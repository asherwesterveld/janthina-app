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
  int _tabIndex = 0; // 0 = Chapters, 1 = Transcript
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

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text('Chapters (${chapters.length})'),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('Transcript (${cues.length})'),
                  ),
                ],
                selected: {_tabIndex},
                onSelectionChanged: (s) => setState(() => _tabIndex = s.first),
              ),
            ),
            Expanded(
              child: _tabIndex == 0
                  ? (chapters.isEmpty
                      ? Center(
                          child: Text(
                            'No chapters available for this episode.',
                            style: TextStyle(color: widget.fgMuted),
                          ),
                        )
                      : ListView.builder(
                          itemCount: chapters.length,
                          itemBuilder: (_, i) {
                            final ch = chapters[i];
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
                                style:
                                    TextStyle(color: widget.fg, fontSize: 14),
                              ),
                              onTap: () => handler.seek(ch.startTime),
                            );
                          },
                        ))
                  : (cues.isEmpty
                      ? Center(
                          child: Text(
                            'No Podcast 2.0 transcript provided for this episode.',
                            style: TextStyle(color: widget.fgMuted),
                          ),
                        )
                      : ListView.builder(
                          itemCount: cues.length,
                          itemBuilder: (_, i) {
                            final cue = cues[i];
                            return InkWell(
                              onTap: cue.startTime > Duration.zero
                                  ? () => handler.seek(cue.startTime)
                                  : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (cue.startTime > Duration.zero)
                                      SizedBox(
                                        width: 56,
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
                                        cue.speaker != null
                                            ? '${cue.speaker}: ${cue.text}'
                                            : cue.text,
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
                          },
                        )),
            ),
          ],
        );
      },
    );
  }
}
