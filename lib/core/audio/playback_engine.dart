import 'package:just_audio/just_audio.dart' show LoopMode;
import '../models/media_models.dart';

/// Platform-agnostic engine contract for local playback (`just_audio` /
/// `media_kit`), Android/iOS Cast, and AirPlay.
abstract interface class PlaybackEngine {
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position);
  Future<void> setSpeed(double speed);
  Future<void> setLoopMode(LoopMode mode);
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
  });
  Future<void> jumpToIndex(int index, {Duration position = Duration.zero});
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int currentIndex,
  });
}
