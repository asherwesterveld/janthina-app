import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/queue_controller.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Client extends Fake implements JellyfinClient {
  @override
  bool get isAuthenticated => false;
}

class _Resolver extends Fake implements StreamResolver {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('app.janthina.player/cast');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late CastManager cast;
  late QueueController queue;
  late List<MethodCall> moves;
  late List<MethodCall> replacements;
  late Future<bool> Function() reply;

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    moves = [];
    replacements = [];
    reply = () async => true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'seekTo') return reply();
      if (call.method == 'moveTrack') {
        moves.add(call);
        return reply();
      }
      if (call.method == 'replaceUpcoming') replacements.add(call);
      return call.method == 'loadQueue' ? true : null;
    });
    cast = CastManager();
    cast.stateNotifier.value = const CastState(
      connectedDevice: CastDeviceInfo(id: '1', name: 'Fixture'),
    );
    queue = QueueController()
      ..setQueue([
        for (final id in ['A', 'B', 'C'])
          AudioTrack(id: id, title: id, artist: '', kind: MediaKind.music),
      ]);
    await cast.loadQueue(queue.queue);
  });

  tearDown(() async {
    await cast.detach();
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test('forward and backward moves use the controller final index', () async {
    for (final (from, to) in [(0, 2), (2, 0), (0, 1)]) {
      expect(await cast.moveTrack(from, to), isTrue);
      expect(queue.reorder(from, to), isTrue);
      final args = moves.last.arguments as Map;
      expect(args['trackId'], 'A');
      expect(args['beforeTrackId'], to == 2 ? null : queue.queue[to + 1].id);
      expect(queue.currentIndex, to);
    }
  });

  test('rejected and failed moves leave the original queue retryable', () async {
    reply = () async => false;
    expect(await cast.moveTrack(0, 2), isFalse);
    reply = () async => throw PlatformException(code: 'disconnected');
    expect(await cast.moveTrack(0, 2), isFalse);
    reply = () async => true;
    expect(await cast.moveTrack(0, 2), isTrue);
    expect(moves.map((m) => m.arguments['trackId']), ['A', 'A', 'A']);
    expect(replacements, isEmpty);
  });

  test('only one move can await a receiver reply', () async {
    final ack = Completer<bool>();
    reply = () => ack.future;
    final first = cast.moveTrack(0, 2);
    final second = cast.moveTrack(1, 0);
    ack.complete(true);
    expect(await first, isTrue);
    expect(await second, isFalse);
    expect(moves, hasLength(1));
  });

  test('ambiguous source or successor does not target the first copy', () async {
    final tracks = queue.queue;
    await cast.loadQueue([...tracks, tracks.first]);
    expect(await cast.moveTrack(0, 2), isFalse);
    expect(await cast.moveTrack(1, 2), isFalse);
    expect(moves, isEmpty);
  });

  test('the bridge can verify its window against pre-move IDs', () async {
    final tracks = [
      for (var i = 0; i < 35; i++)
        AudioTrack(id: '$i', title: '$i', artist: '', kind: MediaKind.music),
    ];
    await cast.loadQueue(tracks, startIndex: 12);
    expect(await cast.moveTrack(9, 15), isTrue);
    final args = moves.single.arguments as Map;
    expect(args['expectedIds'], tracks.map((t) => t.id));
    expect(args['trackId'], '9');
    expect(args['beforeTrackId'], '16');
  });

  test('a partial mirror only accepts moves within its matching slice', () async {
    final tracks = queue.queue;
    await cast.loadQueue(tracks.sublist(1));
    expect(await cast.moveTrack(0, 1, fullQueue: tracks), isFalse);
    expect(await cast.moveTrack(2, 0, fullQueue: tracks), isFalse);
    expect(await cast.moveTrack(2, 1, fullQueue: tracks), isTrue);
    expect(moves.single.arguments['trackId'], 'C');
    expect(moves.single.arguments['beforeTrackId'], 'B');
    expect(await cast.moveTrack(2, 1, fullQueue: tracks), isFalse);
  });

  test('late success cannot overwrite a replacement queue', () async {
    final ack = Completer<bool>();
    reply = () => ack.future;
    final pending = cast.moveTrack(0, 2);
    await cast.loadQueue(queue.queue.reversed.toList());
    ack.complete(true);
    expect(await pending, isFalse);
    expect(await cast.moveTrack(0, 1), isTrue);
    expect(moves.last.arguments['trackId'], 'C');
  });

  test('handler publishes and persists only confirmed moves', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = AppStorage(await SharedPreferences.getInstance());
    await storage.saveLastPlaybackState(
      queue: queue.queue,
      currentIndex: 0,
      positionMs: 0,
    );
    final handler = AppAudioHandler(
      storage: storage,
      jellyfin: _Client(),
      streamResolver: _Resolver(),
      cast: cast,
    );
    addTearDown(handler.disposeHandler);
    void checkOrder(String ids, int index) {
      expect(handler.snapshot.queue.map((t) => t.id).join(), ids);
      expect(handler.snapshot.currentIndex, index);
      final saved = storage.loadLastPlaybackState()!;
      expect(saved.queue.map((t) => t.id).join(), ids);
      expect(saved.currentIndex, index);
    }

    checkOrder('ABC', 0);
    reply = () async => false;
    await handler.seek(const Duration(seconds: 91));
    await Future<void>.delayed(Duration.zero);
    expect(storage.loadLastPlaybackState()!.position, Duration.zero);
    expect(cast.state.position, Duration.zero);
    reply = () async => true;
    await handler.seek(const Duration(seconds: 42));
    await Future<void>.delayed(Duration.zero);
    expect(storage.loadLastPlaybackState()!.position, const Duration(seconds: 42));
    final ack = Completer<bool>();
    reply = () => ack.future;
    final pending = handler.reorderQueue(0, 2);
    checkOrder('ABC', 0);
    ack.complete(false);
    expect(await pending, isFalse);
    checkOrder('ABC', 0);
    reply = () async => true;
    expect(await handler.reorderQueue(0, 2), isTrue);
    expect(moves, hasLength(2));
    checkOrder('BCA', 2);
  });
}
