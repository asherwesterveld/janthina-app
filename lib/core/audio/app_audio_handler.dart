import 'dart:async';
import 'dart:math' as math;
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../api/jellyfin_client.dart';
import '../api/stream_resolver.dart';
import '../cast/cast_manager.dart';
import '../downloads/download_manager.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';
import 'queue_controller.dart';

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
    this.sleepAtEndOfTrack = false,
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
  final bool sleepAtEndOfTrack;
  final String? lastError;

  bool get hasSleepTimer => sleepTimerEndsAt != null || sleepAtEndOfTrack;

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
    bool? sleepAtEndOfTrack,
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
      sleepAtEndOfTrack:
          clearSleepTimer ? false : (sleepAtEndOfTrack ?? this.sleepAtEndOfTrack),
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

class AppAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  AppAudioHandler({
    required this._storage,
    required this._jellyfin,
    required this._streamResolver,
    this._downloads,
    this._cast,
    this._libraryDb,
  }) {
    _settings = _storage.loadSettings();
    unawaited(_init());
  }

  final AppStorage _storage;
  final JellyfinClient _jellyfin;
  final StreamResolver _streamResolver;
  final DownloadManager? _downloads;
  final CastManager? _cast;
  final LibraryDb? _libraryDb;

  bool get _isCasting => _cast?.state.isConnected ?? false;
  bool _isHandingOffToCast = false;
  final AudioPlayer _player = AudioPlayer();
  final QueueController _queueCtrl = QueueController();

  final ValueNotifier<PlaybackSnapshot> snapshotNotifier =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier<Duration>(Duration.zero);
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  late AppSettings _settings;

  PlaybackSnapshot get snapshot => _snapshot;
  Duration get currentPosition => positionNotifier.value;

  final Map<String, Duration> _resumeCache = {};
  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _persistTimer;
  Timer? _sleepTimer;
  DateTime? _pausedAt;
  int _loadGeneration = 0;
  bool _isGaplessPlaylist = false;
  bool _isLoadingSource = false;

  Duration getSavedResumePosition(String trackId) =>
      _resumeCache[trackId] ?? Duration.zero;

  Future<void> _saveResumePos(String trackId, Duration position) async {
    if (position.inSeconds <= 2) {
      _resumeCache.remove(trackId);
    } else {
      _resumeCache[trackId] = position;
    }
    await _libraryDb?.saveResumePosition(trackId, position);
  }

  void updateSettings(AppSettings settings) {
    _settings = settings;
    final track = _snapshot.currentTrack;
    if (track != null) {
      unawaited(_applyReplayGain(track));
    }
  }

  Future<void> _init() async {
    if (_libraryDb != null) {
      try {
        final saved = await _libraryDb.getAllResumePositions();
        _resumeCache.addAll(saved);
      } catch (_) {}
    }

    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _subs.add(_player.playbackEventStream.listen(_broadcastPlaybackState));

    _subs.add(
      _player.currentIndexStream.listen((idx) {
        if (_isCasting ||
            _isHandingOffToCast ||
            _isLoadingSource ||
            !_isGaplessPlaylist ||
            idx == null) {
          return;
        }

        final tag = _player.sequenceState.currentSource?.tag;
        int resolvedIdx;
        if (tag is MediaItem) {
          if (idx >= 0 &&
              idx < _snapshot.queue.length &&
              _snapshot.queue[idx].id == tag.id) {
            resolvedIdx = idx;
          } else {
            resolvedIdx = _snapshot.queue.indexWhere((t) => t.id == tag.id);
            if (resolvedIdx < 0) return;
          }
        } else {
          if (idx < 0 || idx >= _snapshot.queue.length) return;
          resolvedIdx = idx;
        }

        final track = _snapshot.queue[resolvedIdx];
        if (resolvedIdx == _snapshot.currentIndex &&
            _snapshot.currentTrack?.id == track.id) {
          return;
        }

        // Sleep at end of track: pause cleanly at the start of the next track
        if (_snapshot.sleepAtEndOfTrack) {
          unawaited(_player.pause());
          _emit(_snapshot.copyWith(clearSleepTimer: true));
        }

        _queueCtrl.jumpTo(resolvedIdx);
        mediaItem.add(_toMediaItem(track));
        unawaited(_applyReplayGain(track));
        _emit(_snapshot.copyWith(
          currentIndex: resolvedIdx,
          currentTrack: track,
          duration: track.duration,
        ));
      }),
    );

    _subs.add(
      _player.playerStateStream.listen((playerState) {
        if (_isCasting || _isHandingOffToCast) return;
        final buffering = playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering;
        _emit(_snapshot.copyWith(
          isPlaying: playerState.playing,
          isBuffering: buffering,
        ));
        if (playerState.processingState == ProcessingState.completed) {
          unawaited(_handleTrackCompleted());
        }
      }),
    );

    _subs.add(
      _player.positionStream.listen((pos) {
        if (_isCasting || _isHandingOffToCast) return;
        positionNotifier.value = pos;
      }),
    );

    _subs.add(
      _player.durationStream.listen((dur) {
        if (_isCasting || _isHandingOffToCast) return;
        if (dur != null && dur > Duration.zero) {
          _emit(_snapshot.copyWith(duration: dur));
        }
      }),
    );

    _cast?.stateNotifier.addListener(_onCastStateChanged);
    _cast?.onTrackFinished = () {
      if (_isCasting) {
        unawaited(skipToNext());
      }
    };
    _cast?.onAdoptedRemoteMedia = _adoptCastSession;

    _persistTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      _saveCurrentProgress();
    });
  }

  void _adoptCastSession(
    AudioTrack track,
    List<AudioTrack> adoptedQueue,
    Duration position,
    bool isPlaying,
  ) {
    final existingIdx = _snapshot.queue.indexWhere((t) => t.id == track.id);
    final List<AudioTrack> nextQueue;
    final int nextIdx;
    final AudioTrack resolvedTrack;
    if (existingIdx >= 0) {
      nextQueue = _snapshot.queue;
      nextIdx = existingIdx;
      resolvedTrack = _snapshot.queue[existingIdx];
    } else if (adoptedQueue.isNotEmpty) {
      nextQueue = adoptedQueue;
      final qIdx = adoptedQueue.indexWhere((t) => t.id == track.id);
      nextIdx = qIdx >= 0 ? qIdx : 0;
      resolvedTrack = nextQueue[nextIdx];
    } else {
      nextQueue = [track];
      nextIdx = 0;
      resolvedTrack = track;
    }

    _queueCtrl.setQueue(nextQueue, initialIndex: nextIdx);
    positionNotifier.value = position;
    queue.add(nextQueue.map(_toMediaItem).toList());
    mediaItem.add(_toMediaItem(resolvedTrack));
    _emit(_snapshot.copyWith(
      queue: _queueCtrl.queue,
      currentIndex: _queueCtrl.currentIndex,
      currentTrack: resolvedTrack,
      position: position,
      duration: resolvedTrack.duration > Duration.zero
          ? resolvedTrack.duration
          : _snapshot.duration,
      isPlaying: isPlaying,
      isBuffering: false,
      clearError: true,
    ));
  }

  bool _wasCasting = false;

  void _onCastStateChanged() {
    final cs = _cast?.state;
    if (cs == null) return;

    if (!cs.isConnected) {
      if (_wasCasting) {
        _wasCasting = false;
        _emit(_snapshot.copyWith(isPlaying: false, isBuffering: false));
      }
      return;
    }

    final justConnected = !_wasCasting;
    _wasCasting = true;
    _isHandingOffToCast = false;

    if (justConnected) {
      // Dismiss audio_service's local "This phone" notification so ONLY Google Cast SDK's
      // single native media card is shown.
      unawaited(_dismissLocalNotificationForCast());
    }

    // Sync active queue index if the Cast speaker advanced tracks (e.g. via Next/Prev on Cast media card)
    var syncedIdx = _snapshot.currentIndex;
    var syncedTrack = _snapshot.currentTrack;
    if (cs.currentTrackId != null &&
        cs.currentTrackId != _snapshot.currentTrack?.id) {
      final foundIdx =
          _snapshot.queue.indexWhere((t) => t.id == cs.currentTrackId);
      if (foundIdx >= 0) {
        syncedIdx = foundIdx;
        syncedTrack = _snapshot.queue[foundIdx];
      }
    }

    final nextDur = cs.duration > Duration.zero ? cs.duration : _snapshot.duration;
    // Don't flash 0:00 while Cast is still connecting/buffering the handoff
    final nextPos = (cs.position == Duration.zero &&
            !cs.isPlaying &&
            positionNotifier.value > Duration.zero)
        ? positionNotifier.value
        : cs.position;
    positionNotifier.value = nextPos;
    final trackChanged = syncedTrack?.id != _snapshot.currentTrack?.id;
    final stateChanged = trackChanged ||
        syncedIdx != _snapshot.currentIndex ||
        cs.isPlaying != _snapshot.isPlaying ||
        cs.isBuffering != _snapshot.isBuffering ||
        nextDur != _snapshot.duration;
    if (stateChanged) {
      if (trackChanged && cs.currentTrackId != null) {
        _queueCtrl.syncIndexByTrackId(cs.currentTrackId!);
      }
      _emit(_snapshot.copyWith(
        currentIndex: syncedIdx,
        currentTrack: syncedTrack,
        isPlaying: cs.isPlaying,
        isBuffering: cs.isBuffering,
        position: nextPos,
        duration: nextDur,
      ));
    }
  }

  Future<void> _dismissLocalNotificationForCast() async {
    await _player.stop();
    _isGaplessPlaylist = false;
    playbackState.add(
      playbackState.value.copyWith(
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  Future<void> stopLocalForCast() async {
    _isHandingOffToCast = true;
    await _saveCurrentProgress();
    await _dismissLocalNotificationForCast();
    Future<void>.delayed(const Duration(seconds: 6), () {
      _isHandingOffToCast = false;
    });
  }

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    snapshotNotifier.value = next;
  }

  AudioSource _buildAudioSource(AudioTrack t) {
    final resolved = _streamResolver.resolve(t, target: StreamTarget.local);
    if (resolved.isLocalFile) {
      return AudioSource.file(resolved.url, tag: _toMediaItem(t));
    }
    return AudioSource.uri(
      Uri.parse(resolved.url),
      headers: resolved.headers.isEmpty ? null : resolved.headers,
      tag: _toMediaItem(t),
    );
  }

  Future<void> _applyReplayGain(AudioTrack track) async {
    if (!_settings.replayGainEnabled || track.normalizationGain == null) {
      await _player.setVolume(1.0);
      return;
    }
    final db = track.normalizationGain!.clamp(-18.0, 6.0);
    final linear = math.pow(10.0, db / 20.0).toDouble().clamp(0.25, 1.0);
    await _player.setVolume(linear);
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    if (_isCasting) return;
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

  Duration _resolveResumePosition(AudioTrack track) {
    if (!track.kind.isLongForm) return Duration.zero;
    final localSaved = getSavedResumePosition(track.id);
    return localSaved > track.resumePosition
        ? localSaved
        : track.resumePosition;
  }

  Future<void> playQueue(List<AudioTrack> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    _loadGeneration++;
    _isLoadingSource = true;
    _isGaplessPlaylist = false;
    await _saveCurrentProgress();
    _queueCtrl.setQueue(tracks, initialIndex: initialIndex);
    final safeIndex = _queueCtrl.currentIndex;
    final updatedQueue = _queueCtrl.queue;
    final firstTrack = _queueCtrl.currentTrack!;

    queue.add(updatedQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: updatedQueue,
      currentIndex: safeIndex,
      currentTrack: firstTrack,
      shuffleEnabled: false,
      clearError: true,
    ));

    // If casting, stop local phone player and send full queue to Cast device (preserving audiobook/podcast resume!)
    if (_isCasting) {
      _isLoadingSource = false;
      await _castJumpOrLoad(
        safeIndex,
        positionOverride: _resolveResumePosition(firstTrack),
        forceLoadQueue: true,
      );
      return;
    }

    // Use native gapless playlist for music queues
    if (!firstTrack.kind.isLongForm && updatedQueue.length > 1) {
      await _loadGaplessQueue(updatedQueue, safeIndex);
    } else {
      _isGaplessPlaylist = false;
      await _loadSingleIndex(safeIndex);
    }
  }

  Future<void> playSingle(AudioTrack track) async {
    await playQueue([track]);
  }

  Future<void> _loadGaplessQueue(
    List<AudioTrack> tracks,
    int initialIndex,
  ) async {
    final generation = ++_loadGeneration;
    _isLoadingSource = true;
    _isGaplessPlaylist = true;
    final track = tracks[initialIndex];
    if (_settings.offlineMode && _downloads?.getLocalPath(track.id) == null) {
      _isGaplessPlaylist = false;
      _isLoadingSource = false;
      await _player.stop();
      _emit(_snapshot.copyWith(
        currentIndex: initialIndex,
        currentTrack: track,
        isBuffering: false,
        isPlaying: false,
        lastError: 'Offline mode is on — "${track.title}" is not downloaded',
      ));
      return;
    }
    mediaItem.add(_toMediaItem(track));

    _emit(_snapshot.copyWith(
      currentIndex: initialIndex,
      currentTrack: track,
      position: Duration.zero,
      duration: track.duration,
      speed: 1.0,
      isBuffering: true,
      clearError: true,
    ));

    try {
      final sources = tracks.map(_buildAudioSource).toList();
      await _player.setShuffleModeEnabled(false);
      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: Duration.zero,
      );
      if (generation != _loadGeneration) return;
      await _player.setLoopMode(_snapshot.repeatMode);
      await _player.setSpeed(1.0);
      await _applyReplayGain(track);
      if (generation == _loadGeneration) {
        _isLoadingSource = false;
      }
      unawaited(_player.play());
    } on PlayerInterruptedException {
      if (generation == _loadGeneration) {
        _isLoadingSource = false;
      }
      return;
    } catch (e) {
      if (generation != _loadGeneration) return;
      debugPrint('Janthina gapless load failed, falling back to single: $e');
      _isGaplessPlaylist = false;
      _isLoadingSource = false;
      await _loadSingleIndex(initialIndex);
    }
  }

  Future<void> enqueueNext(AudioTrack track) async {
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    final insertAt = _queueCtrl.enqueueNext(track);
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    if (_isGaplessPlaylist) {
      try {
        await _player.insertAudioSource(insertAt, _buildAudioSource(track));
      } catch (e) {
        debugPrint('Janthina enqueueNext player sync error: $e');
      }
    }
  }

  Future<void> enqueueLast(AudioTrack track) async {
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    _queueCtrl.enqueueLast(track);
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    if (_isGaplessPlaylist) {
      try {
        await _player.addAudioSource(_buildAudioSource(track));
      } catch (e) {
        debugPrint('Janthina enqueueLast player sync error: $e');
      }
    }
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (!_queueCtrl.reorder(oldIndex, newIndex)) return;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: _queueCtrl.currentIndex,
    ));

    if (_isGaplessPlaylist) {
      try {
        await _player.moveAudioSource(oldIndex, newIndex);
      } catch (e) {
        debugPrint('Janthina reorderQueue player sync error: $e');
      }
    }
  }

  Future<void> removeFromQueue(int index) async {
    final res = _queueCtrl.removeAt(index);
    if (!res.removed) return;

    final nextQueue = _queueCtrl.queue;
    final nextTrack = _queueCtrl.currentTrack!;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: res.newIndex,
      currentTrack: nextTrack,
    ));

    if (res.removedCurrent) {
      if (_isCasting) {
        await _castJumpOrLoad(res.newIndex, forceLoadQueue: true);
      } else if (_isGaplessPlaylist) {
        try {
          await _player.removeAudioSourceAt(index);
          await _player.seek(Duration.zero, index: res.newIndex);
        } catch (e) {
          debugPrint('Janthina removeFromQueue player sync error: $e');
        }
      } else {
        await _loadSingleIndex(res.newIndex);
      }
      return;
    }

    if (_isGaplessPlaylist) {
      try {
        await _player.removeAudioSourceAt(index);
      } catch (e) {
        debugPrint('Janthina removeFromQueue player sync error: $e');
      }
    }
  }

  Future<void> _castJumpOrLoad(
    int targetIndex, {
    Duration? positionOverride,
    bool forceLoadQueue = false,
  }) async {
    await _player.stop();
    _isGaplessPlaylist = false;
    final track = _snapshot.queue[targetIndex];
    final resumeAt = positionOverride ?? _resolveResumePosition(track);
    _emit(_snapshot.copyWith(
      currentIndex: targetIndex,
      currentTrack: track,
      position: resumeAt,
      duration: track.duration,
      isPlaying: false,
      isBuffering: true,
    ));
    final jumped = !forceLoadQueue &&
        resumeAt == Duration.zero &&
        await _cast!.jumpToTrackId(track.id);
    if (!jumped) {
      await _cast!.loadQueue(
        _snapshot.queue,
        startIndex: targetIndex,
        position: resumeAt,
      );
    }
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _snapshot.queue.length) return;
    await _saveCurrentProgress();
    if (_isCasting) {
      await _castJumpOrLoad(index);
      return;
    }
    if (_isGaplessPlaylist) {
      await _player.seek(Duration.zero, index: index);
      unawaited(_player.play());
    } else {
      await _loadSingleIndex(index);
    }
  }

  Future<void> _loadSingleIndex(int index) async {
    final generation = ++_loadGeneration;
    _isLoadingSource = true;
    final track = _snapshot.queue[index];
    if (_settings.offlineMode && _downloads?.getLocalPath(track.id) == null) {
      _isLoadingSource = false;
      await _player.stop();
      _emit(_snapshot.copyWith(
        currentIndex: index,
        currentTrack: track,
        isBuffering: false,
        isPlaying: false,
        lastError: 'Offline mode is on — "${track.title}" is not downloaded',
      ));
      return;
    }
    mediaItem.add(_toMediaItem(track));

    final speed = _storage.getSpeed(track.kind);
    final resumeAt = _resolveResumePosition(track);

    _emit(_snapshot.copyWith(
      currentIndex: index,
      currentTrack: track,
      position: resumeAt,
      duration: track.duration,
      speed: speed,
      isBuffering: true,
      clearError: true,
    ));

    final resolved = _streamResolver.resolve(track, target: StreamTarget.local);
    if (resolved.isLocalFile) {
      _isLoadingSource = true;
      try {
        await _player.setFilePath(resolved.url);
        if (generation != _loadGeneration) return;
        await _player.setSpeed(speed);
        await _applyReplayGain(track);
        if (resumeAt > const Duration(seconds: 2)) {
          await _player.seek(resumeAt);
        }
        if (generation != _loadGeneration) return;
        unawaited(_player.play());
      } on PlayerInterruptedException {
        return;
      } catch (err) {
        if (generation != _loadGeneration) return;
        await _player.stop();
        _emit(_snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          lastError: 'Playback failed: $err',
        ));
      } finally {
        if (generation == _loadGeneration) _isLoadingSource = false;
      }
      return;
    }

    try {
      await _setSourceAndPlay(
        resolved.url,
        resolved.headers,
        speed,
        resumeAt,
        generation,
        track,
      );
    } on PlayerInterruptedException {
      return;
    } catch (primaryErr) {
      if (generation != _loadGeneration) return;
      debugPrint('Janthina playback primary URL failed: $primaryErr');
      if (resolved.fallbackUrl != null &&
          resolved.fallbackUrl != resolved.url) {
        try {
          await _setSourceAndPlay(
            resolved.fallbackUrl!,
            resolved.headers,
            speed,
            resumeAt,
            generation,
            track,
          );
          return;
        } on PlayerInterruptedException {
          return;
        } catch (fallbackErr) {
          if (generation != _loadGeneration) return;
          await _player.stop();
          _emit(_snapshot.copyWith(
            isBuffering: false,
            isPlaying: false,
            lastError: 'Playback failed: $fallbackErr',
          ));
          return;
        }
      }
      await _player.stop();
      _emit(_snapshot.copyWith(
        isBuffering: false,
        isPlaying: false,
        lastError: 'Playback failed: $primaryErr',
      ));
    } finally {
      if (generation == _loadGeneration) {
        _isLoadingSource = false;
      }
    }
  }

  Future<void> _setSourceAndPlay(
    String url,
    Map<String, String> headers,
    double speed,
    Duration resumeAt,
    int generation,
    AudioTrack track,
  ) async {
    final localPath = _downloads?.getLocalPath(track.id);
    if (localPath != null) {
      await _player.setFilePath(localPath);
    } else {
      await _player.setUrl(url, headers: headers);
    }
    if (generation != _loadGeneration) return;
    await _player.setSpeed(speed);
    await _applyReplayGain(track);
    if (resumeAt > const Duration(seconds: 2)) {
      await _player.seek(resumeAt);
    }
    if (generation != _loadGeneration) return;
    unawaited(_player.play());
  }

  Future<void> _handleTrackCompleted() async {
    final current = _snapshot.currentTrack;
    if (current != null && current.kind.isLongForm) {
      await _saveResumePos(current.id, Duration.zero);
      if (current.kind == MediaKind.podcast) {
        await _storage.setPlayed(current.id, true);
        if (_settings.autoDeletePlayedPodcasts) {
          unawaited(_downloads?.deleteDownload(current.id));
        }
      }
    }

    if (_snapshot.sleepAtEndOfTrack) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }

    if (_isGaplessPlaylist) return;

    if (_snapshot.repeatMode == LoopMode.one) {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
      return;
    }

    if (_snapshot.currentIndex + 1 < _snapshot.queue.length) {
      await _loadSingleIndex(_snapshot.currentIndex + 1);
    } else if (_snapshot.repeatMode == LoopMode.all &&
        _snapshot.queue.isNotEmpty) {
      await _loadSingleIndex(0);
    }
  }

  Future<void> _saveCurrentProgress() async {
    final track = _snapshot.currentTrack;
    if (track == null) return;
    final pos = _isCasting ? _snapshot.position : _player.position;
    final isPaused = _isCasting ? !_snapshot.isPlaying : !_player.playing;

    if (track.kind.isLongForm && pos.inSeconds > 2) {
      await _saveResumePos(track.id, pos);
    }
    if (track.kind != MediaKind.podcast && _jellyfin.isAuthenticated) {
      unawaited(
        _jellyfin.reportProgress(
          itemId: track.id,
          position: pos,
          isPaused: isPaused,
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
  Future<void> play() async {
    if (_isCasting) {
      _cast!.togglePlayPause(true);
      _emit(_snapshot.copyWith(isPlaying: true));
      return;
    }
    final track = _snapshot.currentTrack;
    if (track != null &&
        track.kind.isLongForm &&
        _pausedAt != null &&
        _settings.autoRewindSeconds > 0 &&
        DateTime.now().difference(_pausedAt!).inSeconds >= 60) {
      await skipBy(Duration(seconds: -_settings.autoRewindSeconds));
    }
    _pausedAt = null;
    unawaited(_player.play());
  }

  @override
  Future<void> pause() async {
    if (_isCasting) {
      _cast!.togglePlayPause(false);
      _emit(_snapshot.copyWith(isPlaying: false));
      return;
    }
    _pausedAt = DateTime.now();
    await _player.pause();
    await _saveCurrentProgress();
  }

  @override
  Future<void> seek(Duration position) async {
    positionNotifier.value = position;
    if (_isCasting) {
      _cast!.seekTo(position);
      _emit(_snapshot.copyWith(position: position));
      return;
    }
    await _player.seek(position);
  }

  @override
  Future<void> skipToNext() async {
    if (_snapshot.queue.isEmpty) return;
    await _saveCurrentProgress();
    final next = _snapshot.currentIndex + 1;
    final targetIdx = next < _snapshot.queue.length
        ? next
        : (_snapshot.repeatMode == LoopMode.all ? 0 : -1);
    if (targetIdx < 0) return;

    if (_isCasting) {
      await _castJumpOrLoad(targetIdx, positionOverride: Duration.zero);
      return;
    }

    if (_isGaplessPlaylist && _player.hasNext) {
      await _player.seekToNext();
      // Always unpause when advancing to next track
      unawaited(_player.play());
      return;
    }
    await _loadSingleIndex(targetIdx);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.queue.isEmpty) return;
    if (!_isCasting && _player.position.inSeconds > 4) {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
      return;
    }
    await _saveCurrentProgress();
    final prev = _snapshot.currentIndex - 1;
    final targetIdx = prev >= 0 ? prev : 0;

    if (_isCasting) {
      await _castJumpOrLoad(targetIdx, positionOverride: Duration.zero);
      return;
    }

    if (_isGaplessPlaylist && _player.hasPrevious) {
      await _player.seekToPrevious();
      unawaited(_player.play());
      return;
    }
    if (prev >= 0) {
      await _loadSingleIndex(prev);
    } else {
      await _player.seek(Duration.zero);
      unawaited(_player.play());
    }
  }

  @override
  Future<void> fastForward() => skipBy(const Duration(seconds: 30));

  @override
  Future<void> rewind() => skipBy(const Duration(seconds: -15));

  Future<void> skipBy(Duration delta) async {
    final basePos = _isCasting ? _snapshot.position : _player.position;
    final target = basePos + delta;
    final max = _isCasting
        ? _snapshot.duration
        : (_player.duration ?? _snapshot.duration);
    final clamped = target < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && target > max ? max : target);
    await seek(clamped);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final track = _snapshot.currentTrack;
    await _player.setSpeed(speed);
    if (track != null) {
      await _storage.saveSpeed(track.kind, speed);
    }
    _emit(_snapshot.copyWith(speed: speed));
  }

  Future<void> toggleCurrentTrackFavorite() async {
    final track = _snapshot.currentTrack;
    if (track == null || track.kind == MediaKind.podcast) return;
    final nextFav = !track.isFavorite;
    final updatedTrack = track.copyWith(isFavorite: nextFav);
    _queueCtrl.replaceCurrentTrack(updatedTrack);
    _emit(_snapshot.copyWith(
      currentTrack: updatedTrack,
      queue: _queueCtrl.queue,
    ));
    try {
      await _jellyfin.toggleFavorite(track.id, nextFav);
    } catch (e) {
      debugPrint('Failed to toggle favorite: $e');
    }
  }

  void toggleShuffle() {
    final oldCurrentIdx = _queueCtrl.currentIndex;
    _queueCtrl.toggleShuffle();
    final nextQueue = _queueCtrl.queue;
    final nextIdx = _queueCtrl.currentIndex;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: nextIdx,
      shuffleEnabled: _queueCtrl.shuffleEnabled,
    ));
    if (_isGaplessPlaylist && nextQueue.isNotEmpty) {
      unawaited(
        _syncGaplessOrder(
          oldCurrentIdx: oldCurrentIdx,
          newQueue: nextQueue,
          newCurrentIdx: nextIdx,
        ),
      );
    }
  }

  Future<void> _syncGaplessOrder({
    required int oldCurrentIdx,
    required List<AudioTrack> newQueue,
    required int newCurrentIdx,
  }) async {
    _isLoadingSource = true;
    try {
      await _player.setShuffleModeEnabled(false);
      // Remove items after oldCurrentIdx, then before oldCurrentIdx, leaving
      // the currently playing source untouched in place.
      if (oldCurrentIdx >= 0 && oldCurrentIdx + 1 < _player.audioSources.length) {
        await _player.removeAudioSourceRange(
          oldCurrentIdx + 1,
          _player.audioSources.length,
        );
      }
      if (oldCurrentIdx > 0) {
        await _player.removeAudioSourceRange(0, oldCurrentIdx);
      }
      final before = newQueue.sublist(0, newCurrentIdx);
      final after = newQueue.sublist(newCurrentIdx + 1);
      if (after.isNotEmpty) {
        await _player.addAudioSources(after.map(_buildAudioSource).toList());
      }
      if (before.isNotEmpty) {
        await _player.insertAudioSources(
          0,
          before.map(_buildAudioSource).toList(),
        );
      }
    } catch (e) {
      debugPrint('Janthina queue order sync error: $e');
    } finally {
      _isLoadingSource = false;
    }
  }

  void cycleRepeatMode() {
    final next = _queueCtrl.cycleRepeatMode();
    _emit(_snapshot.copyWith(repeatMode: next));
    if (_isGaplessPlaylist) {
      unawaited(_player.setLoopMode(next));
    }
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration == null) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }
    final endsAt = DateTime.now().add(duration);
    _emit(_snapshot.copyWith(
      sleepTimerEndsAt: endsAt,
      sleepAtEndOfTrack: false,
    ));
    _sleepTimer = Timer(duration, () async {
      await pause();
      _emit(_snapshot.copyWith(clearSleepTimer: true));
    });
  }

  void setSleepAtEndOfTrack(bool enabled) {
    _sleepTimer?.cancel();
    if (!enabled) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }
    _emit(_snapshot.copyWith(
      clearSleepTimer: true,
      sleepAtEndOfTrack: true,
    ));
  }

  @override
  Future<void> stop() async {
    await _saveCurrentProgress();
    await _player.stop();
    await super.stop();
  }

  Future<void> disposeHandler() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    _cast?.stateNotifier.removeListener(_onCastStateChanged);
    _persistTimer?.cancel();
    _sleepTimer?.cancel();
    await _player.dispose();
    snapshotNotifier.dispose();
    positionNotifier.dispose();
  }
}
