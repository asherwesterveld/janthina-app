import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../api/jellyfin_client.dart';
import '../api/stream_resolver.dart';
import '../cast/cast_manager.dart';
import '../downloads/download_manager.dart';
import '../logging/app_logger.dart';
import '../lyrics/lyrics_service.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../podcasts/ad_skip_service.dart';
import '../services/offline_mutation_service.dart';
import '../storage/app_database.dart' show PodcastAdSegment;
import '../storage/app_storage.dart';
import '../storage/library_db.dart';
import 'cast_audio_engine.dart';
import 'local_audio_engine.dart';
import 'playback_engine.dart';
import 'queue_controller.dart';

part 'audio_handler_ad_skip.dart';
part 'audio_handler_cast.dart';
part 'audio_handler_progress.dart';
part 'audio_handler_queue.dart';

/// Pure helper computing remaining wall-clock listening time at [speed].
Duration effectiveRemainingDuration(
  Duration position,
  Duration duration,
  double speed,
) {
  if (duration <= position) return Duration.zero;
  final clamped = speed.clamp(0.5, 3.0);
  return Duration(
    milliseconds: ((duration - position).inMilliseconds / clamped).round(),
  );
}

class SkippedAdNotice {
  const SkippedAdNotice({
    required this.episodeId,
    required this.segmentId,
    required this.startMs,
    required this.endMs,
    required this.snippet,
  });

  final String episodeId;
  final String segmentId;
  final int startMs;
  final int endMs;
  final String snippet;
}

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
      currentTrack: clearCurrentTrack
          ? null
          : (currentTrack ?? this.currentTrack),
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
          sleepAtEndOfTrack ??
          (clearSleepTimer ? false : this.sleepAtEndOfTrack),
      completedLongFormTrack: clearCompletedLongForm
          ? null
          : (completedLongFormTrack ?? this.completedLongFormTrack),
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}

abstract class _AppAudioHandlerCore extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  _AppAudioHandlerCore(
    this._storage,
    this._jellyfin,
    this._streamResolver,
    this._downloads,
    this._cast,
    this._libraryDb, {
    LocalAudioEngine? localEngine,
    AudioPlayer? testPlayer,
  }) {
    _localEngine =
        localEngine ??
        LocalAudioEngine(
          streamResolver: _streamResolver,
          mediaItemMapper: _toMediaItem,
          player: testPlayer,
          offlineMode: () => _settings.offlineMode,
        );
    _castEngine = _cast != null ? CastAudioEngine(_cast) : null;
    if (testPlayer == null) {
      unawaited(_init(configureSession: localEngine == null));
    } else {
      _restoreLastSession();
    }
  }

  static const castNamespace = 'urn:x-cast:app.janthina.cast';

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
  Future<List<AudioTrack>> Function(String mixId)? onFetchMixTracks;
  void Function(AudioTrack track)? onRadioCompletion;
  AdSkipService? _adSkipService;
  OfflineMutationService? _offlineMutations;

  void attachOfflineMutationService(OfflineMutationService service) {
    _offlineMutations = service;
  }

  final ValueNotifier<int> explicitPlayTickNotifier = ValueNotifier<int>(0);
  final ValueNotifier<SkippedAdNotice?> skippedAdNotifier =
      ValueNotifier<SkippedAdNotice?>(null);
  final ValueNotifier<List<PodcastAdSegment>> activeAdSegmentsNotifier =
      ValueNotifier<List<PodcastAdSegment>>(const []);
  final ValueNotifier<PodcastAdSegment?> activeManualSkipAdNotifier =
      ValueNotifier<PodcastAdSegment?>(null);
  List<PodcastAdSegment> _activeAdSegments = const [];
  String? _loadedAdSegmentsEpisodeId;
  final Set<String> _autoSkippedOnceThisSession = {};
  final Set<String> _undoneSegmentIdsThisSession = {};
  int _lastAdSkipCheckMs = -1;
  Timer? _scrubConfirmTimer;

  String? _autoplayFetchedForTrackId;
  bool _isFetchingAutoplay = false;
  bool _isJumpingIndex = false;
  String? _activeMusicQueueId;

  /// Suppresses local player events while handing off to Cast (replaces fixed
  /// timer). Cleared when Cast connects, fails connecting, or user plays locally.
  bool _localSuppressedForCast = false;
  bool _wasCasting = false;
  Duration _lastCastBroadcastPos = Duration.zero;
  String? _castExpectedTrackId;
  DateTime? _castJumpGuardUntil;
  final LyricsService _lyricsService = LyricsService();
  List<Map<String, dynamic>>? _lastCastLyrics;
  String? _lastCastLyricsTrackId;
  String? _castLyricsFetchingTrackId;

  final ValueNotifier<PlaybackSnapshot> snapshotNotifier =
      ValueNotifier<PlaybackSnapshot>(const PlaybackSnapshot());
  final ValueNotifier<Duration> positionNotifier = ValueNotifier<Duration>(
    Duration.zero,
  );
  final ValueNotifier<({String trackId, Duration position})?> undoSeekNotifier =
      ValueNotifier<({String trackId, Duration position})?>(null);
  Timer? _undoSeekTimer;
  DateTime? _lastSleepExtendAt;

  /// User-initiated seek (scrub or chapter jump). For long-form media, records
  /// the prior position for 10s so accidental seeks can be undone.
  Future<void> userSeek(Duration target) async {
    final track = _snapshot.currentTrack;
    final before = currentPosition;
    if (track != null &&
        track.kind.isLongForm &&
        (target - before).abs() >= const Duration(seconds: 5)) {
      _undoSeekTimer?.cancel();
      undoSeekNotifier.value = (trackId: track.id, position: before);
      _undoSeekTimer = Timer(const Duration(seconds: 10), () {
        undoSeekNotifier.value = null;
      });
    }
    await seek(target);
  }

  Future<void> undoLastSeek() async {
    final saved = undoSeekNotifier.value;
    if (saved == null) return;
    _undoSeekTimer?.cancel();
    undoSeekNotifier.value = null;
    if (_snapshot.currentTrack?.id == saved.trackId) {
      await seek(saved.position);
    }
  }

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

  // Capture each sample before awaiting I/O. Keep writes ordered so a slow
  // tick cannot land after a seek, completion or replacement session.
  Future<void> _writes = Future<void>.value();
  int _seekGeneration = 0;
  bool _seeking = false;
  String? _finishedEntry;
  bool get _finished =>
      _finishedEntry != null &&
      _finishedEntry == _queueCtrl.currentEntry?.entryId;
  bool _syncingLocalIndex = false;

  // Cross-part hooks implemented by the mixins below.
  void _checkAdSkipAtPosition(Duration pos, {bool force = false});
  void _handlePodcastScrubOnFastForward(AudioTrack? track, int beforeMs);
  void _cancelPodcastScrub();
  void _adoptCastSession(
    AudioTrack track,
    List<AudioTrack> adoptedQueue,
    Duration position,
    bool isPlaying,
  );
  void _onCastStateChanged();
  void syncCastReceiverOverlay({List<Map<String, dynamic>>? lyrics});
  void _broadcastCastPlaybackState(CastState cs);
  void _syncLocalTrackIndex(int? idx);
  void _broadcastPlaybackState(PlaybackEvent event);
  Duration _resolveResumePosition(AudioTrack track);
  Future<void> _handleTrackCompleted();
  void _reportStartIfJellyfin(AudioTrack track, Duration position);
  void _restoreLastSession();
  void _persistLastPlaybackState({Duration? positionOverride});
  Future<void> _saveCurrentProgress({bool force = false});
  Future<void> _saveResumePos(String trackId, Duration position);
  Future<bool> _prepareOfflineQueue(int requested);
  Future<void> _skipOffline(int direction);
  void _maybePrefetchAutoplayRadio();
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
    String? queueId,
  });
  Future<void> enqueueAllLast(List<AudioTrack> tracks);
  Future<void> jumpToQueueIndex(int index);
  Future<void> toggleCurrentTrackFavorite();
  Future<void> setPlaybackSpeed(double speed);
  Future<void> skipBy(Duration delta);

  void refreshReplayGain() {
    final track = _snapshot.currentTrack;
    if (track != null) {
      unawaited(_applyReplayGain(track));
    }
  }

  Future<void> _init({required bool configureSession}) async {
    if (_libraryDb != null) {
      try {
        final saved = await _libraryDb.getAllResumePositions();
        _resumeCache.addAll(saved);
      } catch (e) {
        AppLogger.instance.log(
          'AudioHandler _init failed to load resume cache: $e',
          level: 'W',
        );
      }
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

    if (configureSession) {
      final session = await AudioSession.instance;
      if (_disposed) return;
      await session.configure(const AudioSessionConfiguration.music());
      if (_disposed) return;
    }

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
        final buffering =
            playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering;
        _emit(
          _snapshot.copyWith(
            isPlaying: playerState.playing,
            isBuffering: buffering,
          ),
        );
        _broadcastPlaybackState(_localEngine.playbackEvent);
        if (playerState.processingState == ProcessingState.completed &&
            _localEngine.processingState == ProcessingState.completed &&
            _ownsLocalSource &&
            !_finished) {
          unawaited(_handleTrackCompleted());
        }
      }),
    );

    _subs.add(
      _localEngine.positionStream.listen((pos) {
        if (_isCasting || !_canSample) return;
        positionNotifier.value = pos;
        _checkAdSkipAtPosition(pos);
      }),
    );

    _subs.add(
      _localEngine.durationStream.listen((dur) {
        if (!_ownsLocalSource) return;
        if (dur != null && dur > Duration.zero) {
          _emit(_snapshot.copyWith(duration: dur));
        }
      }),
    );

    _cast?.stateNotifier.addListener(_onCastStateChanged);
    _cast?.onTrackFinished = () {
      if (_isCasting) {
        final finished = _snapshot.currentTrack;
        if (finished == null || !_canSample) return;
        if (finished.kind.isLongForm) {
          unawaited(_handleTrackCompleted());
          return;
        }
        _seekGeneration++;
        _seeking = false;
        _finishedEntry = _queueCtrl.currentEntry?.entryId;
        final isLastInQueue =
            _snapshot.currentIndex + 1 >= _snapshot.queue.length &&
            _snapshot.repeatMode != LoopMode.all;
        if (finished.kind != MediaKind.music || isLastInQueue) {
          unawaited(
            _storage.clearContinueListening(finished.kind, finished.id),
          );
        }
        onRadioCompletion?.call(finished);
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
        _cast.loadQueue(q, startIndex: idx, position: positionNotifier.value),
      );
    };
    _cast?.onCustomMessage = (namespace, payload) {
      if (namespace != castNamespace) return;
      final type = (payload['type'] as String?) ?? '';
      switch (type) {
        case 'TOGGLE_FAVORITE':
          unawaited(toggleCurrentTrackFavorite());
        case 'SET_SPEED':
          final spd = (payload['speed'] as num?)?.toDouble();
          if (spd != null && spd.isFinite) {
            unawaited(setPlaybackSpeed(spd.clamp(0.5, 3.0)));
          }
        case 'JUMP_TO_QUEUE_ITEM':
          final itemId = payload['itemId'] as String?;
          final qIdx = (payload['queueItemId'] as num?)?.toInt();
          var target = -1;
          if (qIdx != null && qIdx >= 0 && qIdx < _snapshot.queue.length) {
            target = qIdx;
          } else if (itemId != null && itemId.isNotEmpty) {
            target = _snapshot.queue.indexWhere((t) => t.id == itemId);
          }
          if (target >= 0) {
            unawaited(jumpToQueueIndex(target));
          }
        case 'LYRICS_VISIBILITY_CHANGED':
          final show = payload['showLyrics'] as bool?;
          if (show != null && show != _settings.showLyricsOnCast) {
            unawaited(
              _storage.saveSettings(_settings.copyWith(showLyricsOnCast: show)),
            );
          }
      }
    };

    _persistTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      unawaited(_saveCurrentProgress());
    });
  }

  Set<MediaAction> _buildSystemActions({required bool isSpokenWord}) {
    if (isSpokenWord) {
      return const {
        MediaAction.play,
        MediaAction.pause,
        MediaAction.playPause,
        MediaAction.stop,
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.rewind,
        MediaAction.fastForward,
      };
    }
    return const {
      MediaAction.play,
      MediaAction.pause,
      MediaAction.playPause,
      MediaAction.skipToNext,
      MediaAction.skipToPrevious,
      MediaAction.stop,
      MediaAction.seek,
      MediaAction.seekForward,
      MediaAction.seekBackward,
    };
  }

  List<MediaControl> _buildMediaControls({
    required bool isSpokenWord,
    required bool isPlaying,
    required bool isFavorite,
    required double speed,
  }) {
    if (isSpokenWord) {
      final step = ((speed * 4).round() / 4).clamp(0.75, 2.5);
      final code = (step * 100).round().toString().padLeft(3, '0');
      final iconName =
          const {
            '075',
            '100',
            '125',
            '150',
            '175',
            '200',
            '225',
            '250',
          }.contains(code)
          ? 'drawable/ic_media_speed_$code'
          : 'drawable/ic_media_speed';
      final label = speed == speed.roundToDouble()
          ? '${speed.toStringAsFixed(1)}x'
          : '${speed.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '')}x';
      return [
        MediaControl.custom(
          androidIcon: 'drawable/ic_media_replay_10',
          label: 'Rewind 10s',
          name: 'rewind10',
        ),
        if (isPlaying) MediaControl.pause else MediaControl.play,
        MediaControl.custom(
          androidIcon: 'drawable/ic_media_forward_30',
          label: 'Forward 30s',
          name: 'forward30',
        ),
        MediaControl.custom(
          androidIcon: iconName,
          label: label,
          name: 'cycleSpeed',
        ),
      ];
    }
    return [
      MediaControl.skipToPrevious,
      if (isPlaying) MediaControl.pause else MediaControl.play,
      MediaControl.skipToNext,
      MediaControl.custom(
        androidIcon: isFavorite
            ? 'drawable/ic_media_fav_filled'
            : 'drawable/ic_media_fav_outline',
        label: isFavorite ? 'Unfavorite' : 'Favorite',
        name: 'toggleFavorite',
      ),
    ];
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
    if (_snapshot.currentTrack?.id != synced.currentTrack?.id) {
      _seekGeneration++;
      _seeking = false;
    }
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

  bool get _ownsLocalSource =>
      !_disposed &&
      !_isCasting &&
      !_localSuppressedForCast &&
      !_isJumpingIndex &&
      !_localEngine.isLoadingSource &&
      _snapshot.currentTrack != null &&
      _localEngine.currentIndex == _snapshot.currentIndex &&
      _localEngine.currentSourceTagId == _snapshot.currentTrack!.id;

  bool get _canSample {
    if (_disposed || _seeking || _finished || _snapshot.currentTrack == null) {
      return false;
    }
    if (_isCasting) {
      final state = _cast!.state;
      return !state.isConnecting &&
          state.currentTrackId == _snapshot.currentTrack!.id;
    }
    return _ownsLocalSource &&
        _localEngine.processingState == ProcessingState.ready;
  }

  void dismissCompletedLongFormSuggestion() {
    if (_snapshot.completedLongFormTrack != null) {
      _emit(_snapshot.copyWith(clearCompletedLongForm: true));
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
    if (_finished) {
      await seek(Duration.zero);
      if (_disposed || _finished || _snapshot.currentTrack != track) return;
    }
    var reloadOffline = false;
    if (!_isCasting && _settings.offlineMode && track != null) {
      final length = _snapshot.queue.length;
      if (!await _prepareOfflineQueue(_snapshot.currentIndex)) return;
      reloadOffline =
          !_localEngine.loadedOffline || length != _snapshot.queue.length;
    }
    if (!_isCasting &&
        (reloadOffline ||
            _localEngine.processingState == ProcessingState.idle) &&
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
    final wasPlaying = _engine.isPlaying;
    final entry = _queueCtrl.currentEntry?.entryId;
    _pausedAt = DateTime.now();
    await _engine.pause();
    if (_disposed || entry != _queueCtrl.currentEntry?.entryId) return;
    if (_isCasting) {
      _emit(_snapshot.copyWith(isPlaying: false));
    }
    if (wasPlaying) {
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
      case MediaButton.next:
        await skipToNext();
      case MediaButton.previous:
        await skipToPrevious();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (_disposed) return;
    final track = _snapshot.currentTrack;
    if (track == null) return;
    final entry = _queueCtrl.currentEntry?.entryId;
    final idle =
        !_isCasting && _localEngine.processingState == ProcessingState.idle;
    if (!idle && !_isCasting && !_ownsLocalSource) return;
    final request = ++_seekGeneration;
    _seeking = !idle;
    if (!idle) {
      try {
        final engine = _engine;
        if (engine is CastAudioEngine) {
          if (!await engine.seekConfirmed(position) || !_isCasting) return;
        } else {
          await engine.seek(position);
          if (_isCasting) return;
        }
      } finally {
        if (request == _seekGeneration) _seeking = false;
      }
      if (_disposed ||
          request != _seekGeneration ||
          entry != _queueCtrl.currentEntry?.entryId) {
        return;
      }
    }
    _finishedEntry = null;
    positionNotifier.value = position;
    _checkAdSkipAtPosition(position, force: true);
    _persistLastPlaybackState(positionOverride: position);
    if (track.kind.isLongForm) unawaited(_saveResumePos(track.id, position));
    _emit(_snapshot.copyWith(position: position, clearCompletedLongForm: true));
    if (_isCasting && _cast != null) {
      _lastCastBroadcastPos = position;
      _broadcastCastPlaybackState(_cast.state);
    }
  }

  @override
  Future<void> skipToNext() async {
    if (_snapshot.queue.isEmpty) return;
    final current = _snapshot.currentTrack;
    if (current != null &&
        current.kind == MediaKind.music &&
        !current.isUnowned) {
      final pos = _engine.position;
      final dur = _snapshot.duration;
      final isEarly =
          pos.inSeconds > 0 &&
          (pos.inSeconds < 30 ||
              (dur.inMilliseconds > 0 &&
                  pos.inMilliseconds < dur.inMilliseconds * 0.20));
      if (isEarly) {
        unawaited(
          _storage.queueTelemetryEvent(
            eventType: 'early_skip',
            itemId: current.id,
            payloadJson: jsonEncode({
              'elapsedSeconds': pos.inSeconds,
              'durationSeconds': dur.inSeconds,
            }),
          ),
        );
      }
    }
    await _saveCurrentProgress();
    final next = _snapshot.currentIndex + 1;
    final targetIdx = next < _snapshot.queue.length
        ? next
        : (_snapshot.repeatMode == LoopMode.all ? 0 : -1);
    if (targetIdx < 0) return;

    if (!_isCasting && _settings.offlineMode) {
      await _skipOffline(1);
      return;
    }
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
    if (!_isCasting && _settings.offlineMode) {
      if (_localEngine.position.inSeconds > 4) {
        await jumpToQueueIndex(_snapshot.currentIndex);
      } else {
        await _skipOffline(-1);
      }
      return;
    }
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
  Future<void> fastForward() async {
    final track = _snapshot.currentTrack;
    final beforeMs = currentPosition.inMilliseconds;
    await skipBy(const Duration(seconds: 30));
    _handlePodcastScrubOnFastForward(track, beforeMs);
  }

  @override
  Future<void> rewind() {
    _cancelPodcastScrub();
    return skipBy(const Duration(seconds: -10));
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    switch (name) {
      case 'rewind10':
        await rewind();
        return null;
      case 'forward30':
        await fastForward();
        return null;
      case 'toggleFavorite':
        await toggleCurrentTrackFavorite();
        return null;
      case 'cycleSpeed':
        const steps = [1.0, 1.25, 1.5, 1.75, 2.0];
        final cur = _snapshot.speed;
        final next = steps.firstWhere((s) => s > cur + 0.01, orElse: () => 1.0);
        await setPlaybackSpeed(next);
        return null;
      default:
        return super.customAction(name, extras);
    }
  }

  @override
  Future<void> stop() async {
    await _saveCurrentProgress();
    await _localEngine.stop();
    await super.stop();
  }

  // --- Android Auto MediaBrowserService browse tree & voice search ---

  static const String _aaForYou = 'aa_for_you';
  static const String _aaMixes = 'aa_mixes';
  static const String _aaPlaylists = 'aa_playlists';
  static const String _aaPodcasts = 'aa_podcasts';
  static const String _aaAudiobooks = 'aa_audiobooks';
  static const String _aaDownloads = 'aa_downloads';

  MediaItem _aaFolder(String id, String title, String subtitle) => MediaItem(
    id: id,
    title: title,
    displaySubtitle: subtitle,
    playable: false,
  );

  MediaItem _aaTrackItem(AudioTrack t, {String? idPrefix}) => MediaItem(
    id: '${idPrefix ?? 'aa_track:'}${t.id}',
    title: t.title,
    artist: t.artist,
    album: t.album,
    duration: t.duration > Duration.zero ? t.duration : null,
    artUri: (t.artworkUrl != null && t.artworkUrl!.isNotEmpty)
        ? Uri.tryParse(t.artworkUrl!)
        : null,
  );

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    if (parentMediaId == AudioService.browsableRootId) {
      return [
        _aaFolder(_aaForYou, 'For You', 'Favorites & recent music'),
        _aaFolder(_aaMixes, 'Mixes', 'Personalised & seasonal mixes'),
        _aaFolder(_aaPlaylists, 'Playlists', 'Your Jellyfin playlists'),
        _aaFolder(_aaPodcasts, 'Podcasts Inbox', 'Unplayed episodes'),
        _aaFolder(_aaAudiobooks, 'Audiobooks', 'Pick up where you left off'),
        _aaFolder(_aaDownloads, 'Downloads', 'Available offline'),
      ];
    }

    if (parentMediaId == _aaMixes) {
      final mixes = <(String, String)>[
        ('supermix', 'Supermix'),
        ('on-repeat', 'On Repeat'),
        ('forgotten-favorites', 'Forgotten Favorites'),
        ('deep-cuts', 'Deep Cuts'),
        ('discover', 'Discover'),
        ('recently-added', 'Recently Added'),
        if (_settings.isChristmasWindowActive()) ('christmas', 'Christmas Mix'),
      ];
      return mixes
          .map(
            (m) => MediaItem(
              id: 'aa_mix:${m.$1}',
              title: m.$2,
              displaySubtitle: 'Janthina Mix',
            ),
          )
          .toList();
    }

    final db = _libraryDb;
    if (db == null) return const [];

    switch (parentMediaId) {
      case _aaForYou:
        final tracks = await db.getTracks(limit: 40);
        return tracks.map(_aaTrackItem).toList();
      case _aaPlaylists:
        final playlists = await db.getPlaylists();
        return playlists
            .map(
              (p) => MediaItem(
                id: 'aa_playlist:${p.id}',
                title: p.name,
                displaySubtitle: '${p.trackCount} tracks',
                artUri: (p.artworkUrl != null && p.artworkUrl!.isNotEmpty)
                    ? Uri.tryParse(p.artworkUrl!)
                    : null,
              ),
            )
            .toList();
      case _aaPodcasts:
        final states = await db.getEpisodeStates();
        final episodes = await db.getAllCachedPodcastEpisodes();
        final inbox =
            episodes.where((e) => states[e.id]?.played != true).toList()..sort(
              (a, b) => (b.publishedAt ?? DateTime(2000)).compareTo(
                a.publishedAt ?? DateTime(2000),
              ),
            );
        return inbox
            .take(50)
            .map((e) => _aaTrackItem(e, idPrefix: 'aa_podcast:'))
            .toList();
      case _aaAudiobooks:
        final books = await db.getAlbums(kind: MediaKind.audiobook, limit: 100);
        return books
            .map(
              (b) => MediaItem(
                id: 'aa_album:${b.id}',
                title: b.title,
                artist: b.artist,
                artUri: (b.artworkUrl != null && b.artworkUrl!.isNotEmpty)
                    ? Uri.tryParse(b.artworkUrl!)
                    : null,
              ),
            )
            .toList();
      case _aaDownloads:
        final dlRows = await db.getDownloads();
        final items = <MediaItem>[];
        for (final row in dlRows.take(60)) {
          if (_downloads?.getLocalPath(row.trackId) == null) continue;
          items.add(
            MediaItem(
              id: 'aa_track:${row.trackId}',
              title: row.title,
              artist: row.artist,
              album: row.album,
              duration: row.durationMs > 0
                  ? Duration(milliseconds: row.durationMs)
                  : null,
            ),
          );
        }
        return items;
      default:
        return const [];
    }
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    if (mediaId.startsWith('aa_mix:')) {
      final mixId = mediaId.substring('aa_mix:'.length);
      final fetcher = onFetchMixTracks;
      if (fetcher != null) {
        try {
          final tracks = await fetcher(mixId);
          if (tracks.isNotEmpty) {
            await playQueue(tracks);
          }
        } catch (e) {
          AppLogger.instance.log(
            'Android Auto mix playback failed ($mixId): $e',
            level: 'W',
          );
        }
      }
      return;
    }

    final db = _libraryDb;
    if (db == null) return;

    if (mediaId.startsWith('aa_album:')) {
      final albumId = mediaId.substring('aa_album:'.length);
      final tracks = await db.getAlbumTracks(albumId);
      if (tracks.isNotEmpty) {
        await playQueue(tracks);
      }
      return;
    }

    if (mediaId.startsWith('aa_playlist:')) {
      final playlistId = mediaId.substring('aa_playlist:'.length);
      try {
        final tracks = await _jellyfin.getPlaylistTracks(playlistId);
        if (tracks.isNotEmpty) {
          await playQueue(tracks);
        }
      } catch (e) {
        AppLogger.instance.log(
          'Android Auto playlist playback failed ($playlistId): $e',
          level: 'W',
        );
      }
      return;
    }

    if (mediaId.startsWith('aa_podcast:')) {
      final epId = mediaId.substring('aa_podcast:'.length);
      final episodes = await db.getAllCachedPodcastEpisodes();
      final idx = episodes.indexWhere((e) => e.id == epId);
      if (idx >= 0) {
        await playQueue([episodes[idx]]);
      }
      return;
    }

    final trackId = mediaId.startsWith('aa_track:')
        ? mediaId.substring('aa_track:'.length)
        : mediaId;
    final all = await db.getTracks(limit: 5000);
    final idx = all.indexWhere((t) => t.id == trackId);
    if (idx >= 0) {
      await playQueue(all, initialIndex: idx);
      return;
    }
    final episodes = await db.getAllCachedPodcastEpisodes();
    final epIdx = episodes.indexWhere((e) => e.id == trackId);
    if (epIdx >= 0) {
      await playQueue([episodes[epIdx]]);
    }
  }

  @override
  Future<void> playFromSearch(
    String query, [
    Map<String, dynamic>? extras,
  ]) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (_snapshot.currentTrack != null) {
        await play();
      } else {
        final db = _libraryDb;
        if (db != null) {
          final tracks = await db.getTracks(limit: 50);
          if (tracks.isNotEmpty) await playQueue(tracks);
        }
      }
      return;
    }

    final db = _libraryDb;
    if (db == null) return;
    final results = await db.searchLocal(trimmed);
    if (results.songs.isNotEmpty) {
      await playQueue(results.songs);
      return;
    }
    if (results.albums.isNotEmpty) {
      final tracks = await db.getAlbumTracks(results.albums.first.id);
      if (tracks.isNotEmpty) {
        await playQueue(tracks);
        return;
      }
    }
    final lower = trimmed.toLowerCase();
    final episodes = await db.getAllCachedPodcastEpisodes();
    final matched = episodes
        .where(
          (e) =>
              e.title.toLowerCase().contains(lower) ||
              e.artist.toLowerCase().contains(lower),
        )
        .toList();
    if (matched.isNotEmpty) {
      await playQueue([matched.first]);
    }
  }

  Future<void> disposeHandler() async {
    if (_disposed) return;
    unawaited(_saveCurrentProgress());
    _disposed = true;
    _localEngine.detach();
    onFetchAutoplayRadio = null;
    onFetchMixTracks = null;
    onRadioCompletion = null;
    _cast?.onTrackFinished = null;
    _cast?.onCustomMessage = null;
    _cast?.onSpeakerIdle = null;
    _cast?.onAdoptedRemoteMedia = null;
    _cast?.stateNotifier.removeListener(_onCastStateChanged);
    _persistTimer?.cancel();
    _sleepTimer?.cancel();
    _scrubConfirmTimer?.cancel();
    try {
      await Future.wait<void>([
        _writes,
        for (final sub in _subs) sub.cancel(),
        _localEngine.stop(),
      ]);
    } finally {
      _subs.clear();
      await _localEngine.dispose();
      await _castEngine?.dispose();
    }
    explicitPlayTickNotifier.dispose();
    snapshotNotifier.dispose();
    positionNotifier.dispose();
  }
}

class AppAudioHandler extends _AppAudioHandlerCore
    with
        _AudioHandlerAdSkipMixin,
        _AudioHandlerCastMixin,
        _AudioHandlerProgressMixin,
        _AudioHandlerQueueMixin {
  AppAudioHandler({
    required AppStorage storage,
    required JellyfinClient jellyfin,
    required StreamResolver streamResolver,
    DownloadManager? downloads,
    CastManager? cast,
    LibraryDb? libraryDb,
    super.localEngine,
    super.testPlayer,
  }) : super(storage, jellyfin, streamResolver, downloads, cast, libraryDb);

  static bool isLongFormNearEnd(Duration position, Duration duration) {
    if (duration <= Duration.zero) return false;
    final remaining = duration - position;
    return position.inMilliseconds >=
            (duration.inMilliseconds * 0.95).round() ||
        remaining <= const Duration(seconds: 30);
  }
}
