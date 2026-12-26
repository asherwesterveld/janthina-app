import 'dart:async';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:just_audio/just_audio.dart';

import '../api/stream_resolver.dart';
import '../logging/app_logger.dart';
import '../models/media_models.dart';
import 'playback_engine.dart';

/// Local playback engine backed by `just_audio`.
///
/// Uses a single unified `setAudioSources` playlist path for both music and
/// long-form content (audiobooks/podcasts) with per-item start positions.
class LocalAudioEngine implements PlaybackEngine {
  LocalAudioEngine({
    required this.streamResolver,
    required this.mediaItemMapper,
    AudioPlayer? player,
    this.offlineMode,
  }) : _player = player ?? AudioPlayer() {
    _stateSubs = [
      _player.playerStateStream.listen((_) => _emitState()),
      _player.positionStream.listen((_) => _emitState()),
      _player.durationStream.listen((_) => _emitState()),
      _player.currentIndexStream.listen((_) => _emitState()),
    ];
  }

  final StreamResolver streamResolver;
  final bool Function()? offlineMode;
  bool get _offline => offlineMode?.call() ?? false;
  final MediaItem Function(AudioTrack) mediaItemMapper;
  final AudioPlayer _player;
  final StreamController<EngineState> _stateCtrl =
      StreamController<EngineState>.broadcast();
  late final List<StreamSubscription<dynamic>> _stateSubs;

  @override
  Stream<EngineState> get stateStream => _stateCtrl.stream;

  void _emitState() {
    if (_stateCtrl.isClosed || _isLoadingSource) return;
    final st = _player.playerState;
    _stateCtrl.add(
      EngineState(
        isPlaying: st.playing,
        isBuffering:
            st.processingState == ProcessingState.loading ||
            st.processingState == ProcessingState.buffering,
        position: _player.position,
        duration: _player.duration,
        currentIndex: _player.currentIndex,
        currentTrackId: currentSourceTagId,
        completed: st.processingState == ProcessingState.completed,
      ),
    );
  }

  int _loadGeneration = 0;
  bool _isLoadingSource = false;
  bool _loadedOffline = false;
  bool get loadedOffline => _loadedOffline;
  bool _detached = false;

  void detach() {
    _detached = true;
    _loadGeneration++;
  }

  @override
  bool get isActive => true;

  @override
  Duration get position => _player.position;

  @override
  Duration? get duration => _player.duration;

  @override
  bool get isPlaying => _player.playing;

  @override
  double get speed => _player.speed;

  bool get isLoadingSource => _isLoadingSource;
  int? get currentIndex => _player.currentIndex;
  PlaybackEvent get playbackEvent => _player.playbackEvent;
  ProcessingState get processingState => _player.processingState;
  Duration get bufferedPosition => _player.bufferedPosition;
  bool get hasNext => _player.hasNext;
  bool get hasPrevious => _player.hasPrevious;

  String? get currentSourceTagId {
    final tag = _player.sequenceState.currentSource?.tag;
    if (tag is MediaItem) return tag.id;
    return null;
  }

  Stream<PlaybackEvent> get playbackEventStream => _player.playbackEventStream;
  Stream<int?> get currentIndexStream =>
      _player.currentIndexStream.where((_) => !_isLoadingSource);
  Stream<SequenceState?> get sequenceStateStream =>
      _player.sequenceStateStream.where((_) => !_isLoadingSource);
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;

  Future<void> seekToNext() => _player.seekToNext();
  Future<void> seekToPrevious() => _player.seekToPrevious();

  AudioSource _buildAudioSource(AudioTrack t, {String? urlOverride}) {
    if (!_offline) _loadedOffline = false;
    final resolved = streamResolver.resolve(
      t,
      target: StreamTarget.local,
      offlineOnly: _offline,
    );
    if (_offline && (!resolved.isLocalFile || urlOverride != null)) {
      throw StateError('Offline mode requires a downloaded file');
    }
    final targetUrl = urlOverride ?? resolved.url;
    if (urlOverride == null && resolved.isLocalFile) {
      return AudioSource.file(targetUrl, tag: mediaItemMapper(t));
    }
    return AudioSource.uri(
      Uri.parse(targetUrl),
      headers: resolved.headers.isEmpty ? null : resolved.headers,
      tag: mediaItemMapper(t),
    );
  }

  @override
  Future<void> play() async {
    if (!_detached) unawaited(_player.play());
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> stop() {
    _loadGeneration++;
    _isLoadingSource = false;
    return _player.stop();
  }

  // stop() alone leaves the old playlist available to subsequent commands.
  Future<void> unload() async {
    final stopped = stop();
    final generation = _loadGeneration;
    await stopped;
    if (!_detached && generation == _loadGeneration) {
      await _player.clearAudioSources();
    }
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1.0,
    LoopMode loopMode = LoopMode.off,
    bool autoPlay = true,
  }) async {
    if (_detached || tracks.isEmpty) return;
    final generation = ++_loadGeneration;
    _isLoadingSource = true;
    final safeIndex = initialIndex.clamp(0, tracks.length - 1);
    _loadedOffline = false;
    final targetTrack = tracks[safeIndex];
    final safePos = initialPosition > const Duration(seconds: 2)
        ? initialPosition
        : Duration.zero;

    try {
      await _player.setShuffleModeEnabled(false);
      if (generation != _loadGeneration) return;
      final offline = _offline;
      final sources = tracks.map(_buildAudioSource).toList();
      await _player.setAudioSources(
        sources,
        initialIndex: safeIndex,
        initialPosition: safePos,
      );
      if (generation != _loadGeneration) return;
      await _player.setLoopMode(loopMode);
      await _player.setSpeed(speed);
      if (generation == _loadGeneration) {
        _loadedOffline = offline;
        _isLoadingSource = false;
      }
      if (autoPlay && !_detached && generation == _loadGeneration) {
        unawaited(_player.play());
      }
    } on PlayerInterruptedException {
      if (generation == _loadGeneration) {
        _isLoadingSource = false;
      }
      return;
    } catch (primaryErr) {
      if (generation != _loadGeneration) return;
      if (_offline) rethrow;
      final resolved = streamResolver.resolve(
        targetTrack,
        target: StreamTarget.local,
      );
      final fallbackUrl = resolved.fallbackUrl;
      if (fallbackUrl != null && fallbackUrl != resolved.url) {
        AppLogger.instance.log(
          'Janthina local primary load failed, trying fallback: $primaryErr',
          level: 'W',
        );
        try {
          final fallbackSources = [
            for (var i = 0; i < tracks.length; i++)
              _buildAudioSource(
                tracks[i],
                urlOverride: i == safeIndex ? fallbackUrl : null,
              ),
          ];
          await _player.setAudioSources(
            fallbackSources,
            initialIndex: safeIndex,
            initialPosition: safePos,
          );
          if (generation != _loadGeneration) return;
          await _player.setLoopMode(loopMode);
          await _player.setSpeed(speed);
          if (generation == _loadGeneration) {
            _isLoadingSource = false;
          }
          if (autoPlay && !_detached && generation == _loadGeneration) {
            unawaited(_player.play());
          }
          return;
        } on PlayerInterruptedException {
          if (generation == _loadGeneration) {
            _isLoadingSource = false;
          }
          return;
        }
      }
      rethrow;
    } finally {
      if (generation == _loadGeneration) _isLoadingSource = false;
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
    if (forceReload && fullQueue != null && fullQueue.isNotEmpty) {
      await loadQueue(
        fullQueue,
        initialIndex: index,
        initialPosition: position,
        speed: speed ?? _player.speed,
        loopMode: loopMode ?? _player.loopMode,
      );
      return;
    }
    final generation = ++_loadGeneration;
    _isLoadingSource = true;
    try {
      await _player.seek(position, index: index);
      if (!_detached && generation == _loadGeneration) {
        unawaited(_player.play());
      }
    } finally {
      if (generation == _loadGeneration) {
        _isLoadingSource = false;
      }
    }
  }

  @override
  Future<void> insertTrack(int index, AudioTrack track) async {
    try {
      await _player.insertAudioSource(index, _buildAudioSource(track));
    } catch (e) {
      AppLogger.instance.log(
        'Janthina insertTrack player sync error: $e',
        level: 'W',
      );
      rethrow;
    }
  }

  @override
  Future<void> appendTrack(AudioTrack track) async {
    try {
      await _player.addAudioSource(_buildAudioSource(track));
    } catch (e) {
      AppLogger.instance.log(
        'Janthina appendTrack player sync error: $e',
        level: 'W',
      );
      rethrow;
    }
  }

  @override
  Future<void> moveTrack(int oldIndex, int newIndex) async {
    try {
      await _player.moveAudioSource(oldIndex, newIndex);
    } catch (e) {
      AppLogger.instance.log(
        'Janthina moveTrack player sync error: $e',
        level: 'W',
      );
    }
  }

  @override
  Future<void> removeTrackAt(int index) async {
    try {
      await _player.removeAudioSourceAt(index);
    } catch (e) {
      AppLogger.instance.log(
        'Janthina removeTrackAt player sync error: $e',
        level: 'W',
      );
    }
  }

  @override
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int oldCurrentIndex,
    required int newCurrentIndex,
  }) async {
    if (_detached || tracks.isEmpty) return;
    _isLoadingSource = true;
    try {
      await _player.setShuffleModeEnabled(false);
      // Remove items after oldCurrentIndex, then before oldCurrentIndex,
      // leaving the currently playing source untouched in place.
      if (oldCurrentIndex >= 0 &&
          oldCurrentIndex + 1 < _player.audioSources.length) {
        await _player.removeAudioSourceRange(
          oldCurrentIndex + 1,
          _player.audioSources.length,
        );
      }
      if (oldCurrentIndex > 0) {
        await _player.removeAudioSourceRange(0, oldCurrentIndex);
      }
      final before = tracks.sublist(0, newCurrentIndex);
      final after = tracks.sublist(newCurrentIndex + 1);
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
      AppLogger.instance.log('Janthina queue order sync error: $e', level: 'W');
    } finally {
      _isLoadingSource = false;
    }
  }

  @override
  Future<void> dispose() async {
    for (final s in _stateSubs) {
      await s.cancel();
    }
    await _stateCtrl.close();
    await _player.dispose();
  }
}
