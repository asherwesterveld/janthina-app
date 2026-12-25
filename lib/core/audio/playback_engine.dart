import 'package:just_audio/just_audio.dart' show LoopMode;

import '../models/media_models.dart';

class EngineState {
  const EngineState({
    required this.isPlaying,
    required this.isBuffering,
    required this.position,
    this.duration,
    this.currentIndex,
    this.currentTrackId,
    this.completed = false,
  });

  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration? duration;
  final int? currentIndex;
  final String? currentTrackId;
  final bool completed;
}

/// Platform-agnostic engine contract for local playback (`just_audio` /
/// `media_kit`), Android/iOS Cast, and AirPlay.
abstract interface class PlaybackEngine {
  Stream<EngineState> get stateStream;
  bool get isActive;
  Duration get position;
  Duration? get duration;
  bool get isPlaying;
  double get speed;

  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> setLoopMode(LoopMode mode);
  Future<void> setVolume(double volume);

  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1.0,
    LoopMode loopMode = LoopMode.off,
  });

  Future<void> jumpToIndex(
    int index, {
    Duration position = Duration.zero,
    AudioTrack? track,
    List<AudioTrack>? fullQueue,
    bool forceReload = false,
    double? speed,
    LoopMode? loopMode,
  });

  Future<void> insertTrack(int index, AudioTrack track);
  Future<void> appendTrack(AudioTrack track);
  Future<void> moveTrack(int oldIndex, int newIndex);
  Future<void> removeTrackAt(int index);
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int oldCurrentIndex,
    required int newCurrentIndex,
  });

  Future<void> dispose();
}
