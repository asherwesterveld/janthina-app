import 'package:flutter/foundation.dart';
import '../api/jellyfin_client.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../plugin/janthina_plugin_client.dart';
import '../podcasts/podcast_service.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';
import 'download_manager.dart';

typedef SmartDownloadProgressCallback = Future<void> Function({
  required String title,
  required String body,
  int current,
  int total,
});

/// YouTube Music–style smart-download orchestrator.
///
/// Priority order:
/// 1. Manual downloads (never auto-evicted)
/// 2. Podcast inbox episodes (when global auto-download is enabled)
/// 3. For You (Speed Dial) items: tracks, albums & mixes
/// 4. Core mixes: My Mix (`supermix`) and On Repeat (`on-repeat`)
/// 5. Favorites
/// 6. Recently played tracks
///
/// Fills up to 95% of `settings.smartDownloadCapMb` (or up to 80 music tracks
/// per run when cap is unlimited).
class SmartDownloadService {
  SmartDownloadService({
    required this.downloadManager,
    required this.jellyfin,
    required this.podcastService,
    required this.db,
    required this.storage,
    this.pluginClient,
  });

  final DownloadManager downloadManager;
  final JellyfinClient jellyfin;
  final PodcastService podcastService;
  final LibraryDb db;
  final AppStorage storage;
  final JanthinaPluginClient? pluginClient;

  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);

  Future<int> run({
    required AppSettings settings,
    required List<PodcastShow> podcasts,
    int? maxNewPerRun,
    SmartDownloadProgressCallback? onProgress,
  }) async {
    if (runningNotifier.value ||
        settings.offlineMode ||
        !settings.smartDownloadsEnabled) {
      return 0;
    }

    runningNotifier.value = true;
    var added = 0;

    try {
      final capMb = settings.smartDownloadCapMb;
      final int? budgetBytes =
          capMb > 0 ? (capMb * 1024 * 1024 * 0.95).round() : null;
      final musicCap = maxNewPerRun ?? (capMb > 0 ? 500 : 80);

      bool hasRoom() =>
          budgetBytes == null ||
          downloadManager.state.totalBytes < budgetBytes;

      await onProgress?.call(
        title: 'Smart Downloads',
        body: 'Checking podcast inbox & music...',
      );

      // Phase 1: Podcast inbox episodes (prioritized ahead of smart music)
      if (settings.autoDownloadPodcastInbox) {
        final showSettings = await db.getAllShowSettings();
        final epStates = await db.getEpisodeStates();
        final enabledFeeds = podcasts
            .where((s) => showSettings[s.feedUrl]?.autoAddToInbox ?? true)
            .map((s) => s.feedUrl)
            .toList();
        for (final feedUrl in enabledFeeds) {
          if (!hasRoom()) break;
          try {
            await podcastService.refreshFeedIntoDb(feedUrl, db);
          } catch (_) {}
        }
        if (enabledFeeds.isNotEmpty) {
          final inboxEps = await db
              .watchCachedInboxEpisodes(enabledFeeds, episodeStates: epStates)
              .first;
          final missingPods = inboxEps.where((ep) {
            final st = epStates[ep.id];
            if (st?.played == true || st?.inboxState == -1) return false;
            return !downloadManager.state.isDownloaded(ep.id) &&
                !downloadManager.state.isDownloading(ep.id);
          }).toList();
          for (var i = 0; i < missingPods.length; i++) {
            if (!hasRoom()) break;
            final ep = missingPods[i];
            await onProgress?.call(
              title: 'Smart Downloads · Podcasts (${i + 1}/${missingPods.length})',
              body: ep.title,
              current: i,
              total: missingPods.length,
            );
            await downloadManager.downloadTrack(
              ep,
              maxCapMb: capMb,
              isSmart: true,
            );
            if (downloadManager.state.isDownloaded(ep.id)) {
              added++;
            }
          }
        }
      }

      // Phase 2: For You → My Mix / On Repeat → Favorites → Recently Played
      if (jellyfin.isAuthenticated && hasRoom()) {
        final candidates = <AudioTrack>[];
        final seenIds = <String>{};

        void addCandidates(Iterable<AudioTrack> tracks) {
          for (final t in tracks) {
            if (t.isUnowned || t.kind != MediaKind.music) continue;
            if (!seenIds.add(t.id)) continue;
            candidates.add(t);
          }
        }

        // 2a. For You (Speed Dial) items
        await _collectForYouCandidates(settings, addCandidates);

        // 2b. Core mixes: My Mix (supermix) & On Repeat
        final pc = pluginClient;
        if (pc != null) {
          for (final mixId in const ['supermix', 'on-repeat']) {
            try {
              final mix = await pc.getRecommendationMix(mixId);
              if (mix != null) addCandidates(mix.tracks);
            } catch (_) {}
          }
        }

        // 2c. Favorites
        try {
          addCandidates(await jellyfin.getFavoriteTracks(limit: 200));
        } catch (_) {}

        // 2d. Recently played
        try {
          addCandidates(await jellyfin.getRecentlyPlayed(limit: 60));
        } catch (_) {}

        final missingMusic = candidates.where((t) {
          return !downloadManager.state.isDownloaded(t.id) &&
              !downloadManager.state.isDownloading(t.id);
        }).toList();

        var musicAdded = 0;
        for (var i = 0; i < missingMusic.length; i++) {
          if (musicAdded >= musicCap || !hasRoom()) break;
          final track = missingMusic[i];
          await onProgress?.call(
            title: 'Smart Downloads · Music (${i + 1}/${missingMusic.length})',
            body: '${track.title} · ${track.artist}',
            current: i,
            total: missingMusic.length,
          );
          await downloadManager.downloadTrack(
            track,
            maxCapMb: capMb,
            isSmart: true,
          );
          if (downloadManager.state.isDownloaded(track.id)) {
            added++;
            musicAdded++;
          }
        }
      }
    } finally {
      runningNotifier.value = false;
    }

    return added;
  }

  Future<void> _collectForYouCandidates(
    AppSettings settings,
    void Function(Iterable<AudioTrack>) addCandidates,
  ) async {
    final pc = pluginClient;
    SpeedDialResponse? dial;
    if (pc != null) {
      try {
        dial = await pc.getSpeedDial(
          kidsQuota: settings.kidsSpeedDialQuota,
          christmasWindow: settings.christmasWindowParam,
        );
      } catch (_) {}
    }
    if (dial == null) {
      final now = DateTime.now();
      final options =
          '${settings.kidsSpeedDialQuota}:${settings.christmasWindowParam}:${settings.isChristmasWindowActive(now)}';
      final cached = storage.loadCachedSpeedDial(null, options);
      if (cached != null) {
        try {
          dial = SpeedDialResponse.fromJson(cached);
        } catch (_) {}
      }
    }
    if (dial == null) return;

    final trackIds = <String>[];
    for (final tile in dial.tiles) {
      if (tile.isMix) {
        final mixId = tile.mixId;
        if (mixId != null && mixId.isNotEmpty && pc != null) {
          try {
            final mix = await pc.getRecommendationMix(mixId);
            if (mix != null) addCandidates(mix.tracks);
          } catch (_) {}
        }
      } else if (tile.tileType == 'album' && tile.id.isNotEmpty) {
        try {
          addCandidates(await jellyfin.getAlbumTracks(tile.id));
        } catch (_) {}
      } else if (tile.trackIds.isNotEmpty) {
        trackIds.addAll(tile.trackIds);
      } else if (tile.id.isNotEmpty) {
        trackIds.add(tile.id);
      }
    }
    if (trackIds.isNotEmpty) {
      try {
        addCandidates(await jellyfin.getTracksByIds(trackIds));
      } catch (_) {}
    }
  }
}
