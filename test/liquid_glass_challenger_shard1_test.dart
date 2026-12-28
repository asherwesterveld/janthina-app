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
import 'package:janthina/ui/screens/settings_screen.dart';
import 'package:janthina/ui/shell/app_shell.dart';
import 'package:janthina/ui/theme/app_theme.dart';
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

  @override
  Future<String> checkAiCoreStatus() async => 'available';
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
  List<MediaRequestItem> build() => const [
    MediaRequestItem(
      id: 'req-1',
      title: 'Requested Album With A Long Title',
      artist: 'Some Artist Name',
      kind: 'music',
      status: 'pending',
      createdAt: 1735084800000,
    ),
  ];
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
  title: 'Liquid Horizon Extended Mix',
  artist: 'Solstice Orchestra',
  album: 'Refraction Deluxe',
  albumId: 'album-1',
  artistId: 'artist-1',
  duration: Duration(minutes: 4, seconds: 12),
  kind: MediaKind.music,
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

double _wcagContrastRatio(Color fg, Color bg) {
  final l1 = fg.computeLuminance();
  final l2 = bg.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Color _compositeOver(Color fg, Color bg) {
  return Color.alphaBlend(fg, bg);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Gate 2 Challenger Shard 1', () {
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

    Future<void> pumpApp(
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
            podcastsProvider.overrideWith(_TestPodcasts.new),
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
            speedDialProvider.overrideWith(
              (_, _) async => SpeedDialResponse(
                tiles: List.generate(
                  12,
                  (i) => SpeedDialTile(
                    id: 'tile-$i',
                    title: 'Speed Dial Item $i',
                    subtitle: 'Artist $i',
                    tileType: 'song',
                    artworkItemId: 'art-$i',
                    trackIds: ['track-$i'],
                  ),
                ),
              ),
            ),
            mixHubProvider.overrideWith((_) async => null),
            mixCatalogProvider.overrideWith((_) => Stream.value(const [])),
            newReleasesProvider.overrideWith((_) => Stream.value(const [])),
            albumsProvider.overrideWith(
              (_) => Stream.value(
                List.generate(
                  12,
                  (i) => AlbumItem(
                    id: 'album-$i',
                    title: 'Album Title Number $i Extended',
                    artist: 'Artist Name $i',
                    trackCount: 10,
                  ),
                ),
              ),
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
                HomeFeedData(
                  quickPicks: const [_sampleTrack],
                  latestAlbums: List.generate(
                    6,
                    (i) => AlbumItem(
                      id: 'lat-$i',
                      title: 'Latest Album $i',
                      artist: 'Latest Artist $i',
                      trackCount: 8,
                    ),
                  ),
                  continueListening: const [],
                  audiobooks: const [_sampleBook],
                  favorites: const [_sampleTrack],
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.buildTheme(
              null,
              brightness: brightness,
              liquidGlass: liquidGlass,
            ),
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
      await tester.pump(const Duration(milliseconds: 350));
    }

    testWidgets(
      'Area 1: R1 nav bar, mini-player spacing, full slide-away, and landscape rail across bottomInsets 0/24/48 and padding.right 0/48',
      (tester) async {
        for (final bottomInset in [0.0, 24.0, 48.0]) {
          fakeAudio.snapshotNotifier.value = const PlaybackSnapshot();
          try {
            final errors = await runCapturingErrors(() async {
              await pumpApp(
                tester,
                const AppShell(),
                padding: EdgeInsets.only(top: 40, bottom: bottomInset),
              );
              final navCapsule = find.ancestor(
                of: find.text('Home'),
                matching: find.byType(LiquidGlassSurface),
              );
              expect(navCapsule, findsOneWidget);
              final navRect = tester.getRect(navCapsule);
              expect(
                navRect.bottom,
                closeTo(915.0 - math.max(bottomInset, 10.0), 1.0),
              );
              expect(navRect.height, closeTo(58.0, 1.0));
              expect(navRect.top, greaterThan(915.0 * 0.75));
            });
            expect(errors, isEmpty);
          } finally {
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 3));
          }

          fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
            currentTrack: _sampleTrack,
            queue: [_sampleTrack],
            currentIndex: 0,
            isPlaying: true,
            position: Duration(seconds: 30),
            duration: Duration(minutes: 4, seconds: 12),
          );
          try {
            final errors = await runCapturingErrors(() async {
              await pumpApp(
                tester,
                const AppShell(),
                padding: EdgeInsets.only(top: 40, bottom: bottomInset),
              );
              final navCapsule = find.ancestor(
                of: find.text('Home'),
                matching: find.byType(LiquidGlassSurface),
              );
              final miniPill = find.ancestor(
                of: find.text(_sampleTrack.title),
                matching: find.byType(LiquidGlassSurface),
              );
              final navRect = tester.getRect(navCapsule);
              final miniRect = tester.getRect(miniPill.first);
              expect(navRect.top - miniRect.bottom, closeTo(8.0, 1.5));
              expect(miniRect.height, closeTo(68.0, 1.0));

              await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -300));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 350));
              final miniRectAfterScroll = tester.getRect(miniPill.first);
              expect(
                miniRectAfterScroll.bottom,
                closeTo(915.0 - math.max(bottomInset, 10.0), 2.0),
              );
              expect(miniRectAfterScroll.height, closeTo(68.0, 1.0));

              await tester.tap(find.text(_sampleTrack.title).first);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              final navRectExpanded = tester.getRect(navCapsule);
              expect(navRectExpanded.top, greaterThanOrEqualTo(915.0 - 0.5));
            });
            expect(errors, isEmpty);
          } finally {
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 3));
          }
        }

        for (final vp in [
          (size: const Size(640, 360), right: 0.0),
          (size: const Size(640, 360), right: 48.0),
          (size: const Size(1024, 768), right: 0.0),
          (size: const Size(1024, 768), right: 48.0),
        ]) {
          fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
            currentTrack: _sampleTrack,
            queue: [_sampleTrack],
            currentIndex: 0,
            isPlaying: true,
          );
          try {
            final errors = await runCapturingErrors(() async {
              await pumpApp(
                tester,
                const AppShell(),
                size: vp.size,
                padding: EdgeInsets.only(right: vp.right),
              );
              final railSurface = find.ancestor(
                of: find.text('Home'),
                matching: find.byType(LiquidGlassSurface),
              );
              final miniPill = find.ancestor(
                of: find.text(_sampleTrack.title),
                matching: find.byType(LiquidGlassSurface),
              );
              final railRect = tester.getRect(railSurface);
              expect(
                railRect.right,
                closeTo(vp.size.width - math.max(vp.right, 10.0), 1.5),
              );
              expect(tester.getRect(miniPill.first).right, lessThanOrEqualTo(railRect.left + 1.0));
            });
            expect(errors, isEmpty);
          } finally {
            await tester.pumpWidget(const SizedBox());
            await tester.pump(const Duration(seconds: 3));
          }
        }
      },
    );

    testWidgets(
      'Area 2 (passing): Primitives, _YtmBottomBar, landscape rail, and SettingsScreen subpages handle 200% text scaling on 390x844',
      (tester) async {
        // Primitives + Dialog
        final primErrors = await runCapturingErrors(() async {
          tester.view.physicalSize = const Size(390, 844);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          var seg = 'a';
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.buildTheme(null, liquidGlass: true),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(390, 844),
                  textScaler: TextScaler.linear(2.0),
                ),
                child: StatefulBuilder(
                  builder: (ctx, setState) => Scaffold(
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LiquidGlassButton(
                            enabled: true,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Play Everything Right Now'),
                            onPressed: () {},
                          ),
                          LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.tonal,
                            expand: true,
                            icon: const Icon(Icons.download_rounded),
                            label: const Text('Download & Analyze Episode'),
                            onPressed: () {},
                          ),
                          LiquidGlassButton(
                            enabled: true,
                            style: LiquidGlassButtonStyle.outlined,
                            label: const Text('Outlined Button'),
                            onPressed: () {},
                          ),
                          LiquidGlassPill(
                            label: 'Super Long Filter Pill Label',
                            selected: true,
                            icon: Icons.music_note_rounded,
                            onTap: () {},
                          ),
                          LiquidGlassSegmentedControl<String>(
                            enabled: true,
                            segments: const [
                              LiquidGlassSegment(value: 'a', label: 'System', icon: Icons.brightness_auto_rounded),
                              LiquidGlassSegment(value: 'b', label: 'Light', icon: Icons.light_mode_rounded),
                              LiquidGlassSegment(value: 'c', label: 'Dark', icon: Icons.dark_mode_rounded),
                            ],
                            selected: seg,
                            onChanged: (v) => setState(() => seg = v),
                          ),
                          LiquidGlassCard(
                            enabled: true,
                            padding: const EdgeInsets.all(14),
                            onTap: () {},
                            child: const Text('Multi-line liquid glass card content at 200% text scaling'),
                          ),
                          LiquidGlassButton(
                            enabled: true,
                            label: const Text('Open Dialog'),
                            onPressed: () {
                              unawaited(
                                showDialog<void>(
                                  context: ctx,
                                  builder: (_) => LiquidGlassDialog(
                                    enabled: true,
                                    title: const Text('Confirm Long Action Title'),
                                    content: const Text('Are you sure you want to proceed at 200% text scale?'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                                      FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Confirm')),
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
          );
          await tester.tap(find.text('Open Dialog'));
          await tester.pumpAndSettle();
          expect(find.byType(LiquidGlassDialog), findsOneWidget);
        });
        expect(primErrors, isEmpty);

        // Landscape rail at 200%
        try {
          final railErrors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              const AppShell(),
              size: const Size(844, 390),
              padding: const EdgeInsets.only(right: 24),
              textScaler: const TextScaler.linear(2.0),
            );
          });
          expect(railErrors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }

        // _YtmBottomBar + HomeScreen All tab at 200% on 390x844
        try {
          final shellErrors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              const AppShell(),
              size: const Size(390, 844),
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              textScaler: const TextScaler.linear(2.0),
            );
          });
          expect(shellErrors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }

        // SettingsScreen + all 6 subpages at 200%
        try {
          final settingsErrors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              const SettingsScreen(),
              size: const Size(390, 844),
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              textScaler: const TextScaler.linear(2.0),
            );
            for (final title in [
              'Appearance',
              'Content & Libraries',
              'Audio & Streaming',
              'Downloads & Offline',
              'Podcasts & Ad Skipping',
              'Privacy & External Lookups',
            ]) {
              final finder = find.text(title);
              await tester.scrollUntilVisible(
                finder,
                200,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pumpAndSettle();
              final card = find.ancestor(
                of: finder,
                matching: find.byType(LiquidGlassCard),
              ).first;
              await tester.tap(card);
              await tester.pumpAndSettle();
              await tester.tap(find.byType(LiquidGlassBackButton));
              await tester.pumpAndSettle();
            }
          });
          expect(settingsErrors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'Bug (Area 2): HomeScreen Podcasts header row overflows by 123px at 200% text scale on 390x844',
      (tester) async {
        try {
          final errors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              Scaffold(body: HomeScreen(onOpenLogin: () {})),
              size: const Size(390, 844),
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              textScaler: const TextScaler.linear(2.0),
            );
            final podcastsPill = find.widgetWithText(LiquidGlassPill, 'Podcasts');
            final bar = find.ancestor(
              of: podcastsPill,
              matching: find.byType(SingleChildScrollView),
            ).first;
            await tester.drag(bar, const Offset(-200, 0));
            await tester.pumpAndSettle();
            await tester.tap(podcastsPill);
            await tester.pumpAndSettle();
          });
          expect(errors, isEmpty, reason: 'HomeScreen Podcasts 200% overflow: $errors');
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'Bug (Area 2): LibraryScreen sort row overflows by 2.9px at 200% text scale on 390x844',
      (tester) async {
        try {
          final errors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              LibraryScreen(onOpenLogin: () {}),
              size: const Size(390, 844),
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              textScaler: const TextScaler.linear(2.0),
            );
            final reqPill = find.widgetWithText(LiquidGlassPill, 'Requests');
            final scopeBar = find.ancestor(
              of: reqPill,
              matching: find.byType(SingleChildScrollView),
            ).first;
            await tester.drag(scopeBar, const Offset(-800, 0));
            await tester.pumpAndSettle();
            await tester.tap(reqPill);
            await tester.pumpAndSettle();
          });
          expect(errors, isEmpty, reason: 'LibraryScreen sort row 200% overflow: $errors');
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );

    testWidgets(
      'Bug (Area 3): Light-mode and highContrast primary/selected Liquid Glass controls fail WCAG AA 4.5:1 contrast',
      (tester) async {
        final lowContrastFindings = <String>[];

        void checkControlSurface(String label, Finder rootFinder) {
          final surface = tester.widget<LiquidGlassSurface>(
            find.descendant(
              of: rootFinder,
              matching: find.byType(LiquidGlassSurface),
            ).first,
          );
          final decorated = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byWidget(surface),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient is LinearGradient,
              ),
            ).first,
          );
          final grad = (decorated.decoration as BoxDecoration).gradient! as LinearGradient;
          final bgTop = _compositeOver(grad.colors.first, const Color(0xFFFAF9FE));
          final bgBot = _compositeOver(grad.colors.last, const Color(0xFFFAF9FE));

          final textWidget = tester.widget<Text>(
            find.descendant(of: rootFinder, matching: find.byType(Text)).first,
          );
          final defaultStyle = DefaultTextStyle.of(
            tester.element(find.descendant(of: rootFinder, matching: find.byType(Text)).first),
          ).style;
          final fgColor = textWidget.style?.color ?? defaultStyle.color!;
          final worst = math.min(
            _wcagContrastRatio(fgColor, bgTop),
            _wcagContrastRatio(fgColor, bgBot),
          );
          if (worst < 4.5) {
            lowContrastFindings.add('$label: ratio=${worst.toStringAsFixed(2)} (expected >= 4.5)');
          }
        }

        for (final hc in [false, true]) {
          final tag = hc ? 'light+highContrast' : 'light';
          await pumpApp(
            tester,
            Scaffold(
              floatingActionButton: LiquidGlassFloatingActionButton(
                enabled: true,
                onPressed: () {},
                icon: const Icon(Icons.add_rounded),
                label: const Text('New Mix'),
              ),
              body: Column(
                children: [
                  LiquidGlassButton(
                    key: const Key('btn_primary'),
                    enabled: true,
                    label: const Text('Primary'),
                    onPressed: () {},
                  ),
                  LiquidGlassPill(
                    key: const Key('pill_sel'),
                    label: 'Selected Pill',
                    selected: true,
                    onTap: () {},
                  ),
                ],
              ),
            ),
            brightness: Brightness.light,
            highContrast: hc,
          );
          checkControlSurface('$tag btn_primary', find.byKey(const Key('btn_primary')));
          checkControlSurface('$tag pill_sel', find.byKey(const Key('pill_sel')));
          checkControlSurface('$tag fab_ext', find.byType(LiquidGlassFloatingActionButton));
        }

        // Also check _showSpeedSheet selected preset pill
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
        for (final hc in [false, true]) {
          final tag = hc ? 'light+highContrast' : 'light';
          await pumpApp(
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
            brightness: Brightness.light,
            highContrast: hc,
          );
          await tester.tap(find.text('1.0x'));
          await tester.pumpAndSettle();

          final sheetSurface = find.descendant(
            of: find.byType(LiquidGlassSheetContainer),
            matching: find.byType(LiquidGlassSurface),
          ).first;
          final sheetBgGrad = (tester.widget<DecoratedBox>(
            find.descendant(
              of: sheetSurface,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient is LinearGradient,
              ),
            ).first,
          ).decoration as BoxDecoration).gradient! as LinearGradient;
          final sheetBg = _compositeOver(sheetBgGrad.colors.last, const Color(0xFFFAF9FE));

          final preset1x = find.descendant(
            of: find.byType(LiquidGlassSheetContainer),
            matching: find.text('1.0'),
          ).last;
          final presetSurface = find.ancestor(
            of: preset1x,
            matching: find.byType(LiquidGlassSurface),
          ).first;
          final presetGrad = (tester.widget<DecoratedBox>(
            find.descendant(
              of: presetSurface,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is DecoratedBox &&
                    w.decoration is BoxDecoration &&
                    (w.decoration as BoxDecoration).gradient is LinearGradient,
              ),
            ).first,
          ).decoration as BoxDecoration).gradient! as LinearGradient;
          final presetBg = _compositeOver(presetGrad.colors.last, sheetBg);
          final presetFg = tester.widget<Text>(preset1x).style!.color!;
          final ratio = _wcagContrastRatio(presetFg, presetBg);
          if (ratio < 4.5) {
            lowContrastFindings.add('$tag speed_preset_selected: ratio=${ratio.toStringAsFixed(2)} (expected >= 4.5)');
          }

          await tester.tapAt(const Offset(20, 20));
          await tester.pumpAndSettle();
        }

        expect(lowContrastFindings, isEmpty, reason: lowContrastFindings.join('\n'));
      },
    );

    testWidgets(
      'Area 4: Toggle-off (liquidGlassUi: false) preserves Material widgets, zero BackdropFilter, and clean layout',
      (tester) async {
        fakeAudio.snapshotNotifier.value = const PlaybackSnapshot(
          currentTrack: _sampleTrack,
          queue: [_sampleTrack],
          currentIndex: 0,
          isPlaying: true,
        );

        try {
          final errors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              const AppShell(),
              liquidGlass: false,
              padding: const EdgeInsets.only(top: 40, bottom: 24),
              showAudiobooks: false,
              showPodcasts: false,
            );
            expect(find.byType(BackdropFilter), findsNothing);
            expect(
              find.byWidgetPredicate((w) => w is LiquidGlassSurface && w.enabled),
              findsNothing,
            );
            expect(find.byType(FilterChip), findsWidgets);

            await tester.tap(find.text('Library'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 300));
            expect(find.byType(FloatingActionButton), findsOneWidget);
            expect(
              find.byWidgetPredicate((w) => w is LiquidGlassSurface && w.enabled),
              findsNothing,
            );
            expect(find.byType(BackdropFilter), findsNothing);
          });
          expect(errors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }

        try {
          final errors = await runCapturingErrors(() async {
            await pumpApp(
              tester,
              const SettingsScreen(),
              liquidGlass: false,
              size: const Size(390, 844),
            );
            expect(find.byType(LiquidGlassCard), findsNothing);
            expect(find.byType(BackdropFilter), findsNothing);
            await tester.tap(find.text('Appearance'));
            await tester.pumpAndSettle();
            expect(find.byType(SegmentedButton<AppThemeMode>), findsOneWidget);
            expect(
              find.byWidgetPredicate((w) => w is LiquidGlassSurface && w.enabled),
              findsNothing,
            );
            expect(find.byType(BackdropFilter), findsNothing);
          });
          expect(errors, isEmpty);
        } finally {
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        }
      },
    );
  });
}
