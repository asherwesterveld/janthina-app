import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/downloads/smart_download_service.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart' show PodcastAdSegment;
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/l10n/l10n.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/screens/library_screen.dart';
import 'package:janthina/ui/widgets/liquid_glass.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLibraryDb extends Fake implements LibraryDb {}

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
  final ValueNotifier<({String trackId, Duration position})?> undoSeekNotifier =
      ValueNotifier(null);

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

class _FakeSmartDownloadService extends Fake implements SmartDownloadService {
  @override
  final ValueNotifier<bool> runningNotifier = ValueNotifier<bool>(false);
}

class _TestAuth extends AuthNotifier {
  @override
  JellyfinSession? build() => null;
}

class _TestDownloads extends DownloadsNotifier {
  @override
  DownloadsState build() => const DownloadsState();
}

class _TestPodcasts extends PodcastsNotifier {
  @override
  List<PodcastShow> build() => const [];
}

class _TestDislikedTracks extends DislikedTracksNotifier {
  @override
  Set<String> build() => const {};
}

class _TestFavorites extends FavoritesNotifier {
  @override
  List<AudioTrack> build() => const [];
}

class _TestMediaRequests extends MediaRequestsNotifier {
  @override
  List<MediaRequestItem> build() => const [
    MediaRequestItem(
      id: 'req-1',
      title: 'Blue Train',
      artist: 'John Coltrane',
      kind: 'album',
      status: 'pending',
      createdAt: 0,
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Bug 1: showSleepTimerSheet disables inner SafeArea bottom padding inside LiquidGlassSheetContainer',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = AppStorage(await SharedPreferences.getInstance());
      await storage.saveSettings(const AppSettings(liquidGlassUi: true));

      final fakeAudio = _FakeAudioHandler(const PlaybackSnapshot());
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appStorageProvider.overrideWithValue(storage)],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: const EdgeInsets.only(bottom: 24),
                viewPadding: const EdgeInsets.only(bottom: 24),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (ctx) => TextButton(
                  onPressed: () => showSleepTimerSheet(
                    ctx,
                    fakeAudio,
                    const PlaybackSnapshot(),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final sheet = find.byType(LiquidGlassSheetContainer);
      expect(sheet, findsOneWidget);
      final safeAreas = find
          .descendant(of: sheet, matching: find.byType(SafeArea))
          .evaluate()
          .map((e) => e.widget as SafeArea);
      expect(safeAreas.every((sa) => !sa.bottom), isTrue);
    },
  );

  testWidgets(
    'Bug 2: showSleepTimerSheet does not overflow on compact 800x600 viewport',
    (tester) async {
      final fakeAudio = _FakeAudioHandler(const PlaybackSnapshot());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showSleepTimerSheet(
                  ctx,
                  fakeAudio,
                  const PlaybackSnapshot(sleepAtEndOfTrack: true),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Bug 3: Library Requests GridView tiles avoid per-tile BackdropFilters',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = AppStorage(await SharedPreferences.getInstance());
      await storage.saveSettings(const AppSettings(liquidGlassUi: true));

      final fakeAudio = _FakeAudioHandler(const PlaybackSnapshot());
      final jf = JellyfinClient();
      addTearDown(() => jf.dio.close(force: true));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStorageProvider.overrideWithValue(storage),
            libraryDbProvider.overrideWithValue(_FakeLibraryDb()),
            jellyfinClientProvider.overrideWithValue(jf),
            audioHandlerProvider.overrideWithValue(fakeAudio),
            authProvider.overrideWith(_TestAuth.new),
            downloadManagerProvider.overrideWithValue(_FakeDownloadManager()),
            smartDownloadServiceProvider.overrideWithValue(
              _FakeSmartDownloadService(),
            ),
            downloadsProvider.overrideWith(_TestDownloads.new),
            favoritesProvider.overrideWith(_TestFavorites.new),
            mediaRequestsProvider.overrideWith(_TestMediaRequests.new),
            effectiveMediaVisibilityProvider.overrideWithValue((
              isConnected: true,
              hasMusic: true,
              hasAudiobooks: false,
              showMusic: true,
              showAudiobooks: false,
              showPodcasts: false,
            )),
            albumsProvider.overrideWith((_) => Stream.value(const [])),
            artistsProvider.overrideWith((_) => Stream.value(const [])),
            songsProvider.overrideWith((_) => Stream.value(const [])),
            playlistsProvider.overrideWith((_) => Stream.value(const [])),
            audiobooksProvider.overrideWith((_) => Stream.value(const [])),
            podcastsProvider.overrideWith(_TestPodcasts.new),
            dislikedTracksProvider.overrideWith(_TestDislikedTracks.new),
            allBookmarksProvider.overrideWith((_) async => const []),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: LibraryScreen(onOpenLogin: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Requests'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Requests'));
      await tester.pumpAndSettle();
      if (find.byTooltip('Grid view').evaluate().isNotEmpty) {
        await tester.tap(find.byTooltip('Grid view'));
        await tester.pumpAndSettle();
      }
      expect(find.byType(GridView), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GridView),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    },
  );
}
