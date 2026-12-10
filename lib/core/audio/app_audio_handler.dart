import 'dart:async';
import 'dart:math' as math;
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../api/jellyfin_client.dart';
import '../cast/cast_manager.dart';
import '../downloads/download_manager.dart';
import '../models/app_settings.dart';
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
    this._downloads,
    this._cast,
  }) {
    _settings = _storage.loadSettings();
    _init();
  }

  static const _widgetChannel = MethodChannel('app.janthina.player/widget');

  final AppStorage _storage;
  final JellyfinClient _jellyfin;
  final DownloadManager? _downloads;
  final CastManager? _cast;

  bool get _isCasting => _cast?.state.isConnected ?? false;
  final AudioPlayer _player = AudioPlayer();

  final _stateController = StreamController<PlaybackSnapshot>.broadcast();
  final ValueNotifier<PlaybackSnapshot> snapshotNotifier =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  late AppSettings _settings;

  PlaybackSnapshot get snapshot => _snapshot;
  Stream<PlaybackSnapshot> get snapshotStream => _stateController.stream;

  Timer? _persistTimer;
  Timer? _sleepTimer;
  DateTime? _pausedAt;
  int _loadGeneration = 0;
  bool _isGaplessPlaylist = false;

  void updateSettings(AppSettings settings) {
    _settings = settings;
    final track = _snapshot.currentTrack;
    if (track != null) {
      unawaited(_applyReplayGain(track));
    }
  }

  Future<void> _init() async {
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    _player.playbackEventStream.listen(_broadcastPlaybackState);

    _player.currentIndexStream.listen((idx) {
      if (!_isGaplessPlaylist || idx == null) return;
      if (idx < 0 || idx >= _snapshot.queue.length) return;
      if (idx == _snapshot.currentIndex) return;

      // Sleep at end of track: pause cleanly at the start of the next track
      if (_snapshot.sleepAtEndOfTrack) {
        unawaited(_player.pause());
        _emit(_snapshot.copyWith(clearSleepTimer: true));
      }

      final track = _snapshot.queue[idx];
      mediaItem.add(_toMediaItem(track));
      unawaited(_applyReplayGain(track));
      _emit(_snapshot.copyWith(
        currentIndex: idx,
        currentTrack: track,
        duration: track.duration,
      ));
    });

    _player.playerStateStream.listen((playerState) {
      if (_isCasting) return;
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
      if (_isCasting) return;
      _emit(_snapshot.copyWith(position: pos));
    });

    _player.durationStream.listen((dur) {
      if (_isCasting) return;
      if (dur != null && dur > Duration.zero) {
        _emit(_snapshot.copyWith(duration: dur));
      }
    });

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
    } else {
      nextQueue = [track];
      nextIdx = 0;
      resolvedTrack = track;
    }

    queue.add(nextQueue.map(_toMediaItem).toList());
    mediaItem.add(_toMediaItem(resolvedTrack));
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: nextIdx,
      currentTrack: resolvedTrack,
      position: position,
      duration: resolvedTrack.duration > Duration.zero
          ? resolvedTrack.duration
          : _snapshot.duration,
      isPlaying: isPlaying,
      isBuffering: false,
      clearError: true,
    ));
    final device = _cast?.state.connectedDevice;
    if (device != null) {
      _syncRemoteMediaCardDevice(parseCastDeviceName(device.name).$1);
    }
  }

  bool _wasCasting = false;
  bool? _lastCastPlaying;
  String? _lastCastDeviceName;
  String? _lastCastTrackId;

  void _syncRemoteMediaCardDevice(String? deviceName) {
    unawaited(
      _widgetChannel.invokeMethod<void>('setRemoteMediaDevice', {
        'deviceName': deviceName,
      }).catchError((_) {}),
    );
  }

  void _onCastStateChanged() {
    final cs = _cast?.state;
    if (cs == null) return;

    if (!cs.isConnected) {
      if (_wasCasting) {
        _wasCasting = false;
        _lastCastPlaying = null;
        _lastCastDeviceName = null;
        androidPlaybackInfo.add(LocalAndroidPlaybackInfo());
        final track = _snapshot.currentTrack;
        if (track != null) {
          mediaItem.add(_toMediaItem(track));
        }
        _emit(_snapshot.copyWith(isPlaying: false, isBuffering: false));
        _syncRemoteMediaCardDevice(null);
      }
      return;
    }

    final friendlyName = parseCastDeviceName(cs.connectedDevice!.name).$1;
    final justConnected = !_wasCasting;
    _wasCasting = true;

    // Route Android hardware volume keys & SystemUI media card to Remote Cast volume
    const maxSteps = 20;
    androidPlaybackInfo.add(
      RemoteAndroidPlaybackInfo(
        volumeControlType: AndroidVolumeControlType.absolute,
        maxVolume: maxSteps,
        volume: (cs.volume * maxSteps).round().clamp(0, maxSteps),
      ),
    );

    if (justConnected && _snapshot.currentTrack != null) {
      mediaItem.add(_toMediaItem(_snapshot.currentTrack!));
    }

    final nextDur = cs.duration > Duration.zero ? cs.duration : _snapshot.duration;
    _emit(_snapshot.copyWith(
      isPlaying: cs.isPlaying,
      isBuffering: cs.isBuffering,
      position: cs.position,
      duration: nextDur,
    ));
    final isLongForm = _snapshot.currentTrack?.kind.isLongForm ?? false;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          if (isLongForm) MediaControl.rewind else MediaControl.skipToPrevious,
          if (cs.isPlaying) MediaControl.pause else MediaControl.play,
          if (isLongForm) MediaControl.fastForward else MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: cs.isBuffering
            ? AudioProcessingState.buffering
            : AudioProcessingState.ready,
        playing: cs.isPlaying,
        updatePosition: cs.position,
        speed: 1.0,
        queueIndex: _snapshot.currentIndex >= 0 ? _snapshot.currentIndex : null,
      ),
    );

    // Re-apply MediaStyle.setRemotePlaybackInfo whenever playback state, track, or device changes
    final curTrackId = _snapshot.currentTrack?.id;
    if (justConnected ||
        _lastCastPlaying != cs.isPlaying ||
        _lastCastDeviceName != friendlyName ||
        _lastCastTrackId != curTrackId) {
      _lastCastPlaying = cs.isPlaying;
      _lastCastDeviceName = friendlyName;
      _lastCastTrackId = curTrackId;
      _syncRemoteMediaCardDevice(friendlyName);
    }
  }

  @override
  Future<void> androidSetRemoteVolume(int volumeIndex) async {
    if (!_isCasting) return;
    _cast!.setVolume((volumeIndex / 20.0).clamp(0.0, 1.0));
  }

  @override
  Future<void> androidAdjustRemoteVolume(
    AndroidVolumeDirection direction,
  ) async {
    final cast = _cast;
    if (cast == null || !cast.state.isConnected) return;
    final current = cast.state.volume;
    final delta = direction == AndroidVolumeDirection.raise
        ? 0.05
        : (direction == AndroidVolumeDirection.lower ? -0.05 : 0.0);
    if (delta != 0.0) {
      cast.setVolume((current + delta).clamp(0.0, 1.0));
    }
  }

  Future<void> stopLocalForCast() async {
    await _saveCurrentProgress();
    await _player.stop();
    _isGaplessPlaylist = false;
  }

  void _emit(PlaybackSnapshot next) {
    final prevTrackId = _snapshot.currentTrack?.id;
    final prevPlaying = _snapshot.isPlaying;
    _snapshot = next;
    snapshotNotifier.value = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
    if (next.currentTrack?.id != prevTrackId || next.isPlaying != prevPlaying) {
      _syncHomeWidget(next);
    }
  }

  void _syncHomeWidget(PlaybackSnapshot snap) {
    final t = snap.currentTrack;
    unawaited(
      _widgetChannel.invokeMethod<void>('updateWidget', {
        'title': t?.title ?? 'Janthina',
        'artist': t?.artist ?? 'Nothing playing',
        'artworkUrl': t?.artworkUrl ?? '',
        'isPlaying': snap.isPlaying,
        'isFavorite': t?.isFavorite ?? false,
      }).catchError((_) {}),
    );
  }

  AudioSource _buildAudioSource(AudioTrack t) {
    final localPath = _downloads?.getLocalPath(t.id);
    if (localPath != null) {
      return AudioSource.file(localPath, tag: _toMediaItem(t));
    }
    return AudioSource.uri(
      Uri.parse(t.streamUrl),
      headers: t.headers.isEmpty ? null : t.headers,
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
    final localSaved = _storage.getResumePosition(track.id);
    return localSaved > track.resumePosition
        ? localSaved
        : track.resumePosition;
  }

  Future<void> playQueue(List<AudioTrack> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    await _saveCurrentProgress();
    final safeIndex = initialIndex.clamp(0, tracks.length - 1);
    final updatedQueue = List<AudioTrack>.from(tracks);
    final firstTrack = updatedQueue[safeIndex];

    queue.add(updatedQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: updatedQueue,
      currentIndex: safeIndex,
      currentTrack: firstTrack,
      clearError: true,
    ));

    // If casting, stop local phone player and send straight to Cast device (preserving audiobook/podcast resume!)
    if (_isCasting) {
      await _player.stop();
      _isGaplessPlaylist = false;
      final resumeAt = _resolveResumePosition(firstTrack);
      mediaItem.add(_toMediaItem(firstTrack));
      _emit(_snapshot.copyWith(
        position: resumeAt,
        duration: firstTrack.duration,
        isPlaying: false,
        isBuffering: true,
      ));
      await _cast!.loadTrack(firstTrack, position: resumeAt);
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
    await playQueue([track], initialIndex: 0);
  }

  Future<void> _loadGaplessQueue(
    List<AudioTrack> tracks,
    int initialIndex,
  ) async {
    final generation = ++_loadGeneration;
    _isGaplessPlaylist = true;
    final track = tracks[initialIndex];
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
      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: Duration.zero,
      );
      if (generation != _loadGeneration) return;
      await _player.setLoopMode(_snapshot.repeatMode);
      await _player.setSpeed(1.0);
      await _applyReplayGain(track);
      unawaited(_player.play());
    } on PlayerInterruptedException {
      return;
    } catch (e) {
      if (generation != _loadGeneration) return;
      debugPrint('Janthina gapless load failed, falling back to single: $e');
      _isGaplessPlaylist = false;
      await _loadSingleIndex(initialIndex);
    }
  }

  Future<void> enqueueNext(AudioTrack track) async {
    final current = List<AudioTrack>.from(_snapshot.queue);
    if (current.isEmpty) {
      await playSingle(track);
      return;
    }
    final insertAt = (_snapshot.currentIndex + 1).clamp(0, current.length);
    current.insert(insertAt, track);
    queue.add(current.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: current));
    if (_isGaplessPlaylist) {
      try {
        await _player.insertAudioSource(
          insertAt,
          AudioSource.uri(
            Uri.parse(track.streamUrl),
            headers: track.headers.isEmpty ? null : track.headers,
            tag: _toMediaItem(track),
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> enqueueLast(AudioTrack track) async {
    final current = List<AudioTrack>.from(_snapshot.queue);
    if (current.isEmpty) {
      await playSingle(track);
      return;
    }
    current.add(track);
    queue.add(current.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: current));
    if (_isGaplessPlaylist) {
      try {
        await _player.addAudioSource(
          AudioSource.uri(
            Uri.parse(track.streamUrl),
            headers: track.headers.isEmpty ? null : track.headers,
            tag: _toMediaItem(track),
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> reorderQueue(int oldIndex, int newIndex) async {
    final list = List<AudioTrack>.from(_snapshot.queue);
    if (oldIndex < 0 || oldIndex >= list.length) return;
    if (newIndex < 0 || newIndex >= list.length || oldIndex == newIndex) return;

    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);

    var nextCurrentIdx = _snapshot.currentIndex;
    if (oldIndex == nextCurrentIdx) {
      nextCurrentIdx = newIndex;
    } else if (oldIndex < nextCurrentIdx && newIndex >= nextCurrentIdx) {
      nextCurrentIdx -= 1;
    } else if (oldIndex > nextCurrentIdx && newIndex <= nextCurrentIdx) {
      nextCurrentIdx += 1;
    }

    queue.add(list.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: list, currentIndex: nextCurrentIdx));

    if (_isGaplessPlaylist) {
      try {
        await _player.moveAudioSource(oldIndex, newIndex);
      } catch (_) {}
    }
  }

  Future<void> removeFromQueue(int index) async {
    final list = List<AudioTrack>.from(_snapshot.queue);
    if (index < 0 || index >= list.length || list.length <= 1) return;
    list.removeAt(index);

    var nextIdx = _snapshot.currentIndex;
    if (index < nextIdx) {
      nextIdx -= 1;
    } else if (index == nextIdx) {
      nextIdx = nextIdx.clamp(0, list.length - 1);
    }

    queue.add(list.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: list,
      currentIndex: nextIdx,
      currentTrack: list[nextIdx],
    ));

    if (_isGaplessPlaylist) {
      try {
        await _player.removeAudioSourceAt(index);
      } catch (_) {}
    }
  }

  Future<void> jumpToQueueIndex(int index) async {
    if (index < 0 || index >= _snapshot.queue.length) return;
    await _saveCurrentProgress();
    if (_isCasting) {
      await _player.stop();
      final track = _snapshot.queue[index];
      final resumeAt = _resolveResumePosition(track);
      mediaItem.add(_toMediaItem(track));
      _emit(_snapshot.copyWith(
        currentIndex: index,
        currentTrack: track,
        position: resumeAt,
        duration: track.duration,
        isPlaying: false,
        isBuffering: true,
      ));
      await _cast!.loadTrack(track, position: resumeAt);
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
        track,
      );
    } on PlayerInterruptedException {
      return;
    } catch (primaryErr) {
      if (generation != _loadGeneration) return;
      debugPrint('Janthina playback primary URL failed: $primaryErr');
      if (track.fallbackStreamUrl != null &&
          track.fallbackStreamUrl != track.streamUrl) {
        try {
          await _setSourceAndPlay(
            track.fallbackStreamUrl!,
            track.headers,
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
      await _storage.saveResumePosition(current.id, Duration.zero);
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
      await _storage.saveResumePosition(track.id, pos);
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
    final castDevice = _cast?.state.connectedDevice;
    final albumLabel = castDevice != null
        ? 'Casting to ${parseCastDeviceName(castDevice.name).$1}'
        : (track.album ?? track.kind.label);
    return MediaItem(
      id: track.id,
      title: track.title,
      artist: track.artist,
      album: albumLabel,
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
      final track = _snapshot.queue[targetIdx];
      mediaItem.add(_toMediaItem(track));
      _emit(_snapshot.copyWith(
        currentIndex: targetIdx,
        currentTrack: track,
        position: Duration.zero,
        duration: track.duration,
        isPlaying: true,
      ));
      await _cast!.loadTrack(track);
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
      final track = _snapshot.queue[targetIdx];
      mediaItem.add(_toMediaItem(track));
      _emit(_snapshot.copyWith(
        currentIndex: targetIdx,
        currentTrack: track,
        position: Duration.zero,
        duration: track.duration,
        isPlaying: true,
      ));
      await _cast!.loadTrack(track);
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
    final updatedQueue = List<AudioTrack>.from(_snapshot.queue);
    if (_snapshot.currentIndex >= 0 &&
        _snapshot.currentIndex < updatedQueue.length) {
      updatedQueue[_snapshot.currentIndex] = updatedTrack;
    }
    _emit(_snapshot.copyWith(
      currentTrack: updatedTrack,
      queue: updatedQueue,
    ));
    try {
      await _jellyfin.toggleFavorite(track.id, nextFav);
    } catch (e) {
      debugPrint('Failed to toggle favorite: $e');
    }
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
      if (_isGaplessPlaylist) {
        unawaited(_player.setShuffleModeEnabled(true));
      }
    } else {
      _emit(_snapshot.copyWith(shuffleEnabled: nextShuffle));
      if (_isGaplessPlaylist) {
        unawaited(_player.setShuffleModeEnabled(false));
      }
    }
  }

  void cycleRepeatMode() {
    final next = switch (_snapshot.repeatMode) {
      LoopMode.off => LoopMode.all,
      LoopMode.all => LoopMode.one,
      LoopMode.one => LoopMode.off,
    };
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
    _cast?.stateNotifier.removeListener(_onCastStateChanged);
    _persistTimer?.cancel();
    _sleepTimer?.cancel();
    await _player.dispose();
    snapshotNotifier.dispose();
    await _stateController.close();
  }
}
