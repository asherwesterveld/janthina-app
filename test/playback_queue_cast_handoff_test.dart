import 'dart:async';
import 'dart:convert';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/local_audio_engine.dart';
import 'package:janthina/core/audio/playback_engine.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OkAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakeLocalAudioEngine implements LocalAudioEngine {
  _FakeLocalAudioEngine({
    required this.streamResolver,
    required this.mediaItemMapper,
  });

  @override
  final StreamResolver streamResolver;

  @override
  bool Function()? get offlineMode => null;

  @override
  final MediaItem Function(AudioTrack) mediaItemMapper;

  final _stateCtrl = StreamController<EngineState>.broadcast();
  final _playerStateCtrl = StreamController<PlayerState>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration?>.broadcast();
  final _currentIndexCtrl = StreamController<int?>.broadcast();
  final _sequenceStateCtrl = StreamController<SequenceState?>.broadcast();
  final _playbackEventCtrl = StreamController<PlaybackEvent>.broadcast();

  final List<String> calls = [];
  List<AudioTrack> loadedTracks = const [];
  int? _currentIndex;
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _playing = false;
  double _speed = 1.0;
  double _volume = 1.0;
  LoopMode _loopMode = LoopMode.off;
  ProcessingState _processingState = ProcessingState.idle;
  bool _isLoadingSource = false;
  bool _detached = false;
  int loadQueueCount = 0;

  @override
  Stream<EngineState> get stateStream => _stateCtrl.stream;

  @override
  Stream<PlayerState> get playerStateStream => _playerStateCtrl.stream;

  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;

  @override
  Stream<Duration?> get durationStream => _durationCtrl.stream;

  @override
  Stream<int?> get currentIndexStream =>
      _currentIndexCtrl.stream.where((_) => !_isLoadingSource);

  @override
  Stream<SequenceState?> get sequenceStateStream =>
      _sequenceStateCtrl.stream.where((_) => !_isLoadingSource);

  @override
  Stream<PlaybackEvent> get playbackEventStream => _playbackEventCtrl.stream;

  @override
  bool get isActive => true;

  @override
  Duration get position => _position;

  @override
  Duration? get duration => _duration;

  @override
  bool get isPlaying => _playing;

  @override
  double get speed => _speed;

  double get volume => _volume;
  LoopMode get loopMode => _loopMode;

  @override
  bool get isLoadingSource => _isLoadingSource;

  @override
  bool get loadedOffline => false;

  @override
  int? get currentIndex => _currentIndex;

  @override
  ProcessingState get processingState => _processingState;

  @override
  Duration get bufferedPosition => _duration ?? _position;

  @override
  bool get hasNext =>
      _currentIndex != null && _currentIndex! + 1 < loadedTracks.length;

  @override
  bool get hasPrevious => _currentIndex != null && _currentIndex! > 0;

  @override
  String? get currentSourceTagId {
    final idx = _currentIndex;
    if (idx == null || idx < 0 || idx >= loadedTracks.length) return null;
    return loadedTracks[idx].id;
  }

  @override
  PlaybackEvent get playbackEvent => PlaybackEvent(
    processingState: _processingState,
    updatePosition: _position,
    bufferedPosition: bufferedPosition,
    duration: _duration,
    currentIndex: _currentIndex,
  );

  void _emitAll() {
    if (_detached) return;
    _playbackEventCtrl.add(playbackEvent);
    _playerStateCtrl.add(PlayerState(_playing, _processingState));
    _stateCtrl.add(
      EngineState(
        isPlaying: _playing,
        isBuffering: false,
        position: _position,
        duration: _duration,
        currentIndex: _currentIndex,
        currentTrackId: currentSourceTagId,
        completed: _processingState == ProcessingState.completed,
      ),
    );
  }

  void simulatePosition(Duration pos) {
    _position = pos;
    _positionCtrl.add(pos);
    _emitAll();
  }

  void simulateTrackCompleted() {
    _playing = false;
    _processingState = ProcessingState.completed;
    _emitAll();
  }

  @override
  void detach() {
    _detached = true;
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _playing = true;
    if (_processingState == ProcessingState.idle && loadedTracks.isNotEmpty) {
      _processingState = ProcessingState.ready;
    }
    _emitAll();
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _playing = false;
    _emitAll();
  }

  @override
  Future<void> stop() async {
    calls.add('stop');
    _playing = false;
    _processingState = ProcessingState.idle;
    _emitAll();
  }

  @override
  Future<void> unload() async {
    calls.add('unload');
    await stop();
    loadedTracks = const [];
    _currentIndex = null;
  }

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inMilliseconds}');
    _position = position;
    if (_processingState == ProcessingState.completed) {
      _processingState = ProcessingState.ready;
    }
    _positionCtrl.add(position);
    _emitAll();
  }

  @override
  Future<void> setSpeed(double speed) async {
    calls.add('setSpeed:$speed');
    _speed = speed;
    _emitAll();
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    calls.add('setLoopMode:${mode.name}');
    _loopMode = mode;
    _emitAll();
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume;
  }

  @override
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1.0,
    LoopMode loopMode = LoopMode.off,
    bool autoPlay = true,
  }) async {
    loadQueueCount++;
    calls.add(
      'loadQueue:$initialIndex:${initialPosition.inMilliseconds}:$autoPlay',
    );
    _isLoadingSource = true;
    loadedTracks = List<AudioTrack>.from(tracks);
    _currentIndex = initialIndex.clamp(0, tracks.length - 1);
    _position = initialPosition;
    _duration = loadedTracks[_currentIndex!].duration;
    _speed = speed;
    _loopMode = loopMode;
    _processingState = ProcessingState.ready;
    _playing = autoPlay;
    _isLoadingSource = false;
    _currentIndexCtrl.add(_currentIndex);
    _durationCtrl.add(_duration);
    _positionCtrl.add(_position);
    _emitAll();
  }

  @override
  Future<void> jumpToIndex(
    int index, {
    Duration position = Duration.zero,
    AudioTrack? track,
    List<AudioTrack>? fullQueue,
    bool forceReload = false,
    double? speed,
    LoopMode? loopMode,
  }) async {
    calls.add('jumpToIndex:$index:${position.inMilliseconds}');
    if (fullQueue != null) {
      loadedTracks = List<AudioTrack>.from(fullQueue);
    }
    _currentIndex = index.clamp(0, loadedTracks.length - 1);
    _position = position;
    _duration = loadedTracks[_currentIndex!].duration;
    if (speed != null) _speed = speed;
    if (loopMode != null) _loopMode = loopMode;
    _processingState = ProcessingState.ready;
    _playing = true;
    _currentIndexCtrl.add(_currentIndex);
    _durationCtrl.add(_duration);
    _positionCtrl.add(_position);
    _emitAll();
  }

  @override
  Future<void> seekToNext() async {
    if (!hasNext) return;
    await jumpToIndex(_currentIndex! + 1);
  }

  @override
  Future<void> seekToPrevious() async {
    if (!hasPrevious) return;
    await jumpToIndex(_currentIndex! - 1);
  }

  @override
  Future<void> insertTrack(int index, AudioTrack track) async {
    calls.add('insertTrack:$index:${track.id}');
    final mutable = List<AudioTrack>.from(loadedTracks)..insert(index, track);
    loadedTracks = mutable;
    if (_currentIndex != null && index <= _currentIndex!) {
      _currentIndex = _currentIndex! + 1;
    }
  }

  @override
  Future<void> appendTrack(AudioTrack track) async {
    calls.add('appendTrack:${track.id}');
    loadedTracks = [...loadedTracks, track];
  }

  @override
  Future<void> moveTrack(int oldIndex, int newIndex) async {
    calls.add('moveTrack:$oldIndex->$newIndex');
    final mutable = List<AudioTrack>.from(loadedTracks);
    final moved = mutable.removeAt(oldIndex);
    mutable.insert(newIndex, moved);
    loadedTracks = mutable;
    if (_currentIndex == oldIndex) {
      _currentIndex = newIndex;
    } else if (_currentIndex != null) {
      if (oldIndex < _currentIndex! && newIndex >= _currentIndex!) {
        _currentIndex = _currentIndex! - 1;
      } else if (oldIndex > _currentIndex! && newIndex <= _currentIndex!) {
        _currentIndex = _currentIndex! + 1;
      }
    }
  }

  @override
  Future<void> removeTrackAt(int index) async {
    calls.add('removeTrackAt:$index');
    final mutable = List<AudioTrack>.from(loadedTracks)..removeAt(index);
    loadedTracks = mutable;
    if (_currentIndex != null) {
      if (index < _currentIndex!) {
        _currentIndex = _currentIndex! - 1;
      } else if (index == _currentIndex!) {
        _currentIndex = _currentIndex!.clamp(0, mutable.length - 1);
      }
    }
  }

  @override
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int oldCurrentIndex,
    required int newCurrentIndex,
  }) async {
    calls.add('syncQueueOrder:$oldCurrentIndex->$newCurrentIndex');
    loadedTracks = List<AudioTrack>.from(tracks);
    _currentIndex = newCurrentIndex;
  }

  @override
  Future<void> dispose() async {
    await _stateCtrl.close();
    await _playerStateCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _currentIndexCtrl.close();
    await _sequenceStateCtrl.close();
    await _playbackEventCtrl.close();
  }
}

AudioTrack _track(String id, {int seconds = 180}) => AudioTrack(
  id: id,
  title: 'Track $id',
  artist: 'Artist $id',
  album: 'Album',
  duration: Duration(seconds: seconds),
  kind: MediaKind.music,
);

Future<void> _sendCastCallback(String method, [dynamic arguments]) async {
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'app.janthina.player/cast',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const castChannel = MethodChannel('app.janthina.player/cast');

  late AppStorage storage;
  late JellyfinClient jellyfin;
  late StreamResolver streamResolver;
  late _FakeLocalAudioEngine fakeEngine;
  late CastManager cast;
  late AppAudioHandler handler;
  late List<MethodCall> castCalls;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    final dio = Dio()..httpClientAdapter = _OkAdapter();
    addTearDown(() => dio.close(force: true));

    jellyfin = JellyfinClient(dio: dio)
      ..setSession(
        const JellyfinSession(
          serverUrl: 'https://jellyfin.example.test',
          userId: 'u1',
          username: 'alice',
          accessToken: 'tok-1',
          deviceId: 'dev-1',
        ),
      );
    streamResolver = StreamResolver(
      jellyfin: jellyfin,
      qualityProvider: () => StreamingQuality.original,
    );

    castCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(castChannel, (call) async {
          castCalls.add(call);
          switch (call.method) {
            case 'getState':
              return <String, dynamic>{'supported': true, 'connected': false};
            case 'scanDevices':
              return <Map<String, dynamic>>[
                {'id': 'spk-1', 'name': 'Living Room', 'model': 'Nest Audio'},
              ];
            case 'connect':
            case 'loadQueue':
            case 'seekTo':
            case 'jumpToTrackId':
            case 'replaceUpcoming':
            case 'insertTrack':
            case 'removeTrack':
            case 'moveTrack':
            case 'sendCustomMessage':
              return true;
            default:
              return null;
          }
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(castChannel, null);
    });

    cast = CastManager(streamResolver: streamResolver);
    fakeEngine = _FakeLocalAudioEngine(
      streamResolver: streamResolver,
      mediaItemMapper: (t) => MediaItem(id: t.id, title: t.title),
    );
    handler = AppAudioHandler(
      storage: storage,
      jellyfin: jellyfin,
      streamResolver: streamResolver,
      cast: cast,
      localEngine: fakeEngine,
    );
    addTearDown(handler.disposeHandler);
    await Future<void>.delayed(Duration.zero);
  });

  group('Local playback', () {
    test('playQueue, play/pause/seek, speed, loop mode, shuffle restore, completion & sleep timer', () async {
      final t1 = _track('t1');
      final t2 = _track('t2');
      final t3 = _track('t3');
      final t4 = _track('t4');

      await handler.playQueue([t1, t2, t3, t4]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 't3', 't4']);
      expect(handler.snapshot.currentIndex, 0);
      expect(handler.snapshot.isPlaying, isTrue);

      await handler.pause();
      expect(handler.snapshot.isPlaying, isFalse);

      await handler.play();
      expect(handler.snapshot.isPlaying, isTrue);

      await handler.seek(const Duration(seconds: 42));
      expect(handler.snapshot.position, const Duration(seconds: 42));
      expect(handler.currentPosition, const Duration(seconds: 42));

      await handler.setPlaybackSpeed(1.5);
      expect(handler.snapshot.speed, 1.5);
      expect(fakeEngine.speed, 1.5);

      handler.cycleRepeatMode();
      expect(handler.snapshot.repeatMode, LoopMode.all);
      expect(fakeEngine.loopMode, LoopMode.all);
      handler.cycleRepeatMode();
      expect(handler.snapshot.repeatMode, LoopMode.one);
      handler.cycleRepeatMode();
      expect(handler.snapshot.repeatMode, LoopMode.off);

      // Shuffle preserves current track at index 0, unshuffle restores original order.
      await handler.jumpToQueueIndex(1);
      expect(handler.snapshot.currentTrack?.id, 't2');
      handler.toggleShuffle();
      expect(handler.snapshot.shuffleEnabled, isTrue);
      expect(handler.snapshot.currentTrack?.id, 't2');
      expect(handler.snapshot.currentIndex, 0);
      expect(handler.snapshot.queue.map((t) => t.id).toSet(), {
        't1',
        't2',
        't3',
        't4',
      });
      handler.toggleShuffle();
      expect(handler.snapshot.shuffleEnabled, isFalse);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 't3', 't4']);
      expect(handler.snapshot.currentIndex, 1);

      // Natural track completion advances to next track.
      fakeEngine.simulateTrackCompleted();
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentIndex, 2);
      expect(handler.snapshot.currentTrack?.id, 't3');

      // sleepAtEndOfTrack pauses cleanly and clears the timer flag.
      handler.setSleepAtEndOfTrack(true);
      expect(handler.snapshot.sleepAtEndOfTrack, isTrue);
      fakeEngine.simulateTrackCompleted();
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentIndex, 2);
      expect(handler.snapshot.isPlaying, isFalse);
      expect(handler.snapshot.sleepAtEndOfTrack, isFalse);
    });
  });

  group('Queue mutations', () {
    test('enqueueNext, enqueueLast, reorderQueue, removeFromQueue, jumpToQueueIndex, clearQueueKeepCurrent', () async {
      final t1 = _track('t1');
      final t2 = _track('t2');
      final t3 = _track('t3');
      final tNext = _track('tNext');
      final tLast = _track('tLast');

      await handler.playQueue([t1, t2, t3], initialIndex: 1);
      expect(handler.snapshot.currentTrack?.id, 't2');

      await handler.enqueueNext(tNext);
      expect(handler.snapshot.queue.map((t) => t.id), [
        't1',
        't2',
        'tNext',
        't3',
      ]);

      await handler.enqueueLast(tLast);
      expect(handler.snapshot.queue.map((t) => t.id), [
        't1',
        't2',
        'tNext',
        't3',
        'tLast',
      ]);

      // Reorder track after current to before current.
      expect(await handler.reorderQueue(3, 0), isTrue);
      expect(handler.snapshot.queue.map((t) => t.id), [
        't3',
        't1',
        't2',
        'tNext',
        'tLast',
      ]);
      expect(handler.snapshot.currentIndex, 2);

      // Remove before current shifts currentIndex left.
      await handler.removeFromQueue(0);
      expect(handler.snapshot.queue.map((t) => t.id), [
        't1',
        't2',
        'tNext',
        'tLast',
      ]);
      expect(handler.snapshot.currentIndex, 1);

      // Remove after current keeps currentIndex.
      await handler.removeFromQueue(3);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 'tNext']);
      expect(handler.snapshot.currentIndex, 1);

      // Remove current advances to next item at clamped index.
      await handler.removeFromQueue(1);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 'tNext']);
      expect(handler.snapshot.currentIndex, 1);
      expect(handler.snapshot.currentTrack?.id, 'tNext');

      await handler.jumpToQueueIndex(0);
      expect(handler.snapshot.currentTrack?.id, 't1');

      await handler.clearQueueKeepCurrent();
      expect(handler.snapshot.queue.map((t) => t.id), ['t1']);
      expect(handler.snapshot.currentIndex, 0);
    });
  });

  group('Cast handoff', () {
    test('Local -> Cast switches engine, forwards controls, handles callbacks & custom messages, and Cast -> Local restores queue & position', () async {
      final t1 = _track('t1', seconds: 200);
      final t2 = _track('t2', seconds: 220);
      final t3 = _track('t3', seconds: 240);

      await handler.playQueue([t1, t2, t3], initialIndex: 1);
      fakeEngine.simulatePosition(const Duration(seconds: 55));
      await Future<void>.delayed(Duration.zero);

      await handler.stopLocalForCast();
      const device = CastDeviceInfo(
        id: 'spk-1',
        name: 'Living Room',
        model: 'Nest Audio',
      );
      await cast.connect(
        device,
        queue: handler.snapshot.queue,
        startIndex: handler.snapshot.currentIndex,
        position: handler.currentPosition,
      );

      await _sendCastCallback('onSessionStateChanged', {
        'supported': true,
        'connected': true,
        'deviceId': 'spk-1',
        'deviceName': 'Living Room',
        'deviceModel': 'Nest Audio',
        'isPlaying': false,
        'positionMs': 55000,
        'durationMs': 220000,
        'currentTrackId': 't2',
      });
      expect(cast.state.isConnected, isTrue);

      // Speaker idle triggers pending queue load at handoff index & position.
      await _sendCastCallback('onSpeakerIdle');
      await Future<void>.delayed(Duration.zero);
      final loadCall = castCalls.lastWhere((c) => c.method == 'loadQueue');
      final loadArgs = Map<String, dynamic>.from(
        loadCall.arguments as Map<dynamic, dynamic>,
      );
      expect(loadArgs['startIndex'], 1);
      expect(loadArgs['positionMs'], 55000);

      // Forward transport controls to Cast.
      castCalls.clear();
      await handler.play();
      await handler.pause();
      await handler.seek(const Duration(seconds: 90));
      await handler.setPlaybackSpeed(1.25);
      handler.cycleRepeatMode();
      await Future<void>.delayed(Duration.zero);

      expect(castCalls.any((c) => c.method == 'play'), isTrue);
      expect(castCalls.any((c) => c.method == 'pause'), isTrue);
      expect(
        castCalls.any(
          (c) =>
              c.method == 'seekTo' &&
              (c.arguments as Map<dynamic, dynamic>)['positionMs'] == 90000,
        ),
        isTrue,
      );
      expect(
        castCalls.any(
          (c) =>
              c.method == 'setPlaybackRate' &&
              (c.arguments as Map<dynamic, dynamic>)['rate'] == 1.25,
        ),
        isTrue,
      );
      expect(
        castCalls.any(
          (c) =>
              c.method == 'setRepeatMode' &&
              (c.arguments as Map<dynamic, dynamic>)['mode'] == 'all',
        ),
        isTrue,
      );

      // onTrackFinished advances queue on Cast.
      await _sendCastCallback('onTrackFinished');
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentIndex, 2);
      expect(handler.snapshot.currentTrack?.id, 't3');

      // onRemoteMediaAdopted adopts remote track/queue/position.
      await _sendCastCallback('onRemoteMediaAdopted', {
        'trackId': 'adopted-1',
        'title': 'Adopted Song',
        'artist': 'Speaker Artist',
        'durationMs': 190000,
        'positionMs': 33000,
        'isPlaying': true,
        'queue': [
          {
            'trackId': 'adopted-1',
            'title': 'Adopted Song',
            'artist': 'Speaker Artist',
            'durationMs': 190000,
          },
          {
            'trackId': 'adopted-2',
            'title': 'Adopted Next',
            'artist': 'Speaker Artist',
            'durationMs': 210000,
          },
        ],
      });
      expect(handler.snapshot.queue.map((t) => t.id), [
        'adopted-1',
        'adopted-2',
      ]);
      expect(handler.snapshot.currentTrack?.id, 'adopted-1');
      expect(handler.currentPosition, const Duration(seconds: 33));
      expect(handler.snapshot.isPlaying, isTrue);

      // onSpeakerIdle when connected with no pending queue reloads active queue.
      castCalls.clear();
      await _sendCastCallback('onSpeakerIdle');
      await Future<void>.delayed(Duration.zero);
      expect(castCalls.any((c) => c.method == 'loadQueue'), isTrue);

      // Custom messages: TOGGLE_FAVORITE, JUMP_TO_QUEUE_ITEM, LYRICS_VISIBILITY_CHANGED, SET_SPEED.
      await _sendCastCallback('onSessionStateChanged', {
        'supported': true,
        'connected': true,
        'deviceId': 'spk-1',
        'deviceName': 'Living Room',
        'isPlaying': true,
        'positionMs': 40000,
        'durationMs': 190000,
        'currentTrackId': 'adopted-1',
      });

      const castNamespace = 'urn:x-cast:app.janthina.cast';

      await _sendCastCallback('onCustomMessage', {
        'namespace': castNamespace,
        'payload': jsonEncode({'type': 'TOGGLE_FAVORITE'}),
      });
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentTrack?.isFavorite, isTrue);

      await _sendCastCallback('onCustomMessage', {
        'namespace': castNamespace,
        'payload': jsonEncode({
          'type': 'JUMP_TO_QUEUE_ITEM',
          'itemId': 'adopted-2',
        }),
      });
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.currentIndex, 1);
      expect(handler.snapshot.currentTrack?.id, 'adopted-2');

      await _sendCastCallback('onCustomMessage', {
        'namespace': castNamespace,
        'payload': jsonEncode({
          'type': 'LYRICS_VISIBILITY_CHANGED',
          'showLyrics': false,
        }),
      });
      await Future<void>.delayed(Duration.zero);
      expect(storage.loadSettings().showLyricsOnCast, isFalse);

      await _sendCastCallback('onCustomMessage', {
        'namespace': castNamespace,
        'payload': jsonEncode({'type': 'SET_SPEED', 'speed': 1.5}),
      });
      await Future<void>.delayed(Duration.zero);
      expect(handler.snapshot.speed, 1.5);

      // Cast -> Local handoff preserves queue, index, and position and reloads LocalAudioEngine.
      await handler.seek(const Duration(seconds: 77));
      await _sendCastCallback('onSessionStateChanged', {
        'supported': true,
        'connected': true,
        'deviceId': 'spk-1',
        'deviceName': 'Living Room',
        'isPlaying': true,
        'positionMs': 77000,
        'durationMs': 210000,
        'currentTrackId': 'adopted-2',
      });
      final loadsBeforeDisconnect = fakeEngine.loadQueueCount;
      await cast.disconnect();
      await Future<void>.delayed(Duration.zero);

      expect(cast.state.isConnected, isFalse);
      expect(fakeEngine.loadQueueCount, loadsBeforeDisconnect + 1);
      expect(fakeEngine.loadedTracks.map((t) => t.id), [
        'adopted-1',
        'adopted-2',
      ]);
      expect(fakeEngine.currentIndex, 1);
      expect(fakeEngine.position, const Duration(seconds: 77));
      expect(fakeEngine.isPlaying, isFalse);
      expect(handler.snapshot.currentIndex, 1);
      expect(handler.currentPosition, const Duration(seconds: 77));
    });
  });
}
