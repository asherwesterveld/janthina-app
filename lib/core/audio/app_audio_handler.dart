import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../api/jellyfin_client.dart';
import '../models/media_models.dart';
import '../storage/app_storage.dart';

class PlaybackSnapshot {
  const PlaybackSnapshot({
    this.currentTrack,
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.speed = 1.0,
    this.shuffleEnabled = false,
    this.repeatMode = LoopMode.off,
    this.sleepTimerEndsAt,
    this.lastError,
  });

  final AudioTrack? currentTrack;
  final List<AudioTrack> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final double speed;
  final bool shuffleEnabled;
  final LoopMode repeatMode;
  final DateTime? sleepTimerEndsAt;
  final String? lastError;

  PlaybackSnapshot copyWith({
    AudioTrack? currentTrack,
    bool clearCurrentTrack = false,
    List<AudioTrack>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    double? speed,
    bool? shuffleEnabled,
    LoopMode? repeatMode,
    DateTime? sleepTimerEndsAt,
    bool clearSleepTimer = false,
    String? lastError,
    bool clearError = false,
  }) {
    return PlaybackSnapshot(
      currentTrack:
          clearCurrentTrack ? null : (currentTrack ?? this.currentTrack),
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      speed: speed ?? this.speed,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      sleepTimerEndsAt: clearSleepTimer
          ? null
          : (sleepTimerEndsAt ?? this.sleepTimerEndsAt),
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class AppAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  AppAudioHandler({
    required this._storage,
    required this._jellyfin,
  }) {
    _init();
  }

  final AppStorage _storage;
  final JellyfinClient _jellyfin;
  final AudioPlayer _player = AudioPlayer();

  final _stateController = StreamController<PlaybackSnapshot>.broadcast();
  final ValueNotifier<PlaybackSnapshot> snapshotNotifier =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();

  PlaybackSnapshot get snapshot => _snapshot;
  Stream<PlaybackSnapshot> get snapshotStream => _stateController.stream;

  Timer? _persistTimer;
  Timer? _sleepTimer;
  int _loadGeneration = 0;

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _player.playbackEventStream.listen(_broadcastPlaybackState);
    _player.playerStateStream.listen((playerState) {
      final buffering = playerState.processingState == ProcessingState.loading ||
          playerState.processingState == ProcessingState.buffering;
      _emit(_snapshot.copyWith(
        isPlaying: playerState.playing,
        isBuffering: buffering,
      ));
      if (playerState.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
    });

    _player.positionStream.listen((pos) {
      _emit(_snapshot.copyWith(position: pos));
    });

    _player.durationStream.listen((dur) {
      if (dur != null && dur > Duration.zero) {
        _emit(_snapshot.copyWith(duration: dur));
      }
    });

    _persistTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _saveCurrentProgress();
    });
  }

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    snapshotNotifier.value = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    final playing = _player.playing;
    final isLongForm = _snapshot.currentTrack?.kind.isLongForm ?? false;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (isLongForm) MediaControl.rewind else MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          if (isLongForm) MediaControl.fastForward else MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (_player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: _player.position,
        bufferedPosition: _player.bufferedPosition,
        speed: _player.speed,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );
  }

  Future<void> playQueue(List<AudioTrack> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    await _saveCurrentProgress();
    final safeIndex = initialIndex.clamp(0, tracks.length - 1);
    final updatedQueue = List<AudioTrack>.from(tracks);

    queue.add(updatedQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: updatedQueue,
      currentIndex: safeIndex,
      currentTrack: updatedQueue[safeIndex],
    ));

    await _loadAndPlayIndex(safeIndex);
  }

  Future<void> playSingle(AudioTrack track) async {
    await playQueue([track], initialIndex: 0);
  }

  void enqueueNext(AudioTrack track) {
    final current = List<AudioTrack>.from(_snapshot.queue);
    if (current.isEmpty) {
      playSingle(track);
      return;
    }
    final insertAt = (_snapshot.currentIndex + 1).clamp(0, current.length);
    current.insert(insertAt, track);
    queue.add(current.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: current));
  }

  void enqueueLast(AudioTrack track) {
    final current = List<AudioTrack>.from(_snapshot.queue);
    if (current.isEmpty) {
      playSingle(track);
      return;
    }
    current.add(track);
    queue.add(current.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: current));
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _snapshot.queue.length) return;
    await _saveCurrentProgress();
    await _loadAndPlayIndex(index);
  }

  Future<void> _loadAndPlayIndex(int index) async {
    final generation = ++_loadGeneration;
    final track = _snapshot.queue[index];
    mediaItem.add(_toMediaItem(track));

    final speed = _storage.getSpeed(track.kind);
    Duration resumeAt = Duration.zero;
    if (track.kind.isLongForm) {
      final localSaved = _storage.getResumePosition(track.id);
      resumeAt = localSaved > track.resumePosition
          ? localSaved
          : track.resumePosition;
    }

    _emit(_snapshot.copyWith(
      currentIndex: index,
      currentTrack: track,
      position: resumeAt,
      duration: track.duration,
      speed: speed,
      isBuffering: true,
      clearError: true,
    ));

    try {
      await _setSourceAndPlay(
        track.streamUrl,
        track.headers,
        speed,
        resumeAt,
        generation,
      );
    } on PlayerInterruptedException {
      // Another track load superseded this one — not an error.
      return;
    } catch (primaryErr) {
      if (generation != _loadGeneration) return;
      debugPrint('Janthina playback primary URL failed: $primaryErr');
      if (track.fallbackStreamUrl != null &&
          track.fallbackStreamUrl != track.streamUrl) {
        try {
          debugPrint('Janthina retrying with direct stream URL...');
          await _setSourceAndPlay(
            track.fallbackStreamUrl!,
            track.headers,
            speed,
            resumeAt,
            generation,
          );
          return;
        } on PlayerInterruptedException {
          return;
        } catch (fallbackErr) {
          if (generation != _loadGeneration) return;
          debugPrint('Janthina playback fallback failed: $fallbackErr');
          _emit(_snapshot.copyWith(
            isBuffering: false,
            isPlaying: false,
            lastError: 'Playback failed: $fallbackErr',
          ));
          return;
        }
      }
      _emit(_snapshot.copyWith(
        isBuffering: false,
        isPlaying: false,
        lastError: 'Playback failed: $primaryErr',
      ));
    }
  }

  Future<void> _setSourceAndPlay(
    String url,
    Map<String, String> headers,
    double speed,
    Duration resumeAt,
    int generation,
  ) async {
    await _player.setUrl(url, headers: headers);
    if (generation != _loadGeneration) return;
    await _player.setSpeed(speed);
    if (resumeAt > const Duration(seconds: 2)) {
      await _player.seek(resumeAt);
    }
    if (generation != _loadGeneration) return;
    unawaited(_player.play());
  }

  Future<void> _handleTrackCompleted() async {
    final current = _snapshot.currentTrack;
    if (current != null && current.kind.isLongForm) {
      await _storage.saveResumePosition(current.id, Duration.zero);
    }

    if (_snapshot.repeatMode == LoopMode.one) {
      await _player.seek(Duration.zero);
      await _player.play();
      return;
    }

    if (_snapshot.currentIndex + 1 < _snapshot.queue.length) {
      await _loadAndPlayIndex(_snapshot.currentIndex + 1);
    } else if (_snapshot.repeatMode == LoopMode.all &&
        _snapshot.queue.isNotEmpty) {
      await _loadAndPlayIndex(0);
    }
  }

  Future<void> _saveCurrentProgress() async {
    final track = _snapshot.currentTrack;
    if (track == null) return;
    final pos = _player.position;

    if (track.kind.isLongForm && pos.inSeconds > 2) {
      await _storage.saveResumePosition(track.id, pos);
    }
    if (track.kind != MediaKind.podcast && _jellyfin.isAuthenticated) {
      unawaited(
        _jellyfin.reportProgress(
          itemId: track.id,
          position: pos,
          isPaused: !_player.playing,
        ),
      );
    }
  }

  MediaItem _toMediaItem(AudioTrack track) {
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: track.album ?? track.kind.label,
      duration: track.duration > Duration.zero ? track.duration : null,
      artUri: track.artworkUrl != null ? Uri.tryParse(track.artworkUrl!) : null,
    );
  }

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() async {
    await _player.pause();
    await _saveCurrentProgress();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() async {
    if (_snapshot.queue.isEmpty) return;
    await _saveCurrentProgress();
    final next = _snapshot.currentIndex + 1;
    if (next < _snapshot.queue.length) {
      await _loadAndPlayIndex(next);
    } else if (_snapshot.repeatMode == LoopMode.all) {
      await _loadAndPlayIndex(0);
    }
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.queue.isEmpty) return;
    if (_player.position.inSeconds > 4) {
      await _player.seek(Duration.zero);
      return;
    }
    await _saveCurrentProgress();
    final prev = _snapshot.currentIndex - 1;
    if (prev >= 0) {
      await _loadAndPlayIndex(prev);
    } else {
      await _player.seek(Duration.zero);
    }
  }

  @override
  Future<void> fastForward() => skipBy(const Duration(seconds: 30));

  @override
  Future<void> rewind() => skipBy(const Duration(seconds: -15));

  Future<void> skipBy(Duration delta) async {
    final target = _player.position + delta;
    final max = _player.duration ?? _snapshot.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && target > max ? max : target);
    await _player.seek(clamped);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final track = _snapshot.currentTrack;
    await _player.setSpeed(speed);
    if (track != null) {
      await _storage.saveSpeed(track.kind, speed);
    }
    _emit(_snapshot.copyWith(speed: speed));
  }

  void toggleShuffle() {
    final nextShuffle = !_snapshot.shuffleEnabled;
    if (nextShuffle && _snapshot.queue.length > 2) {
      final current = _snapshot.currentTrack;
      final rest = _snapshot.queue
          .where((t) => t.id != current?.id)
          .toList()
        ..shuffle();
      final reordered = [?current, ...rest];
      _emit(_snapshot.copyWith(
        queue: reordered,
        currentIndex: 0,
        shuffleEnabled: true,
      ));
    } else {
      _emit(_snapshot.copyWith(shuffleEnabled: nextShuffle));
    }
  }

  void cycleRepeatMode() {
    final next = switch (_snapshot.repeatMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
    _emit(_snapshot.copyWith(repeatMode: next));
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }
    final endsAt = DateTime.now().add(duration);
    _emit(_snapshot.copyWith(sleepTimerEndsAt: endsAt));
    _sleepTimer = Timer(duration, () async {
      await pause();
      _emit(_snapshot.copyWith(clearSleepTimer: true));
    });
  }

  @override
  Future<void> stop() async {
    await _saveCurrentProgress();
    await _player.stop();
    await super.stop();
  }

  Future<void> disposeHandler() async {
    _persistTimer?.cancel();
    _sleepTimer?.cancel();
    await _player.dispose();
    snapshotNotifier.dispose();
    await _stateController.close();
  }
}
