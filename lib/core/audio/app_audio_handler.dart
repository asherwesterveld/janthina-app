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
import 'cast_audio_engine.dart';
import 'local_audio_engine.dart';
import 'playback_engine.dart';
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
    this.completedLongFormTrack,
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
  final AudioTrack? completedLongFormTrack;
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
    AudioTrack? completedLongFormTrack,
    bool clearCompletedLongForm = false,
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
      completedLongFormTrack: clearCompletedLongForm
          ? null
          : (completedLongFormTrack ?? this.completedLongFormTrack),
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
    _localEngine = LocalAudioEngine(
      streamResolver: _streamResolver,
      mediaItemMapper: _toMediaItem,
    );
    _castEngine = _cast != null ? CastAudioEngine(_cast) : null;
    unawaited(_init());
  }

  final AppStorage _storage;
  final JellyfinClient _jellyfin;
  final StreamResolver _streamResolver;
  final DownloadManager? _downloads;
  final CastManager? _cast;
  final LibraryDb? _libraryDb;

  late final LocalAudioEngine _localEngine;
  late final CastAudioEngine? _castEngine;
  final QueueController _queueCtrl = QueueController();

  bool get _isCasting => _castEngine?.isActive ?? false;
  PlaybackEngine get _engine => _isCasting ? _castEngine! : _localEngine;

  /// Optional callback invoked when a music queue reaches its final track
  /// (with repeat off & no sleep timer) to append radio autoplay tracks.
  Future<List<AudioTrack>> Function(AudioTrack seed)? onFetchAutoplayRadio;
  void Function(AudioTrack track)? onRadioCompletion;
  String? _autoplayFetchedForTrackId;
  bool _isFetchingAutoplay = false;
  bool _isJumpingIndex = false;

  /// Suppresses local player events while handing off to Cast (replaces fixed
  /// timer). Cleared when Cast connects, fails connecting, or user plays locally.
  bool _localSuppressedForCast = false;
  bool _wasCasting = false;
  Duration _lastCastBroadcastPos = Duration.zero;

  final ValueNotifier<PlaybackSnapshot> snapshotNotifier =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier<Duration>(Duration.zero);
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  AppSettings get _settings => _storage.loadSettings();

  PlaybackSnapshot get snapshot => _snapshot;
  Duration get currentPosition => positionNotifier.value;

  final Map<String, Duration> _resumeCache = {};
  String? _activeReportedTrackId;
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _disposed = false;
  Timer? _persistTimer;
  Timer? _sleepTimer;
  DateTime? _pausedAt;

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

  void refreshReplayGain() {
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
      if (_disposed) return;
      _subs.add(
        _libraryDb.watchAllResumePositions().listen((positions) {
          _resumeCache
            ..clear()
            ..addAll(positions);
        }),
      );
    }

    _restoreLastSession();

    final session = await AudioSession.instance;
    if (_disposed) return;
    await session.configure(const AudioSessionConfiguration.music());
    if (_disposed) return;

    _subs.add(_localEngine.playbackEventStream.listen(_broadcastPlaybackState));

    _subs.add(_localEngine.currentIndexStream.listen(_syncLocalTrackIndex));
    _subs.add(
      _localEngine.sequenceStateStream.listen(
        (seq) => _syncLocalTrackIndex(seq?.currentIndex),
      ),
    );

    _subs.add(
      _localEngine.playerStateStream.listen((playerState) {
        if (_isCasting || _localSuppressedForCast) return;
        final buffering = playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering;
        _emit(_snapshot.copyWith(
          isPlaying: playerState.playing,
          isBuffering: buffering,
        ));
        _broadcastPlaybackState(_localEngine.playbackEvent);
        if (playerState.processingState == ProcessingState.completed) {
          unawaited(_handleTrackCompleted());
        }
      }),
    );

    _subs.add(
      _localEngine.positionStream.listen((pos) {
        if (_isCasting || _localSuppressedForCast) return;
        positionNotifier.value = pos;
      }),
    );

    _subs.add(
      _localEngine.durationStream.listen((dur) {
        if (_isCasting || _localSuppressedForCast) return;
        if (dur != null && dur > Duration.zero) {
          _emit(_snapshot.copyWith(duration: dur));
        }
      }),
    );

    _cast?.stateNotifier.addListener(_onCastStateChanged);
    _cast?.onTrackFinished = () {
      if (_isCasting) {
        final finished = _snapshot.currentTrack;
        if (finished != null) onRadioCompletion?.call(finished);
        if (_snapshot.sleepAtEndOfTrack) {
          unawaited(pause());
          _emit(_snapshot.copyWith(clearSleepTimer: true));
          return;
        }
        if (_snapshot.repeatMode == LoopMode.one) {
          unawaited(seek(Duration.zero).then((_) => play()));
        } else {
          unawaited(skipToNext());
        }
      }
    };
    _cast?.onAdoptedRemoteMedia = _adoptCastSession;
    _cast?.onSpeakerIdle = () {
      if (!_isCasting) return;
      final q = _snapshot.queue;
      final idx = _snapshot.currentIndex;
      if (q.isEmpty || idx < 0 || idx >= q.length) return;
      unawaited(
        _cast.loadQueue(
          q,
          startIndex: idx,
          position: positionNotifier.value,
        ),
      );
    };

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

  void _onCastStateChanged() {
    final cs = _cast?.state;
    if (cs == null) return;

    if (!cs.isConnected) {
      if (!cs.isConnecting) {
        _localSuppressedForCast = false;
      }
      if (_wasCasting) {
        _wasCasting = false;
        final handoffQueue = _snapshot.queue;
        final handoffIdx = _snapshot.currentIndex;
        final handoffPos = positionNotifier.value;
        _emit(_snapshot.copyWith(
          isPlaying: false,
          isBuffering: false,
          position: handoffPos,
        ));
        if (handoffQueue.isNotEmpty &&
            handoffIdx >= 0 &&
            handoffIdx < handoffQueue.length) {
          unawaited(_handoffCastToLocal(handoffQueue, handoffIdx, handoffPos));
        }
      }
      return;
    }

    final justConnected = !_wasCasting;
    _wasCasting = true;
    _localSuppressedForCast = false;

    if (justConnected) {
      unawaited(_localEngine.stop());
    }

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

    final trackChanged = syncedTrack?.id != _snapshot.currentTrack?.id;
    final nextDur = cs.duration > Duration.zero ? cs.duration : _snapshot.duration;
    final nextPos = (cs.position == Duration.zero &&
            positionNotifier.value > Duration.zero &&
            !trackChanged)
        ? positionNotifier.value
        : cs.position;
    positionNotifier.value = nextPos;
    final stateChanged = trackChanged ||
        syncedIdx != _snapshot.currentIndex ||
        cs.isPlaying != _snapshot.isPlaying ||
        nextDur != _snapshot.duration ||
        _snapshot.isBuffering;
    final posDrifted =
        (nextPos - _lastCastBroadcastPos).abs() > const Duration(seconds: 2);
    if (justConnected || stateChanged || posDrifted) {
      if (trackChanged && syncedTrack != null) {
        if (cs.currentTrackId != null) {
          _queueCtrl.syncIndexByTrackId(cs.currentTrackId!);
        }
        mediaItem.add(_toMediaItem(syncedTrack));
      }
      _emit(_snapshot.copyWith(
        currentIndex: syncedIdx,
        currentTrack: syncedTrack,
        isPlaying: cs.isPlaying,
        isBuffering: false,
        position: nextPos,
        duration: nextDur,
      ));
      _lastCastBroadcastPos = nextPos;
      _broadcastCastPlaybackState(cs);
      if (trackChanged) {
        if (_snapshot.sleepAtEndOfTrack && !justConnected) {
          unawaited(pause());
          _emit(_snapshot.copyWith(clearSleepTimer: true));
        }
        _maybePrefetchAutoplayRadio();
      }
    }
  }

  void _broadcastCastPlaybackState(CastState cs) {
    final isLongForm = _snapshot.currentTrack?.kind.isLongForm ?? false;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (isLongForm) MediaControl.rewind else MediaControl.skipToPrevious,
          if (cs.isPlaying) MediaControl.pause else MediaControl.play,
          if (isLongForm) MediaControl.fastForward else MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.stop,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: cs.isPlaying,
        updatePosition: positionNotifier.value,
        bufferedPosition: cs.duration,
        speed: cs.isPlaying ? 1.0 : 0.0,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );
  }

  Future<void> _handoffCastToLocal(
    List<AudioTrack> tracks,
    int index,
    Duration position,
  ) async {
    try {
      await _localEngine.loadQueue(
        tracks,
        initialIndex: index,
        initialPosition: position,
        speed: _snapshot.speed,
        loopMode: _snapshot.repeatMode,
        autoPlay: false,
      );
      if (_isCasting) return;
      final track = tracks[index];
      if (_disposed) return;
      positionNotifier.value = position;
      queue.add(tracks.map(_toMediaItem).toList());
      mediaItem.add(_toMediaItem(track));
      _broadcastPlaybackState(_localEngine.playbackEvent);
    } catch (_) {}
  }

  Future<void> stopLocalForCast() async {
    _localSuppressedForCast = true;
    await _saveCurrentProgress();
    await _localEngine.stop();
  }

  void _emit(PlaybackSnapshot next) {
    _publish(next);
  }

  /// Single snapshot publisher keeping queue, index, track, shuffle, and
  /// repeat mode synchronized with [_queueCtrl] when active.
  void _publish(PlaybackSnapshot next) {
    if (_disposed) return;
    final synced = _queueCtrl.isEmpty
        ? next
        : next.copyWith(
            queue: _queueCtrl.queue,
            currentIndex: _queueCtrl.currentIndex,
            currentTrack: _queueCtrl.currentTrack,
            shuffleEnabled: _queueCtrl.shuffleEnabled,
            repeatMode: _queueCtrl.repeatMode,
          );
    _snapshot = synced;
    snapshotNotifier.value = synced;
  }

  Future<void> _applyReplayGain(AudioTrack track) async {
    if (_isCasting ||
        !_settings.replayGainEnabled ||
        track.normalizationGain == null) {
      await _localEngine.setVolume(1.0);
      return;
    }
    final db = track.normalizationGain!.clamp(-18.0, 6.0);
    final linear = math.pow(10.0, db / 20.0).toDouble().clamp(0.25, 1.0);
    await _localEngine.setVolume(linear);
  }

  static bool isLongFormNearEnd(Duration position, Duration duration) {
    if (duration <= Duration.zero) return false;
    final remaining = duration - position;
    return position.inMilliseconds >= (duration.inMilliseconds * 0.95).round() ||
        remaining <= const Duration(seconds: 30);
  }

  bool _syncingLocalIndex = false;

  void _syncLocalTrackIndex(int? idx) {
    if (_syncingLocalIndex ||
        _isJumpingIndex ||
        _isCasting ||
        _localSuppressedForCast ||
        idx == null ||
        _localEngine.isLoadingSource) {
      return;
    }

    final tagId = _localEngine.currentSourceTagId;
    int resolvedIdx;
    if (tagId != null) {
      if (idx >= 0 &&
          idx < _snapshot.queue.length &&
          _snapshot.queue[idx].id == tagId) {
        resolvedIdx = idx;
      } else {
        resolvedIdx = _snapshot.queue.indexWhere((t) => t.id == tagId);
        if (resolvedIdx < 0) return;
      }
    } else {
      if (idx < 0 || idx >= _snapshot.queue.length) return;
      resolvedIdx = idx;
    }

    final prevTrack = _snapshot.currentTrack;
    final track = _snapshot.queue[resolvedIdx];
    if (resolvedIdx == _snapshot.currentIndex && prevTrack?.id == track.id) {
      return;
    }

    _syncingLocalIndex = true;
    try {
      // Mark completed long-form episode only if near end; otherwise save progress.
      if (prevTrack != null && prevTrack.kind.isLongForm) {
        final prevPos = positionNotifier.value;
        final prevDur = _snapshot.duration > Duration.zero
            ? _snapshot.duration
            : prevTrack.duration;
        if (isLongFormNearEnd(prevPos, prevDur)) {
          unawaited(_saveResumePos(prevTrack.id, Duration.zero));
          if (prevTrack.kind == MediaKind.podcast) {
            unawaited(_libraryDb?.setEpisodePlayed(prevTrack.id, true));
            if (_settings.autoDeletePlayedPodcasts) {
              unawaited(_downloads?.deleteDownload(prevTrack.id));
            }
          }
        } else if (prevPos > Duration.zero) {
          unawaited(_saveResumePos(prevTrack.id, prevPos));
        }
      }

      if (_snapshot.sleepAtEndOfTrack) {
        unawaited(_localEngine.pause());
        _emit(_snapshot.copyWith(clearSleepTimer: true));
      }

      _queueCtrl.jumpTo(resolvedIdx);
      mediaItem.add(_toMediaItem(track));
      unawaited(_applyReplayGain(track));
      _reportStartIfJellyfin(track, Duration.zero);
      _emit(_snapshot.copyWith(
        currentIndex: resolvedIdx,
        currentTrack: track,
        duration: track.duration,
      ));
      _broadcastPlaybackState(_localEngine.playbackEvent);
      _maybePrefetchAutoplayRadio();
    } finally {
      _syncingLocalIndex = false;
    }
  }

  void _broadcastPlaybackState(PlaybackEvent event) {
    if (_isCasting || _localSuppressedForCast) return;
    if (!_syncingLocalIndex) {
      _syncLocalTrackIndex(_localEngine.currentIndex);
    }
    final playing = _localEngine.isPlaying;
    final isLongForm = _snapshot.currentTrack?.kind.isLongForm ?? false;

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (isLongForm) MediaControl.rewind else MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          if (isLongForm) MediaControl.fastForward else MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
          MediaAction.stop,
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (_localEngine.processingState) {
          ProcessingState.idle => _localEngine.isLoadingSource
              ? AudioProcessingState.buffering
              : AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: playing,
        updatePosition: _localEngine.position,
        bufferedPosition: _localEngine.bufferedPosition,
        speed: _localEngine.speed,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );
    if (_localEngine.processingState == ProcessingState.ready) {
      unawaited(_cast?.syncMediaRouterSession());
    }
  }

  Duration _resolveResumePosition(AudioTrack track) {
    if (!track.kind.isLongForm) return Duration.zero;
    final localSaved = getSavedResumePosition(track.id);
    if (localSaved > Duration.zero) return localSaved;
    return track.resumePosition;
  }

  bool _isBlockedByOfflineMode(AudioTrack track) {
    return !_isCasting &&
        _settings.offlineMode &&
        _downloads?.getLocalPath(track.id) == null;
  }

  void dismissCompletedLongFormSuggestion() {
    if (_snapshot.completedLongFormTrack != null) {
      _emit(_snapshot.copyWith(clearCompletedLongForm: true));
    }
  }

  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool suppressAutoplayPrefetch = false,
  }) async {
    if (tracks.isEmpty) return;
    _localSuppressedForCast = false;
    await _saveCurrentProgress();
    if (_disposed) return;

    var effectiveTracks = tracks;
    var effectiveInitialIndex = initialIndex.clamp(0, tracks.length - 1);
    if (effectiveTracks[effectiveInitialIndex].kind.isLongForm) {
      effectiveTracks = [effectiveTracks[effectiveInitialIndex]];
      effectiveInitialIndex = 0;
    }
    if (!_isCasting && _settings.offlineMode) {
      final requestedId = tracks[effectiveInitialIndex].id;
      final downloaded = [
        for (final t in tracks)
          if (_downloads?.getLocalPath(t.id) != null) t,
      ];
      if (downloaded.isEmpty) {
        await _localEngine.stop();
        _emit(_snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          lastError: 'Offline mode is on — no downloaded tracks in this queue',
        ));
        return;
      }
      final mappedIdx = downloaded.indexWhere((t) => t.id == requestedId);
      effectiveTracks = downloaded;
      effectiveInitialIndex = mappedIdx >= 0 ? mappedIdx : 0;
    }

    _queueCtrl.setQueue(effectiveTracks, initialIndex: effectiveInitialIndex);
    final safeIndex = _queueCtrl.currentIndex;
    final updatedQueue = _queueCtrl.queue;
    final firstTrack = _queueCtrl.currentTrack!;
    final resumeAt = _resolveResumePosition(firstTrack);
    final speed = _storage.getSpeed(firstTrack.kind);

    queue.add(updatedQueue.map(_toMediaItem).toList());
    mediaItem.add(_toMediaItem(firstTrack));

    if (_isBlockedByOfflineMode(firstTrack)) {
      await _localEngine.stop();
      _emit(_snapshot.copyWith(
        queue: updatedQueue,
        currentIndex: safeIndex,
        currentTrack: firstTrack,
        isBuffering: false,
        isPlaying: false,
        shuffleEnabled: false,
        lastError: 'Offline mode is on — "${firstTrack.title}" is not downloaded',
      ));
      return;
    }

    _emit(_snapshot.copyWith(
      queue: updatedQueue,
      currentIndex: safeIndex,
      currentTrack: firstTrack,
      position: resumeAt,
      duration: firstTrack.duration,
      speed: speed,
      shuffleEnabled: false,
      isBuffering: !_isCasting,
      clearCompletedLongForm: true,
      clearError: true,
    ));
    _persistLastPlaybackState(positionOverride: resumeAt);

    try {
      await _engine.loadQueue(
        updatedQueue,
        initialIndex: safeIndex,
        initialPosition: resumeAt,
        speed: speed,
        loopMode: _snapshot.repeatMode,
      );
      _reportStartIfJellyfin(firstTrack, resumeAt);
      await _applyReplayGain(firstTrack);
      _autoplayFetchedForTrackId = null;
      if (!suppressAutoplayPrefetch) {
        _maybePrefetchAutoplayRadio();
      }
    } catch (err) {
      await _localEngine.stop();
      _emit(_snapshot.copyWith(
        isBuffering: false,
        isPlaying: false,
        lastError: 'Playback failed: $err',
      ));
    }
  }

  Future<void> playSingle(
    AudioTrack track, {
    bool suppressAutoplayPrefetch = false,
  }) =>
      playQueue([track], suppressAutoplayPrefetch: suppressAutoplayPrefetch);

  Future<void> enqueueNext(AudioTrack track) async {
    if (track.kind.isLongForm ||
        (_snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    final insertAt = _queueCtrl.enqueueNext(track);
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    _persistLastPlaybackState();
    await _engine.insertTrack(insertAt, track);
  }

  Future<void> enqueueLast(AudioTrack track) async {
    if (track.kind.isLongForm ||
        (_snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    _queueCtrl.enqueueLast(track);
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    _persistLastPlaybackState();
    await _engine.appendTrack(track);
  }

  Future<void> enqueueAllLast(List<AudioTrack> tracks) async {
    final musicTracks = tracks.where((t) => !t.kind.isLongForm).toList();
    if (musicTracks.isEmpty ||
        (_snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    if (_queueCtrl.isEmpty) {
      await playQueue(musicTracks);
      return;
    }
    final existingIds = _queueCtrl.queue.map((t) => t.id).toSet();
    final unique = <AudioTrack>[];
    for (final t in musicTracks) {
      if (existingIds.add(t.id)) {
        unique.add(t);
      }
    }
    if (unique.isEmpty) return;

    for (final t in unique) {
      _queueCtrl.enqueueLast(t);
    }
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    _persistLastPlaybackState();

    for (final t in unique) {
      await _engine.appendTrack(t);
    }
    unawaited(_engine.setLoopMode(_snapshot.repeatMode));
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    if (!_queueCtrl.reorder(oldIndex, newIndex)) return;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: _queueCtrl.currentIndex,
    ));
    _persistLastPlaybackState();
    await _engine.moveTrack(oldIndex, newIndex);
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
    _persistLastPlaybackState();

    if (res.removedCurrent) {
      await _engine.removeTrackAt(index);
      await _engine.jumpToIndex(
        res.newIndex,
        position: _resolveResumePosition(nextTrack),
        track: nextTrack,
        fullQueue: nextQueue,
        forceReload: true,
        speed: _snapshot.speed,
        loopMode: _snapshot.repeatMode,
      );
      return;
    }

    await _engine.removeTrackAt(index);
  }

  Future<void> clearQueueKeepCurrent() async {
    final cur = _queueCtrl.currentIndex;
    if (cur < 0 || _queueCtrl.queue.length <= 1) return;
    if (_isCasting && _cast != null) {
      final current = _queueCtrl.currentTrack!;
      _queueCtrl.setQueue([current]);
      final nextQueue = _queueCtrl.queue;
      queue.add(nextQueue.map(_toMediaItem).toList());
      _emit(_snapshot.copyWith(
        queue: nextQueue,
        currentIndex: 0,
        currentTrack: current,
      ));
      await _cast.replaceUpcoming(current, const []);
      return;
    }
    for (var i = _queueCtrl.queue.length - 1; i >= 0; i--) {
      if (i != _queueCtrl.currentIndex) {
        await removeFromQueue(i);
      }
    }
  }

  Future<void> replaceUpcomingQueue(List<AudioTrack> upcoming) async {
    final current = _queueCtrl.currentTrack;
    final seen = <String>{if (current != null) current.id};
    final deduped = <AudioTrack>[];
    for (final t in upcoming) {
      if (seen.add(t.id)) {
        deduped.add(t);
      }
    }
    if (_isCasting && _cast != null && current != null) {
      _queueCtrl.setQueue([current, ...deduped]);
      final nextQueue = _queueCtrl.queue;
      queue.add(nextQueue.map(_toMediaItem).toList());
      _emit(_snapshot.copyWith(
        queue: nextQueue,
        currentIndex: 0,
        currentTrack: current,
      ));
      await _cast.replaceUpcoming(current, deduped);
      unawaited(_engine.setLoopMode(_snapshot.repeatMode));
      return;
    }
    await clearQueueKeepCurrent();
    if (deduped.isNotEmpty) {
      await enqueueAllLast(deduped);
    }
    unawaited(_engine.setLoopMode(_snapshot.repeatMode));
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _snapshot.queue.length) return;
    await _saveCurrentProgress();
    final track = _snapshot.queue[index];
    final resumeAt = _resolveResumePosition(track);

    if (_isBlockedByOfflineMode(track)) {
      var fallbackIdx = -1;
      for (var offset = 1; offset < _snapshot.queue.length; offset++) {
        final candIdx = (index + offset) % _snapshot.queue.length;
        if (!_isBlockedByOfflineMode(_snapshot.queue[candIdx])) {
          fallbackIdx = candIdx;
          break;
        }
      }
      if (fallbackIdx >= 0) {
        await jumpToQueueIndex(fallbackIdx);
        return;
      }
      await _localEngine.stop();
      _emit(_snapshot.copyWith(
        currentIndex: index,
        currentTrack: track,
        isBuffering: false,
        isPlaying: false,
        lastError: 'Offline mode is on — "${track.title}" is not downloaded',
      ));
      return;
    }

    _queueCtrl.jumpTo(index);
    mediaItem.add(_toMediaItem(track));
    _emit(_snapshot.copyWith(
      currentIndex: index,
      currentTrack: track,
      position: resumeAt,
      duration: track.duration,
      isBuffering: !_isCasting,
      clearError: true,
    ));

    _isJumpingIndex = true;
    try {
      await _engine.jumpToIndex(
        index,
        position: resumeAt,
        track: track,
        fullQueue: _snapshot.queue,
      );
    } finally {
      _isJumpingIndex = false;
    }
    _reportStartIfJellyfin(track, resumeAt);
    await _applyReplayGain(track);
    _maybePrefetchAutoplayRadio();
  }

  void _maybePrefetchAutoplayRadio() {
    final fetcher = onFetchAutoplayRadio;
    final current = _snapshot.currentTrack;
    if (_isFetchingAutoplay ||
        fetcher == null ||
        current == null ||
        _snapshot.repeatMode != LoopMode.off ||
        _snapshot.sleepAtEndOfTrack ||
        _snapshot.queue.isEmpty ||
        _snapshot.currentIndex != _snapshot.queue.length - 1 ||
        current.kind != MediaKind.music ||
        current.isUnowned ||
        _autoplayFetchedForTrackId == current.id) {
      return;
    }

    _autoplayFetchedForTrackId = current.id;
    _isFetchingAutoplay = true;
    unawaited(() async {
      try {
        final fetched = await fetcher(current);
        if (_disposed) return;
        final existingIds = _snapshot.queue.map((t) => t.id).toSet();
        final fresh = [
          for (final t in fetched)
            if (existingIds.add(t.id)) t,
        ];
        if (fresh.isEmpty) return;
        if (_snapshot.currentTrack?.id == current.id) {
          await enqueueAllLast(fresh);
        }
      } catch (e) {
        debugPrint('Autoplay radio prefetch failed: $e');
      } finally {
        _isFetchingAutoplay = false;
      }
    }());
  }

  Future<void> _handleTrackCompleted() async {
    final current = _snapshot.currentTrack;
    if (current != null) onRadioCompletion?.call(current);
    if (current != null && current.kind.isLongForm) {
      await _saveResumePos(current.id, Duration.zero);
      if (current.kind == MediaKind.podcast) {
        await _libraryDb?.setEpisodePlayed(current.id, true);
        if (_settings.autoDeletePlayedPodcasts) {
          unawaited(_downloads?.deleteDownload(current.id));
        }
      }
      _emit(_snapshot.copyWith(
        completedLongFormTrack: current,
        clearSleepTimer: _snapshot.sleepAtEndOfTrack,
      ));
      return;
    }

    if (_snapshot.sleepAtEndOfTrack) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }

    if (_snapshot.repeatMode == LoopMode.one) {
      await _engine.seek(Duration.zero);
      unawaited(_engine.play());
      return;
    }

    if (_snapshot.currentIndex + 1 < _snapshot.queue.length) {
      await jumpToQueueIndex(_snapshot.currentIndex + 1);
    } else if (_snapshot.repeatMode == LoopMode.all &&
        _snapshot.queue.isNotEmpty) {
      await jumpToQueueIndex(0);
    } else if (current != null &&
        current.kind == MediaKind.music &&
        !current.isUnowned &&
        onFetchAutoplayRadio != null) {
      try {
        final fetched = await onFetchAutoplayRadio!(current);
        if (_disposed || _snapshot.currentTrack?.id != current.id) return;
        if (_snapshot.currentIndex + 1 < _snapshot.queue.length) {
          await jumpToQueueIndex(_snapshot.currentIndex + 1);
          return;
        }
        final existingIds = _snapshot.queue.map((t) => t.id).toSet();
        final fresh = [
          for (final t in fetched)
            if (!existingIds.contains(t.id)) t,
        ];
        if (fresh.isNotEmpty) {
          final nextIdx = _snapshot.queue.length;
          await enqueueAllLast(fresh);
          await jumpToQueueIndex(nextIdx);
        }
      } catch (_) {}
    }
  }

  void _reportStartIfJellyfin(AudioTrack track, Duration position) {
    if (!_jellyfin.isAuthenticated ||
        track.source != MediaSource.jellyfin ||
        track.kind == MediaKind.podcast) {
      return;
    }
    if (_activeReportedTrackId != null && _activeReportedTrackId != track.id) {
      unawaited(
        _jellyfin.reportPlaybackStopped(
          itemId: _activeReportedTrackId!,
          position: _engine.position,
        ),
      );
    }
    _activeReportedTrackId = track.id;
    unawaited(
      _jellyfin.reportPlaybackStart(itemId: track.id, position: position),
    );
  }

  void _restoreLastSession() {
    if (_snapshot.currentTrack != null || !_queueCtrl.isEmpty) return;
    final saved = _storage.loadLastPlaybackState();
    if (saved == null || saved.queue.isEmpty) return;
    final current = saved.queue[saved.currentIndex];
    final safeQueue = current.kind.isLongForm ? [current] : saved.queue;
    final safeIdx = current.kind.isLongForm ? 0 : saved.currentIndex;
    _queueCtrl.setQueue(safeQueue, initialIndex: safeIdx);
    final resumePos = current.kind.isLongForm
        ? (_resumeCache[current.id] ?? saved.position)
        : saved.position;
    final speed = _storage.getSpeed(current.kind);
    positionNotifier.value = resumePos;
    queue.add(safeQueue.map(_toMediaItem).toList());
    mediaItem.add(_toMediaItem(current));
    _emit(_snapshot.copyWith(
      queue: safeQueue,
      currentIndex: safeIdx,
      currentTrack: current,
      position: resumePos,
      duration: current.duration,
      speed: speed,
      isPlaying: false,
      isBuffering: false,
    ));
  }

  void _persistLastPlaybackState({Duration? positionOverride}) {
    if (_disposed) return;
    final q = _snapshot.queue;
    final idx = _snapshot.currentIndex;
    if (q.isEmpty || idx < 0 || idx >= q.length) return;
    final pos = positionOverride ?? positionNotifier.value;
    unawaited(
      _storage.saveLastPlaybackState(
        queue: q,
        currentIndex: idx,
        positionMs: pos.inMilliseconds,
      ),
    );
  }

  Future<void> _saveCurrentProgress({bool force = false}) async {
    final track = _snapshot.currentTrack;
    if (track == null) return;
    final pos = _engine.position;
    final isPaused = !_engine.isPlaying;

    if (track.kind.isLongForm && pos.inSeconds > 2) {
      await _saveResumePos(track.id, pos);
    }
    _persistLastPlaybackState(positionOverride: pos);
    if (track.source == MediaSource.jellyfin &&
        track.kind != MediaKind.podcast &&
        _jellyfin.isAuthenticated &&
        (!isPaused || force)) {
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
    if (_disposed) return;
    final track = _snapshot.currentTrack;
    if (!_isCasting &&
        _localEngine.processingState == ProcessingState.idle &&
        _snapshot.queue.isNotEmpty &&
        _snapshot.currentIndex >= 0 &&
        _snapshot.currentIndex < _snapshot.queue.length) {
      await _localEngine.loadQueue(
        _snapshot.queue,
        initialIndex: _snapshot.currentIndex,
        initialPosition: positionNotifier.value,
        speed: _snapshot.speed,
        loopMode: _snapshot.repeatMode,
      );
      return;
    }
    if (!_isCasting &&
        track != null &&
        track.kind.isLongForm &&
        _pausedAt != null &&
        _settings.autoRewindSeconds > 0 &&
        DateTime.now().difference(_pausedAt!).inSeconds >= 60) {
      await skipBy(Duration(seconds: -_settings.autoRewindSeconds));
    }
    _pausedAt = null;
    await _engine.play();
    if (_isCasting) {
      _emit(_snapshot.copyWith(isPlaying: true));
    }
  }

  @override
  Future<void> pause() async {
    _pausedAt = DateTime.now();
    await _engine.pause();
    if (_isCasting) {
      _emit(_snapshot.copyWith(isPlaying: false));
    } else {
      unawaited(_saveCurrentProgress(force: true));
    }
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    switch (button) {
      case MediaButton.media:
        if (_engine.isPlaying) {
          await pause();
        } else {
          await play();
        }
        break;
      case MediaButton.next:
        await skipToNext();
        break;
      case MediaButton.previous:
        await skipToPrevious();
        break;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    positionNotifier.value = position;
    if (!_isCasting && _localEngine.processingState == ProcessingState.idle) {
      _persistLastPlaybackState(positionOverride: position);
      return;
    }
    await _engine.seek(position);
    if (_isCasting && _cast != null) {
      _emit(_snapshot.copyWith(position: position));
      _lastCastBroadcastPos = position;
      _broadcastCastPlaybackState(_cast.state);
    }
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

    if (!_isCasting && _localEngine.hasNext) {
      await _localEngine.seekToNext();
      unawaited(_localEngine.play());
      return;
    }
    await jumpToQueueIndex(targetIdx);
  }

  @override
  Future<void> skipToPrevious() async {
    if (_snapshot.queue.isEmpty) return;
    if (!_isCasting && _localEngine.position.inSeconds > 4) {
      await _localEngine.seek(Duration.zero);
      unawaited(_localEngine.play());
      return;
    }
    await _saveCurrentProgress();
    final prev = _snapshot.currentIndex - 1;
    final targetIdx = prev >= 0 ? prev : 0;

    if (!_isCasting && _localEngine.hasPrevious) {
      await _localEngine.seekToPrevious();
      unawaited(_localEngine.play());
      return;
    }
    if (prev >= 0) {
      await jumpToQueueIndex(targetIdx);
    } else {
      await _engine.seek(Duration.zero);
      unawaited(_engine.play());
    }
  }

  @override
  Future<void> fastForward() => skipBy(const Duration(seconds: 30));

  @override
  Future<void> rewind() => skipBy(const Duration(seconds: -15));

  Future<void> skipBy(Duration delta) async {
    final basePos = _engine.position;
    final target = basePos + delta;
    final max = _engine.duration ?? _snapshot.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && target > max ? max : target);
    await seek(clamped);
  }

  Future<void> setPlaybackSpeed(double speed) async {
    final track = _snapshot.currentTrack;
    await _engine.setSpeed(speed);
    if (track != null) {
      await _storage.saveSpeed(track.kind, speed);
    }
    _emit(_snapshot.copyWith(speed: speed));
  }

  Future<void> toggleCurrentTrackFavorite() async {
    final track = _snapshot.currentTrack;
    if (track == null || track.kind == MediaKind.podcast) return;
    final originalTrack = track;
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
      if (_snapshot.currentTrack?.id == originalTrack.id) {
        _queueCtrl.replaceCurrentTrack(originalTrack);
        _emit(_snapshot.copyWith(
          currentTrack: originalTrack,
          queue: _queueCtrl.queue,
          lastError: 'Failed to update favorite',
        ));
      } else {
        _emit(_snapshot.copyWith(lastError: 'Failed to update favorite'));
      }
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
    if (nextQueue.isNotEmpty) {
      unawaited(
        _engine.syncQueueOrder(
          nextQueue,
          oldCurrentIndex: oldCurrentIdx,
          newCurrentIndex: nextIdx,
        ),
      );
    }
  }

  void cycleRepeatMode() {
    final next = _queueCtrl.cycleRepeatMode();
    _emit(_snapshot.copyWith(repeatMode: next));
    unawaited(_engine.setLoopMode(next));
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
    await _localEngine.stop();
    await super.stop();
  }

  Future<void> disposeHandler() async {
    if (_disposed) return;
    _persistLastPlaybackState();
    _disposed = true;
    _localEngine.detach();
    onFetchAutoplayRadio = null;
    onRadioCompletion = null;
    _cast?.stateNotifier.removeListener(_onCastStateChanged);
    _persistTimer?.cancel();
    _sleepTimer?.cancel();
    try {
      await Future.wait([
        for (final sub in _subs) sub.cancel(),
        _localEngine.stop(),
      ]);
    } finally {
      _subs.clear();
      await _localEngine.dispose();
      await _castEngine?.dispose();
    }
    snapshotNotifier.dispose();
    positionNotifier.dispose();
  }
}
