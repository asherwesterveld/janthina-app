part of 'app_audio_handler.dart';

mixin _AudioHandlerProgressMixin on _AppAudioHandlerCore {
  Duration getSavedResumePosition(String trackId) =>
      _resumeCache[trackId] ?? Duration.zero;

  Future<void> _write(Future<void> Function() action) {
    _writes = _writes.then((_) => action()).catchError((Object error) {
      AppLogger.instance.log(
        'Playback persistence failed: ${error.runtimeType}: $error',
        level: 'W',
      );
    });
    return _writes;
  }

  @override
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
    final isLastInQueue =
        _snapshot.currentIndex + 1 >= _snapshot.queue.length &&
        _snapshot.repeatMode != LoopMode.all;
    if (track.kind != MediaKind.music || isLastInQueue) {
      unawaited(
        _write(() => _storage.clearContinueListening(track.kind, track.id)),
      );
    }
  }

  @override
  void _syncLocalTrackIndex(int? idx) {
    if (_disposed ||
        _syncingLocalIndex ||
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
        if (AppAudioHandler.isLongFormNearEnd(prevPos, prevDur)) {
          unawaited(_saveResumePos(prevTrack.id, Duration.zero));
          if (prevTrack.kind == MediaKind.podcast) {
            unawaited(_libraryDb?.setEpisodePlayed(prevTrack.id, true));
            if (_settings.autoDeletePlayedPodcasts) {
              unawaited(_libraryDb?.setEpisodeInInbox(prevTrack.id, false));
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
      _emit(
        _snapshot.copyWith(
          currentIndex: resolvedIdx,
          currentTrack: track,
          duration: track.duration,
        ),
      );
      _broadcastPlaybackState(_localEngine.playbackEvent);
      _maybePrefetchAutoplayRadio();
    } finally {
      _syncingLocalIndex = false;
    }
  }

  @override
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
          ProcessingState.idle =>
            _localEngine.isLoadingSource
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

  @override
  Duration _resolveResumePosition(AudioTrack track) {
    if (!track.kind.isLongForm) return Duration.zero;
    return _resumeCache[track.id] ?? track.resumePosition;
  }

  @override
  Future<void> _handleTrackCompleted() async {
    final current = _snapshot.currentTrack;
    if (current == null || _finished) return;
    _finishEntry(current);
    onRadioCompletion?.call(current);
    if (current.kind.isLongForm) {
      _emit(
        _snapshot.copyWith(
          isPlaying: false,
          completedLongFormTrack: current,
          clearSleepTimer: _snapshot.sleepAtEndOfTrack,
        ),
      );
      await _saveResumePos(current.id, Duration.zero);
      if (current.kind == MediaKind.podcast) {
        await _libraryDb?.setEpisodePlayed(current.id, true);
        if (!_disposed && _settings.autoDeletePlayedPodcasts) {
          unawaited(_libraryDb?.setEpisodeInInbox(current.id, false));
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
        if (_disposed ||
            !_finished ||
            _snapshot.currentTrack?.id != current.id) {
          return;
        }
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
      } catch (e) {
        AppLogger.instance.log(
          'Autoplay radio completion fetch failed: $e',
          level: 'D',
        );
      }
    }
  }

  @override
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

  @override
  void _restoreLastSession() {
    if (_snapshot.currentTrack != null || !_queueCtrl.isEmpty) return;
    final saved = _storage.loadLastPlaybackState();
    if (saved == null || saved.queue.isEmpty) return;
    final current = saved.queue[saved.currentIndex];
    final safeQueue = current.kind.isLongForm ? [current] : saved.queue;
    final safeIdx = current.kind.isLongForm ? 0 : saved.currentIndex;
    _queueCtrl.setQueue(safeQueue, initialIndex: safeIdx);
    if (current.kind == MediaKind.music) {
      final matching = _storage
          .loadRecentMusicQueues()
          .where(
            (e) =>
                e.playback.queue[e.playback.currentIndex].id == current.id &&
                e.playback.queue.length == safeQueue.length,
          )
          .firstOrNull;
      _activeMusicQueueId =
          matching?.queueId ??
          'q_restored_${DateTime.now().microsecondsSinceEpoch}';
    } else {
      _activeMusicQueueId = null;
    }
    final resumePos = current.kind.isLongForm
        ? (_resumeCache[current.id] ?? saved.position)
        : saved.position;
    final speed = _storage.getSpeed(current.kind);
    positionNotifier.value = resumePos;
    queue.add(safeQueue.map(_toMediaItem).toList());
    mediaItem.add(_toMediaItem(current));
    _emit(
      _snapshot.copyWith(
        queue: safeQueue,
        currentIndex: safeIdx,
        currentTrack: current,
        position: resumePos,
        duration: current.duration,
        speed: speed,
        isPlaying: false,
        isBuffering: false,
      ),
    );
  }

  @override
  void _persistLastPlaybackState({Duration? positionOverride}) {
    if (_disposed || _finished) return;
    final q = _snapshot.queue;
    final idx = _snapshot.currentIndex;
    if (q.isEmpty || idx < 0 || idx >= q.length) return;
    final pos = positionOverride ?? positionNotifier.value;
    unawaited(
      _write(
        () => _storage.saveLastPlaybackState(
          queue: q,
          currentIndex: idx,
          positionMs: pos.inMilliseconds,
          queueId: q[idx].kind == MediaKind.music ? _activeMusicQueueId : null,
        ),
      ),
    );
  }

  @override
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

  @override
  Future<void> skipBy(Duration delta) async {
    final basePos = _canSample ? _engine.position : currentPosition;
    final target = basePos + delta;
    final max = _canSample
        ? (_engine.duration ?? _snapshot.duration)
        : _snapshot.duration;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (max > Duration.zero && target > max ? max : target);
    await seek(clamped);
  }

  @override
  Future<void> setSpeed(double speed) => setPlaybackSpeed(speed);

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    if (_disposed || !speed.isFinite) return;
    final clamped = speed.clamp(0.5, 3.0);
    final track = _snapshot.currentTrack;
    await _engine.setSpeed(clamped);
    if (_disposed) return;
    if (track != null) {
      await _storage.saveSpeed(track.kind, clamped);
      if (_disposed) return;
    }
    _emit(_snapshot.copyWith(speed: clamped));
    if (_isCasting && _cast != null) {
      _broadcastCastPlaybackState(_cast.state);
      syncCastReceiverOverlay();
    } else {
      _broadcastPlaybackState(_localEngine.playbackEvent);
    }
  }

  @override
  Future<void> toggleCurrentTrackFavorite() async {
    if (_disposed) return;
    final track = _snapshot.currentTrack;
    if (track == null || track.kind == MediaKind.podcast) return;
    final originalTrack = track;
    final nextFav = !track.isFavorite;
    final updatedTrack = track.copyWith(isFavorite: nextFav);
    _queueCtrl.replaceCurrentTrack(updatedTrack);
    _emit(
      _snapshot.copyWith(currentTrack: updatedTrack, queue: _queueCtrl.queue),
    );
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
        if (!_disposed && !synced) {
          _emit(
            _snapshot.copyWith(
              lastError: 'Saved offline — will sync when connected',
            ),
          );
        }
      } else {
        await _jellyfin.toggleFavorite(track.id, nextFav);
      }
      if (!_disposed &&
          track.source == MediaSource.jellyfin &&
          _jellyfin.isAuthenticated &&
          _activeReportedTrackId == track.id) {
        unawaited(
          _jellyfin.reportPlaybackStart(
            itemId: track.id,
            position: currentPosition,
          ),
        );
      }
    } catch (e) {
      AppLogger.instance.log('Failed to toggle favorite: $e', level: 'W');
      if (_disposed) return;
      if (_snapshot.currentTrack?.id == originalTrack.id) {
        _queueCtrl.replaceCurrentTrack(originalTrack);
        _emit(
          _snapshot.copyWith(
            currentTrack: originalTrack,
            queue: _queueCtrl.queue,
            lastError: 'Failed to update favorite',
          ),
        );
      } else {
        _emit(_snapshot.copyWith(lastError: 'Failed to update favorite'));
      }
    }
  }

  void setSleepTimer(Duration? duration) {
    _sleepTimer?.cancel();
    if (_disposed) return;
    if (duration == null) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }
    final endsAt = DateTime.now().add(duration);
    _emit(
      _snapshot.copyWith(sleepTimerEndsAt: endsAt, sleepAtEndOfTrack: false),
    );
    _sleepTimer = Timer(duration, () async {
      if (_disposed) return;
      await pause();
      if (_disposed) return;
      _emit(_snapshot.copyWith(clearSleepTimer: true));
    });
  }

  void setSleepAtEndOfTrack(bool enabled) {
    _sleepTimer?.cancel();
    if (!enabled) {
      _emit(_snapshot.copyWith(clearSleepTimer: true));
      return;
    }
    _emit(_snapshot.copyWith(clearSleepTimer: true, sleepAtEndOfTrack: true));
  }

  /// Extends an active sleep timer by [delta] (default +15m), debounced to
  /// prevent duplicate triggers from shakes or repeated taps.
  void extendSleepTimer([Duration delta = const Duration(minutes: 15)]) {
    final now = DateTime.now();
    final last = _lastSleepExtendAt;
    if (last != null &&
        now.difference(last) < const Duration(milliseconds: 1500)) {
      return;
    }
    final currentEnd = _snapshot.sleepTimerEndsAt;
    if (currentEnd == null) return;
    _lastSleepExtendAt = now;
    final remaining = currentEnd.isAfter(now)
        ? currentEnd.difference(now) + delta
        : delta;
    setSleepTimer(remaining);
  }
}
