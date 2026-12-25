part of 'app_audio_handler.dart';

mixin _AudioHandlerCastMixin on _AppAudioHandlerCore {
  @override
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
    _emit(
      _snapshot.copyWith(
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
      ),
    );
  }

  @override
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
        _emit(
          _snapshot.copyWith(
            isPlaying: false,
            isBuffering: false,
            position: handoffPos,
          ),
        );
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
    final guardActive =
        _castExpectedTrackId != null &&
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
        final foundIdx = _snapshot.queue.indexWhere(
          (t) => t.id == cs.currentTrackId,
        );
        if (foundIdx >= 0) {
          syncedIdx = foundIdx;
          syncedTrack = _snapshot.queue[foundIdx];
        }
      }
    }

    final trackChanged = syncedTrack?.id != _snapshot.currentTrack?.id;
    final nextDur = cs.duration > Duration.zero
        ? cs.duration
        : _snapshot.duration;
    final nextPos =
        (cs.position == Duration.zero &&
            positionNotifier.value > Duration.zero &&
            !trackChanged)
        ? positionNotifier.value
        : cs.position;
    positionNotifier.value = nextPos;
    final stateChanged =
        trackChanged ||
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
      _emit(
        _snapshot.copyWith(
          currentIndex: syncedIdx,
          currentTrack: syncedTrack,
          isPlaying: cs.isPlaying,
          isBuffering: false,
          position: nextPos,
          duration: nextDur,
        ),
      );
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

  /// Pushes Up Next artwork, favorite/speed metadata, and optional synced lyrics
  /// to the custom Janthina Cast Web Receiver over [castNamespace].
  @override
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
        _lyricsService
            .getLyrics(track, _jellyfin)
            .then((result) {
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
            })
            .catchError((Object e) {
              AppLogger.instance.log(
                'Cast lyrics overlay fetch failed: $e',
                level: 'D',
              );
            })
            .whenComplete(() {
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
      cast.sendCustomMessage(_AppAudioHandlerCore.castNamespace, {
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

  @override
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
    } catch (e) {
      AppLogger.instance.log('Cast to local handoff failed: $e', level: 'W');
    }
  }

  Future<void> stopLocalForCast() async {
    final saving = _saveCurrentProgress();
    _localSuppressedForCast = true;
    await saving;
    await _localEngine.stop();
  }
}
