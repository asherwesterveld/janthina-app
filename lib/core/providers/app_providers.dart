import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/jellyfin_client.dart';
import '../audio/app_audio_handler.dart';
import '../cast/cast_manager.dart';
import '../discovery/discovery_service.dart';
import '../downloads/download_manager.dart';
import '../lyrics/lyrics_service.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../podcasts/podcast_service.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';

final appStorageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final libraryDbProvider = Provider<LibraryDb>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final downloadManagerProvider = Provider<DownloadManager>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final castManagerProvider = Provider<CastManager>((ref) {
  return CastManager();
});

final discoveryServiceProvider = Provider<DiscoveryService>((ref) {
  return DiscoveryService();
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

final downloadsProvider =
    NotifierProvider<DownloadsNotifier, DownloadsState>(DownloadsNotifier.new);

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

final castStateProvider =
    NotifierProvider<CastStateNotifier, CastState>(CastStateNotifier.new);

final podcastInboxProvider = FutureProvider<List<AudioTrack>>((ref) async {
  final shows = ref.watch(podcastsProvider);
  if (shows.isEmpty) return [];
  return ref.read(podcastServiceProvider).fetchInbox(shows);
});

final jellyfinClientProvider = Provider<JellyfinClient>((ref) {
  final storage = ref.watch(appStorageProvider);
  final client = JellyfinClient();
  final existing = storage.loadSession();
  if (existing != null) {
    client.setSession(existing);
  }
  client.setStreamingQuality(storage.loadSettings().streamingQuality);
  return client;
});

final podcastServiceProvider = Provider<PodcastService>((ref) {
  return PodcastService();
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

final playbackProvider =
    NotifierProvider<PlaybackNotifier, PlaybackSnapshot>(PlaybackNotifier.new);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    return ref.watch(appStorageProvider).loadSettings();
  }

  Future<void> update(AppSettings next) async {
    state = next;
    await ref.read(appStorageProvider).saveSettings(next);
    ref.read(jellyfinClientProvider).setStreamingQuality(next.streamingQuality);
    ref.read(audioHandlerProvider).updateSettings(next);
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

class AuthNotifier extends Notifier<JellyfinSession?> {
  @override
  JellyfinSession? build() {
    final storage = ref.watch(appStorageProvider);
    final session = storage.loadSession();
    ref.read(jellyfinClientProvider).setSession(session);
    return session;
  }

  Future<void> login({
    required String serverUrl,
    required String username,
    required String password,
    String? serverName,
  }) async {
    final client = ref.read(jellyfinClientProvider);
    final storage = ref.read(appStorageProvider);
    final deviceId = 'janthina-${DateTime.now().millisecondsSinceEpoch}';
    final session = await client.authenticate(
      serverUrl: serverUrl,
      username: username,
      password: password,
      deviceId: deviceId,
      serverName: serverName,
    );
    await storage.saveSession(session);
    state = session;
  }

  Future<void> loginWithQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
    String? serverName,
  }) async {
    final client = ref.read(jellyfinClientProvider);
    final storage = ref.read(appStorageProvider);
    final session = await client.authenticateWithQuickConnect(
      serverUrl: serverUrl,
      secret: secret,
      deviceId: deviceId,
      serverName: serverName,
    );
    await storage.saveSession(session);
    state = session;
  }

  Future<void> logout() async {
    await ref.read(audioHandlerProvider).stop();
    await ref.read(libraryDbProvider).clearAll();
    await ref.read(appStorageProvider).clearSession();
    ref.read(jellyfinClientProvider).setSession(null);
    state = null;
  }
}

final authProvider = NotifierProvider<AuthNotifier, JellyfinSession?>(
  AuthNotifier.new,
);

class PodcastsNotifier extends Notifier<List<PodcastShow>> {
  @override
  List<PodcastShow> build() {
    return ref.watch(appStorageProvider).loadPodcasts();
  }

  Future<void> subscribe(PodcastShow show) async {
    if (state.any((s) => s.feedUrl == show.feedUrl)) return;
    final next = [show, ...state];
    state = next;
    await ref.read(appStorageProvider).savePodcasts(next);
  }

  Future<PodcastFeedResult> subscribeByUrl(String feedUrl) async {
    final feed = await ref.read(podcastServiceProvider).fetchFeed(feedUrl);
    await subscribe(feed.show);
    return feed;
  }

  Future<void> unsubscribe(String feedUrl) async {
    final next = state.where((s) => s.feedUrl != feedUrl).toList();
    state = next;
    await ref.read(appStorageProvider).savePodcasts(next);
  }
}

final podcastsProvider = NotifierProvider<PodcastsNotifier, List<PodcastShow>>(
  PodcastsNotifier.new,
);

final homeFeedProvider = FutureProvider<HomeFeedData>((ref) async {
  final session = ref.watch(authProvider);
  if (session == null) return HomeFeedData.empty;
  final jf = ref.read(jellyfinClientProvider);
  final db = ref.read(libraryDbProvider);
  final data = await jf.getHomeData();
  unawaited(db.upsertAlbums(data.latestAlbums));
  unawaited(db.upsertAlbums(data.audiobooks));
  unawaited(db.upsertTracks(data.quickPicks));
  return data;
});

final albumsProvider = FutureProvider<List<AlbumItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  final db = ref.read(libraryDbProvider);
  final jf = ref.read(jellyfinClientProvider);
  final cached = await db.getAlbums(kind: MediaKind.music, limit: 250);
  if (cached.isNotEmpty) {
    unawaited(jf.getAlbums(limit: 200).then(db.upsertAlbums).catchError((_) {}));
    return cached;
  }
  final fresh = await jf.getAlbums(limit: 60);
  unawaited(db.upsertAlbums(fresh));
  unawaited(
    jf.getAlbums(limit: 200, startIndex: 60).then(db.upsertAlbums).catchError((_) {}),
  );
  return fresh;
});

final artistsProvider = FutureProvider<List<ArtistItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  final db = ref.read(libraryDbProvider);
  final jf = ref.read(jellyfinClientProvider);
  final cached = await db.getArtists(limit: 250);
  if (cached.isNotEmpty) {
    unawaited(jf.getArtists(limit: 200).then(db.upsertArtists).catchError((_) {}));
    return cached;
  }
  final fresh = await jf.getArtists(limit: 60);
  unawaited(db.upsertArtists(fresh));
  unawaited(
    jf.getArtists(limit: 200, startIndex: 60).then(db.upsertArtists).catchError((_) {}),
  );
  return fresh;
});

final songsProvider = FutureProvider<List<AudioTrack>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  final db = ref.read(libraryDbProvider);
  final jf = ref.read(jellyfinClientProvider);
  final cached = await db.getTracks(limit: 250, headers: jf.streamHeaders);
  if (cached.isNotEmpty) {
    unawaited(jf.getSongs(limit: 200).then(db.upsertTracks).catchError((_) {}));
    return cached;
  }
  final fresh = await jf.getSongs(limit: 60);
  unawaited(db.upsertTracks(fresh));
  unawaited(
    jf.getSongs(limit: 200, startIndex: 60).then(db.upsertTracks).catchError((_) {}),
  );
  return fresh;
});

final playlistsProvider = FutureProvider<List<PlaylistItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  final db = ref.read(libraryDbProvider);
  final jf = ref.read(jellyfinClientProvider);
  final cached = await db.getPlaylists();
  if (cached.isNotEmpty) {
    unawaited(jf.getPlaylists().then(db.upsertPlaylists).catchError((_) {}));
    return cached;
  }
  final fresh = await jf.getPlaylists();
  unawaited(db.upsertPlaylists(fresh));
  return fresh;
});

final audiobooksProvider = FutureProvider<List<AlbumItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  final db = ref.read(libraryDbProvider);
  final jf = ref.read(jellyfinClientProvider);
  final cached = await db.getAlbums(kind: MediaKind.audiobook, limit: 100);
  if (cached.isNotEmpty) {
    unawaited(jf.getAudiobooks(limit: 100).then(db.upsertAlbums).catchError((_) {}));
    return cached;
  }
  final fresh = await jf.getAudiobooks(limit: 100);
  unawaited(db.upsertAlbums(fresh));
  return fresh;
});

final favoriteTracksProvider = FutureProvider<List<AudioTrack>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getFavoriteTracks();
});

final lyricsProvider = FutureProvider.family<LyricsResult?, AudioTrack>(
  (ref, track) async {
    final svc = ref.read(lyricsServiceProvider);
    final jf = ref.read(jellyfinClientProvider);
    return svc.getLyrics(track, jf);
  },
);

final albumArtSchemeProvider = FutureProvider.family<ColorScheme?, String?>(
  (ref, artworkUrl) async {
    if (artworkUrl == null || artworkUrl.isEmpty) return null;
    try {
      return await ColorScheme.fromImageProvider(
        provider: CachedNetworkImageProvider(artworkUrl),
        brightness: Brightness.dark,
      );
    } catch (_) {
      return null;
    }
  },
);
