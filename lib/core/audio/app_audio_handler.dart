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
    LocalAudioEngine? localEngine,
    AudioPlayer? testPlayer,
  }) {
    _localEngine = localEngine ?? LocalAudioEngine(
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
  int? _scrubSessionStartMs;
  int _scrubTapCount = 0;
  DateTime? _lastScrubAt;
  Timer? _scrubConfirmTimer;

  void attachAdSkipService(AdSkipService service) {
    _adSkipService = service;
    service.onSegmentsUpdated = () {
      final track = _snapshot.currentTrack;
      if (track != null && track.kind == MediaKind.podcast) {
        unawaited(_loadAdSegmentsForEpisode(track.id));
      } else {
        _activeAdSegments = const [];
        activeAdSegmentsNotifier.value = const [];
        activeManualSkipAdNotifier.value = null;
      }
    };
  }

  Future<void> _loadAdSegmentsForEpisode(String episodeId) async {
    if (_libraryDb == null) return;
    if (_loadedAdSegmentsEpisodeId != episodeId) {
      _autoSkippedOnceThisSession.clear();
      _undoneSegmentIdsThisSession.clear();
    }
    final segs = await _libraryDb.getAdSegments(episodeId);
    if (_snapshot.currentTrack?.id == episodeId) {
      _activeAdSegments = segs;
      _loadedAdSegmentsEpisodeId = episodeId;
      activeAdSegmentsNotifier.value =
          segs.where((s) => s.status == 'active').toList(growable: false);
      _checkAdSkipAtPosition(positionNotifier.value, force: true);
    }
  }

  void _checkAdSkipAtPosition(Duration pos, {bool force = false}) {
    final track = _snapshot.currentTrack;
    if (track == null || track.kind != MediaKind.podcast) {
      if (activeAdSegmentsNotifier.value.isNotEmpty) {
        activeAdSegmentsNotifier.value = const [];
      }
      if (activeManualSkipAdNotifier.value != null) {
        activeManualSkipAdNotifier.value = null;
      }
      return;
    }
    if (_loadedAdSegmentsEpisodeId != track.id) {
      _loadedAdSegmentsEpisodeId = track.id;
      _activeAdSegments = const [];
      activeAdSegmentsNotifier.value = const [];
      activeManualSkipAdNotifier.value = null;
      unawaited(_loadAdSegmentsForEpisode(track.id));
      return;
    }
    if (_activeAdSegments.isEmpty) {
      if (activeManualSkipAdNotifier.value != null) {
        activeManualSkipAdNotifier.value = null;
      }
      return;
    }
    final posMs = pos.inMilliseconds;
    if (!force && (posMs - _lastAdSkipCheckMs).abs() < 300) return;
    _lastAdSkipCheckMs = posMs;

    PodcastAdSegment? insideSeg;
    for (final seg in _activeAdSegments) {
      if (seg.status != 'active' &&
          !_undoneSegmentIdsThisSession.contains(seg.id)) {
        continue;
      }
      if (posMs >= seg.startMs && posMs < seg.endMs - 1500) {
        insideSeg = seg;
        break;
      }
    }

    if (insideSeg == null) {
      if (activeManualSkipAdNotifier.value != null) {
        activeManualSkipAdNotifier.value = null;
      }
      return;
    }

    final shouldAutoSkip = insideSeg.status == 'active' &&
        _settings.smartAdSkipEnabled &&
        _engine.isPlaying &&
        !_autoSkippedOnceThisSession.contains(insideSeg.id) &&
        !_undoneSegmentIdsThisSession.contains(insideSeg.id);

    if (shouldAutoSkip) {
      _autoSkippedOnceThisSession.add(insideSeg.id);
      activeManualSkipAdNotifier.value = null;
      skippedAdNotifier.value = SkippedAdNotice(
        episodeId: track.id,
        segmentId: insideSeg.id,
        startMs: insideSeg.startMs,
        endMs: insideSeg.endMs,
        snippet: insideSeg.snippet,
      );
      unawaited(seek(Duration(milliseconds: insideSeg.endMs)));
    } else {
      if (activeManualSkipAdNotifier.value?.id != insideSeg.id) {
        activeManualSkipAdNotifier.value = insideSeg;
      }
    }
  }

  Future<void> skipActiveManualAd() async {
    final seg = activeManualSkipAdNotifier.value;
    if (seg == null) return;
    activeManualSkipAdNotifier.value = null;
    await seek(Duration(milliseconds: seg.endMs));
  }

  Future<void> undoLastSkippedAd() async {
    final notice = skippedAdNotifier.value;
    if (notice == null) return;
    skippedAdNotifier.value = null;
    _undoneSegmentIdsThisSession.add(notice.segmentId);
    PodcastAdSegment? match;
    for (final seg in _activeAdSegments) {
      if (seg.id == notice.segmentId) {
        match = seg;
        break;
      }
    }
    if (match != null) {
      activeManualSkipAdNotifier.value = match;
    }
    await seek(Duration(milliseconds: notice.startMs));
    final track = _snapshot.currentTrack;
    if (track != null && _adSkipService != null) {
      await _adSkipService!.recordUndoSkip(
        segmentId: notice.segmentId,
        episode: track,
        startMs: notice.startMs,
        endMs: notice.endMs,
        snippet: notice.snippet,
      );
    }
  }

  Future<void> markRecentPodcastWindowAsAd({int windowSeconds = 45}) async {
    final track = _snapshot.currentTrack;
    final adSkip = _adSkipService;
    if (track == null || track.kind != MediaKind.podcast || adSkip == null) return;
    final endMs = currentPosition.inMilliseconds;
    final startMs = math.max(0, endMs - windowSeconds * 1000);
    if (endMs - startMs < 5000) return;
    final localPath = _downloads?.getLocalPath(track.id);
    await adSkip.markAsAd(
      episode: track,
      startMs: startMs,
      endMs: endMs,
      localFilePath: localPath,
    );
  }
  String? _autoplayFetchedForTrackId;
  bool _isFetchingAutoplay = false;
  bool _isJumpingIndex = false;

  /// Suppresses local player events while handing off to Cast (replaces fixed
  /// timer). Cleared when Cast connects, fails connecting, or user plays locally.
  bool _localSuppressedForCast = false;
  bool _wasCasting = false;
  Duration _lastCastBroadcastPos = Duration.zero;
  String? _castExpectedTrackId;
  DateTime? _castJumpGuardUntil;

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

  // Capture each sample before awaiting I/O. Keep writes ordered so a slow
  // tick cannot land after a seek, completion or replacement session.
  Future<void> _writes = Future.value();
  int _seekGeneration = 0;
  bool _seeking = false;
  String? _finishedEntry;
  bool get _finished => _finishedEntry != null &&
      _finishedEntry == _queueCtrl.currentEntry?.entryId;

  Future<void> _write(Future<void> Function() action) {
    _writes = _writes.then((_) => action()).catchError((Object error) {
      debugPrint('Playback persistence failed: ${error.runtimeType}');
    });
    return _writes;
  }

  Future<void> _saveResumePos(String trackId, Duration position) {
    _resumeCache[trackId] = position;
    return _write(() async {
      await _libraryDb?.saveResumePosition(trackId, position);
    });
  }

  void _finishEntry(AudioTrack track) {
    _seekGeneration++;
    _seeking = false;
    _finishedEntry = _queueCtrl.currentEntry?.entryId;
    unawaited(_write(() => _storage.clearContinueListening(track.kind, track.id)));
  }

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
        final buffering = playerState.processingState == ProcessingState.loading ||
            playerState.processingState == ProcessingState.buffering;
        _emit(_snapshot.copyWith(
          isPlaying: playerState.playing,
          isBuffering: buffering,
        ));
        _broadcastPlaybackState(_localEngine.playbackEvent);
        if (playerState.processingState == ProcessingState.completed &&
            _localEngine.processingState == ProcessingState.completed &&
            _ownsLocalSource && !_finished) {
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
        _finishEntry(finished);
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
        _cast.loadQueue(
          q,
          startIndex: idx,
          position: positionNotifier.value,
        ),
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
          if (spd != null) {
            unawaited(setSpeed(spd));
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
            unawaited(_storage.saveSettings(_settings.copyWith(showLyricsOnCast: show)));
          }
      }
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
      _castExpectedTrackId = null;
      _castJumpGuardUntil = null;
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
    final guardActive = _castExpectedTrackId != null &&
        _castJumpGuardUntil != null &&
        DateTime.now().isBefore(_castJumpGuardUntil!);
    if (guardActive) {
      if (cs.currentTrackId == _castExpectedTrackId) {
        _castExpectedTrackId = null;
        _castJumpGuardUntil = null;
      }
    } else {
      _castExpectedTrackId = null;
      _castJumpGuardUntil = null;
      if (cs.currentTrackId != null &&
          cs.currentTrackId != _snapshot.currentTrack?.id) {
        final foundIdx =
            _snapshot.queue.indexWhere((t) => t.id == cs.currentTrackId);
        if (foundIdx >= 0) {
          syncedIdx = foundIdx;
          syncedTrack = _snapshot.queue[foundIdx];
        }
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
      if (justConnected || trackChanged) {
        syncCastReceiverOverlay();
      }
    }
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
      final iconName = const {
        '075', '100', '125', '150', '175', '200', '225', '250',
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

  static const castNamespace = 'urn:x-cast:app.janthina.cast';
  final LyricsService _lyricsService = LyricsService();
  List<Map<String, dynamic>>? _lastCastLyrics;
  String? _lastCastLyricsTrackId;
  String? _castLyricsFetchingTrackId;

  /// Pushes Up Next artwork, favorite/speed metadata, and optional synced lyrics
  /// to the custom Janthina Cast Web Receiver over [castNamespace].
  void syncCastReceiverOverlay({List<Map<String, dynamic>>? lyrics}) {
    final cast = _cast;
    if (cast == null || !cast.state.isConnected) return;
    final track = _snapshot.currentTrack;
    if (track == null) return;
    if (lyrics != null) {
      _lastCastLyrics = lyrics;
      _lastCastLyricsTrackId = track.id;
    } else if (_lastCastLyricsTrackId != track.id) {
      _lastCastLyrics = null;
      _lastCastLyricsTrackId = null;
    }
    final showLyrics = _settings.showLyricsOnCast;
    if (showLyrics &&
        track.kind == MediaKind.music &&
        !track.isUnowned &&
        _lastCastLyricsTrackId != track.id &&
        _castLyricsFetchingTrackId != track.id) {
      final fetchingId = track.id;
      _castLyricsFetchingTrackId = fetchingId;
      unawaited(
        _lyricsService.getLyrics(track, _jellyfin).then((result) {
          if (result == null || result.lines.isEmpty) return;
          if (_snapshot.currentTrack?.id != fetchingId) return;
          if (_cast?.state.isConnected != true) return;
          syncCastReceiverOverlay(
            lyrics: [
              for (final line in result.lines)
                {
                  'timeMs': line.start?.inMilliseconds ?? -1,
                  'text': line.text,
                },
            ],
          );
        }).catchError((_) {}).whenComplete(() {
          if (_castLyricsFetchingTrackId == fetchingId) {
            _castLyricsFetchingTrackId = null;
          }
        }),
      );
    }
    final curIdx = _snapshot.currentIndex;
    final upNext = <Map<String, dynamic>>[];
    if (curIdx >= 0 && curIdx + 1 < _snapshot.queue.length) {
      final slice = _snapshot.queue.sublist(curIdx + 1).take(30).toList();
      for (var i = 0; i < slice.length; i++) {
        final t = slice[i];
        upNext.add({
          'id': t.id,
          'queueItemId': curIdx + 1 + i,
          'title': t.title,
          'artist': t.artist,
          'durationSec': t.duration.inSeconds,
          'artworkUrl': t.artworkUrl ?? '',
        });
      }
    }
    unawaited(
      cast.sendCustomMessage(castNamespace, {
        'type': 'STATE_SYNC',
        'itemId': track.id,
        'trackId': track.id,
        'title': track.title,
        'artist': track.artist,
        'album': track.album ?? '',
        'artworkUrl': track.artworkUrl ?? '',
        'mediaKind': track.kind.name,
        'isFavorite': track.isFavorite,
        'speed': _snapshot.speed,
        'upNext': upNext,
        'showLyrics': showLyrics,
        'lyrics': showLyrics && _lastCastLyricsTrackId == track.id
            ? (_lastCastLyrics ?? const [])
            : const [],
      }),
    );
  }

  void _broadcastCastPlaybackState(CastState cs) {
    final track = _snapshot.currentTrack;
    final isLongForm = track?.kind.isLongForm ?? false;
    final isFav = track?.isFavorite ?? false;
    playbackState.add(
      playbackState.value.copyWith(
        controls: _buildMediaControls(
          isSpokenWord: isLongForm,
          isPlaying: cs.isPlaying,
          isFavorite: isFav,
          speed: _snapshot.speed,
        ),
        systemActions: _buildSystemActions(isSpokenWord: isLongForm),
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
      await _localEngine.stop();
      await _localEngine.loadQueue(
        tracks,
        initialIndex: index,
        initialPosition: position,
        speed: _snapshot.speed,
        loopMode: _snapshot.repeatMode,
        autoPlay: false,
      );
      if (_isCasting || _disposed) return;
      final track = tracks[index];
      await _applyReplayGain(track);
      positionNotifier.value = position;
      queue.add(tracks.map(_toMediaItem).toList());
      mediaItem.add(_toMediaItem(track));
      _broadcastPlaybackState(_localEngine.playbackEvent);
    } catch (_) {}
  }

  Future<void> stopLocalForCast() async {
    final saving = _saveCurrentProgress();
    _localSuppressedForCast = true;
    await saving;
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

  static bool isLongFormNearEnd(Duration position, Duration duration) {
    if (duration <= Duration.zero) return false;
    final remaining = duration - position;
    return position.inMilliseconds >= (duration.inMilliseconds * 0.95).round() ||
        remaining <= const Duration(seconds: 30);
  }

  bool get _ownsLocalSource =>
      !_disposed && !_isCasting && !_localSuppressedForCast &&
      !_isJumpingIndex && !_localEngine.isLoadingSource &&
      _snapshot.currentTrack != null &&
      _localEngine.currentIndex == _snapshot.currentIndex &&
      _localEngine.currentSourceTagId == _snapshot.currentTrack!.id;

  bool get _canSample {
    if (_disposed || _seeking || _finished || _snapshot.currentTrack == null) return false;
    if (_isCasting) {
      final state = _cast!.state;
      return !state.isConnecting && state.currentTrackId == _snapshot.currentTrack!.id;
    }
    return _ownsLocalSource && _localEngine.processingState == ProcessingState.ready;
  }

  bool _syncingLocalIndex = false;

  void _syncLocalTrackIndex(int? idx) {
    if (_syncingLocalIndex ||
        _isJumpingIndex ||
        _isCasting ||
        _localSuppressedForCast ||
        idx == null ||
        _localEngine.processingState == ProcessingState.idle ||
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
      _finishedEntry = null;
      positionNotifier.value = _localEngine.position;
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
    final track = _snapshot.currentTrack;
    final isLongForm = track?.kind.isLongForm ?? false;
    final isFav = track?.isFavorite ?? false;

    playbackState.add(
      playbackState.value.copyWith(
        controls: _buildMediaControls(
          isSpokenWord: isLongForm,
          isPlaying: playing,
          isFavorite: isFav,
          speed: _snapshot.speed,
        ),
        systemActions: _buildSystemActions(isSpokenWord: isLongForm),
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
        updatePosition: _canSample ? _localEngine.position : currentPosition,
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
    return _resumeCache[track.id] ?? track.resumePosition;
  }

  (List<AudioTrack>, int) _offlineQueue(List<AudioTrack> tracks, int index) {
    final downloaded = <AudioTrack>[];
    var mappedIndex = -1;
    for (var i = 0; i < tracks.length; i++) {
      if (_downloads?.getLocalPath(tracks[i].id) == null) continue;
      if (i == index) mappedIndex = downloaded.length;
      downloaded.add(tracks[i]);
    }
    return (downloaded, mappedIndex);
  }

  bool _isBlockedByOfflineMode(AudioTrack track) {
    return !_isCasting &&
        _settings.offlineMode &&
        _downloads?.getLocalPath(track.id) == null;
  }

  // Keep the model and the player's entire auto-advance sequence in sync.
  // A missing current track must not transfer its position to another item.
  Future<bool> _prepareOfflineQueue(int requested) async {
    final (tracks, index) = _offlineQueue(_snapshot.queue, requested);
    if (index < 0) {
      await _localEngine.unload();
      _emit(_snapshot.copyWith(
        isPlaying: false,
        isBuffering: false,
        lastError: 'Offline mode is on — this track is not downloaded',
      ));
      return false;
    }
    if (tracks.length != _snapshot.queue.length) {
      _queueCtrl.setQueue(tracks, initialIndex: index);
      queue.add(tracks.map(_toMediaItem).toList());
      _emit(_snapshot.copyWith(
        queue: _queueCtrl.queue,
        currentIndex: index,
        currentTrack: tracks[index],
        shuffleEnabled: false,
      ));
    }
    return true;
  }

  /// Called when settings enter offline mode. Invalidate even an in-flight
  /// online load; just_audio can otherwise advance without a handler command.
  Future<void> refreshOfflineMode() async {
    if (_disposed || _isCasting || !_settings.offlineMode) return;
    final current = _snapshot.currentTrack;
    final position = positionNotifier.value;
    final playing = _localEngine.isPlaying;
    await _localEngine.stop();
    if (_disposed || _isCasting || !_settings.offlineMode || current == null ||
        current != _snapshot.currentTrack) {
      return;
    }
    if (!await _prepareOfflineQueue(_snapshot.currentIndex)) return;
    if (_disposed || _isCasting || current != _snapshot.currentTrack) return;
    await _localEngine.loadQueue(
      _snapshot.queue,
      initialIndex: _snapshot.currentIndex,
      initialPosition: position,
      speed: _snapshot.speed,
      loopMode: _snapshot.repeatMode,
      autoPlay: playing,
    );
  }

  void dismissCompletedLongFormSuggestion() {
    if (_snapshot.completedLongFormTrack != null) {
      _emit(_snapshot.copyWith(clearCompletedLongForm: true));
    }
  }

  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
  }) async {
    if (tracks.isEmpty) return;
    _localSuppressedForCast = false;
    await _saveCurrentProgress();
    if (_disposed) return;

    var effectiveTracks = tracks;
    var effectiveInitialIndex = initialIndex.clamp(0, tracks.length - 1);
    if (effectiveTracks[effectiveInitialIndex].kind.isLongForm) {
      if (startPosition == null && _libraryDb != null) {
        final selected = effectiveTracks[effectiveInitialIndex];
        await _writes;
        if (_disposed) return;
        startPosition = await _libraryDb.findResumePosition(selected.id);
        if (_disposed) return;
      }
      effectiveTracks = [effectiveTracks[effectiveInitialIndex]];
      effectiveInitialIndex = 0;
    }
    if (!_isCasting && _settings.offlineMode) {
      final (downloaded, mappedIdx) =
          _offlineQueue(effectiveTracks, effectiveInitialIndex);
      if (downloaded.isEmpty) {
        await _localEngine.stop();
        _emit(_snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          lastError: 'Offline mode is on — no downloaded tracks in this queue',
        ));
        return;
      }
      effectiveTracks = downloaded;
      effectiveInitialIndex = mappedIdx >= 0 ? mappedIdx : 0;
    }

    _queueCtrl.setQueue(effectiveTracks, initialIndex: effectiveInitialIndex);
    final safeIndex = _queueCtrl.currentIndex;
    final updatedQueue = _queueCtrl.queue;
    final firstTrack = _queueCtrl.currentTrack!;
    // Offline filtering may substitute another song. Never transfer the
    // missing entry's timestamp to its replacement.
    final resumeAt = startPosition != null && !startPosition.isNegative &&
            initialIndex >= 0 && initialIndex < tracks.length &&
            identical(firstTrack, tracks[initialIndex])
        ? startPosition
        : _resolveResumePosition(firstTrack);
    double speed = _storage.getSpeed(firstTrack.kind);
    if (firstTrack.kind == MediaKind.podcast && _libraryDb != null) {
      final showDefault = await _libraryDb.getEpisodeShowDefaultSpeed(
        firstTrack.id,
        feedUrl: firstTrack.albumId,
        showTitle: firstTrack.artist,
      );
      if (showDefault != null) {
        speed = showDefault;
      }
      if (_disposed) return;
    }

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
    positionNotifier.value = resumeAt;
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
    if (_isBlockedByOfflineMode(track) || track.kind.isLongForm ||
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
    if (_isBlockedByOfflineMode(track) || track.kind.isLongForm ||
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
    final musicTracks = tracks
        .where((t) => !t.kind.isLongForm && !_isBlockedByOfflineMode(t))
        .toList();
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

  Future<bool> reorderQueue(int oldIndex, int newIndex) async {
    if (_disposed) return false;
    final cast = _isCasting ? _cast : null;
    if (cast != null) {
      // Don't publish or persist a speculative move. An acknowledgement for
      // a prior queue must not reorder a replacement with the same track IDs.
      List<String> entryIds() => _queueCtrl.entries.map((e) => e.entryId).toList();
      final original = entryIds();
      final confirmed = await cast.moveTrack(
        oldIndex,
        newIndex,
        fullQueue: _queueCtrl.queue,
      );
      if (!confirmed || _disposed || !_isCasting ||
          !listEquals(original, entryIds())) {
        return false;
      }
    }
    if (!_queueCtrl.reorder(oldIndex, newIndex)) return false;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(
      queue: nextQueue,
      currentIndex: _queueCtrl.currentIndex,
    ));
    if (cast != null) {
      _castExpectedTrackId = _queueCtrl.currentTrack?.id;
      _castJumpGuardUntil = DateTime.now().add(const Duration(milliseconds: 2500));
      syncCastReceiverOverlay();
    }
    _persistLastPlaybackState();
    if (cast == null) await _localEngine.moveTrack(oldIndex, newIndex);
    await _writes;
    return true;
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

    final offline = !_isCasting && _settings.offlineMode;
    if (offline) {
      final length = _snapshot.queue.length;
      if (!await _prepareOfflineQueue(index)) return;
      if (length != _snapshot.queue.length) index = _snapshot.currentIndex;
    }
    _queueCtrl.jumpTo(index);
    if (_isCasting) {
      _castExpectedTrackId = track.id;
      _castJumpGuardUntil = DateTime.now().add(const Duration(milliseconds: 2500));
    }
    _finishedEntry = null;
    positionNotifier.value = resumeAt;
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
        forceReload: offline,
        speed: _snapshot.speed,
        loopMode: _snapshot.repeatMode,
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
    if (current == null || _finished) return;
    _finishEntry(current);
    onRadioCompletion?.call(current);
    if (current.kind.isLongForm) {
      _emit(_snapshot.copyWith(
        isPlaying: false,
        completedLongFormTrack: current,
        clearSleepTimer: _snapshot.sleepAtEndOfTrack,
      ));
      await _saveResumePos(current.id, Duration.zero);
      if (current.kind == MediaKind.podcast) {
        await _libraryDb?.setEpisodePlayed(current.id, true);
        if (!_disposed && _settings.autoDeletePlayedPodcasts) {
          unawaited(_downloads?.deleteDownload(current.id));
        }
      }
      return;
    }

    if (_snapshot.sleepAtEndOfTrack) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }

    if (_snapshot.repeatMode == LoopMode.one) {
      await seek(Duration.zero);
      unawaited(_engine.play());
      return;
    }

    if (_snapshot.currentIndex + 1 < _snapshot.queue.length) {
      await jumpToQueueIndex(_snapshot.currentIndex + 1);
    } else if (_snapshot.repeatMode == LoopMode.all &&
        _snapshot.queue.isNotEmpty) {
      await jumpToQueueIndex(0);
    } else if (current.kind == MediaKind.music &&
        !current.isUnowned &&
        onFetchAutoplayRadio != null) {
      try {
        final fetched = await onFetchAutoplayRadio!(current);
        if (_disposed || !_finished || _snapshot.currentTrack?.id != current.id) return;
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
    if (_disposed || _finished) return;
    final q = _snapshot.queue;
    final idx = _snapshot.currentIndex;
    if (q.isEmpty || idx < 0 || idx >= q.length) return;
    final pos = positionOverride ?? positionNotifier.value;
    unawaited(_write(() => _storage.saveLastPlaybackState(
      queue: q,
      currentIndex: idx,
      positionMs: pos.inMilliseconds,
    )));
  }

  Future<void> _saveCurrentProgress({bool force = false}) async {
    final track = _snapshot.currentTrack;
    if (track == null || !_canSample) return;
    final pos = _engine.position;
    final isPaused = !_engine.isPlaying;
    // Only the transition to paused is a local edit. A later timer, disposal
    // or queue replacement must not re-stamp an old position over sync.
    if (isPaused && !force) return;

    _persistLastPlaybackState(positionOverride: pos);
    if (track.kind.isLongForm && pos.inSeconds > 2) {
      unawaited(_saveResumePos(track.id, pos));
    }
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
    if (_finished) {
      await seek(Duration.zero);
      if (_disposed || _finished || _snapshot.currentTrack != track) return;
    }
    var reloadOffline = false;
    if (!_isCasting && _settings.offlineMode && track != null) {
      final length = _snapshot.queue.length;
      if (!await _prepareOfflineQueue(_snapshot.currentIndex)) return;
      reloadOffline = !_localEngine.loadedOffline || length != _snapshot.queue.length;
    }
    if (!_isCasting &&
        (reloadOffline || _localEngine.processingState == ProcessingState.idle) &&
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
    final track = _snapshot.currentTrack;
    if (track == null) return;
    final entry = _queueCtrl.currentEntry?.entryId;
    final idle = !_isCasting && _localEngine.processingState == ProcessingState.idle;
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
      if (_disposed || request != _seekGeneration ||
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
    if (current != null && current.kind == MediaKind.music && !current.isUnowned) {
      final pos = _engine.position;
      final dur = _snapshot.duration;
      final isEarly = pos.inSeconds > 0 &&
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

  Future<void> _skipOffline(int direction) async {
    final tracks = _snapshot.queue;
    for (var i = 1; i <= tracks.length; i++) {
      final index = _snapshot.currentIndex + i * direction;
      if ((index < 0 || index >= tracks.length) &&
          _snapshot.repeatMode != LoopMode.all) {
        break;
      }
      final candidate = index % tracks.length;
      if (!_isBlockedByOfflineMode(tracks[candidate])) {
        await jumpToQueueIndex(candidate);
        return;
      }
    }
    if (direction < 0) await jumpToQueueIndex(_snapshot.currentIndex);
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
    if (track == null || track.kind != MediaKind.podcast || _adSkipService == null) {
      return;
    }
    final now = DateTime.now();
    if (_lastScrubAt != null &&
        now.difference(_lastScrubAt!).inSeconds <= 12) {
      _scrubTapCount++;
    } else {
      _scrubSessionStartMs = beforeMs;
      _scrubTapCount = 1;
    }
    _lastScrubAt = now;
    _scrubConfirmTimer?.cancel();
    if (_scrubTapCount >= 2 && _scrubTapCount <= 5 && _scrubSessionStartMs != null) {
      final startMs = _scrubSessionStartMs!;
      final endMs = currentPosition.inMilliseconds;
      _scrubConfirmTimer = Timer(const Duration(seconds: 10), () {
        if (_snapshot.currentTrack?.id != track.id) return;
        if (currentPosition.inMilliseconds >= endMs - 5000 &&
            endMs - startMs >= 30000) {
          unawaited(
            _adSkipService?.markAsAd(
              episode: track,
              startMs: startMs,
              endMs: endMs,
              snippet: 'Rapid +30s scrub',
              localFilePath: _downloads?.getLocalPath(track.id),
              source: 'implicit_scrub',
            ),
          );
        }
        _scrubTapCount = 0;
        _scrubSessionStartMs = null;
      });
    }
  }

  @override
  Future<void> rewind() {
    _scrubConfirmTimer?.cancel();
    _scrubTapCount = 0;
    _scrubSessionStartMs = null;
    return skipBy(const Duration(seconds: -10));
  }

  Future<void> skipBy(Duration delta) async {
    final basePos = _canSample ? _engine.position : currentPosition;
    final target = basePos + delta;
    final max = _canSample ? (_engine.duration ?? _snapshot.duration) : _snapshot.duration;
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
    if (_isCasting && _cast != null) {
      _broadcastCastPlaybackState(_cast.state);
      syncCastReceiverOverlay();
    } else {
      _broadcastPlaybackState(_localEngine.playbackEvent);
    }
  }

  @override
  Future<dynamic> customAction(String name, [Map<String, dynamic>? extras]) async {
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
    if (_isCasting && _cast != null) {
      _broadcastCastPlaybackState(_cast.state);
      syncCastReceiverOverlay();
    } else {
      _broadcastPlaybackState(_localEngine.playbackEvent);
    }
    try {
      final mutations = _offlineMutations;
      if (mutations != null) {
        final synced = await mutations.toggleFavorite(track.id, nextFav);
        if (!synced) {
          _emit(_snapshot.copyWith(
            lastError: 'Saved offline — will sync when connected',
          ));
        }
      } else {
        await _jellyfin.toggleFavorite(track.id, nextFav);
      }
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
        playable: true,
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
                playable: true,
              ),
            )
            .toList();
      case _aaPodcasts:
        final states = await db.getEpisodeStates();
        final episodes = await db.getAllCachedPodcastEpisodes();
        final inbox = episodes
            .where((e) => states[e.id]?.played != true)
            .toList()
          ..sort(
            (a, b) => (b.publishedAt ?? DateTime(2000))
                .compareTo(a.publishedAt ?? DateTime(2000)),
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
                playable: true,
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
              playable: true,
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
        } catch (_) {}
      }
      return;
    }

    final db = _libraryDb;
    if (db == null) return;

    if (mediaId.startsWith('aa_album:')) {
      final albumId = mediaId.substring('aa_album:'.length);
      final tracks = await db.getAlbumTracks(albumId);
      if (tracks.isNotEmpty) {
        await playQueue(tracks, initialIndex: 0);
      }
      return;
    }

    if (mediaId.startsWith('aa_playlist:')) {
      final playlistId = mediaId.substring('aa_playlist:'.length);
      try {
        final tracks = await _jellyfin.getPlaylistTracks(playlistId);
        if (tracks.isNotEmpty) {
          await playQueue(tracks, initialIndex: 0);
        }
      } catch (_) {}
      return;
    }

    if (mediaId.startsWith('aa_podcast:')) {
      final epId = mediaId.substring('aa_podcast:'.length);
      final episodes = await db.getAllCachedPodcastEpisodes();
      final idx = episodes.indexWhere((e) => e.id == epId);
      if (idx >= 0) {
        await playQueue([episodes[idx]], initialIndex: 0);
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
      await playQueue([episodes[epIdx]], initialIndex: 0);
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
          if (tracks.isNotEmpty) await playQueue(tracks, initialIndex: 0);
        }
      }
      return;
    }

    final db = _libraryDb;
    if (db == null) return;
    final results = await db.searchLocal(trimmed);
    if (results.songs.isNotEmpty) {
      await playQueue(results.songs, initialIndex: 0);
      return;
    }
    if (results.albums.isNotEmpty) {
      final tracks = await db.getAlbumTracks(results.albums.first.id);
      if (tracks.isNotEmpty) {
        await playQueue(tracks, initialIndex: 0);
        return;
      }
    }
    final lower = trimmed.toLowerCase();
    final episodes = await db.getAllCachedPodcastEpisodes();
    final matched = episodes
        .where((e) =>
            e.title.toLowerCase().contains(lower) ||
            e.artist.toLowerCase().contains(lower))
        .toList();
    if (matched.isNotEmpty) {
      await playQueue([matched.first], initialIndex: 0);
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
    try {
      await Future.wait([
        _writes,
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
