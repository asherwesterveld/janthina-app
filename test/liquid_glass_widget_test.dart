import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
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
import 'package:janthina/core/podcasts/ad_skip_service.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart'
    show AppDatabase, Bookmark, PodcastAdSegment;
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/l10n/l10n.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:janthina/ui/screens/library_screen.dart';
import 'package:janthina/ui/screens/search_screen.dart';
import 'package:janthina/ui/screens/settings_screen.dart';
import 'package:janthina/ui/shell/app_shell.dart';
import 'package:janthina/ui/widgets/account_sheet.dart';
import 'package:janthina/ui/widgets/liquid_glass.dart';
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
    const Duration(seconds: 30),
  );

  @override
  final ValueNotifier<({String trackId, Duration position})?> undoSeekNotifier =
      ValueNotifier(null);

  @override
  final ValueNotifier<int> explicitPlayTickNotifier = ValueNotifier<int>(0);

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
  Future<void> setPlaybackSpeed(double speed) async {
    snapshotNotifier.value = snapshotNotifier.value.copyWith(speed: speed);
  }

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
  void setSleepAtEndOfTrack(bool enabled) {}

  @override
  void setSleepTimer(Duration? duration) {}

  @override
  void syncCastReceiverOverlay({List<Map<String, dynamic>>? lyrics}) {}
}

class _FakeSmartDownloadService extends Fake implements SmartDownloadService {
  @override
  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);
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

class _FakeAdSkipService extends Fake implements AdSkipService {
  @override
  final ValueNotifier<bool> sweepRunningNotifier = ValueNotifier<bool>(false);

  @override
  Future<int> runChargingSweep({bool ignoreCharging = false}) async => 0;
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
  _TestPodcasts([this._shows = const [_sampleShow]]);
  final List<PodcastShow> _shows;

  @override
  List<PodcastShow> build() => _shows;
}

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

class _TestAuth extends AuthNotifier {
  _TestAuth(this._session);
  final JellyfinSession? _session;

  @override
  JellyfinSession? build() => _session;
}

const _sampleSession = JellyfinSession(
  serverUrl: 'https://jellyfin.example.test',
  userId: 'u1',
  username: 'alice',
  accessToken: 'tok',
  deviceId: 'dev1',
);

const _sampleTrack = AudioTrack(
  id: 'track-1',
  title: 'Liquid Horizon',
  artist: 'Solstice',
  album: 'Refraction',
  albumId: 'album-1',
  artistId: 'artist-1',
  duration: Duration(minutes: 4, seconds: 12),
  kind: MediaKind.music,
);

const _sampleAlbum = AlbumItem(
  id: 'album-1',
  title: 'Refraction',
  artist: 'Solstice',
  trackCount: 10,
);

const _sampleArtist = ArtistItem(
  id: 'artist-1',
  name: 'Solstice',
  albumCount: 3,
);

const _samplePlaylist = PlaylistItem(
  id: 'pl-1',
  name: 'Evening Glass',
  trackCount: 8,
);

const _sampleBook = AlbumItem(
  id: 'book-1',
  title: 'Project Hail Mary',
  artist: 'Andy Weir',
  kind: MediaKind.audiobook,
  duration: Duration(hours: 16),
);

const _sampleShow = PodcastShow(
  feedUrl: 'https://example.test/feed.xml',
  title: 'Systems Podcast',
  author: 'Host Name',
  description: 'Systems engineering weekly.',
);

const _sampleEpisode = AudioTrack(
  id: 'ep-1',
  title: 'Episode 1: Audio Pipelines',
  artist: 'Systems Podcast',
  album: 'Systems Podcast',
  albumId: 'https://example.test/feed.xml',
  source: MediaSource.podcast,
  externalUrl: 'https://example.test/ep1.mp3',
  duration: Duration(minutes: 42),
  kind: MediaKind.podcast,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('LiquidGlassSurface renders in dark and light modes', (
    tester,
  ) async {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final variant in LiquidGlassVariant.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: LiquidGlassSurface(
                  variant: variant,
                  tintColor: Colors.deepPurple,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Glass'),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Glass'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('LiquidGlassSurface respects highContrast accessibility', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: Scaffold(
            body: Center(
              child: LiquidGlassSurface(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('High Contrast Glass'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('High Contrast Glass'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LiquidGlassInteractive handles tap cleanly', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidGlassInteractive(
              onTap: () => tapped = true,
              child: const SizedBox(width: 100, height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(LiquidGlassInteractive));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('LiquidGlassPill, IconButton, and BackButton meet 48dp targets', (
    tester,
  ) async {
    var pillTapped = false;
    var iconTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LiquidGlassPill(
                label: 'Music',
                selected: true,
                onTap: () => pillTapped = true,
              ),
              LiquidGlassIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Search',
                active: true,
                onPressed: () => iconTapped = true,
              ),
              const LiquidGlassBackButton(enabled: true),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(LiquidGlassPill)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(LiquidGlassIconButton).first).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(LiquidGlassBackButton)).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.byType(LiquidGlassPill));
    await tester.tap(find.byType(LiquidGlassIconButton).first);
    await tester.pumpAndSettle();
    expect(pillTapped, isTrue);
    expect(iconTapped, isTrue);
    expect(tester.takeException(), isNull);
  });

  group('R1 & R2 AppShell, Primitives, and Screen Coverage', () {
    late AppStorage storage;
    late LibraryDb db;
    late JellyfinClient jellyfin;
    late StreamResolver streamResolver;
    late _FakeAudioHandler fakeAudio;
    late _FakeCastManager fakeCast;
    late _FakeAdSkipService fakeAdSkip;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = AppStorage(await SharedPreferences.getInstance());
      await storage.saveSettings(const AppSettings(liquidGlassUi: true));
      db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      final dio = Dio()..httpClientAdapter = _EmptyHttpAdapter();
      addTearDown(() => dio.close(force: true));
      jellyfin = JellyfinClient(dio: dio)..setSession(_sampleSession);
      streamResolver = StreamResolver(
        jellyfin: jellyfin,
        qualityProvider: () => StreamingQuality.original,
      );
      fakeAudio = _FakeAudioHandler(const PlaybackSnapshot());
      fakeCast = _FakeCastManager(const CastState());
      fakeAdSkip = _FakeAdSkipService();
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

    Future<void> pumpWithAppOverrides(
      WidgetTester tester,
      Widget child, {
      Size size = const Size(412, 915),
      EdgeInsets padding = EdgeInsets.zero,
      Brightness brightness = Brightness.dark,
      bool highContrast = false,
      TextScaler textScaler = TextScaler.noScaling,
      bool liquidGlass = true,
      JellyfinSession? session = _sampleSession,
      bool showAudiobooks = true,
      bool showPodcasts = true,
      List<PodcastShow> podcasts = const [_sampleShow],
    }) async {
      await storage.saveSettings(AppSettings(liquidGlassUi: liquidGlass));
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            appStorageProvider.overrideWithValue(storage),
            libraryDbProvider.overrideWithValue(db),
            jellyfinClientProvider.overrideWithValue(jellyfin),
            streamResolverProvider.overrideWithValue(streamResolver),
            audioHandlerProvider.overrideWithValue(fakeAudio),
            castManagerProvider.overrideWithValue(fakeCast),
            adSkipServiceProvider.overrideWithValue(fakeAdSkip),
            downloadManagerProvider.overrideWithValue(_FakeDownloadManager()),
            smartDownloadServiceProvider.overrideWithValue(
              _FakeSmartDownloadService(),
            ),
            authProvider.overrideWith(() => _TestAuth(session)),
            downloadsProvider.overrideWith(_TestDownloads.new),
            pinnedItemsProvider.overrideWith(_TestPins.new),
            podcastsProvider.overrideWith(() => _TestPodcasts(podcasts)),
            favoritesProvider.overrideWith(_TestFavorites.new),
            mediaRequestsProvider.overrideWith(_TestMediaRequests.new),
            followedArtistsProvider.overrideWith(_TestFollowedArtists.new),
            dislikedTracksProvider.overrideWith(_TestDislikedTracks.new),
            effectiveMediaVisibilityProvider.overrideWithValue((
              isConnected: session != null,
              hasMusic: session != null,
              hasAudiobooks: session != null && showAudiobooks,
              showMusic: session != null,
              showAudiobooks: session != null && showAudiobooks,
              showPodcasts: showPodcasts,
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
                  serverId: _sampleSession.serverUrl,
                  trackId: _sampleTrack.id,
                  positionMs: 45000,
                  note: 'Chorus',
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
            theme: ThemeData(brightness: brightness),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, inner) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                size: size,
                padding: padding,
                viewPadding: padding,
                highContrast: highContrast,
                textScaler: textScaler,
              ),
              child: inner!,
            ),
            home: child,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets(
      'R1: AppShell anchors floating Liquid Glass nav bar at bottom across viewports and tabs',
      (tester) async {
        const viewports = [
          (
            label: 'Pixel 412x915 bottom=24',
            size: Size(412, 915),
            padding: EdgeInsets.only(top: 40, bottom: 24),
          ),
          (
            label: 'Compact 390x844 bottom=34',
            size: Size(390, 844),
            padding: EdgeInsets.only(top: 47, bottom: 34),
          ),
          (
            label: 'Zero-inset 412x915 bottom=0',
            size: Size(412, 915),
            padding: EdgeInsets.zero,
          ),
        ];

        for (final vp in viewports) {
          try {
            final errors = await runCapturingErrors(() async {
              await pumpWithAppOverrides(
                tester,
                const AppShell(),
                size: vp.size,
                padding: vp.padding,
              );

              final navCapsuleFinder = find.ancestor(
                of: find.text('Home'),
                matching: find.byType(LiquidGlassSurface),
              );
              expect(navCapsuleFinder, findsOneWidget, reason: vp.label);

              final expectedBottom =
                  vp.size.height - math.max(vp.padding.bottom, 10.0);
              for (final tab in [
                (label: 'Home', finder: find.text('Home')),
                (label: 'Search', finder: find.byIcon(Icons.search_outlined)),
                (label: 'Library', finder: find.text('Library')),
              ]) {
                await tester.tap(tab.finder);
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 300));

                final navRect = tester.getRect(navCapsuleFinder);
                expect(
                  navRect.bottom,
                  closeTo(expectedBottom, 1.0),
                  reason: '${vp.label} (${tab.label}) bottom=$navRect',
                );
                expect(
                  navRect.top,
                  greaterThan(vp.size.height * 0.75),
                  reason:
                      '${vp.label} (${tab.label}) must stay in bottom quarter',
                );
                expect(
                  navRect.height,
                  closeTo(58.0, 1.0),
                  reason: '${vp.label} (${tab.label}) height=~58',
                );
              }
            });
            expect(errors, isEmpty, reason: vp.label);
          } finally {
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 3));
          }
        }
      },
    );

    testWidgets(
      'R1: Liquid Glass mini-player sits strictly above _YtmBottomBar without overlap and keeps minHeight when bottomNavHeight == 0',
      (tester) async {
        fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
          currentTrack: _sampleTrack,
          queue: [_sampleTrack],
          currentIndex: 0,
          isPlaying: true,
          position: Duration(seconds: 30),
          duration: Duration(minutes: 4, seconds: 12),
        );

        try {
          await pumpWithAppOverrides(
            tester,
            const AppShell(),
            padding: const EdgeInsets.only(top: 40, bottom: 24),
          );

          final navCapsuleFinder = find.ancestor(
            of: find.text('Home'),
            matching: find.byType(LiquidGlassSurface),
          );
          final miniPlayerFinder = find.ancestor(
            of: find.text(_sampleTrack.title),
            matching: find.byType(LiquidGlassSurface),
          );
          expect(navCapsuleFinder, findsOneWidget);
          expect(miniPlayerFinder, findsWidgets);

          final navRect = tester.getRect(navCapsuleFinder);
          final miniRect = tester.getRect(miniPlayerFinder.first);
          expect(miniRect.bottom, lessThanOrEqualTo(navRect.top));
          expect(navRect.top - miniRect.bottom, closeTo(8.0, 1.5));
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }

        // Scroll-minimized nav case: NowPlayingSheet with bottomNavHeight: 0 must
        // keep pill height at minHeight without adding bottomInset (34).
        final ctrl = AnimationController(vsync: tester, value: 0.0);
        addTearDown(ctrl.dispose);
        await pumpWithAppOverrides(
          tester,
          Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: NowPlayingSheet(
                    controller: ctrl,
                    minHeight: 68,
                    bottomNavHeight: 0,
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
          size: const Size(390, 844),
          padding: const EdgeInsets.only(top: 47, bottom: 34),
        );

        final minimizedGlassFinder = find.ancestor(
          of: find.text(_sampleTrack.title),
          matching: find.byType(LiquidGlassSurface),
        );
        expect(minimizedGlassFinder, findsWidgets);
        final minimizedRect = tester.getRect(minimizedGlassFinder.first);
        expect(minimizedRect.height, closeTo(68.0, 1.0));
        expect(minimizedRect.bottom, closeTo(844.0 - 34.0, 1.5));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'R1: Landscape AppShell (844x390, padding.right: 0) renders _YtmNavigationRail without overflow or clipping',
      (tester) async {
        try {
          final errors = await runCapturingErrors(() async {
            await pumpWithAppOverrides(
              tester,
              const AppShell(),
              size: const Size(844, 390),
            );
            final railSurface = find.ancestor(
              of: find.byTooltip('Home'),
              matching: find.byType(LiquidGlassSurface),
            );
            expect(railSurface, findsOneWidget);
            final railRect = tester.getRect(railSurface);
            expect(railRect.right, lessThanOrEqualTo(844.0));
            expect(railRect.left, greaterThan(700.0));
          });
          expect(errors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'R2: Shared primitives render in dark, light, highContrast, and 200% text scale, and fall back to Material when disabled',
      (tester) async {
        final configs = [
          (
            label: 'dark 1x',
            brightness: Brightness.dark,
            highContrast: false,
            scaler: TextScaler.noScaling,
          ),
          (
            label: 'light 1x',
            brightness: Brightness.light,
            highContrast: false,
            scaler: TextScaler.noScaling,
          ),
          (
            label: 'highContrast 1x',
            brightness: Brightness.dark,
            highContrast: true,
            scaler: TextScaler.noScaling,
          ),
          (
            label: 'dark 200% on 390x844',
            brightness: Brightness.dark,
            highContrast: false,
            scaler: const TextScaler.linear(2.0),
          ),
        ];

        for (final cfg in configs) {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final errors = await runCapturingErrors(() async {
            var seg = 'a';
            await tester.pumpWidget(
              MaterialApp(
                theme: ThemeData(brightness: cfg.brightness),
                home: MediaQuery(
                  data: MediaQueryData(
                    size: const Size(390, 844),
                    highContrast: cfg.highContrast,
                    textScaler: cfg.scaler,
                  ),
                  child: Builder(
                    builder: (context) => Scaffold(
                      appBar: buildLiquidGlassAppBar(
                        context,
                        liquidGlass: true,
                        title: const Text('Glass Bar'),
                      ),
                      floatingActionButton: LiquidGlassFloatingActionButton(
                        enabled: true,
                        onPressed: () {},
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Create'),
                        tooltip: 'Create item',
                      ),
                      body: StatefulBuilder(
                        builder: (ctx, setState) => SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              LiquidGlassPill(
                                label: 'Locked Offline',
                                selected: false,
                                locked: true,
                                onTap: () {},
                              ),
                              const SizedBox(height: 8),
                              LiquidGlassButton(
                                enabled: true,
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: const Text('Primary Action Label'),
                                onPressed: () {},
                              ),
                              const SizedBox(height: 8),
                              LiquidGlassCard(
                                enabled: true,
                                padding: const EdgeInsets.all(12),
                                onTap: () {},
                                child: const Text('Card Content'),
                              ),
                              const SizedBox(height: 8),
                              LiquidGlassSegmentedControl<String>(
                                enabled: true,
                                segments: const [
                                  LiquidGlassSegment(value: 'a', label: 'Auto'),
                                  LiquidGlassSegment(
                                    value: 'b',
                                    label: 'Light',
                                  ),
                                ],
                                selected: seg,
                                onChanged: (v) => setState(() => seg = v),
                              ),
                              const SizedBox(height: 8),
                              LiquidGlassButton(
                                enabled: true,
                                style: LiquidGlassButtonStyle.tonal,
                                label: const Text('Show Dialog & Toast'),
                                onPressed: () {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    buildLiquidGlassSnackBar(
                                      ctx,
                                      liquidGlass: true,
                                      message: 'Glass Toast',
                                      actionLabel: 'Undo',
                                      onAction: () {},
                                    ),
                                  );
                                  unawaited(
                                    showDialog<void>(
                                      context: ctx,
                                      builder: (_) => LiquidGlassDialog(
                                        enabled: true,
                                        title: const Text('Dialog Title'),
                                        content: const Text('Dialog Body'),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx),
                                            child: const Text('OK'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            expect(find.text('Glass Bar'), findsOneWidget);
            expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
            expect(find.byType(LiquidGlassButton), findsNWidgets(2));
            expect(find.byType(LiquidGlassCard), findsOneWidget);
            expect(
              find.byType(LiquidGlassSegmentedControl<String>),
              findsOneWidget,
            );
            expect(
              find.byType(LiquidGlassFloatingActionButton),
              findsOneWidget,
            );

            await tester.ensureVisible(find.text('Show Dialog & Toast'));
            await tester.tap(find.text('Show Dialog & Toast'));
            await tester.pumpAndSettle();
            expect(find.byType(LiquidGlassDialog), findsOneWidget);
            expect(find.text('Dialog Title'), findsOneWidget);
            expect(find.text('Glass Toast'), findsOneWidget);
            expect(find.text('Undo'), findsOneWidget);
            await tester.tap(find.text('OK'));
            await tester.pumpAndSettle();
            expect(find.text('Dialog Title'), findsNothing);
            ScaffoldMessenger.of(
              tester.element(find.byType(Scaffold)),
            ).hideCurrentSnackBar();
            await tester.pumpAndSettle();
            expect(find.text('Glass Toast'), findsNothing);
          });
          expect(errors, isEmpty, reason: cfg.label);
        }

        // Disabled (enabled: false) restores standard Material widgets.
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                appBar: buildLiquidGlassAppBar(
                  context,
                  liquidGlass: false,
                  title: const Text('Material Bar'),
                ),
                floatingActionButton: LiquidGlassFloatingActionButton(
                  enabled: false,
                  onPressed: () {},
                  icon: const Icon(Icons.add_rounded),
                ),
                body: ListView(
                  children: [
                    LiquidGlassPill(
                      label: 'Choice',
                      selected: true,
                      enabled: false,
                      onTap: () {},
                    ),
                    LiquidGlassButton(
                      enabled: false,
                      label: const Text('Material Button'),
                      onPressed: () {},
                    ),
                    const LiquidGlassCard(
                      enabled: false,
                      child: Text('Material Card'),
                    ),
                    LiquidGlassSegmentedControl<String>(
                      enabled: false,
                      segments: const [
                        LiquidGlassSegment(value: 'a', label: 'A'),
                        LiquidGlassSegment(value: 'b', label: 'B'),
                      ],
                      selected: 'a',
                      onChanged: (_) {},
                    ),
                    LiquidGlassDialog(
                      enabled: false,
                      title: const Text('Material Dialog'),
                      content: const Text('Body'),
                      actions: [
                        TextButton(onPressed: () {}, child: const Text('OK')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(find.byType(ChoiceChip), findsOneWidget);
        expect(find.byType(FilledButton), findsOneWidget);
        expect(find.byType(Card), findsOneWidget);
        expect(find.byType(SegmentedButton<String>), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
      },
    );

    testWidgets(
      'R2: LiquidGlassBlurScope(enabled: false) suppresses nested BackdropFilter and watchLiquidGlassUi falls back safely without appStorageProvider',
      (tester) async {
        late bool watched;
        late bool read;
        late bool fromContext;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: Consumer(
                  builder: (context, ref, _) {
                    watched = watchLiquidGlassUi(ref);
                    read = readLiquidGlassUi(ref);
                    fromContext = readLiquidGlassUiFromContext(context);
                    return LiquidGlassBlurScope(
                      enabled: false,
                      child: Column(
                        children: [
                          const LiquidGlassCard(
                            enabled: true,
                            child: Text('No Nested Blur Card'),
                          ),
                          LiquidGlassButton(
                            enabled: true,
                            label: const Text('No Nested Blur Button'),
                            onPressed: () {},
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(watched, AppSettings.defaultLiquidGlassUi);
        expect(read, AppSettings.defaultLiquidGlassUi);
        expect(fromContext, AppSettings.defaultLiquidGlassUi);
        expect(
          find.descendant(
            of: find.byType(LiquidGlassBlurScope),
            matching: find.byType(BackdropFilter),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'R2: HomeScreen renders LiquidGlassPill/Button/Card when enabled and restores FilterChip/FilledButton/Card when disabled',
      (tester) async {
        // Connected music-only HomeScreen: shows QuickLaunchCards, mood pills, and Why these?
        for (final glass in [true, false]) {
          await pumpWithAppOverrides(
            tester,
            Scaffold(body: HomeScreen(onOpenLogin: () {})),
            liquidGlass: glass,
            showAudiobooks: false,
            showPodcasts: false,
          );

          if (glass) {
            expect(find.byType(LiquidGlassPill), findsWidgets);
            expect(find.byType(FilterChip), findsNothing);
            expect(find.byType(LiquidGlassCard), findsWidgets);
            expect(find.byType(LiquidGlassButton), findsWidgets);
          } else {
            expect(find.byType(LiquidGlassPill), findsNothing);
            expect(find.byType(FilterChip), findsWidgets);
            expect(find.byType(LiquidGlassCard), findsNothing);
            expect(find.byType(CircleAvatar), findsWidgets);
          }
          expect(tester.takeException(), isNull);
        }

        // Podcasts tab with inbox episodes + AdSkipService toggles Download & Analyze button.
        for (final glass in [true, false]) {
          await pumpWithAppOverrides(
            tester,
            Scaffold(body: HomeScreen(onOpenLogin: () {})),
            liquidGlass: glass,
            session: null,
            showAudiobooks: false,
          );
          if (glass) {
            expect(find.byType(LiquidGlassButton), findsWidgets);
            expect(find.byType(FilledButton), findsNothing);
          } else {
            expect(find.byType(FilledButton), findsWidgets);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'R2: LibraryScreen uses LiquidGlassFloatingActionButton and toggles cleanly',
      (tester) async {
        for (final glass in [true, false]) {
          await pumpWithAppOverrides(
            tester,
            LibraryScreen(onOpenLogin: () {}),
            liquidGlass: glass,
            size: const Size(390, 844),
            padding: const EdgeInsets.only(top: 40, bottom: 24),
          );

          expect(find.byType(LiquidGlassFloatingActionButton), findsOneWidget);
          if (glass) {
            expect(find.byType(FloatingActionButton), findsNothing);
            expect(find.byType(LiquidGlassPill), findsWidgets);
          } else {
            expect(find.byType(FloatingActionButton), findsOneWidget);
            expect(find.byType(FilterChip), findsWidgets);
          }
          expect(tester.takeException(), isNull);
        }
      },
    );

    testWidgets(
      'R2: SettingsScreen Appearance renders LiquidGlassSegmentedControl & LiquidGlassCard and toggles cleanly to Material',
      (tester) async {
        await pumpWithAppOverrides(
          tester,
          const SettingsScreen(),
          size: const Size(390, 844),
        );

        expect(
          tester.getRect(find.text('Appearance')).top,
          greaterThanOrEqualTo(kToolbarHeight),
          reason:
              'SettingsScreen first item must clear the AppBar when extendBodyBehindAppBar is enabled',
        );
        await tester.tap(find.text('Appearance'));
        await tester.pumpAndSettle();

        expect(
          find.byType(LiquidGlassSegmentedControl<AppThemeMode>),
          findsOneWidget,
        );
        expect(find.byType(LiquidGlassCard), findsWidgets);
        expect(find.byType(SegmentedButton<AppThemeMode>), findsNothing);

        // Toggle Liquid Glass off via the Appearance switch.
        final glassSwitch = find.widgetWithText(
          SwitchListTile,
          'Liquid Glass',
        );
        expect(glassSwitch, findsOneWidget);
        await tester.tap(glassSwitch);
        await tester.pumpAndSettle();

        expect(find.byType(SegmentedButton<AppThemeMode>), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'R2: NowPlayingSheet renders glass controls and speed/sleep sheets without duplicate grab handles',
      (tester) async {
        fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
          currentTrack: _sampleEpisode,
          queue: [_sampleEpisode],
          currentIndex: 0,
          isPlaying: true,
          position: Duration(minutes: 2),
          duration: Duration(minutes: 42),
        );

        final ctrl = AnimationController(vsync: tester, value: 1.0);
        addTearDown(ctrl.dispose);

        try {
          await pumpWithAppOverrides(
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

          expect(find.byType(LiquidGlassIconButton), findsWidgets);

          // Open Speed sheet and verify single grab handle inside LiquidGlassSheetContainer.
          await tester.tap(find.text('1.0x'));
          await tester.pumpAndSettle();

          final speedSheet = find.byType(LiquidGlassSheetContainer);
          expect(speedSheet, findsOneWidget);
          final speedHandles = find
              .descendant(
                of: speedSheet,
                matching: find.byWidgetPredicate((w) {
                  if (w is Container && w.decoration is BoxDecoration) {
                    final constraints = w.constraints;
                    return constraints != null &&
                        constraints.maxWidth == 36 &&
                        constraints.maxHeight == 4;
                  }
                  return false;
                }),
              )
              .evaluate()
              .length;
          expect(speedHandles, 1);

          // Dismiss speed sheet, then open Sleep timer sheet.
          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();

          await tester.tap(find.byTooltip('Sleep Timer'));
          await tester.pumpAndSettle();

          final sleepSheet = find.byType(LiquidGlassSheetContainer);
          expect(sleepSheet, findsOneWidget);
          final sleepHandles = find
              .descendant(
                of: sleepSheet,
                matching: find.byWidgetPredicate((w) {
                  if (w is Container && w.decoration is BoxDecoration) {
                    final constraints = w.constraints;
                    return constraints != null &&
                        constraints.maxWidth == 36 &&
                        constraints.maxHeight == 4;
                  }
                  return false;
                }),
              )
              .evaluate()
              .length;
          expect(sleepHandles, 1);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'LiquidGlassActionGroup wraps actions in shared glass when enabled and plain Row when disabled',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  LiquidGlassActionGroup(
                    enabled: true,
                    children: [
                      LiquidGlassIconButton(
                        bare: true,
                        icon: Icons.view_list_rounded,
                        tooltip: 'List view',
                        onPressed: () {},
                      ),
                      LiquidGlassIconButton(
                        bare: true,
                        icon: Icons.add_rounded,
                        tooltip: 'Add',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  LiquidGlassActionGroup(
                    enabled: false,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.view_list_rounded),
                        onPressed: () {},
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_rounded),
                        onPressed: () {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
        final groups = find.byType(LiquidGlassActionGroup);
        expect(groups, findsNWidgets(2));
        expect(
          find.descendant(
            of: groups.first,
            matching: find.byType(LiquidGlassSurface),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: groups.last,
            matching: find.byType(LiquidGlassSurface),
          ),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LibraryScreen uses floating 2-row header with category filter popup and keeps floating + when Liquid Glass is ON',
      (tester) async {
        await pumpWithAppOverrides(
          tester,
          LibraryScreen(onOpenLogin: () {}),
        );
        expect(find.byType(LiquidGlassFloatingActionButton), findsOneWidget);
        expect(find.byType(LiquidGlassTopEdgeFade), findsOneWidget);
        expect(find.byIcon(Icons.view_list_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);

        await pumpWithAppOverrides(
          tester,
          LibraryScreen(onOpenLogin: () {}),
          liquidGlass: false,
        );
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byType(LiquidGlassTopEdgeFade), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AppShell landscape Liquid Glass renders icon-only compact split vertical capsule',
      (tester) async {
        try {
          await pumpWithAppOverrides(
            tester,
            const AppShell(),
            size: const Size(915, 412),
            padding: const EdgeInsets.only(right: 24),
          );
          final railSurfaces = find
              .descendant(
                of: find.byType(Row).first,
                matching: find.byType(LiquidGlassSurface),
              )
              .evaluate()
              .where((e) {
                final box = e.renderObject as RenderBox?;
                return box != null && box.localToGlobal(Offset.zero).dx > 750;
              })
              .toList();
          expect(railSurfaces.length, greaterThanOrEqualTo(2));
          for (final elem in railSurfaces) {
            final box = elem.renderObject as RenderBox;
            expect(box.size.height, lessThan(200));
            expect(
              find.descendant(
                of: find.byWidget(elem.widget),
                matching: find.byType(Text),
              ),
              findsNothing,
            );
          }
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'AccountAvatarButton sits at identical (left, top) on Home, Search, and Library at textScale 1.3',
      (tester) async {
        const padding = EdgeInsets.only(top: 48);
        const scaler = TextScaler.linear(1.3);

        await pumpWithAppOverrides(
          tester,
          Scaffold(body: HomeScreen(onOpenLogin: () {})),
          padding: padding,
          textScaler: scaler,
        );
        final homeAvatar = tester.getRect(find.byType(AccountAvatarButton));

        await pumpWithAppOverrides(
          tester,
          Scaffold(body: SearchScreen(onOpenLogin: () {})),
          padding: padding,
          textScaler: scaler,
        );
        final searchAvatar = tester.getRect(find.byType(AccountAvatarButton));

        await pumpWithAppOverrides(
          tester,
          Scaffold(body: LibraryScreen(onOpenLogin: () {})),
          padding: padding,
          textScaler: scaler,
        );
        final libraryAvatar = tester.getRect(find.byType(AccountAvatarButton));

        expect(searchAvatar.left, closeTo(homeAvatar.left, 0.1));
        expect(searchAvatar.top, closeTo(homeAvatar.top, 0.1));
        expect(libraryAvatar.left, closeTo(homeAvatar.left, 0.1));
        expect(libraryAvatar.top, closeTo(homeAvatar.top, 0.1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SearchScreen dismisses keyboard focus when interacting outside the search bar',
      (tester) async {
        await pumpWithAppOverrides(
          tester,
          Scaffold(body: SearchScreen(onOpenLogin: () {})),
        );
        final field = find.byType(TextField);
        await tester.tap(field);
        await tester.pump();
        final editable = tester.widget<EditableText>(find.byType(EditableText));
        expect(editable.focusNode.hasFocus, isTrue);

        // Tap outside the search bar (lower half of screen)
        await tester.tapAt(const Offset(200, 500));
        await tester.pump();
        expect(editable.focusNode.hasFocus, isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Explicit play expands full-size player in AppShell',
      (tester) async {
        fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
          currentTrack: _sampleTrack,
          queue: [_sampleTrack],
          currentIndex: 0,
          isPlaying: true,
          position: Duration(seconds: 5),
          duration: Duration(minutes: 3),
        );
        try {
          await pumpWithAppOverrides(tester, const AppShell());
          // Trigger explicit play
          fakeAudio.explicitPlayTickNotifier.value++;
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));
          // Full player shows Minimize button once expanded
          expect(find.byTooltip('Minimize'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'Back navigation resets Library filtered -> Library All -> Home All, and Home filtered -> Home All',
      (tester) async {
        try {
          await pumpWithAppOverrides(tester, const AppShell());

          // Filter Home to Music, then press system back -> resets Home to All
          await tester.tap(find.text('Music'));
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          // Still on Home tab (not popped out)
          expect(find.text('Home'), findsOneWidget);

          // Navigate to Library, filter to Downloads, press back -> resets Library to All
          await tester.tap(find.text('Library'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Downloads'));
          await tester.pumpAndSettle();
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          // Still on Library (All scope shows Favorites/Downloads chips)
          expect(find.text('Downloads'), findsWidgets);

          // Press back again from Library All -> returns to Home All
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.text('All'), findsWidgets);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );
  });
}
