import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/local_audio_engine.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Engine extends Fake implements LocalAudioEngine {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final states = StreamController<PlayerState>.broadcast(sync: true);
  @override
  Stream<Duration> get positionStream => positions.stream;
  @override
  Stream<PlayerState> get playerStateStream => states.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => const Stream.empty();
  @override
  Stream<int?> get currentIndexStream => const Stream.empty();
  @override
  Stream<SequenceState?> get sequenceStateStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  bool isLoadingSource = false;
  @override
  int? currentIndex;
  @override
  String? currentSourceTagId;
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration position = Duration.zero;
  @override
  bool isPlaying = false;
  @override
  Duration? duration;
  @override
  void detach() {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {
    await positions.close();
    await states.close();
  }

  @override
  PlaybackEvent get playbackEvent => PlaybackEvent();
  @override
  double get speed => 1;
  @override
  Duration get bufferedPosition => position;
  @override
  Future<void> setVolume(double volume) async {}
  final seekDone = Completer<void>();
  @override
  Future<void> seek(Duration position) => seekDone.future;
  Duration? loaded;
  @override
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1,
    LoopMode loopMode = LoopMode.off,
    bool autoPlay = true,
  }) async {
    loaded = position = initialPosition;
    currentIndex = initialIndex;
    currentSourceTagId = tracks[initialIndex].id;
    processingState = ProcessingState.ready;
    isPlaying = autoPlay;
  }
}

class _Db extends Fake implements LibraryDb {
  final values = <String, Duration>{};
  @override
  Future<Duration?> findResumePosition(String trackId) async => values[trackId];
  @override
  Future<double?> getEpisodeShowDefaultSpeed(
    String episodeId, {
    String? feedUrl,
    String? showTitle,
  }) async => null;
  Completer<void>? delay;
  @override
  Future<Map<String, Duration>> getAllResumePositions() async => values;
  @override
  Stream<Map<String, Duration>> watchAllResumePositions() =>
      const Stream.empty();
  @override
  Future<void> saveResumePosition(
    String trackId,
    Duration position, {
    String serverId = '',
  }) async {
    final pending = delay;
    delay = null;
    if (pending != null) await pending.future;
    values[trackId] = position;
  }
}

const saved = Duration(seconds: 45);
AudioTrack track(MediaKind kind) => AudioTrack(
  id: kind.name,
  title: 'Title',
  artist: 'Artist',
  kind: kind,
  duration: const Duration(minutes: 10),
);

AppAudioHandler open(
  AppStorage storage,
  LocalAudioEngine engine, [
  LibraryDb? db,
]) {
  final client = JellyfinClient();
  return AppAudioHandler(
    storage: storage,
    jellyfin: client,
    streamResolver: StreamResolver(
      jellyfin: client,
      qualityProvider: () => throw StateError('network'),
    ),
    localEngine: engine,
    libraryDb: db,
  );
}

Future<AppStorage> seed(MediaKind kind) async {
  SharedPreferences.setMockInitialValues({});
  final storage = AppStorage(await SharedPreferences.getInstance());
  await storage.saveLastPlaybackState(
    queue: [track(MediaKind.music), track(kind)],
    currentIndex: 1,
    positionMs: saved.inMilliseconds,
  );
  return storage;
}

Future<void> close(WidgetTester tester, AppAudioHandler handler) async {
  await tester.runAsync(handler.disposeHandler);
}

void main() {
  for (final synced in [Duration.zero, const Duration(seconds: 87)]) {
    testWidgets('paused timer and Continue preserve synced $synced', (
      tester,
    ) async {
      final storage = await seed(MediaKind.podcast);
      final db = _Db();
      final engine = _Engine();
      final handler = open(storage, engine, db);
      await tester.pump();
      await handler.play();
      expect(engine.loaded, saved);
      engine.isPlaying = false;
      db.values['podcast'] = synced;
      await tester.pump(const Duration(seconds: 6));
      final afterTick = db.values['podcast'];
      await handler.playQueue([
        track(MediaKind.podcast).copyWith(resumePosition: saved),
      ]);
      await close(tester, handler);
      expect(afterTick, synced);
      expect(engine.loaded, synced);
    });
    testWidgets(
      'Continue uses synced podcast position $synced before stream delivery',
      (tester) async {
        final storage = await seed(MediaKind.podcast);
        final db = _Db();
        final engine = _Engine();
        final handler = open(storage, engine, db);
        await tester.pump();
        db.values['podcast'] = synced;
        await handler.playQueue([
          track(MediaKind.podcast).copyWith(resumePosition: saved),
        ]);
        await close(tester, handler);
        expect(engine.loaded, synced);
      },
    );
  }
  testWidgets('Continue Listening starts music at the saved queue offset', (
    tester,
  ) async {
    final storage = await seed(MediaKind.music);
    final engine = _Engine();
    final handler = open(storage, engine);
    final session = storage.loadLastPlaybackState()!;
    await handler.playQueue(
      session.queue,
      initialIndex: session.currentIndex,
      startPosition: session.position,
    );
    await tester.pump();
    await close(tester, handler);
    expect(engine.currentIndex, 1);
    expect(engine.loaded, saved);
  });
  testWidgets('late seek result cannot revive a completed session', (
    tester,
  ) async {
    final storage = await seed(MediaKind.audiobook);
    final engine = _Engine();
    final handler = open(storage, engine);
    await handler.play();
    final seeking = handler.seek(const Duration(seconds: 65));
    engine.processingState = ProcessingState.completed;
    engine.states.add(PlayerState(true, ProcessingState.completed));
    engine.seekDone.complete();
    await seeking;
    await tester.pump();
    await close(tester, handler);
    expect(storage.loadLastPlaybackState(), isNull);
    expect(storage.loadContinueListening(MediaKind.audiobook), isNull);
  });
  testWidgets(
    'seek before Play replaces both saved offsets, ignores wrong source',
    (tester) async {
      final storage = await seed(MediaKind.audiobook);
      final db = _Db()..values['audiobook'] = saved;
      final engine = _Engine();
      final handler = open(storage, engine, db);
      addTearDown(handler.disposeHandler);
      await tester.pump();
      await handler.fastForward();
      await tester.pump();
      const target = Duration(seconds: 75);
      expect(handler.currentPosition, target);
      expect(db.values['audiobook'], target);
      await handler.play();
      expect(engine.loaded, target);
      engine.currentSourceTagId = 'stale';
      engine.position = const Duration(seconds: 4);
      engine.positions.add(engine.position);
      await tester.pump(const Duration(seconds: 6));
      await close(tester, handler);
      expect(storage.loadLastPlaybackState()!.position, target);
      expect(db.values['audiobook'], target);
    },
  );
  testWidgets('completion wins over in-flight tick, next tick and disposal', (
    tester,
  ) async {
    final storage = await seed(MediaKind.audiobook);
    final engine = _Engine();
    final db = _Db();
    final handler = open(storage, engine, db);
    addTearDown(handler.disposeHandler);
    await tester.pump();
    await handler.play();
    engine.position = const Duration(seconds: 51);
    final pending = db.delay = Completer<void>();
    await tester.pump(const Duration(seconds: 5));
    engine.position = const Duration(minutes: 10);
    engine.positions.add(engine.position);
    engine.processingState = ProcessingState.completed;
    engine.states.add(PlayerState(true, ProcessingState.completed));
    pending.complete();
    await tester.pump();
    expect(handler.snapshot.completedLongFormTrack?.id, 'audiobook');
    handler.dismissCompletedLongFormSuggestion();
    await tester.pump(const Duration(seconds: 6));
    await close(tester, handler);
    expect(db.values['audiobook'], Duration.zero);
    expect(storage.loadLastPlaybackState(), isNull);
  });
  for (final kind in MediaKind.values) {
    testWidgets('idle $kind survives timer, reopen and Play', (tester) async {
      final storage = await seed(kind);
      final engine = _Engine();
      final first = open(storage, engine);
      addTearDown(first.disposeHandler);
      engine.positions.add(Duration.zero);
      await tester.pump(const Duration(seconds: 6));
      expect(storage.loadLastPlaybackState()!.position, saved);
      await close(tester, first);
      final next = _Engine();
      final second = open(storage, next);
      addTearDown(second.disposeHandler);
      await second.play();
      expect(next.loaded, saved);
      expect(next.currentIndex, kind.isLongForm ? 0 : 1);
      await close(tester, second);
    });
  }
}
