import 'dart:async';

import 'package:just_audio/just_audio.dart' show LoopMode;

import '../cast/cast_manager.dart';
import '../models/media_models.dart';
import 'playback_engine.dart';

/// Remote Cast playback engine wrapping [CastManager].
class CastAudioEngine implements PlaybackEngine {
  CastAudioEngine(this._cast) {
    _cast.stateNotifier.addListener(_emitState);
  }

  final CastManager _cast;
  double _speed = 1.0;
  final StreamController<EngineState> _stateCtrl =
      StreamController<EngineState>.broadcast();

  @override
  Stream<EngineState> get stateStream => _stateCtrl.stream;

  void _emitState() {
    if (_stateCtrl.isClosed) return;
    final cs = _cast.state;
    _stateCtrl.add(
      EngineState(
        isPlaying: cs.isPlaying,
        isBuffering: cs.isConnecting,
        position: cs.position,
        duration: cs.duration,
        currentTrackId: cs.currentTrackId,
      ),
    );
  }

  @override
  bool get isActive => _cast.state.isConnected;

  @override
  Duration get position => _cast.state.position;

  @override
  Duration? get duration => _cast.state.duration;

  @override
  bool get isPlaying => _cast.state.isPlaying;

  @override
  double get speed => _speed;

  @override
  Future<void> play() async {
    _cast.togglePlayPause(true);
  }

  @override
  Future<void> pause() async {
    _cast.togglePlayPause(false);
  }

  /// Stopping the local handler must NOT tear down an active Cast session.
  @override
  Future<void> stop() async {
    _cast.togglePlayPause(false);
  }

  @override
  Future<void> seek(Duration position) async {
    await seekConfirmed(position);
  }

  Future<bool> seekConfirmed(Duration position) => _cast.seekTo(position);

  @override
  Future<void> setSpeed(double speed) async {
    _speed = speed;
    await _cast.setPlaybackRate(speed);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    final modeStr = switch (mode) {
      LoopMode.one => 'one',
      LoopMode.all => 'all',
      LoopMode.off => 'off',
    };
    await _cast.setRepeatMode(modeStr);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1.0,
    LoopMode loopMode = LoopMode.off,
  }) async {
    _speed = speed;
    await _cast.loadQueue(
      tracks,
      startIndex: initialIndex,
      position: initialPosition,
      speed: speed,
    );
    if (loopMode != LoopMode.off) {
      await setLoopMode(loopMode);
    }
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
    if (speed != null) {
      _speed = speed;
    }
    final jumped =
        !forceReload &&
        position == Duration.zero &&
        track != null &&
        await _cast.jumpToTrackId(track.id);
    if (jumped) {
      if (speed != null) {
        await _cast.setPlaybackRate(speed);
      }
    } else if (fullQueue != null && fullQueue.isNotEmpty) {
      await _cast.loadQueue(
        fullQueue,
        startIndex: index,
        position: position,
        speed: _speed,
      );
    }
  }

  @override
  Future<void> insertTrack(int index, AudioTrack track) =>
      _cast.insertTrack(index, track);

  @override
  Future<void> appendTrack(AudioTrack track) => _cast.appendTrack(track);

  @override
  Future<void> moveTrack(int oldIndex, int newIndex) =>
      _cast.moveTrack(oldIndex, newIndex);

  @override
  Future<void> removeTrackAt(int index) => _cast.removeTrackAt(index);

  @override
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int oldCurrentIndex,
    required int newCurrentIndex,
  }) async {
    if (tracks.isEmpty ||
        newCurrentIndex < 0 ||
        newCurrentIndex >= tracks.length) {
      return;
    }
    await _cast.replaceUpcoming(
      tracks[newCurrentIndex],
      tracks.sublist(newCurrentIndex + 1),
    );
  }

  @override
  Future<void> dispose() async {
    _cast.stateNotifier.removeListener(_emitState);
    await _stateCtrl.close();
  }
}
