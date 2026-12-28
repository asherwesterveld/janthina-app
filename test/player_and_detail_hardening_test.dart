import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart'
    show AppDatabase, PodcastAdSegment;
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/l10n/l10n.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/screens/details/album_detail_screen.dart';
import 'package:janthina/ui/screens/details/author_detail_screen.dart';
import 'package:janthina/ui/screens/details/playlist_detail_screen.dart';
import 'package:janthina/ui/screens/details/podcast_detail_screen.dart';
import 'package:janthina/ui/widgets/artwork_image.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyHttpAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{"Items":[],"TotalRecordCount":0}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeAudioHandler extends Fake implements AppAudioHandler {
  _FakeAudioHandler(PlaybackSnapshot initial)
    : snapshotNotifier = ValueNotifier<PlaybackSnapshot>(initial);

  @override
  final ValueNotifier<PlaybackSnapshot> snapshotNotifier;

  @override
  final ValueNotifier<Duration> positionNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );

  @override
  final ValueNotifier<SkippedAdNotice?> skippedAdNotifier =
      ValueNotifier<SkippedAdNotice?>(null);

  @override
  final ValueNotifier<List<PodcastAdSegment>> activeAdSegmentsNotifier =
      ValueNotifier<List<PodcastAdSegment>>(const []);

  @override
  final ValueNotifier<PodcastAdSegment?> activeManualSkipAdNotifier =
      ValueNotifier<PodcastAdSegment?>(null);

  @override
  PlaybackSnapshot get snapshot => snapshotNotifier.value;

  @override
  Duration get currentPosition => positionNotifier.value;

  @override
  Duration getSavedResumePosition(String trackId) => Duration.zero;

  @override
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
    String? queueId,
  }) async {}

  @override
  Future<void> playSingle(
    AudioTrack track, {
    bool suppressAutoplayPrefetch = false,
  }) async {}

  @override
  Future<void> jumpToQueueIndex(int index) async {}

  @override
  Future<void> toggleCurrentTrackFavorite() async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> skipToNext() async {}
}

class _FakeDownloadManager extends Fake implements DownloadManager {
  @override
  final ValueNotifier<DownloadsState> stateNotifier = ValueNotifier(
    const DownloadsState(),
  );

  @override
  final ValueNotifier<Map<String, double>> progressNotifier = ValueNotifier(
    const {},
  );

  @override
  Future<void> deleteDownload(String trackId) async {
    final next = Map<String, DownloadedItem>.from(stateNotifier.value.items)
      ..remove(trackId);
    stateNotifier.value = DownloadsState(items: next);
  }
}

class _FakeCastManager extends Fake implements CastManager {
  @override
  final ValueNotifier<CastState> stateNotifier = ValueNotifier(
    const CastState(),
  );

  @override
  CastState get state => stateNotifier.value;
}

class _StubPodcastService extends Fake implements PodcastService {
  @override
  Future<PodcastFeedResult?> refreshFeedIntoDb(
    String feedUrl,
    LibraryDb db,
  ) async {
    return const PodcastFeedResult(notModified: true);
  }
}

class _FakeFavorites extends FavoritesNotifier {
  _FakeFavorites(this._items);

  final List<AudioTrack> _items;

  @override
  List<AudioTrack> build() => _items;

  @override
  Future<void> refresh() async {}
}

class _FakePodcasts extends PodcastsNotifier {
  _FakePodcasts(this._shows);

  final List<PodcastShow> _shows;

  @override
  List<PodcastShow> build() => _shows;
}

class _FakeMediaRequests extends MediaRequestsNotifier {
  @override
  List<MediaRequestItem> build() => const [];
}

class _FakeJellyfinClient extends JellyfinClient {
  _FakeJellyfinClient() {
    setSession(
      const JellyfinSession(
        serverUrl: 'https://example.invalid',
        userId: 'user-1',
        username: 'user',
        accessToken: 'token',
        deviceId: 'test',
      ),
    );
    dio.httpClientAdapter = _EmptyHttpAdapter();
  }

  @override
  Future<
    List<
      ({
        AudioTrack track,
        String entryId,
        DateTime? dateAdded,
        DateTime? releaseDate,
      })
    >
  >
  getPlaylistEntries(String playlistId) async => const [];
}

DownloadedItem _downloadedItem(
  String trackId, {
  MediaKind kind = MediaKind.podcast,
}) {
  return DownloadedItem(
    trackId: trackId,
    title: 'Title $trackId',
    artist: 'Artist',
    localPath: '/tmp/$trackId.mp3',
    relativePath: '$trackId.mp3',
    sizeBytes: 1024,
    kind: kind,
    downloadedAt: DateTime(2026),
  );
}

void main() {
  late AppDatabase rawDb;
  late LibraryDb db;
  late AppStorage storage;
  late _FakeDownloadManager dlMgr;
  late _FakeCastManager castMgr;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = AppStorage(prefs);
    await storage.saveSettings(const AppSettings(offlineMode: true));
    rawDb = AppDatabase(NativeDatabase.memory());
    db = LibraryDb.forTesting(rawDb);
    dlMgr = _FakeDownloadManager();
    castMgr = _FakeCastManager();
  });

  tearDown(() async {
    await rawDb.close();
  });

  Widget buildApp({
    required Widget home,
    AppAudioHandler? audioHandler,
    JellyfinClient? jellyfinClient,
    List<AudioTrack> favorites = const [],
    List<PodcastShow> podcasts = const [],
    List<AlbumItem> audiobooks = const [],
  }) {
    final handler = audioHandler ?? _FakeAudioHandler(const PlaybackSnapshot());
    final jf = jellyfinClient ?? _FakeJellyfinClient();
    return ProviderScope(
      overrides: [
        appStorageProvider.overrideWithValue(storage),
        libraryDbProvider.overrideWithValue(db),
        audioHandlerProvider.overrideWithValue(handler),
        downloadManagerProvider.overrideWithValue(dlMgr),
        castManagerProvider.overrideWithValue(castMgr),
        jellyfinClientProvider.overrideWithValue(jf),
        podcastServiceProvider.overrideWithValue(_StubPodcastService()),
        podcastInboxRefreshProvider.overrideWith((_) async {}),
        favoritesProvider.overrideWith(() => _FakeFavorites(favorites)),
        podcastsProvider.overrideWith(() => _FakePodcasts(podcasts)),
        audiobooksProvider.overrideWith((_) => Stream.value(audiobooks)),
        mediaRequestsProvider.overrideWith(_FakeMediaRequests.new),
        albumArtSchemeProvider.overrideWith((ref, req) => null),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
  }

  testWidgets('NowPlayingMiniPlayer uses compact artwork URL and cacheWidth: 128', (
    tester,
  ) async {
    const compactUrl1 =
        'https://example.invalid/Items/t1/Images/Primary?fillWidth=240&quality=90';
    const compactUrl2 =
        'https://example.invalid/Items/t2/Images/Primary?fillWidth=240&quality=90';
    const queue = [
      AudioTrack(
        id: 't1',
        title: 'Mini Song 1',
        artist: 'Artist 1',
        artworkUrl: compactUrl1,
        kind: MediaKind.music,
      ),
      AudioTrack(
        id: 't2',
        title: 'Mini Song 2',
        artist: 'Artist 2',
        artworkUrl: compactUrl2,
        kind: MediaKind.music,
      ),
    ];
    final handler = _FakeAudioHandler(
      PlaybackSnapshot(
        currentTrack: queue.first,
        queue: queue,
        currentIndex: 0,
      ),
    );
    final ctrl = AnimationController(vsync: tester, value: 0.0);
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      buildApp(
        audioHandler: handler,
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: NowPlayingSheet(
                  controller: ctrl,
                  minHeight: 68,
                  bottomNavHeight: 80,
                  onOpenAlbum: (_) {},
                  onOpenArtist: (_) {},
                  onOpenAuthor: (_, _) {},
                  onOpenPodcastShow: (_) {},
                  onOpenFavorites: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final artworkWidgets = tester
        .widgetList<ArtworkImage>(find.byType(ArtworkImage))
        .where((w) => w.url == compactUrl1 || w.url == compactUrl2)
        .toList();
    expect(artworkWidgets, isNotEmpty);
    for (final art in artworkWidgets) {
      expect(art.cacheWidth, 128);
      expect(art.url, isNot(contains('maxWidth=1200')));
    }
  });

  testWidgets(
    'PlaylistDetailScreen.favorites renders localized title and favorites once',
    (tester) async {
      const favTracks = [
        AudioTrack(
          id: 'fav-1',
          title: 'Starlight',
          artist: 'Muse',
          duration: Duration(minutes: 4),
          kind: MediaKind.music,
          isFavorite: true,
        ),
        AudioTrack(
          id: 'fav-2',
          title: 'Knights',
          artist: 'Muse',
          duration: Duration(minutes: 6),
          kind: MediaKind.music,
          isFavorite: true,
        ),
      ];

      await tester.pumpWidget(
        buildApp(
          favorites: favTracks,
          home: const PlaylistDetailScreen.favorites(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Liked Music'), findsOneWidget);
      expect(find.text('Starlight'), findsOneWidget);
      expect(find.text('Knights'), findsOneWidget);
      expect(find.text('2 tracks • 10 min'), findsOneWidget);
    },
  );

  testWidgets(
    'PodcastDetailScreen updates filtered downloaded episodes and inbox state',
    (tester) async {
      const show = PodcastShow(
        feedUrl: 'https://example.test/pod.xml',
        title: 'Tech Show',
        author: 'Host',
      );
      const ep1 = AudioTrack(
        id: 'ep-1',
        title: 'Episode One',
        artist: 'Tech Show',
        album: 'Tech Show',
        albumId: 'https://example.test/pod.xml',
        source: MediaSource.podcast,
        kind: MediaKind.podcast,
        duration: Duration(minutes: 30),
      );
      const ep2 = AudioTrack(
        id: 'ep-2',
        title: 'Episode Two',
        artist: 'Tech Show',
        album: 'Tech Show',
        albumId: 'https://example.test/pod.xml',
        source: MediaSource.podcast,
        kind: MediaKind.podcast,
        duration: Duration(minutes: 45),
      );

      await db.upsertPodcast(show);
      await db.replacePodcastEpisodes(show.feedUrl, const [ep1, ep2]);
      await db.setEpisodeInInbox(ep1.id, true);
      await db.setEpisodeInInbox(ep2.id, false);
      dlMgr.stateNotifier.value = DownloadsState(
        items: {ep1.id: _downloadedItem(ep1.id)},
      );

      await tester.pumpWidget(
        buildApp(
          podcasts: const [show],
          home: const PodcastDetailScreen(show: show),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Episode One'), findsOneWidget);
      expect(find.text('Episode Two'), findsOneWidget);

      // Filter by Downloaded: only ep1 is visible initially.
      await tester.tap(find.widgetWithText(ChoiceChip, 'Downloaded'));
      await tester.pumpAndSettle();
      expect(find.text('Episode One'), findsOneWidget);
      expect(find.text('Episode Two'), findsNothing);

      // Downloading ep2 updates the Downloaded filter reactively.
      dlMgr.stateNotifier.value = DownloadsState(
        items: {
          ep1.id: _downloadedItem(ep1.id),
          ep2.id: _downloadedItem(ep2.id),
        },
      );
      await tester.pumpAndSettle();
      expect(find.text('Episode One'), findsOneWidget);
      expect(find.text('Episode Two'), findsOneWidget);

      // Switch back to All and add ep2 to inbox.
      await tester.tap(find.widgetWithText(ChoiceChip, 'All (2)'));
      await tester.pumpAndSettle();

      final addToInboxBtn = find.byTooltip('Add to Inbox');
      expect(addToInboxBtn, findsOneWidget);
      await tester.tap(addToInboxBtn);
      await tester.pumpAndSettle();

      final states = await db.getEpisodeStates();
      expect(states[ep2.id]?.inboxState, 1);
      expect(find.byTooltip('Add to Inbox'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets('AuthorDetailScreen reacts to resumePositionsProvider updates', (
    tester,
  ) async {
    const book = AlbumItem(
      id: 'book-reactive-1',
      title: 'Project Hail Mary',
      artist: 'Andy Weir',
      kind: MediaKind.audiobook,
      duration: Duration(hours: 10),
    );

    await tester.pumpWidget(
      buildApp(
        audiobooks: const [book],
        home: const AuthorDetailScreen(authorName: 'Andy Weir'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('10 hr'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await db.saveResumePosition(book.id, const Duration(hours: 2, minutes: 30));
    await tester.pumpAndSettle();

    final indicator = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(indicator.value, closeTo(0.25, 0.01));

    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  testWidgets(
    'AlbumDetailScreen uses MediaRequestButton for unowned albums in portrait and two-pane',
    (tester) async {
      const unownedAlbum = AlbumItem(
        id: 'unowned_album_1',
        title: 'Discovery LP',
        artist: 'New Artist',
        source: MediaSource.discovery,
      );

      await tester.pumpWidget(
        buildApp(home: const AlbumDetailScreen(album: unownedAlbum)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Request'), findsOneWidget);
      expect(find.text('Open in app'), findsOneWidget);

      // Verify landscape two-pane layout also renders the shared action buttons.
      tester.view.physicalSize = const Size(900, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpAndSettle();
      expect(find.text('Request'), findsOneWidget);
      expect(find.text('Open in app'), findsOneWidget);
    },
  );
}
