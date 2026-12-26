part of 'app_audio_handler.dart';

mixin _AudioHandlerAdSkipMixin on _AppAudioHandlerCore {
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
      activeAdSegmentsNotifier.value = segs
          .where((s) => s.status == 'active')
          .toList(growable: false);
      _checkAdSkipAtPosition(positionNotifier.value, force: true);
    }
  }

  @override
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

    final shouldAutoSkip =
        insideSeg.status == 'active' &&
        _settings.smartAdSkipEnabled &&
        _engine.isPlaying &&
        AdSkipService.shouldAutoSkipSegment(
          source: insideSeg.source,
          confidence: insideSeg.confidence,
        ) &&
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
    if (track == null || track.kind != MediaKind.podcast || adSkip == null) {
      return;
    }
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

  @override
  void _handlePodcastScrubOnFastForward(AudioTrack? track, int beforeMs) {
    if (track == null ||
        track.kind != MediaKind.podcast ||
        _adSkipService == null) {
      return;
    }
    final now = DateTime.now();
    if (_lastScrubAt != null && now.difference(_lastScrubAt!).inSeconds <= 12) {
      _scrubTapCount++;
    } else {
      _scrubSessionStartMs = beforeMs;
      _scrubTapCount = 1;
    }
    _lastScrubAt = now;
    _scrubConfirmTimer?.cancel();
    if (_scrubTapCount >= 2 &&
        _scrubTapCount <= 5 &&
        _scrubSessionStartMs != null) {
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
  void _cancelPodcastScrub() {
    _scrubConfirmTimer?.cancel();
    _scrubTapCount = 0;
    _scrubSessionStartMs = null;
  }
}
