import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/models/media_models.dart';
import '../../../core/podcasts/ad_skip_service.dart';
import '../../../core/podcasts/podcast_service.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/storage/app_database.dart' show PodcastAdSegment;
import '../../../core/storage/library_db.dart';
import '../../../l10n/l10n.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_routes.dart';
import '../../widgets/download_helpers.dart';
import '../../widgets/artwork_image.dart';
import '../../widgets/external_links.dart';
import '../../widgets/linkified_text.dart';
import 'podcast_detail_screen.dart';

class PodcastEpisodeDetailScreen extends ConsumerStatefulWidget {
  const PodcastEpisodeDetailScreen({
    super.key,
    required this.episode,
    this.show,
    this.allEpisodes,
  });

  final AudioTrack episode;
  final PodcastShow? show;
  final List<AudioTrack>? allEpisodes;

  @override
  ConsumerState<PodcastEpisodeDetailScreen> createState() =>
      _PodcastEpisodeDetailScreenState();
}

class _PodcastEpisodeDetailScreenState
    extends ConsumerState<PodcastEpisodeDetailScreen> {
  Podcast20Extras? _extras;
  List<PodcastChapter> _chapters = const [];
  List<TranscriptCue> _transcriptCues = const [];
  List<Map<String, dynamic>> _bookmarks = const [];
  List<PodcastAdSegment> _adSegments = const [];
  final Set<String> _expandedAdIds = {};
  bool _loadingExtras = true;
  bool _analyzingAds = false;
  AdAnalysisReport? _lastAdReport;

  @override
  void initState() {
    super.initState();
    unawaited(_loadExtras());
    unawaited(_loadBookmarks());
    unawaited(_loadAdSegments());
  }

  PodcastShow? _resolveShow() {
    if (widget.show != null) return widget.show;
    final shows = ref.read(podcastsProvider);
    return shows
        .where(
          (s) => s.title.toLowerCase() == widget.episode.artist.toLowerCase(),
        )
        .firstOrNull;
  }

  Future<void> _loadExtras() async {
    final svc = ref.read(podcastServiceProvider);
    var extras = svc.extrasForEpisode(widget.episode.id);
    if (extras == null) {
      final show = _resolveShow();
      if (show != null) {
        extras = await svc.fetchEpisodeExtras(show, widget.episode.id);
      }
    }
    List<PodcastChapter> chapters = const [];
    if (extras?.chaptersUrl != null) {
      chapters = await svc.fetchChapters(widget.episode, extras);
    }
    final local = await ref
        .read(libraryDbProvider)
        .getLocalTranscript(widget.episode.id);
    final localCues = local != null
        ? LibraryDb.decodeTranscriptCues(local.cuesJson)
        : const <TranscriptCue>[];
    final cues = localCues.isNotEmpty
        ? localCues
        : await svc.fetchTranscript(extras);
    if (mounted) {
      setState(() {
        _extras = extras;
        _chapters = chapters;
        _transcriptCues = cues;
        _loadingExtras = false;
      });
    }
  }

  Future<void> _loadBookmarks() async {
    try {
      final rows = await ref
          .read(libraryDbProvider)
          .getBookmarks(widget.episode.id);
      if (mounted) setState(() => _bookmarks = rows);
    } catch (e) {
      AppLogger.instance.log('Load episode bookmarks failed: $e', level: 'D');
    }
  }

  Future<void> _loadAdSegments() async {
    try {
      final segs = await ref
          .read(libraryDbProvider)
          .getAdSegments(widget.episode.id);
      if (mounted) setState(() => _adSegments = segs);
    } catch (e) {
      AppLogger.instance.log('Load episode ad segments failed: $e', level: 'D');
    }
  }

  Future<void> _playEpisode({Duration? seekTo, bool fromStart = false}) async {
    final handler = ref.read(audioHandlerProvider);
    if (fromStart) {
      await ref
          .read(libraryDbProvider)
          .saveResumePosition(widget.episode.id, Duration.zero);
    }
    final queue = widget.allEpisodes;
    final idx = queue?.indexWhere((e) => e.id == widget.episode.id) ?? -1;
    // Bind the chapter to this load, not whichever item is active afterwards.
    await handler.playQueue(
      idx >= 0 ? queue! : [widget.episode],
      initialIndex: idx >= 0 ? idx : 0,
      startPosition: fromStart ? Duration.zero : seekTo,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      adAnalyzedEpisodesProvider,
      (_, _) => unawaited(_loadAdSegments()),
    );
    final l10n = l10nOf(context);
    final ep = widget.episode;
    final scheme = Theme.of(context).colorScheme;
    final artScheme = ref.watch(albumArtSchemeProvider(ep.artworkUrl)).value;
    final headerTint =
        artScheme?.primaryContainer.withValues(alpha: 0.55) ??
        scheme.primaryContainer.withValues(alpha: 0.35);

    final isDownloaded = ref.watch(
      downloadsProvider.select((s) => s.isDownloaded(ep.id)),
    );
    final adCount = ref.watch(
      adAnalyzedEpisodesProvider.select((a) => a.value?[ep.id]),
    );
    final dlProgress = ref.watch(
      downloadProgressProvider.select((m) => m[ep.id]),
    );
    final epState = ref.watch(episodeStatesProvider).value?[ep.id];
    final inInboxList = ref.watch(
      podcastInboxProvider.select(
        (async) => async.value?.any((e) => e.id == ep.id) ?? false,
      ),
    );
    final isPlayed = epState?.played ?? false;
    final inInbox =
        epState?.inboxState == 1 ||
        ((epState?.inboxState ?? 0) != -1 && inInboxList);

    final savedPos = ref
        .read(audioHandlerProvider)
        .getSavedResumePosition(ep.id);
    final totalMs = ep.duration.inMilliseconds;
    final resumeMs = savedPos.inMilliseconds;
    final hasProgress = totalMs > 0 && resumeMs > 5000 && !isPlayed;
    final progress = hasProgress ? (resumeMs / totalMs).clamp(0.0, 1.0) : 0.0;
    final remaining = ep.duration - savedPos;

    final show = _resolveShow();
    final dateText = ep.publishedAt != null
        ? DateFormat.yMMMd().format(ep.publishedAt!.toLocal())
        : null;
    final notes = (_extras?.formattedDescription?.isNotEmpty == true)
        ? _extras!.formattedDescription!
        : (ep.description != null && ep.description!.isNotEmpty)
        ? ep.description!
        : l10n.infoNoShowNotes;

    final textScale = MediaQuery.textScalerOf(context)
        .scale(1.0)
        .clamp(1.0, 3.0);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280 + 92 * (textScale - 1.0),
            pinned: true,
            actions: [
              IconButton(
                icon: dlProgress != null
                    ? Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              value: dlProgress,
                              strokeWidth: 2,
                            ),
                          ),
                          const Icon(Icons.close_rounded, size: 12),
                        ],
                      )
                    : Icon(
                        downloadIconFor(
                          isDownloaded: isDownloaded,
                          isSmart: ref.watch(
                            downloadsProvider.select(
                              (s) => s.items[ep.id]?.isSmart ?? false,
                            ),
                          ),
                          isAdAnalyzed: adCount != null,
                        ),
                        color: isDownloaded
                            ? ((adCount ?? 0) > 0
                                  ? AppTheme.statusAdSkip
                                  : downloadIconColorFor(
                                      context,
                                      isDownloaded: isDownloaded,
                                      isSmart: ref.watch(
                                        downloadsProvider.select(
                                          (s) =>
                                              s.items[ep.id]?.isSmart ?? false,
                                        ),
                                      ),
                                    ))
                            : null,
                      ),
                style: isDownloaded
                    ? IconButton.styleFrom(
                        backgroundColor:
                            ((adCount ?? 0) > 0
                                    ? AppTheme.statusAdSkip
                                    : scheme.primary)
                                .withValues(alpha: 0.18),
                      )
                    : null,
                tooltip: dlProgress != null
                    ? l10n.downloadCancelTooltip
                    : (isDownloaded
                          ? (adCount != null
                                ? (adCount > 0
                                      ? l10n.episodeDownloadedAdsBlocked(
                                          adCount,
                                        )
                                      : l10n.episodeDownloadedCheckedAds)
                                : downloadTooltipFor(
                                    isDownloaded: true,
                                    isSmart: ref.watch(
                                      downloadsProvider.select(
                                        (s) => s.items[ep.id]?.isSmart ?? false,
                                      ),
                                    ),
                                    isDownloading: false,
                                    l10n: l10n,
                                  ))
                          : l10n.downloadEpisodeTooltip),
                onPressed: () =>
                    unawaited(handleTrackDownloadTap(context, ref, ep)),
              ),
              IconButton(
                icon: Icon(
                  inInbox ? Icons.inbox_rounded : Icons.inbox_outlined,
                  color: inInbox ? scheme.primary : null,
                ),
                style: inInbox
                    ? IconButton.styleFrom(
                        backgroundColor: scheme.primary.withValues(alpha: 0.18),
                      )
                    : null,
                tooltip: inInbox
                    ? l10n.playerRemoveFromInbox
                    : l10n.playerAddToInbox,
                onPressed: () async {
                  await setPodcastEpisodeInInbox(ref, ep.id, !inInbox);
                },
              ),
              IconButton(
                icon: const Icon(Icons.open_in_new_rounded),
                tooltip: l10n.commonOpenInAnotherApp,
                onPressed: () => showOpenInAnotherAppSheet(
                  context,
                  '${ep.title} ${ep.artist}',
                  kind: MediaKind.podcast,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [headerTint, scheme.surface],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 44, 20, 14),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Semantics(
                          button: true,
                          label: l10n.episodeViewArtworkSemantics,
                          child: GestureDetector(
                            onTap: () => showFullScreenArtwork(
                              context,
                              url: ep.artworkUrl,
                              title: ep.title,
                              kind: MediaKind.podcast,
                            ),
                            child: ArtworkImage(
                              url: highResArtworkUrl(ep.artworkUrl),
                              size: 120,
                              radius: 14,
                              kind: MediaKind.podcast,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          ep.title,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Semantics(
                          button: show != null,
                          label: ep.artist,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: show != null
                                ? () => unawaited(
                                    Navigator.push(
                                      context,
                                      buildZoomFadeRoute(
                                        PodcastDetailScreen(show: show),
                                      ),
                                    ),
                                  )
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Text(
                                [
                                  ep.artist,
                                  ?dateText,
                                  if (ep.duration > Duration.zero)
                                    formatDuration(ep.duration),
                                ].join(' • '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: show != null
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 150),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (hasProgress) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    if (hasProgress) ...[
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () =>
                              unawaited(_playEpisode(fromStart: true)),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.replay_rounded, size: 17),
                                const SizedBox(width: 4),
                                Text(l10n.bookStartFromBeginning),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      flex: hasProgress ? 2 : 3,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => unawaited(_playEpisode()),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          hasProgress && remaining > Duration.zero
                              ? l10n.bookResumeWithRemaining(
                                  formatDuration(remaining),
                                )
                              : (hasProgress
                                    ? l10n.bookResume
                                    : l10n.episodePlay),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        onPressed: () async {
                          await ref
                              .read(libraryDbProvider)
                              .setEpisodePlayed(ep.id, !isPlayed);
                          ref.invalidate(podcastInboxProvider);
                        },
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isPlayed
                                    ? Icons.check_circle_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 17,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isPlayed
                                    ? l10n.tilePlayed
                                    : l10n.bookMarkButton,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _analyzingAds
                            ? null
                            : () async {
                                final adSkip = ref.read(adSkipServiceProvider);
                                if (adSkip == null) return;
                                setState(() => _analyzingAds = true);
                                try {
                                  final svc = ref.read(podcastServiceProvider);
                                  var extras =
                                      _extras ?? svc.extrasForEpisode(ep.id);
                                  if (extras == null) {
                                    final show = _resolveShow();
                                    if (show != null) {
                                      extras = await svc.fetchEpisodeExtras(
                                        show,
                                        ep.id,
                                      );
                                    }
                                  }
                                  final cues = await svc.fetchTranscript(
                                    extras,
                                  );
                                  final localPath = ref
                                      .read(downloadManagerProvider)
                                      .getLocalPath(ep.id);
                                  final report = await adSkip
                                      .analyzeEpisodeDetailed(
                                        ep,
                                        localFilePath: localPath,
                                        cues: cues,
                                        description: notes,
                                        forceImmediate: true,
                                      );
                                  final localAfter = await ref
                                      .read(libraryDbProvider)
                                      .getLocalTranscript(ep.id);
                                  final updatedCues = localAfter != null
                                      ? LibraryDb.decodeTranscriptCues(
                                          localAfter.cuesJson,
                                        )
                                      : const <TranscriptCue>[];
                                  await _loadAdSegments();
                                  if (mounted) {
                                    setState(() {
                                      _lastAdReport = report;
                                      if (updatedCues.isNotEmpty) {
                                        _transcriptCues = updatedCues;
                                      } else if (cues.isNotEmpty) {
                                        _transcriptCues = cues;
                                      }
                                    });
                                  }
                                } finally {
                                  if (mounted) {
                                    setState(() => _analyzingAds = false);
                                  }
                                }
                              },
                        icon: _analyzingAds
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          _analyzingAds
                              ? l10n.playerAnalyzingForAds
                              : l10n.playerAnalyzeForAds,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_adSegments.isNotEmpty || _lastAdReport != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        initiallyExpanded: _lastAdReport != null,
                        leading: Icon(
                          Icons.fast_forward_rounded,
                          color: scheme.primary,
                        ),
                        title: Text(
                          _adSegments.isEmpty
                              ? l10n.episodeSmartAdCheck
                              : l10n.episodeDetectedAdsCount(
                                  _adSegments.length,
                                ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: _lastAdReport != null
                            ? Text(
                                _lastAdReport!.shortSummary,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant,
                                ),
                              )
                            : null,
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          12,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final s in _adSegments) ...[
                            () {
                              final isExpanded = _expandedAdIds.contains(s.id);
                              final overlapping = _transcriptCues
                                  .where(
                                    (c) =>
                                        c.startTime.inMilliseconds >=
                                            s.startMs - 2000 &&
                                        c.startTime.inMilliseconds <=
                                            s.endMs + 2000,
                                  )
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${formatDuration(Duration(milliseconds: s.startMs))} – '
                                            '${formatDuration(Duration(milliseconds: s.endMs))} • ${s.source}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          isExpanded
                                              ? Icons.expand_less_rounded
                                              : Icons.expand_more_rounded,
                                          size: 18,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ],
                                    ),
                                    subtitle:
                                        !isExpanded && s.snippet.isNotEmpty
                                        ? Text(
                                            s.snippet,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          )
                                        : null,
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          s.status == 'undone'
                                              ? l10n.episodeAdStatusUndone
                                              : l10n.commonActive,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: s.status == 'undone'
                                                ? scheme.onSurfaceVariant
                                                : scheme.primary,
                                          ),
                                        ),
                                        if (s.status != 'undone')
                                          IconButton(
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            tooltip: l10n.episodeNotAnAdTooltip,
                                            constraints: const BoxConstraints(
                                              minWidth: 48,
                                              minHeight: 48,
                                            ),
                                            onPressed: () async {
                                              final adSkip = ref.read(
                                                adSkipServiceProvider,
                                              );
                                              if (adSkip == null) return;
                                              await adSkip.recordUndoSkip(
                                                segmentId: s.id,
                                                episode: ep,
                                                startMs: s.startMs,
                                                endMs: s.endMs,
                                                snippet: s.snippet,
                                              );
                                              await _loadAdSegments();
                                            },
                                          ),
                                      ],
                                    ),
                                    onTap: () => setState(() {
                                      if (isExpanded) {
                                        _expandedAdIds.remove(s.id);
                                      } else {
                                        _expandedAdIds.add(s.id);
                                      }
                                    }),
                                  ),
                                  if (isExpanded)
                                    Container(
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.55),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (s.source ==
                                              'dai_transcript_diff') ...[
                                            Text(
                                              l10n.episodeDynamicAdHeader,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: scheme.primary,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              s.snippet.isNotEmpty
                                                  ? s.snippet
                                                  : l10n.episodeDynamicAdFallback,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                height: 1.35,
                                              ),
                                            ),
                                          ] else if (overlapping.isNotEmpty)
                                            for (final c in overlapping)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  bottom: 4,
                                                ),
                                                child: Text(
                                                  '[${formatDuration(c.startTime)}] ${c.text}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    height: 1.35,
                                                  ),
                                                ),
                                              )
                                          else
                                            Text(
                                              s.snippet.isNotEmpty
                                                  ? s.snippet
                                                  : l10n.episodeNoAdTranscript,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                height: 1.35,
                                              ),
                                            ),
                                          const SizedBox(height: 6),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton.icon(
                                              style: TextButton.styleFrom(
                                                minimumSize: const Size(48, 48),
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .padded,
                                              ),
                                              onPressed: () => unawaited(
                                                _playEpisode(
                                                  seekTo: Duration(
                                                    milliseconds: s.startMs,
                                                  ),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.play_arrow_rounded,
                                                size: 16,
                                              ),
                                              label: Text(l10n.episodeJumpToAd),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            }(),
                          ],
                          if (_lastAdReport != null) ...[
                            const Divider(height: 16),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  tapTargetSize: MaterialTapTargetSize.padded,
                                ),
                                onPressed: () async {
                                  await Clipboard.setData(
                                    ClipboardData(
                                      text: _lastAdReport!.toDiagnosticText(),
                                    ),
                                  );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          l10nOf(context).episodeReportCopied,
                                        ),
                                        duration: const Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.copy_rounded, size: 16),
                                label: Text(l10n.episodeCopyReport),
                              ),
                            ),
                            SelectableText(
                              _lastAdReport!.toDiagnosticText(),
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.4,
                                fontFamily: 'monospace',
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                Text(
                  l10n.infoShowNotesHeading,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                if (_loadingExtras && _extras == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: LinearProgressIndicator(),
                  ),
                LinkifiedText(
                  text: notes,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: scheme.onSurface.withValues(alpha: 0.9),
                  ),
                  linkColor: scheme.primary,
                  onTimestampTap: (dur) => unawaited(_playEpisode(seekTo: dur)),
                ),
                if (_chapters.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      initiallyExpanded: true,
                      title: Row(
                        children: [
                          Text(
                            l10n.bookChaptersHeading,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_chapters.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      children: [
                        for (final ch in _chapters)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.play_arrow_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            title: Text(
                              ch.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Text(
                              formatDuration(ch.startTime),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            onTap: () =>
                                unawaited(_playEpisode(seekTo: ch.startTime)),
                          ),
                      ],
                    ),
                  ),
                ],
                if (_bookmarks.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      title: Row(
                        children: [
                          Text(
                            l10n.bookBookmarksHeading,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_bookmarks.length}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      children: [
                        for (final bm in _bookmarks)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.bookmark_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            title: Text(
                              (bm['note'] as String?)?.isNotEmpty == true
                                  ? bm['note'] as String
                                  : l10n.bookmarkDefaultNote,
                            ),
                            trailing: Text(
                              formatDuration(
                                Duration(
                                  milliseconds: (bm['positionMs'] as int?) ?? 0,
                                ),
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            onTap: () => unawaited(
                              _playEpisode(
                                seekTo: Duration(
                                  milliseconds: (bm['positionMs'] as int?) ?? 0,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
