import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/radio_service.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/widgets/external_links.dart';
import 'package:janthina/ui/widgets/media_context_menu.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _song = AudioTrack(
  id: 'song',
  title: 'Fixture Song',
  artist: 'Band',
  kind: MediaKind.music,
);
const _book = AudioTrack(
  id: 'book',
  title: 'Fixture Book',
  artist: 'Author',
  kind: MediaKind.audiobook,
);

const _playlist = PlaylistItem(id: 'playlist', name: 'Fixture Playlist');

class _FixtureClient extends JellyfinClient {
  late final playlistTracks = Completer<List<AudioTrack>>();

  @override
  Future<List<AudioTrack>> getPlaylistTracks(String playlistId) =>
      playlistTracks.future;
}

class _FixtureHandler implements AppAudioHandler {
  @override
  final ValueNotifier<({String trackId, Duration position})?> undoSeekNotifier =
      ValueNotifier(null);
  @override
  final snapshotNotifier = ValueNotifier(const PlaybackSnapshot());

  @override
  PlaybackSnapshot get snapshot => snapshotNotifier.value;

  @override
  final positionNotifier = ValueNotifier(const Duration(seconds: 45));

  @override
  Duration get currentPosition => positionNotifier.value;

  @override
  Future<void> seek(Duration position) async =>
      positionNotifier.value = position;

  @override
  final ValueNotifier<SkippedAdNotice?> skippedAdNotifier = ValueNotifier(null);

  @override
  Future<void> skipBy(Duration delta) => seek(currentPosition + delta);

  @override
  Future<void> rewind() => skipBy(const Duration(seconds: -15));

  @override
  Future<void> fastForward() => skipBy(const Duration(seconds: 30));

  @override
  Future<void> enqueueAllLast(List<AudioTrack> tracks) async {
    if (tracks.isEmpty || (snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    final ids = snapshot.queue.map((track) => track.id).toSet();
    snapshotNotifier.value = snapshot.copyWith(
      currentTrack: snapshot.currentTrack ?? tracks.first,
      queue: [...snapshot.queue, ...tracks.where((track) => ids.add(track.id))],
    );
  }

  @override
  Future<void> playSingle(
    AudioTrack track, {
    bool suppressAutoplayPrefetch = false,
  }) async {
    snapshotNotifier.value = PlaybackSnapshot(
      currentTrack: track,
      queue: [track],
    );
  }

  @override
  final ValueNotifier<List<PodcastAdSegment>> activeAdSegmentsNotifier =
      ValueNotifier<List<PodcastAdSegment>>(const []);

  @override
  final ValueNotifier<PodcastAdSegment?> activeManualSkipAdNotifier =
      ValueNotifier<PodcastAdSegment?>(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late AppStorage storage;
  late LibraryDb db;
  late _FixtureHandler handler;
  late _FixtureClient client;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    await db.hasWholeItemBookmark('fixture');
    handler = _FixtureHandler();
    client = _FixtureClient();
  });

  Widget fixture(Widget home) => ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(storage),
      jellyfinClientProvider.overrideWithValue(client),
      libraryDbProvider.overrideWithValue(db),
      episodeStatesProvider.overrideWith((_) => const Stream.empty()),
      downloadManagerProvider.overrideWithValue(
        DownloadManager.forTesting(db, '.'),
      ),
      audioHandlerProvider.overrideWithValue(handler),
      radioServiceProvider.overrideWith(
        (ref) => RadioService(
          jellyfin: ref.read(jellyfinClientProvider),
          pluginClient: ref.read(janthinaPluginClientProvider),
          libraryDb: db,
          storage: storage,
          isDownloaded: (_) => false,
        ),
      ),
      castManagerProvider.overrideWithValue(CastManager()),
    ],
    child: MaterialApp(home: home),
  );

  Future<void> openMenu(WidgetTester tester, MediaMenuTarget target) async {
    await tester.pumpWidget(
      fixture(
        Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => showMediaContextMenu(context, ref, target),
              child: const Text('Open fixture menu'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open fixture menu'));
    await tester.pumpAndSettle();
  }

  Future<void> openBookPlayer(
    WidgetTester tester, {
    required bool expanded,
  }) async {
    handler.snapshotNotifier.value = const PlaybackSnapshot(
      currentTrack: _book,
      queue: [_book],
      currentIndex: 0,
      duration: Duration(minutes: 5),
    );
    final controller = AnimationController(
      vsync: tester,
      value: expanded ? 1 : 0,
    );
    addTearDown(controller.dispose);
    await tester.binding.setSurfaceSize(const Size(440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      fixture(
        Scaffold(
          body: NowPlayingSheet(
            controller: controller,
            minHeight: 64,
            bottomNavHeight: 56,
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
            onOpenAuthor: (_, _) {},
            onOpenPodcastShow: (_) {},
            onOpenFavorites: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('music queue options follow the active playback kind', (
    tester,
  ) async {
    await openMenu(tester, MediaMenuTarget.track(_song));
    expect(find.text('Play next'), findsOneWidget);
    expect(find.text('Add to queue'), findsOneWidget);

    handler.snapshotNotifier.value = const PlaybackSnapshot(
      currentTrack: _book,
    );
    await tester.pumpAndSettle();
    expect(find.text('Play next'), findsNothing);
    expect(find.text('Add to queue'), findsNothing);
    expect(find.text('Start radio'), findsOneWidget);
  });

  testWidgets('a queue no-op does not announce success', (tester) async {
    handler.snapshotNotifier.value = const PlaybackSnapshot(
      currentTrack: _song,
      queue: [_song],
      currentIndex: 0,
    );
    await openMenu(tester, MediaMenuTarget.track(_song));
    await tester.tap(find.text('Add to queue'));
    await tester.pumpAndSettle();
    expect(find.text('Added to queue'), findsNothing);
    expect(find.text('No tracks added to queue'), findsOneWidget);
  });

  testWidgets('Play next starts an empty queue in playlist order', (
    tester,
  ) async {
    const second = AudioTrack(
      id: 'second',
      title: 'Second song',
      artist: 'Band',
      kind: MediaKind.music,
    );
    client.playlistTracks.complete([_song, second]);
    await openMenu(tester, MediaMenuTarget.playlist(_playlist));
    await tester.tap(find.text('Play next'));
    await tester.pumpAndSettle();
    expect(handler.snapshot.queue, [_song, second]);
    expect(handler.snapshot.currentTrack, _song);
    expect(find.text('Added to Play next'), findsOneWidget);
  });

  testWidgets('radio ignores a spoken-word seed', (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(
      fixture(
        Consumer(
          builder: (_, widgetRef, _) {
            ref = widgetRef;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    await playTrackWithRadio(ref, _book);
    expect(handler.snapshot.currentTrack, isNull);
  });

  testWidgets('playlist radio can start after the menu closes', (tester) async {
    await openMenu(tester, MediaMenuTarget.playlist(_playlist));
    await tester.tap(find.text('Start radio'));
    await tester.pumpAndSettle();
    expect(find.text('Start radio'), findsNothing);
    client.playlistTracks.complete([_song]);
    await tester.pumpAndSettle();
    expect(handler.snapshot.currentTrack, _song);
  });

  testWidgets('expanded spoken-word rewind matches its ten-second icon', (
    tester,
  ) async {
    await openBookPlayer(tester, expanded: true);
    final back = find.byIcon(Icons.replay_10_rounded).hitTestable();
    expect(back, findsOneWidget);
    await tester.tap(back);
    expect(handler.currentPosition, const Duration(seconds: 35));
    expect(find.byTooltip('Back 10 seconds').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('compact spoken-word swipes preserve their direction', (
    tester,
  ) async {
    await openBookPlayer(tester, expanded: false);
    final title = find.text(_book.title).hitTestable();
    await tester.drag(title, const Offset(-90, 0));
    await tester.pumpAndSettle();
    expect(handler.currentPosition, const Duration(seconds: 75));
    await tester.drag(title, const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(handler.currentPosition, const Duration(seconds: 65));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('portrait queue swipe up and down never crashes or overflows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final queue = List<AudioTrack>.generate(
      5,
      (i) => AudioTrack(
        id: 'track_$i',
        title: 'Track $i',
        artist: 'Artist $i',
        kind: MediaKind.music,
      ),
    );
    handler.snapshotNotifier.value = PlaybackSnapshot(
      currentTrack: queue.first,
      queue: queue,
      currentIndex: 0,
      duration: const Duration(minutes: 3),
    );
    final controller = AnimationController(vsync: tester, value: 1.0);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      fixture(
        Scaffold(
          body: NowPlayingSheet(
            controller: controller,
            minHeight: 68,
            bottomNavHeight: 56,
            onOpenAlbum: (_) {},
            onOpenArtist: (_) {},
            onOpenAuthor: (_, _) {},
            onOpenPodcastShow: (_) {},
            onOpenFavorites: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Drag up on QUEUE to open to Mid
    await tester.drag(find.text('QUEUE'), const Offset(0, -260));
    await tester.pumpAndSettle();
    expect(find.text('Track 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Drag up again to Full
    await tester.drag(find.text('QUEUE'), const Offset(0, -320));
    await tester.pumpAndSettle();
    expect(find.text('Track 1'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Drag down to Mid and tap QUEUE tab to close
    await tester.drag(find.text('QUEUE'), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('QUEUE'));
    await tester.pumpAndSettle();
    expect(find.text('Track 1'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });
}
