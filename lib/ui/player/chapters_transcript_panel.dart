import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/podcasts/podcast_service.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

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
  Future<(List<PodcastChapter>, List<TranscriptCue>)>? _podcastFuture;
  Future<AudiobookDetails?>? _bookFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ChaptersTranscriptPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _load();
    }
  }

  void _load() {
    if (widget.track.kind == MediaKind.podcast) {
      _podcastFuture = _loadPodcastData();
    } else {
      final bookId = widget.track.albumId ?? widget.track.id;
      _bookFuture = ref.read(jellyfinClientProvider).getAudiobookDetails(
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
    var extras = svc.extrasForEpisode(widget.track.id);
    if (extras == null) {
      final show = ref.read(podcastsProvider).cast<PodcastShow?>().firstWhere(
            (s) => s!.title.toLowerCase() == widget.track.artist.toLowerCase(),
            orElse: () => null,
          );
      if (show != null) {
        extras = await svc.fetchEpisodeExtras(show, widget.track.id);
      }
    }
    final results = await Future.wait([
      svc.fetchChapters(widget.track, extras),
      svc.fetchTranscript(extras),
    ]);
    return (
      results[0] as List<PodcastChapter>,
      results[1] as List<TranscriptCue>,
    );
  }

  List<TranscriptCue> _cuesForChapter(
    List<PodcastChapter> chapters,
    int index,
    List<TranscriptCue> allCues,
  ) {
    if (allCues.isEmpty) return const [];
    final start = chapters[index].startTime;
    final end =
        index + 1 < chapters.length ? chapters[index + 1].startTime : null;
    return allCues.where((c) {
      if (c.startTime < start) return false;
      if (end != null && c.startTime >= end) return false;
      return true;
    }).toList();
  }

  Widget _buildCueTile(TranscriptCue cue) {
    final handler = ref.read(audioHandlerProvider);
    return InkWell(
      onTap:
          cue.startTime > Duration.zero ? () => handler.seek(cue.startTime) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (cue.startTime > Duration.zero)
              Container(
                width: 68,
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  formatDuration(cue.startTime),
                  style: TextStyle(
                    color: widget.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                cue.speaker != null ? '${cue.speaker}: ${cue.text}' : cue.text,
                style: TextStyle(
                  color: widget.fg,
                  fontSize: 13.5,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final handler = ref.read(audioHandlerProvider);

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
                'No embedded chapters found for this audiobook.',
                style: TextStyle(color: widget.fgMuted),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: chapters.length,
            itemBuilder: (_, i) {
              final ch = chapters[i];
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
                  style: TextStyle(color: widget.fg, fontSize: 14),
                ),
                onTap: () => handler.seek(ch.start),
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
        final chapters = snap.data?.$1 ?? const <PodcastChapter>[];
        final cues = snap.data?.$2 ?? const <TranscriptCue>[];

        if (chapters.isEmpty && cues.isEmpty) {
          return Center(
            child: Text(
              'No chapters or transcript available for this episode.',
              style: TextStyle(color: widget.fgMuted),
            ),
          );
        }

        if (chapters.isEmpty) {
          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: cues.length,
            itemBuilder: (_, i) => _buildCueTile(cues[i]),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 6),
          itemCount: chapters.length,
          itemBuilder: (_, i) {
            final ch = chapters[i];
            final chCues = _cuesForChapter(chapters, i, cues);
            if (chCues.isEmpty) {
              return ListTile(
                dense: true,
                leading: Text(
                  formatDuration(ch.startTime),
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
                  style: TextStyle(color: widget.fg, fontSize: 14),
                ),
                onTap: () => handler.seek(ch.startTime),
              );
            }
            return ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => handler.seek(ch.startTime),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.play_arrow_rounded,
                        size: 16,
                        color: widget.accent,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        formatDuration(ch.startTime),
                        style: TextStyle(
                          color: widget.accent,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              title: Text(
                ch.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: widget.fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                '${chCues.length} transcript lines',
                style: TextStyle(color: widget.fgMuted, fontSize: 11.5),
              ),
              children: [
                for (final cue in chCues) _buildCueTile(cue),
              ],
            );
          },
        );
      },
    );
  }
}
