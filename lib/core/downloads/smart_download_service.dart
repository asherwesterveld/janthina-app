import 'package:flutter/foundation.dart';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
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
    this.defaultOnProgress,
    this.onFinished,
  });

  final DownloadManager downloadManager;
  final JellyfinClient jellyfin;
  final PodcastService podcastService;
  final LibraryDb db;
  final AppStorage storage;
  final JanthinaPluginClient? pluginClient;
  final SmartDownloadProgressCallback? defaultOnProgress;
  final Future<void> Function()? onFinished;

  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);
  bool lastRunHitCap = false;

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
    lastRunHitCap = false;
    var added = 0;

    try {
      final capMb = settings.smartDownloadCapMb;
      final int? budgetBytes = capMb > 0
          ? (capMb * 1024 * 1024 * 0.95).round()
          : null;
      final musicCap = maxNewPerRun ?? (capMb > 0 ? 500 : 80);

      bool hasRoom() =>
          budgetBytes == null || downloadManager.state.totalBytes < budgetBytes;

      bool hasRoomForPodcasts() {
        if (budgetBytes == null) return true;
        final nonEvictableBytes = downloadManager.state.items.values
            .where((d) => !(d.isSmart && d.kind != MediaKind.podcast))
            .fold<int>(0, (sum, d) => sum + d.sizeBytes);
        return nonEvictableBytes < budgetBytes;
      }

      final progressCb = onProgress ?? defaultOnProgress;
      DateTime? lastProgressAt;
      Future<void> emitProgress({
        required String title,
        required String body,
        int current = 0,
        int total = 0,
        bool force = false,
      }) async {
        if (progressCb == null) return;
        final now = DateTime.now();
        if (!force &&
            total > 0 &&
            current > 0 &&
            current < total &&
            lastProgressAt != null &&
            now.difference(lastProgressAt!) <
                const Duration(milliseconds: 600)) {
          return;
        }
        lastProgressAt = now;
        await progressCb(
          title: title,
          body: body,
          current: current,
          total: total,
        );
      }

      await emitProgress(
        title: 'Smart Downloads in progress',
        body: 'Checking podcast inbox & music...',
        force: true,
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
          if (!hasRoomForPodcasts()) {
            lastRunHitCap = true;
            break;
          }
          try {
            await podcastService.refreshFeedIntoDb(feedUrl, db);
          } catch (e) {
            AppLogger.instance.log(
              'SmartDownload podcast feed refresh failed ($feedUrl): $e',
              level: 'D',
            );
          }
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
          var consecutiveFailures = 0;
          for (var i = 0; i < missingPods.length; i++) {
            if (!hasRoomForPodcasts()) {
              lastRunHitCap = true;
              break;
            }
            if (consecutiveFailures >= 3) break;
            final ep = missingPods[i];
            await emitProgress(
              title:
                  'Smart Downloads · Podcasts (${i + 1}/${missingPods.length})',
              body: ep.title,
              current: i,
              total: missingPods.length,
              force: i == 0,
            );
            await downloadManager.downloadTrack(
              ep,
              maxCapMb: capMb,
              isSmart: true,
            );
            if (downloadManager.state.isDownloaded(ep.id)) {
              added++;
              consecutiveFailures = 0;
            } else {
              consecutiveFailures++;
            }
          }
        }
      }

      // Phase 2: For You → My Mix / On Repeat → Favorites → Recently Played
      if (jellyfin.isAuthenticated && !hasRoom()) {
        lastRunHitCap = true;
      } else if (jellyfin.isAuthenticated) {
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
            } catch (e) {
              AppLogger.instance.log(
                'SmartDownload mix fetch failed ($mixId): $e',
                level: 'D',
              );
            }
          }
        }

        // 2c. Favorites
        try {
          addCandidates(await jellyfin.getFavoriteTracks(limit: 200));
        } catch (e) {
          AppLogger.instance.log(
            'SmartDownload favorites fetch failed: $e',
            level: 'W',
          );
        }

        // 2d. Recently played
        try {
          addCandidates(await jellyfin.getRecentlyPlayed(limit: 60));
        } catch (e) {
          AppLogger.instance.log(
            'SmartDownload recently played fetch failed: $e',
            level: 'W',
          );
        }

        final missingMusic = candidates.where((t) {
          return !downloadManager.state.isDownloaded(t.id) &&
              !downloadManager.state.isDownloading(t.id);
        }).toList();

        var musicAdded = 0;
        var consecutiveFailures = 0;
        for (var i = 0; i < missingMusic.length; i++) {
          if (musicAdded >= musicCap ||
              !hasRoom() ||
              consecutiveFailures >= 3) {
            break;
          }
          final track = missingMusic[i];
          await emitProgress(
            title: 'Smart Downloads · Music (${i + 1}/${missingMusic.length})',
            body: '${track.title} · ${track.artist}',
            current: i,
            total: missingMusic.length,
            force: i == 0 || i == missingMusic.length - 1,
          );
          await downloadManager.downloadTrack(
            track,
            maxCapMb: capMb,
            isSmart: true,
          );
          if (downloadManager.state.isDownloaded(track.id)) {
            added++;
            musicAdded++;
            consecutiveFailures = 0;
          } else {
            consecutiveFailures++;
          }
        }
      }
    } finally {
      runningNotifier.value = false;
      if (onProgress == null && onFinished != null) {
        await onFinished!();
      }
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
      } catch (e) {
        AppLogger.instance.log(
          'SmartDownload SpeedDial fetch failed: $e',
          level: 'D',
        );
      }
    }
    if (dial == null) {
      final now = DateTime.now();
      final options =
          '${settings.kidsSpeedDialQuota}:${settings.christmasWindowParam}:${settings.isChristmasWindowActive(now)}';
      final cached = storage.loadCachedSpeedDial(null, options);
      if (cached != null) {
        try {
          dial = SpeedDialResponse.fromJson(cached);
        } catch (e) {
          AppLogger.instance.log(
            'SmartDownload SpeedDial cache parse failed: $e',
            level: 'W',
          );
        }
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
          } catch (e) {
            AppLogger.instance.log(
              'SmartDownload SpeedDial mix fetch failed ($mixId): $e',
              level: 'D',
            );
          }
        }
      } else if (tile.tileType == 'album' && tile.id.isNotEmpty) {
        try {
          addCandidates(await jellyfin.getAlbumTracks(tile.id));
        } catch (e) {
          AppLogger.instance.log(
            'SmartDownload SpeedDial album fetch failed (${tile.id}): $e',
            level: 'D',
          );
        }
      } else if (tile.trackIds.isNotEmpty) {
        trackIds.addAll(tile.trackIds);
      } else if (tile.id.isNotEmpty) {
        trackIds.add(tile.id);
      }
    }
    if (trackIds.isNotEmpty) {
      try {
        addCandidates(await jellyfin.getTracksByIds(trackIds));
      } catch (e) {
        AppLogger.instance.log(
          'SmartDownload SpeedDial tracks fetch failed: $e',
          level: 'D',
        );
      }
    }
  }
}
