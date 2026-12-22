import 'package:flutter/foundation.dart';
import '../api/jellyfin_client.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../podcasts/podcast_service.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';
import 'download_manager.dart';

/// Background smart-download orchestrator that caches inbox podcast episodes
/// (when global auto-download is enabled) and favorite / quick-pick music
/// tracks within the configured storage cap.
class SmartDownloadService {
  SmartDownloadService({
    required this.downloadManager,
    required this.jellyfin,
    required this.podcastService,
    required this.db,
    required this.storage,
  });

  final DownloadManager downloadManager;
  final JellyfinClient jellyfin;
  final PodcastService podcastService;
  final LibraryDb db;
  final AppStorage storage;

  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);

  Future<int> run({
    required AppSettings settings,
    required List<PodcastShow> podcasts,
    int maxNewPerRun = 15,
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
          capMb > 0 ? (capMb * 1024 * 1024 * 0.85).round() : null;

      bool hasRoom() =>
          budgetBytes == null ||
          downloadManager.state.totalBytes < budgetBytes;

      // Phase 1: Global auto-download for podcast inbox episodes only
      if (settings.autoDownloadPodcastInbox) {
        final showSettings = await db.getAllShowSettings();
        final epStates = await db.getEpisodeStates();
        final enabledFeeds = podcasts
            .where((s) => showSettings[s.feedUrl]?.autoAddToInbox ?? true)
            .map((s) => s.feedUrl)
            .toList();
        for (final feedUrl in enabledFeeds) {
          if (added >= maxNewPerRun || !hasRoom()) break;
          try {
            await podcastService.refreshFeedIntoDb(feedUrl, db);
          } catch (_) {}
        }
        if (enabledFeeds.isNotEmpty) {
          final inboxEps = await db
              .watchCachedInboxEpisodes(enabledFeeds, episodeStates: epStates)
              .first;
          for (final ep in inboxEps) {
            if (added >= maxNewPerRun || !hasRoom()) break;
            final st = epStates[ep.id];
            if (st?.played == true || st?.inboxState == -1) continue;
            if (downloadManager.state.isDownloaded(ep.id) ||
                downloadManager.state.isDownloading(ep.id)) {
              continue;
            }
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

      // Phase 2: Favorite & Quick-Pick Music from Jellyfin (fallback: local DB)
      if (jellyfin.isAuthenticated && added < maxNewPerRun && hasRoom()) {
        final candidates = <AudioTrack>[];
        final seenIds = <String>{};

        void addCandidates(Iterable<AudioTrack> tracks) {
          for (final t in tracks) {
            if (t.isUnowned || seenIds.contains(t.id)) continue;
            seenIds.add(t.id);
            candidates.add(t);
          }
        }

        try {
          addCandidates(await jellyfin.getFavoriteTracks());
        } catch (_) {}

        try {
          addCandidates(await db.getTracks(limit: 40));
        } catch (_) {}

        for (final track in candidates) {
          if (added >= maxNewPerRun || !hasRoom()) break;
          if (downloadManager.state.isDownloaded(track.id) ||
              downloadManager.state.isDownloading(track.id)) {
            continue;
          }
          await downloadManager.downloadTrack(
            track,
            maxCapMb: capMb,
            isSmart: true,
          );
          if (downloadManager.state.isDownloaded(track.id)) {
            added++;
          }
        }
      }
    } finally {
      runningNotifier.value = false;
    }

    return added;
  }
}
