import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/downloads/smart_download_service.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/services/widget_sync_service.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/core/storage/library_repository.dart';
import 'package:janthina/l10n/app_localizations.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:janthina/ui/screens/library_screen.dart';
import 'package:janthina/ui/screens/login_screen.dart';
import 'package:janthina/ui/screens/media_requests_screen.dart';
import 'package:janthina/ui/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAudioHandler extends Fake implements AppAudioHandler {
  final List<String> enqueuedNext = [];
  final List<String> enqueuedLast = [];

  @override
  Future<void> enqueueNext(AudioTrack track) async {
    enqueuedNext.add(track.id);
  }

  @override
  Future<void> enqueueAllLast(List<AudioTrack> tracks) async {
    enqueuedLast.addAll(tracks.map((t) => t.id));
  }
}

class _FakeSmartDownload extends Fake implements SmartDownloadService {
  @override
  final runningNotifier = ValueNotifier(false);
}

class _FakeLibraryDb extends Fake implements LibraryDb {
  @override
  Future<List<PodcastShow>> getPodcasts() async => const [];

  @override
  Future<Set<String>> getDislikedTrackIds({
    bool includeDeleted = false,
  }) async => const {};

  @override
  Future<List<String>> getFollowedArtists({
    bool includeDeleted = false,
  }) async => const [];
}

class _FakeLibraryRepo extends Fake implements LibraryRepository {
  _FakeLibraryRepo(this.tracksByAlbum);

  final Map<String, List<AudioTrack>> tracksByAlbum;

  @override
  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    MediaKind kind = MediaKind.music,
  }) async {
    return tracksByAlbum[albumId] ?? const [];
  }
}

class _FakeJellyfin extends Fake implements JellyfinClient {
  Completer<bool>? qcCompleter;
  int authWithQcCalls = 0;

  @override
  VoidCallback? onUnauthorized;

  @override
  String? artworkUrl(String? itemId, {String? tag, int maxWidth = 360}) =>
      itemId == null ? null : 'https://example.test/art/$itemId';

  @override
  Future<({String serverUrl, String serverName})> resolveServer(
    String rawUrl,
  ) async {
    return (serverUrl: 'https://example.test', serverName: 'Test Server');
  }

  @override
  Future<List<PublicUser>> getPublicUsers(String serverUrl) async => const [];

  @override
  Future<bool> isQuickConnectEnabled(String serverUrl) async => true;

  @override
  Future<QuickConnectSession> initiateQuickConnect({
    required String serverUrl,
    required String deviceId,
  }) async {
    return const QuickConnectSession(code: '123456', secret: 'sec-1');
  }

  @override
  Future<bool> checkQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
  }) async {
    return (qcCompleter ?? Completer<bool>()).future;
  }

  @override
  Future<JellyfinSession> authenticateWithQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
    String? serverName,
  }) async {
    authWithQcCalls++;
    return JellyfinSession(
      serverUrl: serverUrl,
      userId: 'u1',
      username: 'user',
      accessToken: 'tok',
      deviceId: deviceId,
      serverName: serverName,
    );
  }
}

class _FakePluginClient extends Fake implements JanthinaPluginClient {
  Completer<bool>? syncPodcastsCompleter;

  @override
  Future<PluginCapabilities?> detectCapabilities({
    bool forceRefresh = false,
  }) async {
    return const PluginCapabilities(
      version: '0.1.8',
      serverTimeMs: 0,
      features: PluginFeatures(podcastSync: true),
    );
  }

  @override
  Future<bool> syncPodcasts() async {
    return (syncPodcastsCompleter ?? (Completer<bool>()..complete(true)))
        .future;
  }

  @override
  Future<List<MediaRequestItem>> getMediaRequests() async => const [];
}

class _FakeWidgetSync extends Fake implements WidgetSyncService {
  int updateCalls = 0;
  List<Map<String, dynamic>>? lastTiles;

  @override
  void updateForYouTiles(List<Map<String, dynamic>> tiles) {
    updateCalls++;
    lastTiles = tiles;
  }
}

class _Playback extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _Downloads extends DownloadsNotifier {
  @override
  DownloadsState build() => const DownloadsState();
}

class _Pins extends PinnedItemsNotifier {
  @override
  List<PinnedItem> build() => const [];
}

class _Podcasts extends PodcastsNotifier {
  @override
  List<PodcastShow> build() => const [];
}

class _Favorites extends FavoritesNotifier {
  @override
  List<AudioTrack> build() => const [];
}

class _Disliked extends DislikedTracksNotifier {
  _Disliked(this.ids);
  final Set<String> ids;

  @override
  Set<String> build() => ids;
}

class _Excluded extends ExcludedRecommendationsNotifier {
  _Excluded(this.ids);
  final Set<String> ids;

  @override
  Set<String> build() => ids;
}

class _Requests extends MediaRequestsNotifier {
  _Requests(this.items);
  final List<MediaRequestItem> items;
  final List<String> deletedIds = [];
  final List<String> toggledTitles = [];

  @override
  List<MediaRequestItem> build() => items;

  @override
  Future<void> deleteRequest(String id) async {
    deletedIds.add(id);
    state = state.where((r) => r.id != id).toList();
  }

  @override
  Future<bool> toggleRequest({
    required String title,
    String artist = '',
    String? album,
    String kind = 'music',
    String? externalId,
    String? sourceUrl,
    String? notes,
  }) async {
    toggledTitles.add(title);
    state = [
      ...state,
      MediaRequestItem(
        id: 'local_${toggledTitles.length}',
        title: title,
        artist: artist,
        album: album,
        kind: kind,
        notes: notes,
        status: 'pending',
        createdAt: 1,
      ),
    ];
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late AppStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = AppStorage(prefs);
  });

  Widget wrapApp(Widget child, List<dynamic> overrides) {
    return ProviderScope(
      overrides: overrides.cast(),
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      ),
    );
  }

  testWidgets('Library Dislikes count badge matches dislikedTracksProvider', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapApp(Scaffold(body: LibraryScreen(onOpenLogin: () {})), [
        appStorageProvider.overrideWithValue(storage),
        libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
        jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
        audioHandlerProvider.overrideWithValue(_FakeAudioHandler()),
        playbackProvider.overrideWith(_Playback.new),
        downloadsProvider.overrideWith(_Downloads.new),
        favoritesProvider.overrideWith(_Favorites.new),
        podcastsProvider.overrideWith(_Podcasts.new),
        pluginCapabilitiesProvider.overrideWith((_) async => null),
        dislikedTracksProvider.overrideWith(() => _Disliked({'t1', 't2'})),
        excludedRecommendationsProvider.overrideWith(
          () => _Excluded({'e1', 'e2', 'e3', 'e4', 'e5'}),
        ),
        songsProvider.overrideWith((_) => Stream.value(const [])),
        albumsProvider.overrideWith((_) => Stream.value(const [])),
        artistsProvider.overrideWith((_) => Stream.value(const [])),
        playlistsProvider.overrideWith((_) => Stream.value(const [])),
        audiobooksProvider.overrideWith((_) => Stream.value(const [])),
        podcastInboxProvider.overrideWith((_) => Stream.value(const [])),
        allPodcastEpisodesProvider.overrideWith((_) async => const []),
        resumePositionsProvider.overrideWith((_) => Stream.value(const {})),
      ]),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Dislikes'));
    await tester.tap(find.text('Dislikes'));
    await tester.pumpAndSettle();

    expect(find.text('2 dislikes'), findsOneWidget);
    expect(find.text('5 dislikes'), findsNothing);
  });

  testWidgets(
    'LibraryViews swipe toast does not fire when album tracks resolve empty',
    (tester) async {
      final audio = _FakeAudioHandler();
      final repo = _FakeLibraryRepo({
        'a_empty': const [],
        'a_full': const [
          AudioTrack(
            id: 'trk_1',
            title: 'Track 1',
            artist: 'Artist 1',
            kind: MediaKind.music,
          ),
        ],
      });
      await storage.saveLibraryGridMode('all:all', false);

      await tester.pumpWidget(
        wrapApp(Scaffold(body: LibraryScreen(onOpenLogin: () {})), [
          appStorageProvider.overrideWithValue(storage),
          libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
          libraryRepositoryProvider.overrideWithValue(repo),
          jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
          audioHandlerProvider.overrideWithValue(audio),
          playbackProvider.overrideWith(_Playback.new),
          downloadsProvider.overrideWith(_Downloads.new),
          favoritesProvider.overrideWith(_Favorites.new),
          podcastsProvider.overrideWith(_Podcasts.new),
          pluginCapabilitiesProvider.overrideWith((_) async => null),
          songsProvider.overrideWith((_) => Stream.value(const [])),
          albumsProvider.overrideWith(
            (_) => Stream.value(const [
              AlbumItem(id: 'a_empty', title: 'Empty Album', artist: 'A'),
              AlbumItem(id: 'a_full', title: 'Full Album', artist: 'B'),
            ]),
          ),
          artistsProvider.overrideWith((_) => Stream.value(const [])),
          playlistsProvider.overrideWith((_) => Stream.value(const [])),
          audiobooksProvider.overrideWith((_) => Stream.value(const [])),
          podcastInboxProvider.overrideWith((_) => Stream.value(const [])),
          allPodcastEpisodesProvider.overrideWith((_) async => const []),
          resumePositionsProvider.overrideWith((_) => Stream.value(const {})),
        ]),
      );
      await tester.pumpAndSettle();

      // Swipe right (Play next) on Empty Album -> no enqueue, no toast.
      await tester.drag(find.text('Empty Album'), const Offset(650, 0));
      await tester.pumpAndSettle();
      expect(audio.enqueuedNext, isEmpty);
      expect(find.text('Added to Play next'), findsNothing);

      // Swipe left (Add to queue) on Empty Album -> no enqueue, no toast.
      await tester.drag(find.text('Empty Album'), const Offset(-650, 0));
      await tester.pumpAndSettle();
      expect(audio.enqueuedLast, isEmpty);
      expect(find.text('Added to queue'), findsNothing);

      // Swipe right (Play next) on Full Album -> enqueues and shows toast.
      await tester.drag(find.text('Full Album'), const Offset(650, 0));
      await tester.pumpAndSettle();
      expect(audio.enqueuedNext, ['trk_1']);
      expect(find.text('Added to Play next'), findsOneWidget);
    },
  );

  testWidgets('Library Requests grid mode supports cancel confirmation', (
    tester,
  ) async {
    final reqNotifier = _Requests(const [
      MediaRequestItem(
        id: 'req_1',
        title: 'Moonlight Sonata',
        artist: 'Beethoven',
        kind: 'album',
        status: 'pending',
        createdAt: 1,
      ),
    ]);

    await tester.pumpWidget(
      wrapApp(Scaffold(body: LibraryScreen(onOpenLogin: () {})), [
        appStorageProvider.overrideWithValue(storage),
        libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
        jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
        audioHandlerProvider.overrideWithValue(_FakeAudioHandler()),
        playbackProvider.overrideWith(_Playback.new),
        downloadsProvider.overrideWith(_Downloads.new),
        favoritesProvider.overrideWith(_Favorites.new),
        podcastsProvider.overrideWith(_Podcasts.new),
        pluginCapabilitiesProvider.overrideWith((_) async => null),
        mediaRequestsProvider.overrideWith(() => reqNotifier),
        songsProvider.overrideWith((_) => Stream.value(const [])),
        albumsProvider.overrideWith((_) => Stream.value(const [])),
        artistsProvider.overrideWith((_) => Stream.value(const [])),
        playlistsProvider.overrideWith((_) => Stream.value(const [])),
        audiobooksProvider.overrideWith((_) => Stream.value(const [])),
        podcastInboxProvider.overrideWith((_) => Stream.value(const [])),
        allPodcastEpisodesProvider.overrideWith((_) async => const []),
        resumePositionsProvider.overrideWith((_) => Stream.value(const {})),
      ]),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();

    expect(find.text('Moonlight Sonata'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Cancel request for "Moonlight Sonata"?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await tester.pumpAndSettle();

    expect(reqNotifier.deletedIds, ['req_1']);
    expect(find.text('Request cancelled'), findsOneWidget);
  });

  testWidgets('LoginScreen QuickConnect cancel ignores in-flight auth result', (
    tester,
  ) async {
    final qcCompleter = Completer<bool>();
    final jf = _FakeJellyfin()..qcCompleter = qcCompleter;

    await tester.pumpWidget(
      wrapApp(const LoginScreen(), [
        appStorageProvider.overrideWithValue(storage),
        jellyfinClientProvider.overrideWithValue(jf),
      ]),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'example.test');
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign in with Quick Connect'));
    await tester.pumpAndSettle();

    // Advance past the 2-second poll tick so checkQuickConnect is in flight.
    await tester.pump(const Duration(seconds: 2));

    // Cancel Quick Connect before checkQuickConnect resolves.
    await tester.tap(find.text('Use password instead'));
    await tester.pumpAndSettle();

    // Resolve the in-flight checkQuickConnect with true.
    qcCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(jf.authWithQcCalls, 0);
  });

  testWidgets('SettingsScreen unmounting mid-sync does not read disposed ref', (
    tester,
  ) async {
    final syncCompleter = Completer<bool>();
    final plugin = _FakePluginClient()..syncPodcastsCompleter = syncCompleter;

    await tester.pumpWidget(
      wrapApp(
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                unawaited(
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                );
              },
              child: const Text('Open Settings'),
            ),
          ),
        ),
        [
          appStorageProvider.overrideWithValue(storage),
          libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
          jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
          janthinaPluginClientProvider.overrideWithValue(plugin),
          audioHandlerProvider.overrideWithValue(_FakeAudioHandler()),
          playbackProvider.overrideWith(_Playback.new),
          downloadsProvider.overrideWith(_Downloads.new),
          podcastsProvider.overrideWith(_Podcasts.new),
          smartDownloadServiceProvider.overrideWithValue(_FakeSmartDownload()),
          pluginCapabilitiesProvider.overrideWith(
            (_) async => const PluginCapabilities(
              version: '0.1.8',
              serverTimeMs: 0,
              features: PluginFeatures(podcastSync: true),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Companion Plugin & Recommendations'),
      200,
    );
    await tester.tap(find.text('Companion Plugin & Recommendations'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Sync podcasts & preferences now'),
      200,
    );
    await tester.tap(find.text('Sync podcasts & preferences now'));
    await tester.pump();

    // Pop back while syncPodcasts() is still awaiting.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Complete syncPodcasts after unmount -> must not throw StateError.
    syncCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'ForYouGridSection deduplicates widget tile sync across rebuilds',
    (tester) async {
      final widgetSync = _FakeWidgetSync();
      final speedDialValue = ValueNotifier<SpeedDialResponse?>(
        const SpeedDialResponse(
          tiles: [
            SpeedDialTile(
              id: 'tile_1',
              tileType: 'mix',
              title: 'Mix One',
              subtitle: 'Sub One',
              mixId: 'mix_1',
              artworkItemId: 'art_1',
            ),
          ],
        ),
      );
      addTearDown(speedDialValue.dispose);
      final rebuildTrigger = ValueNotifier<int>(0);
      addTearDown(rebuildTrigger.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStorageProvider.overrideWithValue(storage),
            pinnedItemsProvider.overrideWith(_Pins.new),
            jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
            audioHandlerProvider.overrideWithValue(_FakeAudioHandler()),
            playbackProvider.overrideWith(_Playback.new),
            downloadsProvider.overrideWith(_Downloads.new),
            smartDownloadServiceProvider.overrideWithValue(
              _FakeSmartDownload(),
            ),
            podcastsProvider.overrideWith(_Podcasts.new),
            pluginCapabilitiesProvider.overrideWith((_) async => null),
            widgetSyncServiceProvider.overrideWithValue(widgetSync),
            speedDialProvider.overrideWith((_, mood) async {
              return speedDialValue.value;
            }),
            audiobooksProvider.overrideWith((_) => Stream.value(const [])),
            podcastInboxProvider.overrideWith((_) => Stream.value(const [])),
            newReleasesProvider.overrideWith((_) => Stream.value(const [])),
            homeFeedProvider.overrideWith(
              (_) => Stream.value(HomeFeedData.empty),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ValueListenableBuilder<int>(
              valueListenable: rebuildTrigger,
              builder: (context, _, _) =>
                  Scaffold(body: HomeScreen(onOpenLogin: () {})),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(widgetSync.updateCalls, 1);

      // Trigger parent rebuild with identical SpeedDialResponse tiles.
      rebuildTrigger.value = 1;
      await tester.pumpAndSettle();

      expect(widgetSync.updateCalls, 1);

      // Now change tiles and invalidate speedDialProvider -> syncs again.
      speedDialValue.value = const SpeedDialResponse(
        tiles: [
          SpeedDialTile(
            id: 'tile_2',
            tileType: 'mix',
            title: 'Mix Two',
            subtitle: 'Sub Two',
            mixId: 'mix_2',
            artworkItemId: 'art_2',
          ),
        ],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(HomeScreen)),
      );
      container.invalidate(speedDialProvider);
      await tester.pumpAndSettle();

      expect(widgetSync.updateCalls, 2);
    },
  );

  testWidgets('MediaRequestsScreen dialog disposes controllers on cancel', (
    tester,
  ) async {
    final plugin = _FakePluginClient();
    await tester.pumpWidget(
      wrapApp(const MediaRequestsScreen(), [
        janthinaPluginClientProvider.overrideWithValue(plugin),
      ]),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Some Album');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Library new request dialog disposes controllers safely across pop transition',
    (tester) async {
      final reqNotifier = _Requests(const []);
      await tester.pumpWidget(
        wrapApp(Scaffold(body: LibraryScreen(onOpenLogin: () {})), [
          appStorageProvider.overrideWithValue(storage),
          libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
          jellyfinClientProvider.overrideWithValue(_FakeJellyfin()),
          audioHandlerProvider.overrideWithValue(_FakeAudioHandler()),
          playbackProvider.overrideWith(_Playback.new),
          downloadsProvider.overrideWith(_Downloads.new),
          favoritesProvider.overrideWith(_Favorites.new),
          podcastsProvider.overrideWith(_Podcasts.new),
          pluginCapabilitiesProvider.overrideWith((_) async => null),
          mediaRequestsProvider.overrideWith(() => reqNotifier),
          songsProvider.overrideWith((_) => Stream.value(const [])),
          albumsProvider.overrideWith((_) => Stream.value(const [])),
          artistsProvider.overrideWith((_) => Stream.value(const [])),
          playlistsProvider.overrideWith((_) => Stream.value(const [])),
          audiobooksProvider.overrideWith((_) => Stream.value(const [])),
          podcastInboxProvider.overrideWith((_) => Stream.value(const [])),
          allPodcastEpisodesProvider.overrideWith((_) async => const []),
          resumePositionsProvider.overrideWith((_) => Stream.value(const {})),
        ]),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Requests'));
      await tester.pumpAndSettle();

      // Open dialog, enter composing text, and cancel mid-focus.
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Draft Title',
          selection: TextSelection.collapsed(offset: 11),
          composing: TextRange(start: 6, end: 11),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reqNotifier.toggledTitles, isEmpty);

      // Re-open dialog, enter composing text, and submit.
      await tester.tap(find.text('Request'));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Kind of Blue',
          selection: TextSelection.collapsed(offset: 12),
          composing: TextRange(start: 8, end: 12),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Submit'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(reqNotifier.toggledTitles, ['Kind of Blue']);
    },
  );
}
