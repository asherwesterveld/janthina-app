import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/downloads/smart_download_service.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart'
    show AppDatabase, Bookmark, PodcastAdSegment;
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/l10n/l10n.dart';
import 'package:janthina/ui/player/bookmarks_panel.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/screens/details/album_detail_screen.dart';
import 'package:janthina/ui/screens/details/artist_detail_screen.dart';
import 'package:janthina/ui/screens/details/audiobook_detail_view.dart';
import 'package:janthina/ui/screens/details/author_detail_screen.dart';
import 'package:janthina/ui/screens/details/playlist_detail_screen.dart';
import 'package:janthina/ui/screens/details/podcast_detail_screen.dart';
import 'package:janthina/ui/screens/details/podcast_episode_detail_screen.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:janthina/ui/screens/library_screen.dart';
import 'package:janthina/ui/screens/search_screen.dart';
import 'package:janthina/ui/screens/settings_screen.dart';
import 'package:janthina/ui/widgets/cast_sheet.dart';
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
  @override
  final ValueNotifier<({String trackId, Duration position})?> undoSeekNotifier =
      ValueNotifier(null);
  _FakeAudioHandler(PlaybackSnapshot initial)
    : snapshotNotifier = ValueNotifier<PlaybackSnapshot>(initial);

  @override
  final ValueNotifier<PlaybackSnapshot> snapshotNotifier;

  @override
  final ValueNotifier<Duration> positionNotifier = ValueNotifier<Duration>(
    const Duration(seconds: 30),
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
  Duration getSavedResumePosition(String trackId) => const Duration(minutes: 5);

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
  Future<void> seek(Duration position) async {
    positionNotifier.value = position;
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  void syncCastReceiverOverlay({List<Map<String, dynamic>>? lyrics}) {}
}

class _FakeSmartDownloadService extends Fake implements SmartDownloadService {
  @override
  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);
}

class _FakeDownloadManager extends Fake implements DownloadManager {
  @override
  final ValueNotifier<Map<String, double>> progressNotifier =
      ValueNotifier<Map<String, double>>(const {});

  @override
  String? getLocalPath(String trackId) => null;
}

class _FakeCastManager extends Fake implements CastManager {
  _FakeCastManager(CastState initial)
    : stateNotifier = ValueNotifier<CastState>(initial);

  @override
  final ValueNotifier<CastState> stateNotifier;

  @override
  CastState get state => stateNotifier.value;

  @override
  Future<void> scanDevices({bool silent = false}) async {}

  @override
  void setVolume(double level) {}

  @override
  Future<void> disconnect() async {}
}

class _TestDownloads extends DownloadsNotifier {
  @override
  DownloadsState build() => const DownloadsState();
}

class _TestPins extends PinnedItemsNotifier {
  @override
  List<PinnedItem> build() => const [];
}

class _TestPodcasts extends PodcastsNotifier {
  @override
  List<PodcastShow> build() => const [_sampleShow];
}

const _sampleShow = PodcastShow(
  feedUrl: 'https://example.test/feed.xml',
  title: 'Systems Engineering Podcast Show',
  author: 'Host Name Extra',
  description: 'A detailed podcast about software systems.',
);

const _sampleEpisode = AudioTrack(
  id: 'ep-1',
  title:
      'Episode 142: Deep Dive Into Distributed Consensus And Audio Pipelines',
  artist: 'Systems Engineering Podcast Show',
  album: 'Systems Engineering Podcast Show',
  albumId: 'https://example.test/feed.xml',
  source: MediaSource.podcast,
  externalUrl: 'https://example.test/ep1.mp3',
  duration: Duration(minutes: 58),
  kind: MediaKind.podcast,
  description: 'Long episode description for layout verification.',
);

class _TestFavorites extends FavoritesNotifier {
  @override
  List<AudioTrack> build() => const [_sampleTrack];
}

class _TestMediaRequests extends MediaRequestsNotifier {
  @override
  List<MediaRequestItem> build() => const [];
}

class _TestFollowedArtists extends FollowedArtistsNotifier {
  @override
  List<String> build() => const [];
}

class _TestDislikedTracks extends DislikedTracksNotifier {
  @override
  Set<String> build() => const {};
}

const _sampleTrack = AudioTrack(
  id: 'track-1',
  title: 'A Reasonably Long Track Title For Scaling Checks',
  artist: 'Artist Name With Extra Words',
  album: 'Discovery Album Title',
  albumId: 'album-1',
  artistId: 'artist-1',
  duration: Duration(minutes: 4, seconds: 12),
  kind: MediaKind.music,
);

const _sampleAlbum = AlbumItem(
  id: 'album-1',
  title: 'Discovery Album Title',
  artist: 'Artist Name',
  trackCount: 10,
);

const _sampleArtist = ArtistItem(
  id: 'artist-1',
  name: 'Artist Name',
  albumCount: 3,
);

const _samplePlaylist = PlaylistItem(
  id: 'pl-1',
  name: 'Daily Mix Playlist',
  trackCount: 12,
);

const _sampleBook = AlbumItem(
  id: 'book-1',
  title: 'Project Hail Mary',
  artist: 'Andy Weir',
  kind: MediaKind.audiobook,
  duration: Duration(hours: 16),
);

void _assertAllIconButtonsHaveTooltips(WidgetTester tester, String scopeName) {
  final finder = find.byType(IconButton);
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final btn = tester.widget<IconButton>(finder.at(i));
    expect(
      btn.tooltip != null && btn.tooltip!.trim().isNotEmpty,
      isTrue,
      reason: '$scopeName IconButton #$i (${btn.icon}) is missing a tooltip',
    );
  }
}

void _assertIconButtonsMinSize(
  WidgetTester tester,
  String scopeName, {
  double minDimension = 48.0,
}) {
  final finder = find.byType(IconButton);
  final count = finder.evaluate().length;
  for (var i = 0; i < count; i++) {
    final item = finder.at(i);
    if (!item.hitTestable().evaluate().isNotEmpty) continue;
    final size = tester.getSize(item);
    expect(
      size.width >= minDimension && size.height >= minDimension,
      isTrue,
      reason:
          '$scopeName IconButton #$i size ${size.width}x${size.height} < ${minDimension}x$minDimension',
    );
  }
}

bool _hasInteractiveButtonSemantics(
  WidgetTester tester, {
  required String expectedLabelSubstring,
}) {
  final root = RendererBinding
      .instance
      .rootPipelineOwner
      .semanticsOwner
      ?.rootSemanticsNode;
  if (root != null) {
    var found = false;
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.flagsCollection.isButton &&
          data.label.toLowerCase().contains(
            expectedLabelSubstring.toLowerCase(),
          )) {
        found = true;
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(root);
    if (found) return true;
  }
  for (final widget in tester.widgetList<Semantics>(find.byType(Semantics))) {
    final label = widget.properties.label ?? '';
    if (widget.properties.button == true &&
        label.toLowerCase().contains(expectedLabelSubstring.toLowerCase())) {
      return true;
    }
  }
  return false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppStorage storage;
  late LibraryDb db;
  late JellyfinClient jellyfin;
  late StreamResolver streamResolver;
  late _FakeAudioHandler fakeAudio;
  late _FakeCastManager fakeCast;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    await storage.saveSettings(const AppSettings());
    db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);

    final dio = Dio()..httpClientAdapter = _EmptyHttpAdapter();
    addTearDown(() => dio.close(force: true));
    jellyfin = JellyfinClient(dio: dio)
      ..setSession(
        const JellyfinSession(
          serverUrl: 'https://jellyfin.example.test',
          userId: 'u1',
          username: 'alice',
          accessToken: 'tok',
          deviceId: 'dev1',
        ),
      );
    streamResolver = StreamResolver(
      jellyfin: jellyfin,
      qualityProvider: () => StreamingQuality.original,
    );
    fakeAudio = _FakeAudioHandler(
      const PlaybackSnapshot(
        currentTrack: _sampleTrack,
        queue: [_sampleTrack],
        currentIndex: 0,
        isPlaying: true,
        position: Duration(seconds: 30),
        duration: Duration(minutes: 4, seconds: 12),
      ),
    );
    fakeCast = _FakeCastManager(
      const CastState(
        devices: [
          CastDeviceInfo(
            id: 'spk-1',
            name: 'Kitchen Speaker',
            model: 'Nest Mini',
          ),
        ],
        connectedDevice: CastDeviceInfo(
          id: 'spk-2',
          name: 'Living Room TV',
          model: 'Chromecast',
          isSelected: true,
        ),
        volume: 0.5,
      ),
    );
  });

  Future<List<FlutterErrorDetails>> runCapturingErrors(
    Future<void> Function() body,
  ) async {
    final errors = <FlutterErrorDetails>[];
    final prevOnError = FlutterError.onError;
    FlutterError.onError = errors.add;
    try {
      await body();
    } finally {
      FlutterError.onError = prevOnError;
    }
    return errors;
  }

  Future<List<FlutterErrorDetails>> pumpAt200PercentScale(
    WidgetTester tester,
    Widget child,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    return runCapturingErrors(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStorageProvider.overrideWithValue(storage),
            libraryDbProvider.overrideWithValue(db),
            jellyfinClientProvider.overrideWithValue(jellyfin),
            streamResolverProvider.overrideWithValue(streamResolver),
            audioHandlerProvider.overrideWithValue(fakeAudio),
            castManagerProvider.overrideWithValue(fakeCast),
            downloadManagerProvider.overrideWithValue(_FakeDownloadManager()),
            smartDownloadServiceProvider.overrideWithValue(
              _FakeSmartDownloadService(),
            ),
            downloadsProvider.overrideWith(_TestDownloads.new),
            pinnedItemsProvider.overrideWith(_TestPins.new),
            podcastsProvider.overrideWith(_TestPodcasts.new),
            favoritesProvider.overrideWith(_TestFavorites.new),
            mediaRequestsProvider.overrideWith(_TestMediaRequests.new),
            followedArtistsProvider.overrideWith(_TestFollowedArtists.new),
            dislikedTracksProvider.overrideWith(_TestDislikedTracks.new),
            effectiveMediaVisibilityProvider.overrideWithValue((
              isConnected: true,
              hasMusic: true,
              hasAudiobooks: true,
              showMusic: true,
              showAudiobooks: true,
              showPodcasts: true,
            )),
            pluginCapabilitiesProvider.overrideWith((_) async => null),
            speedDialProvider.overrideWith((_, _) async => null),
            mixHubProvider.overrideWith((_) async => null),
            mixCatalogProvider.overrideWith((_) => Stream.value(const [])),
            newReleasesProvider.overrideWith((_) => Stream.value(const [])),
            albumsProvider.overrideWith(
              (_) => Stream.value(const [_sampleAlbum]),
            ),
            artistsProvider.overrideWith(
              (_) => Stream.value(const [_sampleArtist]),
            ),
            songsProvider.overrideWith(
              (_) => Stream.value(const [_sampleTrack]),
            ),
            playlistsProvider.overrideWith(
              (_) => Stream.value(const [_samplePlaylist]),
            ),
            audiobooksProvider.overrideWith(
              (_) => Stream.value(const [_sampleBook]),
            ),
            podcastInboxProvider.overrideWith(
              (_) => Stream.value(const [_sampleEpisode]),
            ),
            episodeStatesProvider.overrideWith((_) => Stream.value(const {})),
            resumePositionsProvider.overrideWith((_) => Stream.value(const {})),
            adAnalyzedEpisodesProvider.overrideWith(
              (_) => Stream.value(const {}),
            ),
            allPodcastEpisodesProvider.overrideWith(
              (_) async => const [_sampleEpisode],
            ),
            allBookmarksProvider.overrideWith(
              (_) async => [
                Bookmark(
                  id: 'bm-1',
                  serverId: 'https://jellyfin.example.test',
                  trackId: _sampleTrack.id,
                  positionMs: 45000,
                  note: 'Favorite chorus',
                  createdAt: 1735084800000,
                ),
              ],
            ),
            homeFeedProvider.overrideWith(
              (_) => Stream.value(
                const HomeFeedData(
                  quickPicks: [_sampleTrack],
                  latestAlbums: [_sampleAlbum],
                  continueListening: [],
                  audiobooks: [_sampleBook],
                  favorites: [_sampleTrack],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, inner) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: const Size(390, 844),
                textScaler: const TextScaler.linear(2.0),
              ),
              child: inner!,
            ),
            home: child,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    });
  }

  testWidgets(
    'NowPlayingSheet (mini & expanded) has tooltips, Semantics, >=48dp touch targets, and 0 overflows at 200% text scale',
    (tester) async {
      final ctrl = AnimationController(vsync: tester, value: 0.0);
      addTearDown(ctrl.dispose);

      final semanticsHandle = tester.ensureSemantics();
      try {
        final errors = await pumpAt200PercentScale(
          tester,
          Scaffold(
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
        );
        expect(errors, isEmpty);
        _assertAllIconButtonsHaveTooltips(tester, 'NowPlayingSheet(mini)');
        _assertIconButtonsMinSize(tester, 'NowPlayingSheet(mini)');
        expect(
          _hasInteractiveButtonSemantics(
            tester,
            expectedLabelSubstring: 'Now playing',
          ),
          isTrue,
        );

        // Expand sheet to full view and verify all expanded controls.
        final expandErrors = await runCapturingErrors(() async {
          ctrl.value = 1.0;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
        });
        expect(expandErrors, isEmpty);
        _assertAllIconButtonsHaveTooltips(tester, 'NowPlayingSheet(expanded)');
        _assertIconButtonsMinSize(tester, 'NowPlayingSheet(expanded)');
      } finally {
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 3));
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets(
    'cast_sheet.dart has tooltips, >=48dp touch targets, and 0 overflows at 200% text scale',
    (tester) async {
      final errors = await pumpAt200PercentScale(
        tester,
        Scaffold(
          body: Consumer(
            builder: (context, ref, _) => Center(
              child: ElevatedButton(
                onPressed: () => showCastPickerSheet(context, ref),
                child: const Text('Open Cast'),
              ),
            ),
          ),
        ),
      );
      expect(errors, isEmpty);
      final sheetErrors = await runCapturingErrors(() async {
        await tester.tap(find.text('Open Cast'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      });

      expect(sheetErrors, isEmpty);
      _assertAllIconButtonsHaveTooltips(tester, 'CastSheet');
      _assertIconButtonsMinSize(tester, 'CastSheet');

      final lyricsBtn = find.widgetWithText(FilledButton, 'Lyrics');
      if (lyricsBtn.evaluate().isNotEmpty) {
        final sz = tester.getSize(lyricsBtn);
        expect(sz.width >= 48 && sz.height >= 48, isTrue);
      }
    },
  );

  testWidgets(
    'BookmarksPanel has tooltips, >=48dp touch targets, and 0 overflows at 200% text scale',
    (tester) async {
      await db.saveBookmark(
        id: 'bm-1',
        trackId: _sampleTrack.id,
        position: const Duration(seconds: 45),
        note: 'Key solo entrance',
      );

      final errors = await pumpAt200PercentScale(
        tester,
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: BookmarksPanel(
              track: _sampleTrack,
              accent: Colors.deepPurple,
              fg: Colors.white,
              fgMuted: Colors.white70,
            ),
          ),
        ),
      );
      expect(errors, isEmpty);
      _assertAllIconButtonsHaveTooltips(tester, 'BookmarksPanel');
      _assertIconButtonsMinSize(tester, 'BookmarksPanel');
    },
  );

  testWidgets(
    'HomeScreen has tooltips, custom gesture Semantics, and 0 overflows at 200% text scale',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        final errors = await pumpAt200PercentScale(
          tester,
          Scaffold(body: HomeScreen(onOpenLogin: () {})),
        );
        expect(errors, isEmpty);
        _assertAllIconButtonsHaveTooltips(tester, 'HomeScreen');
        expect(
          _hasInteractiveButtonSemantics(
            tester,
            expectedLabelSubstring: 'A Reasonably Long Track Title',
          ),
          isTrue,
        );
      } finally {
        semanticsHandle.dispose();
      }
    },
  );

  testWidgets('LibraryScreen has tooltips and 0 overflows at 200% text scale', (
    tester,
  ) async {
    final errors = await pumpAt200PercentScale(
      tester,
      Scaffold(body: LibraryScreen(onOpenLogin: () {})),
    );
    expect(errors, isEmpty);
    _assertAllIconButtonsHaveTooltips(tester, 'LibraryScreen');
  });

  testWidgets('SearchScreen has tooltips and 0 overflows at 200% text scale', (
    tester,
  ) async {
    final errors = await pumpAt200PercentScale(
      tester,
      const Scaffold(body: SearchScreen()),
    );
    expect(errors, isEmpty);
    _assertAllIconButtonsHaveTooltips(tester, 'SearchScreen');
  });

  testWidgets(
    'SettingsScreen has tooltips and 0 overflows at 200% text scale',
    (tester) async {
      final errors = await pumpAt200PercentScale(
        tester,
        const SettingsScreen(),
      );
      expect(errors, isEmpty);
      _assertAllIconButtonsHaveTooltips(tester, 'SettingsScreen');
    },
  );

  testWidgets(
    'NowPlayingSheet expanded long-form (podcast & audiobook, speed 1.25) has tooltips, >=48dp touch targets, and 0 overflows at 200% text scale',
    (tester) async {
      const longFormAudiobook = AudioTrack(
        id: 'book-track-1',
        title: 'Project Hail Mary Special Unabridged Edition Chapter 1',
        artist: 'Andy Weir',
        album: 'Project Hail Mary',
        albumId: 'book-1',
        duration: Duration(hours: 2),
        kind: MediaKind.audiobook,
      );

      for (final (label, track) in [
        ('podcast', _sampleEpisode),
        ('audiobook', longFormAudiobook),
      ]) {
        fakeAudio.snapshotNotifier.value = PlaybackSnapshot(
          currentTrack: track,
          queue: [track],
          currentIndex: 0,
          isPlaying: true,
          speed: 1.25,
          position: const Duration(minutes: 5),
          duration: track.duration,
        );
        fakeAudio.activeManualSkipAdNotifier.value =
            track.kind == MediaKind.podcast
            ? const PodcastAdSegment(
                id: 'seg-2',
                episodeId: 'ep-1',
                feedUrl: 'https://example.test/feed.xml',
                startMs: 50000,
                endMs: 80000,
                confidence: 0.9,
                snippet: 'Midroll ad',
                source: 'local',
                status: 'active',
                createdAt: 1000,
              )
            : null;

        final ctrl = AnimationController(vsync: tester, value: 1.0);
        try {
          final errors = await pumpAt200PercentScale(
            tester,
            Scaffold(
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
          );
          expect(errors, isEmpty, reason: '$label NowPlayingSheet overflowed');
          _assertAllIconButtonsHaveTooltips(tester, 'NowPlayingSheet($label)');
          _assertIconButtonsMinSize(tester, 'NowPlayingSheet($label)');

          final speedBtn = find.ancestor(
            of: find.text('1.25x'),
            matching: find.byType(InkWell),
          );
          expect(speedBtn, findsOneWidget);
          final speedSize = tester.getSize(speedBtn);
          expect(
            speedSize.width >= 48 && speedSize.height >= 48,
            isTrue,
            reason:
                'NowPlayingSheet($label) speed button ${speedSize.width}x${speedSize.height} < 48x48',
          );
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
          ctrl.dispose();
        }
      }
    },
  );

  testWidgets(
    'All 7 detail screens have tooltips, >=48dp touch targets, and 0 overflows at 200% text scale',
    (tester) async {
      final cases = <(String, Widget)>[
        ('PodcastDetailScreen', const PodcastDetailScreen(show: _sampleShow)),
        (
          'PodcastEpisodeDetailScreen',
          const PodcastEpisodeDetailScreen(episode: _sampleEpisode),
        ),
        ('AlbumDetailScreen', const AlbumDetailScreen(album: _sampleAlbum)),
        ('AudiobookDetailView', const AudiobookDetailView(book: _sampleBook)),
        (
          'PlaylistDetailScreen',
          const PlaylistDetailScreen(playlist: _samplePlaylist),
        ),
        ('ArtistDetailScreen', const ArtistDetailScreen(artist: _sampleArtist)),
        (
          'AuthorDetailScreen(populated)',
          AuthorDetailScreen(authorName: _sampleBook.artist),
        ),
        (
          'AuthorDetailScreen(empty)',
          const AuthorDetailScreen(authorName: 'Unknown Author'),
        ),
      ];

      for (final (name, screen) in cases) {
        final errors = await pumpAt200PercentScale(tester, screen);
        expect(errors, isEmpty, reason: '$name had FlutterErrors: $errors');
        _assertAllIconButtonsHaveTooltips(tester, name);
        _assertIconButtonsMinSize(tester, name);
      }
    },
  );
}
