part of 'app_audio_handler.dart';

mixin _AudioHandlerQueueMixin on _AppAudioHandlerCore {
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
  @override
  Future<bool> _prepareOfflineQueue(int requested) async {
    final (tracks, index) = _offlineQueue(_snapshot.queue, requested);
    if (index < 0) {
      await _localEngine.unload();
      _emit(
        _snapshot.copyWith(
          isPlaying: false,
          isBuffering: false,
          lastError: 'Offline mode is on — this track is not downloaded',
        ),
      );
      return false;
    }
    if (tracks.length != _snapshot.queue.length) {
      _queueCtrl.setQueue(tracks, initialIndex: index);
      queue.add(tracks.map(_toMediaItem).toList());
      _emit(
        _snapshot.copyWith(
          queue: _queueCtrl.queue,
          currentIndex: index,
          currentTrack: tracks[index],
          shuffleEnabled: false,
        ),
      );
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
    if (_disposed ||
        _isCasting ||
        !_settings.offlineMode ||
        current == null ||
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

  @override
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
    String? queueId,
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
      final (downloaded, mappedIdx) = _offlineQueue(
        effectiveTracks,
        effectiveInitialIndex,
      );
      if (downloaded.isEmpty) {
        await _localEngine.stop();
        _emit(
          _snapshot.copyWith(
            isBuffering: false,
            isPlaying: false,
            lastError:
                'Offline mode is on — no downloaded tracks in this queue',
          ),
        );
        return;
      }
      effectiveTracks = downloaded;
      effectiveInitialIndex = mappedIdx >= 0 ? mappedIdx : 0;
    }

    _queueCtrl.setQueue(effectiveTracks, initialIndex: effectiveInitialIndex);
    explicitPlayTickNotifier.value++;
    final safeIndex = _queueCtrl.currentIndex;
    final updatedQueue = _queueCtrl.queue;
    final firstTrack = _queueCtrl.currentTrack!;
    _activeMusicQueueId = firstTrack.kind == MediaKind.music
        ? ((queueId != null && queueId.isNotEmpty)
              ? queueId
              : 'q_${DateTime.now().microsecondsSinceEpoch}')
        : null;
    // Offline filtering may substitute another song. Never transfer the
    // missing entry's timestamp to its replacement.
    final resumeAt =
        startPosition != null &&
            !startPosition.isNegative &&
            initialIndex >= 0 &&
            initialIndex < tracks.length &&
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
      _emit(
        _snapshot.copyWith(
          queue: updatedQueue,
          currentIndex: safeIndex,
          currentTrack: firstTrack,
          isBuffering: false,
          isPlaying: false,
          shuffleEnabled: false,
          lastError:
              'Offline mode is on — "${firstTrack.title}" is not downloaded',
        ),
      );
      return;
    }

    _emit(
      _snapshot.copyWith(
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
      ),
    );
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
      _emit(
        _snapshot.copyWith(
          isBuffering: false,
          isPlaying: false,
          lastError: 'Playback failed: $err',
        ),
      );
    }
  }

  Future<void> playSingle(
    AudioTrack track, {
    bool suppressAutoplayPrefetch = false,
  }) => playQueue([track], suppressAutoplayPrefetch: suppressAutoplayPrefetch);

  Future<void> enqueueNext(AudioTrack track) async {
    if (_disposed ||
        _isBlockedByOfflineMode(track) ||
        track.kind.isLongForm ||
        (_snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    final insertAt = _queueCtrl.enqueueNext(track);
    final insertedEntryId = _queueCtrl.entries[insertAt].entryId;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    try {
      await _engine.insertTrack(insertAt, track);
      if (_disposed) return;
      _persistLastPlaybackState();
    } catch (e) {
      AppLogger.instance.log(
        'enqueueNext failed, rolling back: $e',
        level: 'W',
      );
      if (!_disposed) {
        final rollbackIdx = _queueCtrl.entries.indexWhere(
          (entry) => entry.entryId == insertedEntryId,
        );
        if (rollbackIdx >= 0) {
          _queueCtrl.removeAt(rollbackIdx);
        }
        final restored = _queueCtrl.queue;
        queue.add(restored.map(_toMediaItem).toList());
        _emit(
          _snapshot.copyWith(
            queue: restored,
            lastError: 'Queue update failed: $e',
          ),
        );
        _persistLastPlaybackState();
      }
    }
  }

  Future<void> enqueueLast(AudioTrack track) async {
    if (_disposed ||
        _isBlockedByOfflineMode(track) ||
        track.kind.isLongForm ||
        (_snapshot.currentTrack?.kind.isLongForm ?? false)) {
      return;
    }
    if (_queueCtrl.isEmpty) {
      await playSingle(track);
      return;
    }
    final insertAt = _queueCtrl.enqueueLast(track);
    final insertedEntryId = _queueCtrl.entries[insertAt].entryId;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));
    try {
      await _engine.appendTrack(track);
      if (_disposed) return;
      _persistLastPlaybackState();
    } catch (e) {
      AppLogger.instance.log(
        'enqueueLast failed, rolling back: $e',
        level: 'W',
      );
      if (!_disposed) {
        final rollbackIdx = _queueCtrl.entries.indexWhere(
          (entry) => entry.entryId == insertedEntryId,
        );
        if (rollbackIdx >= 0) {
          _queueCtrl.removeAt(rollbackIdx);
        }
        final restored = _queueCtrl.queue;
        queue.add(restored.map(_toMediaItem).toList());
        _emit(
          _snapshot.copyWith(
            queue: restored,
            lastError: 'Queue update failed: $e',
          ),
        );
        _persistLastPlaybackState();
      }
    }
  }

  @override
  Future<void> enqueueAllLast(List<AudioTrack> tracks) async {
    if (_disposed) return;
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

    final insertedEntryIds = <String>[];
    for (final t in unique) {
      final idx = _queueCtrl.enqueueLast(t);
      insertedEntryIds.add(_queueCtrl.entries[idx].entryId);
    }
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(_snapshot.copyWith(queue: nextQueue));

    var appendedCount = 0;
    try {
      for (final t in unique) {
        await _engine.appendTrack(t);
        appendedCount++;
        if (_disposed) return;
      }
      _persistLastPlaybackState();
      unawaited(_engine.setLoopMode(_snapshot.repeatMode));
    } catch (e) {
      AppLogger.instance.log(
        'enqueueAllLast failed at $appendedCount/${unique.length}, rolling back: $e',
        level: 'W',
      );
      if (!_disposed) {
        for (var i = insertedEntryIds.length - 1; i >= appendedCount; i--) {
          final entryId = insertedEntryIds[i];
          final rollbackIdx = _queueCtrl.entries.indexWhere(
            (entry) => entry.entryId == entryId,
          );
          if (rollbackIdx >= 0) {
            _queueCtrl.removeAt(rollbackIdx);
          }
        }
        final restored = _queueCtrl.queue;
        queue.add(restored.map(_toMediaItem).toList());
        _emit(
          _snapshot.copyWith(
            queue: restored,
            lastError: 'Queue update failed: $e',
          ),
        );
        _persistLastPlaybackState();
        if (appendedCount > 0) {
          unawaited(_engine.setLoopMode(_snapshot.repeatMode));
        }
      }
    }
  }

  Future<bool> reorderQueue(int oldIndex, int newIndex) async {
    if (_disposed) return false;
    final cast = _isCasting ? _cast : null;
    if (cast != null) {
      // Don't publish or persist a speculative move. An acknowledgement for
      // a prior queue must not reorder a replacement with the same track IDs.
      List<String> entryIds() =>
          _queueCtrl.entries.map((e) => e.entryId).toList();
      final original = entryIds();
      final confirmed = await cast.moveTrack(
        oldIndex,
        newIndex,
        fullQueue: _queueCtrl.queue,
      );
      if (!confirmed ||
          _disposed ||
          !_isCasting ||
          !listEquals(original, entryIds())) {
        return false;
      }
    }
    if (!_queueCtrl.reorder(oldIndex, newIndex)) return false;
    final nextQueue = _queueCtrl.queue;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(
      _snapshot.copyWith(
        queue: nextQueue,
        currentIndex: _queueCtrl.currentIndex,
      ),
    );
    if (cast != null) {
      _castExpectedTrackId = _queueCtrl.currentTrack?.id;
      _castJumpGuardUntil = DateTime.now().add(
        const Duration(milliseconds: 2500),
      );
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
    _emit(
      _snapshot.copyWith(
        queue: nextQueue,
        currentIndex: res.newIndex,
        currentTrack: nextTrack,
      ),
    );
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
      _emit(
        _snapshot.copyWith(
          queue: nextQueue,
          currentIndex: 0,
          currentTrack: current,
        ),
      );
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
      _emit(
        _snapshot.copyWith(
          queue: nextQueue,
          currentIndex: 0,
          currentTrack: current,
        ),
      );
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

  @override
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
      _emit(
        _snapshot.copyWith(
          currentIndex: index,
          currentTrack: track,
          isBuffering: false,
          isPlaying: false,
          lastError: 'Offline mode is on — "${track.title}" is not downloaded',
        ),
      );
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
      _castJumpGuardUntil = DateTime.now().add(
        const Duration(milliseconds: 2500),
      );
    }
    _finishedEntry = null;
    positionNotifier.value = resumeAt;
    mediaItem.add(_toMediaItem(track));
    _emit(
      _snapshot.copyWith(
        currentIndex: index,
        currentTrack: track,
        position: resumeAt,
        duration: track.duration,
        isBuffering: !_isCasting,
        clearError: true,
      ),
    );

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

  @override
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
        AppLogger.instance.log(
          'Autoplay radio prefetch failed: $e',
          level: 'D',
        );
      } finally {
        _isFetchingAutoplay = false;
      }
    }());
  }

  @override
  Future<void> _skipOffline(int direction) async {
    final tracks = _snapshot.queue;
    if (tracks.isEmpty) return;
    if (_snapshot.currentIndex < 0 || _snapshot.currentIndex >= tracks.length) {
      return;
    }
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

  void toggleShuffle() {
    final oldCurrentIdx = _queueCtrl.currentIndex;
    _queueCtrl.toggleShuffle();
    final nextQueue = _queueCtrl.queue;
    final nextIdx = _queueCtrl.currentIndex;
    queue.add(nextQueue.map(_toMediaItem).toList());
    _emit(
      _snapshot.copyWith(
        queue: nextQueue,
        currentIndex: nextIdx,
        shuffleEnabled: _queueCtrl.shuffleEnabled,
      ),
    );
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
}
