import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/jellyfin_client.dart';
import '../audio/app_audio_handler.dart';
import '../models/media_models.dart';
import '../podcasts/podcast_service.dart';
import '../storage/app_storage.dart';

final appStorageProvider = Provider<AppStorage>((ref) {
  throw UnimplementedError('Must be overridden in main()');
});

final jellyfinClientProvider = Provider<JellyfinClient>((ref) {
  final storage = ref.watch(appStorageProvider);
  final client = JellyfinClient();
  final existing = storage.loadSession();
  if (existing != null) {
    client.setSession(existing);
  }
  return client;
});

final podcastServiceProvider = Provider<PodcastService>((ref) {
  return PodcastService();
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
  return ref.read(jellyfinClientProvider).getHomeData();
});

final albumsProvider = FutureProvider<List<AlbumItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getAlbums();
});

final artistsProvider = FutureProvider<List<ArtistItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getArtists();
});

final songsProvider = FutureProvider<List<AudioTrack>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getSongs();
});

final playlistsProvider = FutureProvider<List<PlaylistItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getPlaylists();
});

final audiobooksProvider = FutureProvider<List<AlbumItem>>((ref) async {
  if (ref.watch(authProvider) == null) return [];
  return ref.read(jellyfinClientProvider).getAudiobooks();
});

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
