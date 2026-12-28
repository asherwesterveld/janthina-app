import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/media_models.dart';
import '../../core/podcasts/ad_skip_service.dart';
import '../../core/podcasts/podcast_service.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart'
    show PodcastAdSegment, PodcastLocalTranscript;
import '../../core/storage/library_db.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

/// Returns indices of transcript cues whose text contains [query]
/// (case-insensitive). Empty queries return an empty list.
@visibleForTesting
List<int> searchTranscriptCues(List<TranscriptCue> cues, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty || cues.isEmpty) return const [];
  final hits = <int>[];
  for (var i = 0; i < cues.length; i++) {
    if (cues[i].text.toLowerCase().contains(q)) {
      hits.add(i);
    }
  }
  return hits;
}

/// Computes contiguous `[startIndex, endIndex)` cue slices for each chapter
/// in a single linear pass (assuming cues are ordered by timestamp).
@visibleForTesting
List<({int startIndex, int endIndex})> indexTranscriptChapters(
  List<PodcastChapter> chapters,
  List<TranscriptCue> cues,
) {
  if (chapters.isEmpty) return const [];
  if (cues.isEmpty) {
    return List<({int startIndex, int endIndex})>.filled(chapters.length, (
      startIndex: 0,
      endIndex: 0,
    ));
  }
  final sortedCues = cues;
  final out = <({int startIndex, int endIndex})>[];
  var cursor = 0;
  for (var i = 0; i < chapters.length; i++) {
    final start = chapters[i].startTime;
    final end = i + 1 < chapters.length ? chapters[i + 1].startTime : null;
    while (cursor < sortedCues.length && sortedCues[cursor].startTime < start) {
      cursor++;
    }
    final sliceStart = cursor;
    var sliceEnd = cursor;
    while (sliceEnd < sortedCues.length &&
        (end == null || sortedCues[sliceEnd].startTime < end)) {
      sliceEnd++;
    }
    out.add((startIndex: sliceStart, endIndex: sliceEnd));
    cursor = sliceEnd;
  }
  return out;
}

class ChaptersTranscriptPanel extends ConsumerStatefulWidget {
  const ChaptersTranscriptPanel({
    super.key,
    required this.track,
    required this.fg,
    required this.fgMuted,
    required this.accent,
  });

  final AudioTrack track;
  final Color fg;
  final Color fgMuted;
  final Color accent;

  @override
  ConsumerState<ChaptersTranscriptPanel> createState() =>
      _ChaptersTranscriptPanelState();
}

class _ChaptersTranscriptPanelState
    extends ConsumerState<ChaptersTranscriptPanel> {
  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();
  final GlobalKey _activeCueKey = GlobalKey();
  String _searchQuery = '';
  Future<(List<PodcastChapter>, List<TranscriptCue>)>? _podcastFuture;
  Future<AudiobookDetails?>? _bookFuture;
  StreamSubscription<PodcastLocalTranscript?>? _localTranscriptSub;
  List<TranscriptCue> _localCues = const [];
  List<AnchorMatch> _localAnchors = const [];
  bool _syncToAudio = true;
  int? _manualExpandedChapter;
  static const Key _centerKey = ValueKey('transcript_center_sliver');
  int _lastSyncedChapter = -1;
  int _lastSyncedCue = -1;
  int _anchorCueIdx = 0;
  List<PodcastChapter>? _cachedChaptersRef;
  List<TranscriptCue>? _cachedCuesRef;
  int _cachedChaptersLen = -1;
  int _cachedCuesLen = -1;
  List<({int startIndex, int endIndex})> _cachedChapterRanges = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ChaptersTranscriptPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _syncToAudio = true;
      _manualExpandedChapter = null;
      _lastSyncedChapter = -1;
      _lastSyncedCue = -1;
      _anchorCueIdx = 0;
      _localCues = const [];
      _localAnchors = const [];
      _searchQuery = '';
      _searchCtrl.clear();
      _load();
    }
  }

  @override
  void dispose() {
    unawaited(_localTranscriptSub?.cancel());
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _load() {
    unawaited(_localTranscriptSub?.cancel());
    _localTranscriptSub = null;
    if (widget.track.kind == MediaKind.podcast) {
      _podcastFuture = _loadPodcastData();
      _localTranscriptSub = ref
          .read(libraryDbProvider)
          .watchLocalTranscript(widget.track.id)
          .listen((local) {
            if (!mounted) return;
            final cues = local != null
                ? LibraryDb.decodeTranscriptCues(local.cuesJson)
                : const <TranscriptCue>[];
            final anchors = (local != null && local.source == 'rss_remapped')
                ? AdSkipService.decodeAnchors(local.offsetSummary)
                : const <AnchorMatch>[];
            setState(() {
              _localCues = cues;
              _localAnchors = anchors;
              _lastSyncedCue = -1;
              _lastSyncedChapter = -1;
            });
          });
    } else {
      final bookId = widget.track.albumId ?? widget.track.id;
      _bookFuture = ref
          .read(jellyfinClientProvider)
          .getAudiobookDetails(
            AlbumItem(
              id: bookId,
              title: widget.track.album ?? widget.track.title,
              artist: widget.track.artist,
              kind: MediaKind.audiobook,
            ),
          );
    }
  }

  Future<(List<PodcastChapter>, List<TranscriptCue>)> _loadPodcastData() async {
    final svc = ref.read(podcastServiceProvider);
    final db = ref.read(libraryDbProvider);
    var extras = svc.extrasForEpisode(widget.track.id);
    if (extras == null) {
      final show = ref
          .read(podcastsProvider)
          .where(
            (s) => s.title.toLowerCase() == widget.track.artist.toLowerCase(),
          )
          .firstOrNull;
      if (show != null) {
        extras = await svc.fetchEpisodeExtras(show, widget.track.id);
      }
    }
    final chaptersFuture = svc.fetchChapters(widget.track, extras);
    final localTranscript = await db.getLocalTranscript(widget.track.id);
    final localCues = localTranscript != null
        ? LibraryDb.decodeTranscriptCues(localTranscript.cuesJson)
        : const <TranscriptCue>[];
    final transcriptCues = localCues.isNotEmpty
        ? localCues
        : await svc.fetchTranscript(extras);
    final chapters = await chaptersFuture;
    return (chapters, transcriptCues);
  }

  List<TranscriptCue> _cuesForChapter(
    List<PodcastChapter> chapters,
    int index,
    List<TranscriptCue> allCues,
  ) {
    if (allCues.isEmpty || index < 0 || index >= chapters.length) {
      return const [];
    }
    if (!identical(_cachedChaptersRef, chapters) ||
        !identical(_cachedCuesRef, allCues) ||
        _cachedChaptersLen != chapters.length ||
        _cachedCuesLen != allCues.length) {
      _cachedChaptersRef = chapters;
      _cachedCuesRef = allCues;
      _cachedChaptersLen = chapters.length;
      _cachedCuesLen = allCues.length;
      _cachedChapterRanges = indexTranscriptChapters(chapters, allCues);
    }
    final range = _cachedChapterRanges[index];
    if (range.endIndex <= range.startIndex) return const [];
    return allCues.sublist(range.startIndex, range.endIndex);
  }

  void _syncToCue(int targetIdx, {bool forceReanchor = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _activeCueKey.currentContext;
      if (!forceReanchor && ctx != null) {
        unawaited(
          Scrollable.ensureVisible(
            ctx,
            alignment: 0.25,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          ),
        );
        return;
      }
      if (_anchorCueIdx != targetIdx) {
        setState(() => _anchorCueIdx = targetIdx);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || !_scrollCtrl.hasClients) return;
          final pos = _scrollCtrl.position;
          final targetOffset = targetIdx > 0
              ? (-48.0).clamp(pos.minScrollExtent, pos.maxScrollExtent)
              : 0.0;
          _scrollCtrl.jumpTo(targetOffset);
        });
      } else if (_scrollCtrl.hasClients) {
        final pos = _scrollCtrl.position;
        final targetOffset = targetIdx > 0
            ? (-48.0).clamp(pos.minScrollExtent, pos.maxScrollExtent)
            : 0.0;
        _scrollCtrl.jumpTo(targetOffset);
      }
    });
  }

  PodcastAdSegment? _matchingAdForCue(
    TranscriptCue cue,
    List<PodcastAdSegment> ads,
  ) {
    final ms = cue.startTime.inMilliseconds;
    for (final seg in ads) {
      if (ms >= seg.startMs && ms < seg.endMs) return seg;
    }
    return null;
  }

  Widget _buildCueTile(
    TranscriptCue cue, {
    bool isActive = false,
    PodcastAdSegment? adSegment,
    int? nextCueMs,
  }) {
    final handler = ref.read(audioHandlerProvider);
    final adSkip = ref.read(adSkipServiceProvider);
    final isAd = adSegment != null;
    const adColor = Colors.amber;
    final bgColor = isActive
        ? widget.accent.withValues(alpha: 0.24)
        : (isAd ? adColor.withValues(alpha: 0.20) : AppTheme.transparent);
    final borderColor = isActive
        ? widget.accent
        : (isAd ? adColor : null);
    final tsColor = isAd ? adColor : widget.accent;
    final canMark = adSkip != null && cue.startTime > Duration.zero;
    return Semantics(
      button: cue.startTime > Duration.zero,
      label: cue.startTime > Duration.zero
          ? l10nOf(context).chaptersSeekTo(formatDuration(cue.startTime))
          : null,
      child: InkWell(
        key: isActive ? _activeCueKey : null,
        onTap: cue.startTime > Duration.zero
            ? () => unawaited(handler.userSeek(cue.startTime))
            : null,
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            border: borderColor != null
                ? Border(left: BorderSide(color: borderColor, width: 3))
                : null,
          ),
          padding: EdgeInsets.fromLTRB(
            borderColor != null ? 9 : 12,
            6,
            12,
            6,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cue.startTime > Duration.zero)
                Container(
                  width: 66,
                  padding: const EdgeInsets.only(right: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDuration(cue.startTime),
                        style: TextStyle(
                          color: tsColor,
                          fontSize: 12,
                          fontWeight:
                              (isActive || isAd) ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      if (canMark)
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            if (isAd) {
                              final cueStartMs = cue.startTime.inMilliseconds;
                              final cueEndMs =
                                  (nextCueMs != null && nextCueMs > cueStartMs)
                                  ? nextCueMs
                                  : adSegment.endMs;
                              await adSkip.markCueNotAd(
                                segment: adSegment,
                                episode: widget.track,
                                cueStartMs: cueStartMs,
                                cueEndMs: cueEndMs,
                                cueText: cue.text,
                              );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Marked as not an ad'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            } else {
                              final startMs = cue.startTime.inMilliseconds;
                              final endMs =
                                  (nextCueMs != null && nextCueMs > startMs)
                                  ? nextCueMs
                                  : startMs + 30000;
                              final localPath = ref
                                  .read(downloadManagerProvider)
                                  .getLocalPath(widget.track.id);
                              await adSkip.markAsAd(
                                episode: widget.track,
                                startMs: startMs,
                                endMs: endMs,
                                snippet: cue.text.length > 140
                                    ? cue.text.substring(0, 140)
                                    : cue.text,
                                localFilePath: localPath,
                              );
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Marked segment as ad'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            }
                          },
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 28,
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.only(top: 4, bottom: 2),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isAd
                                    ? adColor.withValues(alpha: 0.30)
                                    : AppTheme.transparent,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isAd
                                      ? adColor
                                      : widget.fgMuted.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                'Ad',
                                style: TextStyle(
                                  color: isAd ? adColor : widget.fgMuted,
                                  fontSize: 10.5,
                                  fontWeight: isAd
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: Text(
                  cue.speaker != null
                      ? '${cue.speaker}: ${cue.text}'
                      : cue.text,
                  style: TextStyle(
                    color: isActive ? widget.accent : widget.fg,
                    fontSize: 13.5,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _scrollToOffset(double offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final clamped = offset.clamp(0.0, _scrollCtrl.position.maxScrollExtent);
      unawaited(
        _scrollCtrl.animateTo(
          clamped,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final handler = ref.read(audioHandlerProvider);
    final liquidGlass = watchLiquidGlassUi(ref);

    if (widget.track.kind == MediaKind.audiobook) {
      return FutureBuilder<AudiobookDetails?>(
        future: _bookFuture,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final chapters = snap.data?.chapters ?? const <AudiobookChapter>[];
          if (chapters.isEmpty) {
            return Center(
              child: Text(
                l10nOf(context).chaptersNoneAudiobook,
                style: TextStyle(color: widget.fgMuted),
              ),
            );
          }
          final activeCh = ref.watch(
            playbackPositionProvider.select(
              (pos) => _findActiveBookChapterIndex(chapters, pos),
            ),
          );
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: chapters.length,
            itemBuilder: (_, i) {
              final ch = chapters[i];
              final isActive = i == activeCh;
              return ListTile(
                dense: true,
                leading: Text(
                  formatDuration(ch.start),
                  style: TextStyle(
                    color: widget.accent,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                title: Text(
                  ch.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isActive ? widget.accent : widget.fg,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 14,
                  ),
                ),
                onTap: () => unawaited(handler.seek(ch.start)),
              );
            },
          );
        },
      );
    }

    return FutureBuilder<(List<PodcastChapter>, List<TranscriptCue>)>(
      future: _podcastFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final baseChapters = snap.data?.$1 ?? const <PodcastChapter>[];
        final baseCues = snap.data?.$2 ?? const <TranscriptCue>[];
        final cues = _localCues.isNotEmpty ? _localCues : baseCues;
        final chapters = (_localAnchors.isNotEmpty && baseChapters.isNotEmpty)
            ? [
                for (final ch in baseChapters)
                  PodcastChapter(
                    title: ch.title,
                    startTime: AdSkipService.remapTimestamp(
                      ch.startTime,
                      _localAnchors,
                    ),
                    imgUrl: ch.imgUrl,
                    url: ch.url,
                  ),
              ]
            : baseChapters;

        if (chapters.isEmpty && cues.isEmpty) {
          return Center(
            child: Text(
              l10nOf(context).chaptersNonePodcast,
              style: TextStyle(color: widget.fgMuted),
            ),
          );
        }

        final (activeChapter, activeCue) = ref.watch(
          playbackPositionProvider.select(
            (pos) => (
              _findActivePodcastChapterIndex(chapters, pos),
              _findActiveCueIndex(cues, pos),
            ),
          ),
        );

        return ValueListenableBuilder<List<PodcastAdSegment>>(
          valueListenable: handler.activeAdSegmentsNotifier,
          builder: (context, activeAds, _) {
        if (chapters.isEmpty) {
          if (_syncToAudio && activeCue >= 0 && activeCue != _lastSyncedCue) {
            final isInitial = _lastSyncedCue < 0;
            _lastSyncedCue = activeCue;
            _syncToCue(activeCue, forceReanchor: isInitial);
          }
          final anchor = _anchorCueIdx.clamp(0, cues.length - 1);
          return Stack(
            children: [
              NotificationListener<UserScrollNotification>(
                onNotification: (n) {
                  if (n.direction.name != 'idle' && _syncToAudio) {
                    setState(() => _syncToAudio = false);
                  }
                  return false;
                },
                child: CustomScrollView(
                  controller: _scrollCtrl,
                  center: _centerKey,
                  slivers: [
                    if (anchor > 0)
                      SliverList.builder(
                        itemCount: anchor,
                        itemBuilder: (_, i) {
                          final idx = anchor - 1 - i;
                          return _buildCueTile(
                            cues[idx],
                            isActive: idx == activeCue,
                            adSegment: _matchingAdForCue(cues[idx], activeAds),
                            nextCueMs: idx + 1 < cues.length
                                ? cues[idx + 1].startTime.inMilliseconds
                                : null,
                          );
                        },
                      ),
                    SliverList.builder(
                      key: _centerKey,
                      itemCount: cues.length - anchor,
                      itemBuilder: (_, i) {
                        final idx = anchor + i;
                        return _buildCueTile(
                          cues[idx],
                          isActive: idx == activeCue,
                          adSegment: _matchingAdForCue(cues[idx], activeAds),
                          nextCueMs: idx + 1 < cues.length
                              ? cues[idx + 1].startTime.inMilliseconds
                              : null,
                        );
                      },
                    ),
                    const SliverToBoxAdapter(child: SizedBox(height: 56)),
                  ],
                ),
              ),
              if (!_syncToAudio)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8,
                  child: Center(
                    child: LiquidGlassButton(
                      enabled: liquidGlass,
                      style: LiquidGlassButtonStyle.tonal,
                      onPressed: () {
                        setState(() {
                          _syncToAudio = true;
                          _lastSyncedCue = -1;
                        });
                      },
                      icon: const Icon(Icons.my_location_rounded, size: 16),
                      label: Text(l10nOf(context).commonSync),
                    ),
                  ),
                ),
            ],
          );
        }

        final expandedChapter = _syncToAudio
            ? (activeChapter >= 0 ? activeChapter : 0)
            : _manualExpandedChapter;

        if (_syncToAudio && _searchQuery.trim().isEmpty) {
          if (activeCue >= 0 &&
              (activeCue != _lastSyncedCue ||
                  activeChapter != _lastSyncedChapter)) {
            final isInitial = _lastSyncedCue < 0;
            _lastSyncedCue = activeCue;
            _lastSyncedChapter = activeChapter;
            final chIdx = expandedChapter ?? 0;
            final chCues = _cuesForChapter(chapters, chIdx, cues);
            final cueInChapter = chCues.indexWhere(
              (c) => identical(c, cues[activeCue]),
            );
            if (cueInChapter >= 0) {
              _syncToCue(cueInChapter, forceReanchor: isInitial);
            }
          } else if (activeChapter >= 0 &&
              activeChapter != _lastSyncedChapter) {
            _lastSyncedChapter = activeChapter;
            _scrollToOffset(activeChapter * 54.0);
          }
        }

        final headerBg = Color.alphaBlend(
          widget.accent.withValues(alpha: 0.22),
          Theme.of(context).colorScheme.surfaceContainerHigh,
        );

        final searchHits = searchTranscriptCues(cues, _searchQuery);
        final isSearching = _searchQuery.trim().isNotEmpty;

        final searchField = TextField(
          controller: _searchCtrl,
          style: TextStyle(color: widget.fg, fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            hintText: l10nOf(context).transcriptSearchHint,
            hintStyle: TextStyle(color: widget.fgMuted, fontSize: 13),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 18,
              color: widget.fgMuted,
            ),
            suffixIcon: isSearching
                ? IconButton(
                    tooltip: l10nOf(context).commonClear,
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: widget.fgMuted,
                    ),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            filled: !liquidGlass,
            fillColor: liquidGlass
                ? AppTheme.transparent
                : widget.fg.withValues(alpha: 0.08),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(liquidGlass ? 14 : 10),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (v) => setState(() {
            _searchQuery = v;
            if (v.trim().isNotEmpty) _syncToAudio = false;
          }),
        );

        return Column(
          children: [
            if (cues.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: liquidGlass
                    ? LiquidGlassSurface(
                        enableBlur: false,
                        variant: LiquidGlassVariant.clear,
                        radius: 14,
                        enableShadow: false,
                        child: searchField,
                      )
                    : searchField,
              ),
            Expanded(
              child: isSearching
                  ? (searchHits.isEmpty
                        ? Center(
                            child: Text(
                              l10nOf(context).transcriptSearchEmpty,
                              style: TextStyle(color: widget.fgMuted),
                            ),
                          )
                        : ListView.builder(
                            itemCount: searchHits.length,
                            itemBuilder: (context, i) {
                              final cue = cues[searchHits[i]];
                              final timed = cue.startTime > Duration.zero;
                              final leadIn = Duration(
                                milliseconds: math.max(
                                  0,
                                  cue.startTime.inMilliseconds - 2000,
                                ),
                              );
                              return ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                leading: timed
                                    ? Text(
                                        formatDuration(cue.startTime),
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: widget.accent,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      )
                                    : null,
                                title: Text(
                                  cue.text,
                                  style: TextStyle(
                                    color: widget.fg,
                                    fontSize: 13,
                                  ),
                                ),
                                onTap: timed
                                    ? () => unawaited(
                                        ref
                                            .read(audioHandlerProvider)
                                            .userSeek(leadIn),
                                      )
                                    : null,
                              );
                            },
                          ))
                  : Stack(
                      children: [
                        NotificationListener<UserScrollNotification>(
                          onNotification: (n) {
                            if (n.direction.name != 'idle' && _syncToAudio) {
                              setState(() {
                                _syncToAudio = false;
                                _manualExpandedChapter ??= activeChapter >= 0
                                    ? activeChapter
                                    : 0;
                              });
                            }
                            return false;
                          },
                          child: Builder(
                            builder: (context) {
                              Widget buildChapterHeader(int i) {
                                final ch = chapters[i];
                                final chCues = _cuesForChapter(
                                  chapters,
                                  i,
                                  cues,
                                );
                                final isExpanded =
                                    expandedChapter == i && chCues.isNotEmpty;
                                final isCurrentChapter = i == activeChapter;
                                final headerInner = Semantics(
                                  button: true,
                                  label: ch.title,
                                  child: InkWell(
                                    onTap: () {
                                      if (chCues.isEmpty) {
                                        unawaited(handler.seek(ch.startTime));
                                        return;
                                      }
                                      setState(() {
                                        _syncToAudio = false;
                                        _manualExpandedChapter = isExpanded
                                            ? null
                                            : i;
                                        _anchorCueIdx = 0;
                                      });
                                    },
                                    child: Container(
                                      constraints: const BoxConstraints(
                                        minHeight: 54,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      decoration: (!liquidGlass && isExpanded)
                                          ? BoxDecoration(
                                              border: Border(
                                                bottom: BorderSide(
                                                  color: widget.fgMuted
                                                      .withValues(alpha: 0.2),
                                                ),
                                              ),
                                            )
                                          : null,
                                      child: Row(
                                        children: [
                                          Semantics(
                                            button: true,
                                            label: l10nOf(context)
                                                .chaptersSeekTo(
                                                  formatDuration(ch.startTime),
                                                ),
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              onTap: () => unawaited(
                                                handler.seek(ch.startTime),
                                              ),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 8,
                                                    ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.play_arrow_rounded,
                                                      size: 16,
                                                      color: widget.accent,
                                                    ),
                                                    const SizedBox(width: 2),
                                                    Text(
                                                      formatDuration(
                                                        ch.startTime,
                                                      ),
                                                      style: TextStyle(
                                                        color: widget.accent,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              ch.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isCurrentChapter
                                                    ? widget.accent
                                                    : widget.fg,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          if (chCues.isNotEmpty)
                                            Icon(
                                              isExpanded
                                                  ? Icons.expand_less_rounded
                                                  : Icons.expand_more_rounded,
                                              color: widget.fgMuted,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                                return liquidGlass
                                    ? LiquidGlassSurface(
                                        enabled: isExpanded || isCurrentChapter,
                                        enableBlur: false,
                                        variant: LiquidGlassVariant.clear,
                                        radius: 12,
                                        tintColor: widget.accent,
                                        tintOpacity: isExpanded ? 0.24 : 0.14,
                                        enableShadow: false,
                                        child: Material(
                                          type: MaterialType.transparency,
                                          child: headerInner,
                                        ),
                                      )
                                    : Material(
                                        color: isExpanded
                                            ? headerBg
                                            : (isCurrentChapter
                                                  ? widget.accent.withValues(
                                                      alpha: 0.10,
                                                    )
                                                  : AppTheme.transparent),
                                        child: headerInner,
                                      );
                              }

                              final expIdx = expandedChapter;
                              final expCues = expIdx != null
                                  ? _cuesForChapter(chapters, expIdx, cues)
                                  : const <TranscriptCue>[];
                              if (expIdx == null || expCues.isEmpty) {
                                return CustomScrollView(
                                  controller: _scrollCtrl,
                                  slivers: [
                                    for (var i = 0; i < chapters.length; i++)
                                      SliverToBoxAdapter(
                                        child: buildChapterHeader(i),
                                      ),
                                    const SliverToBoxAdapter(
                                      child: SizedBox(height: 56),
                                    ),
                                  ],
                                );
                              }
                              final anchor = _anchorCueIdx.clamp(
                                0,
                                expCues.length - 1,
                              );
                              return CustomScrollView(
                                controller: _scrollCtrl,
                                center: _centerKey,
                                slivers: [
                                  for (var i = 0; i < expIdx; i++)
                                    SliverToBoxAdapter(
                                      child: buildChapterHeader(i),
                                    ),
                                  SliverToBoxAdapter(
                                    child: buildChapterHeader(expIdx),
                                  ),
                                  if (anchor > 0)
                                    SliverList.builder(
                                      itemCount: anchor,
                                      itemBuilder: (_, ci) {
                                        final idx = anchor - 1 - ci;
                                        final cue = expCues[idx];
                                        return _buildCueTile(
                                          cue,
                                          isActive:
                                              activeCue >= 0 &&
                                              identical(cue, cues[activeCue]),
                                          adSegment: _matchingAdForCue(
                                            cue,
                                            activeAds,
                                          ),
                                          nextCueMs: idx + 1 < expCues.length
                                              ? expCues[idx + 1]
                                                    .startTime
                                                    .inMilliseconds
                                              : null,
                                        );
                                      },
                                    ),
                                  SliverList.builder(
                                    key: _centerKey,
                                    itemCount: expCues.length - anchor,
                                    itemBuilder: (_, ci) {
                                      final idx = anchor + ci;
                                      final cue = expCues[idx];
                                      return _buildCueTile(
                                        cue,
                                        isActive:
                                            activeCue >= 0 &&
                                            identical(cue, cues[activeCue]),
                                        adSegment: _matchingAdForCue(
                                          cue,
                                          activeAds,
                                        ),
                                        nextCueMs: idx + 1 < expCues.length
                                            ? expCues[idx + 1]
                                                  .startTime
                                                  .inMilliseconds
                                            : null,
                                      );
                                    },
                                  ),
                                  for (
                                    var i = expIdx + 1;
                                    i < chapters.length;
                                    i++
                                  )
                                    SliverToBoxAdapter(
                                      child: buildChapterHeader(i),
                                    ),
                                  const SliverToBoxAdapter(
                                    child: SizedBox(height: 56),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        if (!_syncToAudio)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 8,
                            child: Center(
                              child: LiquidGlassButton(
                                enabled: liquidGlass,
                                style: LiquidGlassButtonStyle.tonal,
                                onPressed: () {
                                  setState(() {
                                    _syncToAudio = true;
                                    _manualExpandedChapter = null;
                                    _lastSyncedChapter = -1;
                                    _lastSyncedCue = -1;
                                  });
                                },
                                icon: const Icon(
                                  Icons.my_location_rounded,
                                  size: 16,
                                ),
                                label: Text(l10nOf(context).commonSync),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
          },
        );
      },
    );
  }
}

int _findActiveBookChapterIndex(List<AudiobookChapter> chapters, Duration pos) {
  var lo = 0;
  var hi = chapters.length - 1;
  var ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (pos >= chapters[mid].start) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}

int _findActivePodcastChapterIndex(
  List<PodcastChapter> chapters,
  Duration pos,
) {
  var lo = 0;
  var hi = chapters.length - 1;
  var ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    if (pos >= chapters[mid].startTime) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}

int _findActiveCueIndex(List<TranscriptCue> cues, Duration pos) {
  var lo = 0;
  var hi = cues.length - 1;
  var ans = -1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final start = cues[mid].startTime;
    if (start <= Duration.zero) {
      if (mid == 0 || cues[mid - 1].startTime <= Duration.zero) {
        lo = mid + 1;
      } else {
        for (var i = 0; i < cues.length; i++) {
          if (cues[i].startTime > Duration.zero && pos >= cues[i].startTime) {
            ans = i;
          }
        }
        return ans;
      }
    } else if (pos >= start) {
      ans = mid;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return ans;
}
