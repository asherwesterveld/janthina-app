import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/jellyfin_client.dart';
import '../api/stream_resolver.dart';
import '../audio/app_audio_handler.dart';
import '../cast/cast_manager.dart';
import '../discovery/discovery_service.dart';
import '../downloads/download_manager.dart';
import '../downloads/smart_download_service.dart';
import '../lyrics/lyrics_service.dart';
import '../logging/app_logger.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../models/recommendation_exclusion.dart';
import '../plugin/janthina_plugin_client.dart';
import '../podcasts/ad_skip_service.dart';
import '../podcasts/podcast_service.dart';
import '../services/offline_mutation_service.dart';
import '../services/widget_sync_service.dart';
import '../storage/app_database.dart' show Bookmark;
import '../storage/app_storage.dart';
import '../storage/library_db.dart';
import '../storage/library_repository.dart';

final appStorageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final libraryDbProvider = Provider<LibraryDb>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return LibraryRepository(
    jellyfin: ref.watch(jellyfinClientProvider),
    db: ref.watch(libraryDbProvider),
    storage: ref.watch(appStorageProvider),
  );
});

final downloadManagerProvider = Provider<DownloadManager>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final smartDownloadServiceProvider = Provider<SmartDownloadService>((ref) {
  final adSkip = ref.watch(adSkipServiceProvider);
  return SmartDownloadService(
    downloadManager: ref.watch(downloadManagerProvider),
    jellyfin: ref.watch(jellyfinClientProvider),
    podcastService: ref.watch(podcastServiceProvider),
    db: ref.watch(libraryDbProvider),
    storage: ref.watch(appStorageProvider),
    pluginClient: ref.watch(janthinaPluginClientProvider),
    defaultOnProgress: adSkip == null
        ? null
        : ({
            required String title,
            required String body,
            int current = 0,
            int total = 0,
          }) => adSkip.updateSmartDownloadNotification(
            title: title,
            body: body,
            current: current,
            total: total,
          ),
    onFinished: adSkip == null ? null : adSkip.stopSmartDownloadNotification,
  );
});

final castManagerProvider = Provider<CastManager>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final widgetSyncServiceProvider = Provider<WidgetSyncService?>((ref) => null);

final offlineMutationServiceProvider = Provider<OfflineMutationService>((ref) {
  final service = OfflineMutationService(
    jellyfin: ref.watch(jellyfinClientProvider),
    db: ref.watch(libraryDbProvider),
    isOfflineMode: () => ref.read(settingsProvider).offlineMode,
  );
  return service;
});

final adSkipServiceProvider = Provider<AdSkipService?>((ref) => null);

final discoveryServiceProvider = Provider<DiscoveryService>((ref) {
  final service = DiscoveryService(
    isEnabled: () => ref.read(settingsProvider).enableExternalDiscovery,
  );
  ref.listen<bool>(settingsProvider.select((s) => s.enableExternalDiscovery), (
    _,
    enabled,
  ) {
    if (!enabled) service.clearCache();
  });
  ref.listen<JellyfinSession?>(authProvider, (_, _) {
    service.clearCache();
  });
  ref.onDispose(service.clearCache);
  return service;
});

class FollowedArtistsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() {
    final storage = ref.watch(appStorageProvider);
    final db = ref.watch(libraryDbProvider);
    final legacy = storage.loadFollowedArtists();
    unawaited(
      Future.microtask(() async {
        final rows = await db.getFollowedArtists(includeDeleted: true);
        if (rows.isEmpty && legacy.isNotEmpty) {
          await db.replaceFollowedArtists(legacy);
          state = legacy;
        } else {
          final active = await db.getFollowedArtists();
          state = active;
        }
      }),
    );
    return legacy;
  }

  bool isFollowing(String artistName) {
    final lower = artistName.trim().toLowerCase();
    return state.any((a) => a.trim().toLowerCase() == lower);
  }

  Future<void> toggle(String artistName, {String? artistId}) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return;
    final lower = trimmed.toLowerCase();
    final willFollow = !isFollowing(trimmed);
    final next = !willFollow
        ? state.where((a) => a.trim().toLowerCase() != lower).toList()
        : [trimmed, ...state];
    state = next;
    await ref
        .read(libraryDbProvider)
        .setArtistFollowed(trimmed, willFollow, artistId: artistId);
    await ref.read(appStorageProvider).saveFollowedArtists(next);
    if (artistId != null &&
        artistId.isNotEmpty &&
        !artistId.startsWith('mb_') &&
        !artistId.startsWith('ext_') &&
        ref.read(authProvider) != null) {
      unawaited(
        ref
            .read(offlineMutationServiceProvider)
            .toggleFavorite(artistId, willFollow)
            .catchError((Object e) {
              AppLogger.instance.log(
                'Followed artist favorite toggle sync failed: $e',
                level: 'D',
              );
              return false;
            }),
      );
    }
    if (!ref.read(settingsProvider).offlineMode &&
        ref.read(pluginCapabilitiesProvider).value != null) {
      unawaited(
        ref
            .read(janthinaPluginClientProvider)
            .syncFollowedArtists(next)
            .catchError((Object e) {
              AppLogger.instance.log(
                'Followed artists plugin sync failed: $e',
                level: 'D',
              );
              return null;
            }),
      );
    }
  }

  Future<void> syncWithPlugin() async {
    if (ref.read(settingsProvider).offlineMode ||
        ref.read(pluginCapabilitiesProvider).value == null) {
      return;
    }
    final synced = await ref
        .read(janthinaPluginClientProvider)
        .syncFollowedArtists(state);
    if (synced != null) {
      state = synced;
      await ref.read(libraryDbProvider).replaceFollowedArtists(synced);
    }
  }
}

final followedArtistsProvider =
    NotifierProvider<FollowedArtistsNotifier, List<String>>(
      FollowedArtistsNotifier.new,
    );

class DislikedTracksNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    final storage = ref.watch(appStorageProvider);
    final db = ref.watch(libraryDbProvider);
    final legacy = storage.loadDislikedTrackIds();
    unawaited(
      Future.microtask(() async {
        final existingAll = await db.getDislikedTrackIds(includeDeleted: true);
        if (existingAll.isEmpty && legacy.isNotEmpty) {
          await db.upsertDislikedTrackIds(legacy);
        }
        var current = await db.getDislikedTrackIds();
        state = current;
        final caps = ref.read(pluginCapabilitiesProvider).value;
        if (caps != null) {
          final remote = await ref
              .read(janthinaPluginClientProvider)
              .getDislikedTrackIds();
          if (remote.isNotEmpty) {
            final merged = {...current, ...remote};
            await db.upsertDislikedTrackIds(remote);
            state = merged;
            await storage.saveDislikedTrackIds(merged);
          }
        }
      }),
    );
    return legacy;
  }

  Future<void> toggle(String itemId) async {
    final storage = ref.read(appStorageProvider);
    final db = ref.read(libraryDbProvider);
    final next = Set<String>.from(state);
    final disliked = !next.contains(itemId);
    if (disliked) {
      next.add(itemId);
    } else {
      next.remove(itemId);
    }
    state = next;
    await db.setTrackDisliked(itemId, disliked);
    await storage.saveDislikedTrackIds(next);
    await ref
        .read(janthinaPluginClientProvider)
        .setTrackDisliked(itemId, disliked);
  }
}

final dislikedTracksProvider =
    NotifierProvider<DislikedTracksNotifier, Set<String>>(
      DislikedTracksNotifier.new,
    );

class MediaRequestsNotifier extends Notifier<List<MediaRequestItem>> {
  @override
  List<MediaRequestItem> build() {
    final caps = ref.watch(pluginCapabilitiesProvider).value;
    if (caps?.features.mediaRequests == true) {
      unawaited(Future.microtask(refresh));
    }
    return const [];
  }

  Future<void> refresh() async {
    final caps = ref.read(pluginCapabilitiesProvider).value;
    if (caps?.features.mediaRequests != true) return;
    try {
      final list = await ref
          .read(janthinaPluginClientProvider)
          .getMediaRequests();
      state = list;
    } catch (e) {
      AppLogger.instance.log('MediaRequests refresh failed: $e', level: 'W');
    }
  }

  Future<void> deleteRequest(String id) async {
    state = state.where((r) => r.id != id).toList();
    final caps = ref.read(pluginCapabilitiesProvider).value;
    if (caps?.features.mediaRequests == true && !id.startsWith('local_')) {
      await ref.read(janthinaPluginClientProvider).deleteMediaRequest(id);
    }
  }

  MediaRequestItem? findMatch({
    String? externalId,
    required String title,
    String artist = '',
  }) {
    final ext = externalId?.trim() ?? '';
    final tLower = title.trim().toLowerCase();
    final aLower = artist.trim().toLowerCase();
    for (final r in state) {
      if (ext.isNotEmpty && (r.externalId?.trim() ?? '') == ext) {
        return r;
      }
      if (r.title.trim().toLowerCase() == tLower &&
          (aLower.isEmpty || r.artist.trim().toLowerCase() == aLower)) {
        return r;
      }
    }
    return null;
  }

  Future<bool> toggleRequest({
    required String title,
    String artist = '',
    String? album,
    String kind = 'music',
    String? externalId,
    String? sourceUrl,
    String? notes,
  }) async {
    final existing = findMatch(
      externalId: externalId,
      title: title,
      artist: artist,
    );
    final caps = ref.read(pluginCapabilitiesProvider).value;
    final client = ref.read(janthinaPluginClientProvider);

    if (existing != null) {
      state = state.where((r) => r.id != existing.id).toList();
      if (caps?.features.mediaRequests == true &&
          !existing.id.startsWith('local_')) {
        await client.deleteMediaRequest(existing.id);
      }
      return false;
    }

    if (caps?.features.mediaRequests == true) {
      final created = await client.submitMediaRequest(
        title: title,
        artist: artist,
        album: album,
        kind: kind,
        externalId: externalId,
        sourceUrl: sourceUrl,
        notes: notes,
      );
      if (created != null) {
        state = [created, ...state];
        return true;
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    state = [
      MediaRequestItem(
        id: 'local_$now',
        title: title,
        artist: artist,
        album: album,
        kind: kind,
        externalId: externalId,
        sourceUrl: sourceUrl,
        notes: notes,
        status: 'pending',
        createdAt: now,
      ),
      ...state,
    ];
    return true;
  }
}

final mediaRequestsProvider =
    NotifierProvider<MediaRequestsNotifier, List<MediaRequestItem>>(
      MediaRequestsNotifier.new,
    );

class PinnedItemsNotifier extends Notifier<List<PinnedItem>> {
  @override
  List<PinnedItem> build() {
    final storage = ref.watch(appStorageProvider);
    final db = ref.watch(libraryDbProvider);
    final legacy = storage.loadPinnedItems();
    unawaited(
      Future.microtask(() async {
        final current = await db.getPinnedItems();
        if (current.isEmpty && legacy.isNotEmpty) {
          for (final item in legacy.reversed) {
            await db.setPinnedItem(item, true);
          }
          state = await db.getPinnedItems();
        } else {
          state = current;
        }
      }),
    );
    return legacy;
  }

  bool isPinned(String id, PinnedItemKind kind) {
    return state.any((e) => e.id == id && e.kind == kind);
  }

  Future<bool> togglePin(PinnedItem item) async {
    final exists = isPinned(item.id, item.kind);
    final next = exists
        ? state.where((e) => !(e.id == item.id && e.kind == item.kind)).toList()
        : [item, ...state];
    state = next;
    await ref.read(libraryDbProvider).setPinnedItem(item, !exists);
    await ref.read(appStorageProvider).savePinnedItems(next);
    return !exists;
  }
}

final pinnedItemsProvider =
    NotifierProvider<PinnedItemsNotifier, List<PinnedItem>>(
      PinnedItemsNotifier.new,
    );

final authorPhotoProvider =
    FutureProvider.family<String?, ({String name, String? id})>((
      ref,
      key,
    ) async {
      if (ref.watch(settingsProvider.select((s) => s.offlineMode))) return null;
      if (ref.watch(authProvider) == null) return null;
      return ref
          .read(jellyfinClientProvider)
          .getAuthorPhotoUrl(key.name, authorId: key.id);
    });

final newReleasesProvider = StreamProvider<List<NewReleaseItem>>((ref) async* {
  final storage = ref.watch(appStorageProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  final followed = ref.watch(followedArtistsProvider);
  final artists = ref.watch(artistsProvider).value ?? const <ArtistItem>[];
  final ownedAlbums = ref.watch(albumsProvider).value ?? const <AlbumItem>[];
  final seedNames = followed.isNotEmpty
      ? followed
      : artists.take(5).map((a) => a.name).toList();
  if (seedNames.isEmpty) {
    yield const [];
    return;
  }
  final seedKey = seedNames.join('|').toLowerCase();
  final cached = storage.loadCachedNewReleases(seedKey);
  if (cached != null && cached.isNotEmpty) {
    try {
      yield cached.map(NewReleaseItem.fromJson).toList();
    } catch (e) {
      AppLogger.instance.log('newReleases cache parse failed: $e', level: 'D');
    }
  }
  if (offlineMode) return;
  try {
    final fresh = await ref
        .read(discoveryServiceProvider)
        .fetchNewReleases(artistNames: seedNames, ownedAlbums: ownedAlbums);
    yield fresh;
    unawaited(
      storage.saveCachedNewReleases(
        seedKey,
        fresh.map((e) => e.toJson()).toList(),
      ),
    );
  } catch (e) {
    AppLogger.instance.log('newReleases fetch failed: $e', level: 'W');
    if (cached == null) yield const [];
  }
});

class DownloadsNotifier extends Notifier<DownloadsState> {
  @override
  DownloadsState build() {
    final mgr = ref.watch(downloadManagerProvider);
    void listener() => state = mgr.stateNotifier.value;
    mgr.stateNotifier.addListener(listener);
    ref.onDispose(() => mgr.stateNotifier.removeListener(listener));
    return mgr.stateNotifier.value;
  }
}

final downloadsProvider = NotifierProvider<DownloadsNotifier, DownloadsState>(
  DownloadsNotifier.new,
);

class DownloadProgressNotifier extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() {
    final mgr = ref.watch(downloadManagerProvider);
    void listener() => state = mgr.progressNotifier.value;
    mgr.progressNotifier.addListener(listener);
    ref.onDispose(() => mgr.progressNotifier.removeListener(listener));
    return mgr.progressNotifier.value;
  }
}

final downloadProgressProvider =
    NotifierProvider<DownloadProgressNotifier, Map<String, double>>(
      DownloadProgressNotifier.new,
    );

class CastStateNotifier extends Notifier<CastState> {
  @override
  CastState build() {
    final mgr = ref.watch(castManagerProvider);
    void listener() => state = mgr.stateNotifier.value;
    mgr.stateNotifier.addListener(listener);
    ref.onDispose(() => mgr.stateNotifier.removeListener(listener));
    return mgr.stateNotifier.value;
  }
}

final castStateProvider = NotifierProvider<CastStateNotifier, CastState>(
  CastStateNotifier.new,
);

final jellyfinClientProvider = Provider<JellyfinClient>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final streamResolverProvider = Provider<StreamResolver>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final janthinaPluginClientProvider = Provider<JanthinaPluginClient>((ref) {
  return JanthinaPluginClient(
    jellyfin: ref.watch(jellyfinClientProvider),
    db: ref.watch(libraryDbProvider),
    storage: ref.watch(appStorageProvider),
  );
});

final pluginCapabilitiesCacheProvider =
    Provider<ValueNotifier<PluginCapabilities?>>((ref) {
      final notifier = ValueNotifier<PluginCapabilities?>(null);
      ref.onDispose(notifier.dispose);
      return notifier;
    });

final pluginCapabilitiesProvider = FutureProvider<PluginCapabilities?>((
  ref,
) async {
  final session = ref.watch(authProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  if (session == null || offlineMode) {
    ref.read(pluginCapabilitiesCacheProvider).value = null;
    return null;
  }
  final caps = await ref
      .read(janthinaPluginClientProvider)
      .detectCapabilities();
  if (ref.mounted) {
    ref.read(pluginCapabilitiesCacheProvider).value = caps;
  }
  return caps;
});

bool isChristmasMix(String id) => id == 'christmas' || id == 'kids-christmas';

final recommendationSeasonProvider = Provider.autoDispose((ref) {
  final settings = ref.watch(settingsProvider);
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  Timer schedule() =>
      Timer(midnight.difference(DateTime.now()), ref.invalidateSelf);
  var timer = schedule();
  ref.onCancel(() => timer.cancel());
  ref.onResume(() => timer = schedule());
  ref.onDispose(() => timer.cancel());
  return (
    window: settings.christmasWindowParam,
    active: settings.isChristmasWindowActive(now),
  );
});

final smartMixProvider = FutureProvider.autoDispose
    .family<SmartMixResult?, ({MixRoute route, bool refresh})>((
      ref,
      request,
    ) async {
      final session = ref.watch(authProvider);
      final offlineMode = ref.watch(
        settingsProvider.select((s) => s.offlineMode),
      );
      if (session == null || offlineMode) return null;
      final client = ref.watch(janthinaPluginClientProvider);
      final route = request.route;
      if (route.recommendation) {
        final season = ref.watch(recommendationSeasonProvider);
        if (!season.active && isChristmasMix(route.id)) return null;
        return client.getRecommendationMix(route.id, refresh: request.refresh);
      }
      final caps = await ref.watch(pluginCapabilitiesProvider.future);
      if (!ref.mounted || caps?.features.smartMixes != true) return null;
      return client.getSmartMix(route.id);
    });

final mixCatalogProvider = StreamProvider<List<MixCardItem>>((ref) async* {
  final storage = ref.watch(appStorageProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  final cached = storage.loadCachedMixCatalog();
  if (cached != null && cached.isNotEmpty) {
    try {
      yield cached.map(MixCardItem.fromJson).toList();
    } catch (e) {
      AppLogger.instance.log('mixCatalog cache parse failed: $e', level: 'D');
    }
  }
  final caps = ref.watch(pluginCapabilitiesProvider).value;
  if (caps?.features.smartMixes != true || offlineMode) {
    if (cached == null) yield const [];
    return;
  }
  try {
    final list = await ref.read(janthinaPluginClientProvider).getMixCatalog();
    if (list.isNotEmpty) {
      final previewCounts = list
          .take(3)
          .map((c) => '${c.id}:${c.previewArtworkUrls.length}')
          .join(', ');
      AppLogger.instance.log(
        '[plugin] Loaded ${list.length} mix cards ($previewCounts)',
      );
      yield list;
      unawaited(
        storage.saveCachedMixCatalog(list.map((c) => c.toJson()).toList()),
      );
      return;
    }
  } catch (e) {
    AppLogger.instance.log('[plugin] mixCatalogProvider failed: $e');
  }
  if (cached != null && cached.isNotEmpty) return;
  yield const [
    MixCardItem(
      id: 'supermix',
      endpoint: 'supermix',
      title: 'My Mix',
      subtitle: 'Favorites, top plays & discovery',
      category: 'core',
      accentHex: '#5B4B8A',
    ),
    MixCardItem(
      id: 'on-repeat',
      endpoint: 'on-repeat',
      title: 'On Repeat',
      subtitle: 'Songs you\'ve been playing lately',
      category: 'core',
      accentHex: '#8A3B5E',
    ),
    MixCardItem(
      id: 'explore',
      endpoint: 'explore',
      title: 'Explore Mix',
      subtitle: 'Unheard tracks matching your taste',
      category: 'core',
      accentHex: '#2E6F65',
    ),
    MixCardItem(
      id: 'forgotten-favorites',
      endpoint: 'forgotten-favorites',
      title: 'Forgotten Favorites',
      subtitle: 'Loved & past heavy-rotation tracks',
      category: 'core',
      accentHex: '#3A6B7C',
    ),
    MixCardItem(
      id: 'recently-discovered',
      endpoint: 'recently-discovered',
      title: 'Recently Discovered',
      subtitle: 'Fresh additions with few plays',
      category: 'core',
      accentHex: '#7B4F3B',
    ),
  ];
});

final podcastServiceProvider = Provider<PodcastService>((ref) {
  return PodcastService();
});

final adAnalyzedEpisodesProvider = StreamProvider<Map<String, int>>((ref) {
  return ref.watch(libraryDbProvider).watchAdAnalyzedEpisodeCounts();
});

final lyricsServiceProvider = Provider<LyricsService>((ref) {
  return LyricsService();
});

final audioHandlerProvider = Provider<AppAudioHandler>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

class PlaybackNotifier extends Notifier<PlaybackSnapshot> {
  @override
  PlaybackSnapshot build() {
    final handler = ref.watch(audioHandlerProvider);
    void listener() {
      state = handler.snapshotNotifier.value;
    }

    handler.snapshotNotifier.addListener(listener);
    ref.onDispose(() => handler.snapshotNotifier.removeListener(listener));
    return handler.snapshotNotifier.value;
  }
}

final playbackProvider = NotifierProvider<PlaybackNotifier, PlaybackSnapshot>(
  PlaybackNotifier.new,
);

class PlaybackPositionNotifier extends Notifier<Duration> {
  @override
  Duration build() {
    final handler = ref.watch(audioHandlerProvider);
    void listener() {
      state = handler.positionNotifier.value;
    }

    handler.positionNotifier.addListener(listener);
    ref.onDispose(() => handler.positionNotifier.removeListener(listener));
    return handler.positionNotifier.value;
  }
}

final playbackPositionProvider =
    NotifierProvider<PlaybackPositionNotifier, Duration>(
      PlaybackPositionNotifier.new,
    );

final isMeteredNetworkProvider =
    NotifierProvider<IsMeteredNetworkNotifier, bool>(
      IsMeteredNetworkNotifier.new,
    );

class IsMeteredNetworkNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setMetered(bool metered) {
    if (state == metered) return;
    state = metered;
    final settings = ref.read(settingsProvider);
    ref
        .read(jellyfinClientProvider)
        .setStreamingQuality(
          metered
              ? settings.meteredStreamingQuality
              : settings.streamingQuality,
        );
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(appStorageProvider).loadSettings();
  }

  StreamingQuality _effectiveQuality(AppSettings s) {
    final metered = ref.read(isMeteredNetworkProvider);
    return metered ? s.meteredStreamingQuality : s.streamingQuality;
  }

  void applySynced(AppSettings merged) {
    final prev = state;
    state = merged;
    if (merged.streamingQuality != prev.streamingQuality ||
        merged.meteredStreamingQuality != prev.meteredStreamingQuality) {
      ref
          .read(jellyfinClientProvider)
          .setStreamingQuality(_effectiveQuality(merged));
    }
    if (merged.replayGainEnabled != prev.replayGainEnabled) {
      ref.read(audioHandlerProvider).refreshReplayGain();
    }
  }

  Future<void> update(AppSettings next) async {
    final prev = state;
    state = next;
    await ref.read(appStorageProvider).saveSettings(next);
    if (!ref.mounted) return;
    if (next.offlineMode && !prev.offlineMode && state.offlineMode) {
      await ref.read(audioHandlerProvider).refreshOfflineMode();
      if (!ref.mounted || state != next) return;
    }
    if (next.streamingQuality != prev.streamingQuality ||
        next.meteredStreamingQuality != prev.meteredStreamingQuality) {
      ref
          .read(jellyfinClientProvider)
          .setStreamingQuality(_effectiveQuality(next));
    }
    if (next.replayGainEnabled != prev.replayGainEnabled) {
      ref.read(audioHandlerProvider).refreshReplayGain();
    }
    if (!next.offlineMode &&
        ref
                .read(pluginCapabilitiesCacheProvider)
                .value
                ?.features
                .preferencesSync ==
            true) {
      unawaited(
        ref.read(janthinaPluginClientProvider).syncPreferences(next).catchError(
          (Object e) {
            AppLogger.instance.log(
              'Preferences plugin sync failed: $e',
              level: 'D',
            );
            return null;
          },
        ),
      );
    }
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SessionExpiredNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markExpired() => state = true;
  void clear() => state = false;
}

final sessionExpiredProvider = NotifierProvider<SessionExpiredNotifier, bool>(
  SessionExpiredNotifier.new,
);

// The host destroys the entire old provider tree, including any pushed routes.
// Never publish a new identity into providers that own another profile's DB.
typedef ReplaceRuntime = Future<void> Function(AppStorage next, bool expired);
final replaceRuntimeProvider = Provider<ReplaceRuntime>(
  (ref) => (_, _) async {},
);

class AuthNotifier extends Notifier<JellyfinSession?> {
  bool _changing = false;

  @override
  JellyfinSession? build() {
    final storage = ref.watch(appStorageProvider);
    final client = ref.read(jellyfinClientProvider);
    client.onUnauthorized = () => unawaited(handleUnauthorized());
    ref.onDispose(() => client.onUnauthorized = null);
    return storage.loadSession();
  }

  Future<void> handleUnauthorized() => _leave(expired: true);
  Future<void> logout() => _leave(expired: false);

  Future<void> _leave({required bool expired}) async {
    if (!ref.mounted || _changing || state == null) return;
    _changing = true;
    final storage = ref.read(appStorageProvider);
    final replace = ref.read(replaceRuntimeProvider);
    ref.read(jellyfinClientProvider).detach();
    state = null;
    try {
      await storage.clearSession();
    } finally {
      await replace(storage.forSession(null), expired);
    }
  }

  Future<void> _login(
    Future<JellyfinSession> Function(JellyfinClient) authenticate,
  ) async {
    if (!ref.mounted || _changing || state != null) return;
    _changing = true;
    final client = ref.read(jellyfinClientProvider);
    final storage = ref.read(appStorageProvider);
    final replace = ref.read(replaceRuntimeProvider);
    try {
      final session = await authenticate(client);
      if (!ref.mounted) return;
      final next = storage.forSession(session);
      await next.saveSession(session);
      client.detach();
      await replace(next, false);
    } catch (e) {
      AppLogger.instance.log('Auth login failed: $e', level: 'W');
      _changing = false;
      rethrow;
    }
  }

  Future<void> login({
    required String serverUrl,
    required String username,
    required String password,
    String? serverName,
  }) => _login(
    (client) => client.authenticate(
      serverUrl: serverUrl,
      username: username,
      password: password,
      deviceId: ref.read(appStorageProvider).getOrCreateDeviceId(),
      serverName: serverName,
    ),
  );

  Future<void> loginWithQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
    String? serverName,
  }) => _login(
    (client) => client.authenticateWithQuickConnect(
      serverUrl: serverUrl,
      secret: secret,
      deviceId: deviceId,
      serverName: serverName,
    ),
  );
}

final authProvider = NotifierProvider<AuthNotifier, JellyfinSession?>(
  AuthNotifier.new,
);

class PodcastsNotifier extends Notifier<List<PodcastShow>> {
  @override
  List<PodcastShow> build() {
    unawaited(_loadFromDb());
    return const [];
  }

  Future<void> _loadFromDb() async {
    final shows = await ref.read(libraryDbProvider).getPodcasts();
    state = shows;
  }

  Future<void> reloadFromDb() => _loadFromDb();

  void _triggerPodcastSyncIfAvailable() {
    if (ref.read(settingsProvider).offlineMode) return;
    if (ref.read(pluginCapabilitiesProvider).value?.features.podcastSync ==
        true) {
      unawaited(
        ref.read(janthinaPluginClientProvider).syncPodcasts().catchError((
          Object e,
        ) {
          AppLogger.instance.log('Podcasts plugin sync failed: $e', level: 'D');
          return false;
        }),
      );
    }
  }

  Future<void> subscribe(
    PodcastShow show, {
    List<AudioTrack>? initialEpisodes,
  }) async {
    if (state.any((s) => s.feedUrl == show.feedUrl)) return;
    state = [show, ...state];
    await ref.read(appStorageProvider).clearDeletedPodcast(show.feedUrl);
    final db = ref.read(libraryDbProvider);
    await db.upsertPodcast(show);
    if (initialEpisodes != null && initialEpisodes.isNotEmpty) {
      await db.replacePodcastEpisodes(show.feedUrl, initialEpisodes);
      await db.seedInitialShowInbox(show.feedUrl);
    } else {
      unawaited(
        ref
            .read(podcastServiceProvider)
            .refreshFeedIntoDb(show.feedUrl, db)
            .then((_) async {
              await db.seedInitialShowInbox(show.feedUrl);
              ref.invalidate(podcastInboxProvider);
              _triggerPodcastSyncIfAvailable();
            })
            .catchError((Object e) {
              AppLogger.instance.log(
                'Podcast initial feed refresh failed '
                '(${AppLogger.sanitizeUrlForLog(show.feedUrl)}): '
                '${AppLogger.summarizeErrorForLog(e)}',
                level: 'W',
              );
              return null;
            }),
      );
    }
    ref.invalidate(podcastInboxProvider);
    _triggerPodcastSyncIfAvailable();
  }

  Future<PodcastFeedResult> subscribeByUrl(String feedUrl) async {
    final feed = await ref.read(podcastServiceProvider).fetchFeed(feedUrl);
    final show = feed.show;
    if (show != null) {
      await subscribe(show, initialEpisodes: feed.episodes);
      final db = ref.read(libraryDbProvider);
      await db.updatePodcastHttpCache(
        show.feedUrl,
        etag: feed.etag,
        lastModified: feed.lastModified,
      );
    }
    return feed;
  }

  Future<void> unsubscribe(String feedUrl) async {
    state = state.where((s) => s.feedUrl != feedUrl).toList();
    await ref
        .read(appStorageProvider)
        .recordDeletedPodcast(feedUrl, DateTime.now().millisecondsSinceEpoch);
    await ref.read(libraryDbProvider).deletePodcast(feedUrl);
    _triggerPodcastSyncIfAvailable();
  }
}

final podcastsProvider = NotifierProvider<PodcastsNotifier, List<PodcastShow>>(
  PodcastsNotifier.new,
);

final homeFeedProvider = StreamProvider<HomeFeedData>((ref) async* {
  final session = ref.watch(authProvider);
  if (session == null) {
    yield HomeFeedData.empty;
    return;
  }
  final storage = ref.read(appStorageProvider);
  final cached = storage.loadCachedHomeFeed();
  if (cached != null) {
    yield cached;
  }
  final jf = ref.read(jellyfinClientProvider);
  final db = ref.read(libraryDbProvider);
  try {
    final data = await jf.getHomeData();
    unawaited(storage.saveCachedHomeFeed(data));
    unawaited(db.upsertAlbums(data.latestAlbums));
    unawaited(db.upsertAlbums(data.audiobooks));
    unawaited(db.upsertTracks(data.quickPicks));
    yield data;
  } catch (e) {
    AppLogger.instance.log('homeFeedProvider refresh failed: $e', level: 'D');
    if (cached == null) rethrow;
  }
});

final albumsProvider = StreamProvider<List<AlbumItem>>((ref) {
  if (ref.watch(authProvider) == null) return Stream.value(const []);
  final repo = ref.read(libraryRepositoryProvider);
  unawaited(
    repo.getAlbums().catchError((Object e) {
      AppLogger.instance.log('albumsProvider refresh failed: $e', level: 'D');
      return const <AlbumItem>[];
    }),
  );
  return repo.watchAlbums();
});

final artistsProvider = StreamProvider<List<ArtistItem>>((ref) {
  if (ref.watch(authProvider) == null) return Stream.value(const []);
  final repo = ref.read(libraryRepositoryProvider);
  unawaited(
    repo.getArtists().catchError((Object e) {
      AppLogger.instance.log('artistsProvider refresh failed: $e', level: 'D');
      return const <ArtistItem>[];
    }),
  );
  return repo.watchArtists();
});

final songsProvider = StreamProvider<List<AudioTrack>>((ref) {
  if (ref.watch(authProvider) == null) return Stream.value(const []);
  final repo = ref.read(libraryRepositoryProvider);
  unawaited(
    repo.getSongs().catchError((Object e) {
      AppLogger.instance.log('songsProvider refresh failed: $e', level: 'D');
      return const <AudioTrack>[];
    }),
  );
  return repo.watchSongs();
});

final playlistsProvider = StreamProvider<List<PlaylistItem>>((ref) {
  if (ref.watch(authProvider) == null) return Stream.value(const []);
  final repo = ref.read(libraryRepositoryProvider);
  unawaited(
    repo.getPlaylists().catchError((Object e) {
      AppLogger.instance.log(
        'playlistsProvider refresh failed: $e',
        level: 'D',
      );
      return const <PlaylistItem>[];
    }),
  );
  return repo.watchPlaylists();
});

final audiobooksProvider = StreamProvider<List<AlbumItem>>((ref) {
  if (ref.watch(authProvider) == null) return Stream.value(const []);
  final repo = ref.read(libraryRepositoryProvider);
  unawaited(
    repo.getAudiobooks().catchError((Object e) {
      AppLogger.instance.log(
        'audiobooksProvider refresh failed: $e',
        level: 'D',
      );
      return const <AlbumItem>[];
    }),
  );
  return repo.watchAudiobooks();
});

typedef EffectiveMediaVisibility = ({
  bool isConnected,
  bool hasMusic,
  bool hasAudiobooks,
  bool showMusic,
  bool showAudiobooks,
  bool showPodcasts,
});

/// Effective media-type visibility combining connection state, synced settings,
/// and whether music/audiobooks actually exist in the local library mirror.
final effectiveMediaVisibilityProvider = Provider<EffectiveMediaVisibility>((
  ref,
) {
  final isConnected = ref.watch(authProvider) != null;
  if (!isConnected) {
    return (
      isConnected: false,
      hasMusic: false,
      hasAudiobooks: false,
      showMusic: false,
      showAudiobooks: false,
      showPodcasts: true,
    );
  }
  final settings = ref.watch(settingsProvider);
  final hasSongs = ref.watch(
    songsProvider.select((s) => (s.value ?? const []).isNotEmpty),
  );
  final hasAlbums = ref.watch(
    albumsProvider.select((s) => (s.value ?? const []).isNotEmpty),
  );
  final hasPlaylists = ref.watch(
    playlistsProvider.select((s) => (s.value ?? const []).isNotEmpty),
  );
  final hasHomeMusic = ref.watch(
    homeFeedProvider.select(
      (s) =>
          (s.value?.quickPicks.isNotEmpty ?? false) ||
          (s.value?.latestAlbums.isNotEmpty ?? false),
    ),
  );
  final hasBooks = ref.watch(
    audiobooksProvider.select((s) => (s.value ?? const []).isNotEmpty),
  );
  final hasHomeAudiobooks = ref.watch(
    homeFeedProvider.select((s) => s.value?.audiobooks.isNotEmpty ?? false),
  );
  final hasMusic = hasSongs || hasAlbums || hasPlaylists || hasHomeMusic;
  final hasAudiobooks = hasBooks || hasHomeAudiobooks;

  final showMusic = settings.showMusic && hasMusic;
  final showAudiobooks = settings.showAudiobooks && hasAudiobooks;
  final showPodcasts = settings.showPodcasts || (!showMusic && !showAudiobooks);

  return (
    isConnected: true,
    hasMusic: hasMusic,
    hasAudiobooks: hasAudiobooks,
    showMusic: showMusic,
    showAudiobooks: showAudiobooks,
    showPodcasts: showPodcasts,
  );
});

class OpenLoginRequestNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void request() => state++;
}

final openLoginRequestProvider =
    NotifierProvider<OpenLoginRequestNotifier, int>(
      OpenLoginRequestNotifier.new,
    );

class FavoritesNotifier extends Notifier<List<AudioTrack>> {
  final Map<String, ({AudioTrack track, DateTime at})> _pendingAdds = {};
  final Map<String, DateTime> _pendingRemoves = {};
  static const _grace = Duration(seconds: 15);

  @override
  List<AudioTrack> build() {
    final session = ref.watch(authProvider);
    if (session == null) return const [];
    unawaited(_refresh());
    return const [];
  }

  Future<void> _refresh() async {
    try {
      final list = await ref.read(jellyfinClientProvider).getFavoriteTracks();
      AppLogger.instance.log(
        'FavoritesNotifier refreshed: ${list.length} server tracks',
        level: 'D',
      );
      final now = DateTime.now();
      _pendingAdds.removeWhere((_, v) => now.difference(v.at) > _grace);
      _pendingRemoves.removeWhere((_, at) => now.difference(at) > _grace);

      final filtered = list
          .where((t) => !_pendingRemoves.containsKey(t.id))
          .toList();
      final byId = {for (final t in filtered) t.id: t};
      final recentIds = ref.read(appStorageProvider).loadRecentFavoriteIds();
      final recentTracks = <AudioTrack>[];
      final placed = <String>{};
      for (final id in recentIds) {
        final match = byId[id];
        if (match != null && placed.add(id)) {
          recentTracks.add(match);
        }
      }
      final rest = filtered.where((t) => !placed.contains(t.id)).toList();
      final ordered = [...recentTracks, ...rest];
      final existingIds = ordered.map((t) => t.id).toSet();
      final missingAdds = _pendingAdds.values
          .where((v) => !existingIds.contains(v.track.id))
          .map((v) => v.track)
          .toList();
      state = [...missingAdds, ...ordered];
    } catch (e) {
      AppLogger.instance.log(
        'FavoritesNotifier refresh failed: $e',
        level: 'W',
      );
    }
  }

  Future<void> refresh() => _refresh();

  void toggleOptimistic(AudioTrack track) {
    final now = DateTime.now();
    unawaited(
      ref
          .read(appStorageProvider)
          .recordRecentFavorite(track.id, track.isFavorite),
    );
    if (track.isFavorite) {
      _pendingRemoves.remove(track.id);
      _pendingAdds[track.id] = (track: track, at: now);
      if (!state.any((t) => t.id == track.id)) {
        state = [track, ...state];
      }
    } else {
      _pendingAdds.remove(track.id);
      _pendingRemoves[track.id] = now;
      state = state.where((t) => t.id != track.id).toList();
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<AudioTrack>>(
  FavoritesNotifier.new,
);

final resumePositionsProvider =
    StreamProvider<Map<String, ResumePositionRecord>>((ref) {
      return ref.watch(libraryDbProvider).watchAllResumePositionRecords();
    });

final episodeStatesProvider = StreamProvider<Map<String, EpisodeStateRecord>>(
  (ref) => ref.read(libraryDbProvider).watchEpisodeStates(),
);

final podcastInboxRefreshProvider = FutureProvider<void>((ref) async {
  final shows = ref.watch(podcastsProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  if (shows.isEmpty || offlineMode) return;
  final db = ref.read(libraryDbProvider);
  final svc = ref.read(podcastServiceProvider);
  final showSettings = await db.getAllShowSettings();
  final enabledShows = shows
      .where((s) => showSettings[s.feedUrl]?.autoAddToInbox ?? true)
      .toList();
  if (enabledShows.isEmpty) return;
  await svc.refreshFeedsBounded(
    enabledShows.map((s) => s.feedUrl).toList(),
    db,
  );
});

Future<void> setPodcastEpisodeInInbox(
  WidgetRef ref,
  String episodeId,
  bool inInbox,
) async {
  await ref.read(libraryDbProvider).setEpisodeInInbox(episodeId, inInbox);
  if (!inInbox && ref.read(downloadsProvider).isDownloaded(episodeId)) {
    await ref.read(downloadManagerProvider).deleteDownload(episodeId);
  }
  ref.invalidate(podcastInboxProvider);
}

final podcastInboxProvider = StreamProvider<List<AudioTrack>>((ref) async* {
  final shows = ref.watch(podcastsProvider);
  if (shows.isEmpty) {
    yield const [];
    return;
  }
  // Trigger network feed refresh independently of episodeStatesProvider.
  ref.watch(podcastInboxRefreshProvider);
  final episodeStates =
      ref.watch(episodeStatesProvider).value ??
      const <String, EpisodeStateRecord>{};
  final db = ref.read(libraryDbProvider);

  final showSettings = await db.getAllShowSettings();
  final enabledShows = shows
      .where((s) => showSettings[s.feedUrl]?.autoAddToInbox ?? true)
      .toList();
  if (enabledShows.isEmpty) {
    yield const [];
    return;
  }

  final feedUrls = enabledShows.map((s) => s.feedUrl).toList();
  yield* db
      .watchCachedInboxEpisodes(feedUrls, episodeStates: episodeStates)
      .map(
        (episodes) => episodes.where((ep) {
          final st = episodeStates[ep.id];
          return st == null || st.inboxState != -1;
        }).toList(),
      );
});

typedef LyricsRequest = ({
  String id,
  String title,
  String artist,
  String? album,
  int durationMs,
  MediaKind kind,
});

final lyricsProvider = FutureProvider.autoDispose
    .family<LyricsResult?, LyricsRequest>((ref, req) async {
      final svc = ref.read(lyricsServiceProvider);
      final jf = ref.read(jellyfinClientProvider);
      final allowExternal = ref.watch(
        settingsProvider.select((s) => s.enableExternalLyrics),
      );
      final track = AudioTrack(
        id: req.id,
        title: req.title,
        artist: req.artist,
        album: req.album,
        duration: Duration(milliseconds: req.durationMs),
        kind: req.kind,
      );
      return svc.getLyrics(track, jf, allowExternalFallback: allowExternal);
    });

const int _kMaxAlbumArtSchemeCache = 64;
final Map<String, ColorScheme> _albumArtSchemeCache = {};

/// Synchronous lookup for a previously computed album-art [ColorScheme] so
/// track swipes can apply the cached palette on frame 0 with no async flash.
ColorScheme? peekCachedAlbumArtScheme(String? url, Brightness brightness) {
  if (url == null || url.isEmpty) return null;
  final key = '${brightness.name}|$url';
  final hit = _albumArtSchemeCache.remove(key);
  if (hit != null) {
    _albumArtSchemeCache[key] = hit;
  }
  return hit;
}

final albumArtSchemeProvider = FutureProvider.autoDispose
    .family<ColorScheme?, ({String? url, Brightness brightness})>((
      ref,
      req,
    ) async {
      final artworkUrl = req.url;
      if (artworkUrl == null || artworkUrl.isEmpty) return null;
      final cacheKey = '${req.brightness.name}|$artworkUrl';
      final cached = _albumArtSchemeCache.remove(cacheKey);
      if (cached != null) {
        _albumArtSchemeCache[cacheKey] = cached;
        return cached;
      }
      try {
        final scheme = await ColorScheme.fromImageProvider(
          provider: ResizeImage(
            CachedNetworkImageProvider(artworkUrl),
            width: 64,
            height: 64,
          ),
          brightness: req.brightness,
        );
        _albumArtSchemeCache[cacheKey] = scheme;
        while (_albumArtSchemeCache.length > _kMaxAlbumArtSchemeCache) {
          _albumArtSchemeCache.remove(_albumArtSchemeCache.keys.first);
        }
        return scheme;
      } catch (e) {
        AppLogger.instance.log(
          'albumArtSchemeProvider failed ($artworkUrl): $e',
          level: 'D',
        );
        return null;
      }
    });

/// All bookmarks (both whole-item `positionMs == -1` and timestamped `positionMs >= 0`).
final allBookmarksProvider = FutureProvider<List<Bookmark>>((ref) async {
  return ref.read(libraryDbProvider).getAllBookmarks();
});

final allPodcastEpisodesProvider = FutureProvider<List<AudioTrack>>((
  ref,
) async {
  ref.watch(podcastsProvider);
  return ref.read(libraryDbProvider).getAllCachedPodcastEpisodes();
});

// =============================================================================
// Sprint 6: Recommendations, Speed Dial, Mix Hub, Exclusions & Telemetry
// =============================================================================

class ExcludedRecommendationsNotifier extends Notifier<Set<String>> {
  late Set<RecommendationExclusion> _entries;
  int _revision = 0;
  bool _writing = false;
  Future<void>? _loading;

  @override
  Set<String> build() {
    final storage = ref.watch(appStorageProvider);
    final session = ref.watch(authProvider);
    final offline = ref.watch(settingsProvider.select((s) => s.offlineMode));
    final revision = ++_revision;
    _loading = null;
    _writing = false;
    _entries = session == null ? {} : storage.loadRecommendationExclusions();
    if (session != null && !offline) {
      unawaited(
        Future.microtask(() {
          if (ref.mounted && revision == _revision) unawaited(refresh());
        }),
      );
    }
    return _ids;
  }

  Set<String> get _ids => _entries.map((e) => e.id).toSet();

  bool contains(String itemId, String kind) {
    final entry = parseExclusion(itemId, kind);
    return entry != null &&
        (_entries.contains(entry) ||
            _entries.contains((kind: null, id: entry.id)));
  }

  bool get _online =>
      ref.read(authProvider) != null && !ref.read(settingsProvider).offlineMode;

  Future<void> refresh() {
    if (!_online || _writing) return Future.value();
    final revision = _revision;
    return _loading ??= _refresh(revision).whenComplete(() {
      if (revision == _revision) _loading = null;
    });
  }

  Future<void> _refresh(int revision) async {
    final remote = await ref.read(janthinaPluginClientProvider).getExclusions();
    if (!ref.mounted || revision != _revision || remote == null) return;
    if (remote.length == _entries.length && remote.containsAll(_entries)) {
      return;
    }
    await _publish(remote);
  }

  Future<void> _publish(Set<RecommendationExclusion> entries) async {
    final storage = ref.read(appStorageProvider);
    _entries = entries;
    state = _ids;
    ref.invalidate(speedDialProvider);
    ref.invalidate(mixHubProvider);
    ref.invalidate(smartMixProvider);
    try {
      await storage.saveRecommendationExclusions(entries);
    } catch (e) {
      // The server already confirmed the action. Don't invite a second toggle.
      AppLogger.instance.log(
        '[plugin] Could not cache recommendation exclusions: $e',
        level: 'W',
      );
    }
  }

  // Apply the action shown in the menu, even if a refresh finished mid-tap.
  Future<bool> toggle(
    String itemId, {
    String itemKind = 'song',
    bool? exclude,
  }) async {
    final entry = parseExclusion(itemId, itemKind);
    if (entry == null || !_online || _writing) return false;
    final desired = exclude ?? !contains(itemId, itemKind);
    final revision = ++_revision;
    _loading =
        null; // A GET issued before this write cannot replace its result.
    _writing = true;
    try {
      final confirmed = await ref
          .read(janthinaPluginClientProvider)
          .setExcluded(entry.id, desired, itemKind: entry.kind!);
      if (!confirmed || !ref.mounted || revision != _revision) return false;
      final next = {..._entries}..remove((kind: null, id: entry.id));
      if (desired) {
        next.add(entry);
      } else {
        next.remove(entry);
      }
      await _publish(next);
      return true;
    } finally {
      if (revision == _revision) _writing = false;
    }
  }
}

final excludedRecommendationsProvider =
    NotifierProvider<ExcludedRecommendationsNotifier, Set<String>>(
      ExcludedRecommendationsNotifier.new,
    );

class SpeedDialRefreshEpochNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final speedDialRefreshEpochProvider =
    NotifierProvider<SpeedDialRefreshEpochNotifier, int>(
      SpeedDialRefreshEpochNotifier.new,
    );

final speedDialProvider = FutureProvider.autoDispose
    .family<SpeedDialResponse?, String?>((ref, mood) async {
      final refreshEpoch = ref.watch(speedDialRefreshEpochProvider);
      final settings = ref.watch(
        settingsProvider.select(
          (s) => (offline: s.offlineMode, quota: s.kidsSpeedDialQuota),
        ),
      );
      final season = ref.watch(recommendationSeasonProvider);
      if (mood == 'christmas' && !season.active) return null;
      final session = ref.watch(authProvider);
      if (session == null) return null;
      final storage = ref.watch(appStorageProvider);
      final options = '${settings.quota}:${season.window}:${season.active}';
      SpeedDialResponse? scoped(SpeedDialResponse? response) {
        if (response == null || response.activeMood != mood) return null;
        if (response.christmasActive && !season.active) return null;
        if (mood == 'christmas' && !response.christmasActive) return null;
        return SpeedDialResponse(
          activeMood: mood,
          christmasActive: response.christmasActive,
          kidsQuota: response.kidsQuota,
          fromCache: response.fromCache,
          tiles: response.tiles.where((tile) {
            final holiday = isChristmasMix(tile.mixId ?? '');
            if (holiday && !response.christmasActive) return false;
            if (mood == 'christmas' && tile.isMix && !holiday) return false;
            final kids = tile.lane == 'kids';
            if (mood != null && kids != (mood == 'kids')) return false;
            return !tile.isMix || (tile.mixId?.startsWith('kids-') == kids);
          }).toList(),
        );
      }

      if (settings.offline) {
        final cached = storage.loadCachedSpeedDial(mood, options);
        if (cached == null) return null;
        final response = SpeedDialResponse.fromJson(cached);
        return scoped(response);
      }

      final client = ref.watch(janthinaPluginClientProvider);
      var current = true;
      ref.onDispose(() => current = false);
      final response = scoped(
        await client.getSpeedDial(
          mood: mood,
          kidsQuota: settings.quota,
          christmasWindow: season.window,
          refresh: refreshEpoch > 0,
        ),
      );
      if (response == null) return null;
      if (current) {
        try {
          await storage.saveCachedSpeedDial(mood, options, {
            'activeMood': response.activeMood,
            'christmasActive': response.christmasActive,
            'kidsQuota': response.kidsQuota,
            'fromCache': true,
            'tiles': [
              for (final tile in response.tiles)
                {
                  'id': tile.id,
                  'tileType': tile.tileType,
                  'title': tile.title,
                  'subtitle': tile.subtitle,
                  'badge': tile.badge,
                  'lane': tile.lane,
                  'score': tile.score,
                  'endpoint': tile.endpoint,
                  'mixId': tile.mixId,
                  'artworkItemId': tile.artworkItemId,
                  'previewArtworkIds': tile.previewArtworkIds,
                  'trackIds': tile.trackIds,
                },
            ],
          });
        } catch (e) {
          // Persistence is optional; it must not discard a valid online result.
          AppLogger.instance.log(
            'SpeedDial cache write failed: $e',
            level: 'D',
          );
        }
      }
      return response;
    });

final mixHubProvider = FutureProvider.autoDispose<MixHubResponse?>((ref) async {
  final session = ref.watch(authProvider);
  final offlineMode = ref.watch(settingsProvider.select((s) => s.offlineMode));
  if (session == null || offlineMode) return null;
  final season = ref.watch(recommendationSeasonProvider);
  final hub = await ref
      .watch(janthinaPluginClientProvider)
      .getMixHub(christmasWindow: season.window);
  if (hub == null) return null;
  final active = season.active && hub.christmasActive;
  final sections = <MixHubSection>[];
  for (final section in hub.sections) {
    final mixes = section.mixes.where((mix) {
      if (!active && isChristmasMix(mix.id)) return false;
      if (section.id == 'kids') return mix.id.startsWith('kids-');
      if (section.id == 'seasonal') return active && isChristmasMix(mix.id);
      return !mix.id.startsWith('kids-');
    }).toList();
    if (mixes.isNotEmpty) {
      sections.add(
        MixHubSection(id: section.id, title: section.title, mixes: mixes),
      );
    }
  }
  return MixHubResponse(christmasActive: active, sections: sections);
});
