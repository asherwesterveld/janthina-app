import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/models/media_models.dart';
import '../../core/podcasts/podcast_service.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/linkified_text.dart';
import '../widgets/liquid_glass.dart';

class LongFormInfoPanel extends ConsumerStatefulWidget {
  const LongFormInfoPanel({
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
  ConsumerState<LongFormInfoPanel> createState() => _LongFormInfoPanelState();
}

class _LongFormInfoPanelState extends ConsumerState<LongFormInfoPanel> {
  Future<Podcast20Extras?>? _podFuture;
  Future<AudiobookDetails?>? _bookDetailsFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant LongFormInfoPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _load();
    }
  }

  void _load() {
    if (widget.track.kind == MediaKind.podcast) {
      _podFuture = _loadPodcastInfo();
    } else if (widget.track.kind == MediaKind.audiobook) {
      final bookId = widget.track.albumId ?? widget.track.id;
      final jf = ref.read(jellyfinClientProvider);
      _bookDetailsFuture = jf.getAudiobookDetails(
        AlbumItem(
          id: bookId,
          title: widget.track.album ?? widget.track.title,
          artist: widget.track.artist,
          kind: MediaKind.audiobook,
        ),
      );
    }
  }

  Future<Podcast20Extras?> _loadPodcastInfo() async {
    final svc = ref.read(podcastServiceProvider);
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
    return extras;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.track.kind == MediaKind.audiobook) {
      return _buildAudiobookInfo();
    }
    return _buildPodcastInfo();
  }

  Widget _buildPodcastInfo() {
    final ep = widget.track;
    final liquidGlass = watchLiquidGlassUi(ref);
    final dateText = ep.publishedAt != null
        ? DateFormat.yMMMd().format(ep.publishedAt!.toLocal())
        : null;

    return FutureBuilder<Podcast20Extras?>(
      future: _podFuture,
      builder: (context, snap) {
        final l10n = l10nOf(context);
        final extras = snap.data;
        final notes = (extras?.formattedDescription?.isNotEmpty == true)
            ? extras!.formattedDescription!
            : (ep.description != null && ep.description!.isNotEmpty)
            ? ep.description!
            : l10n.infoNoShowNotes;

        final notesBody = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.infoShowNotesHeading,
              style: TextStyle(
                color: widget.fg,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            LinkifiedText(
              text: notes,
              style: TextStyle(color: widget.fg, fontSize: 13.5, height: 1.5),
              linkColor: widget.accent,
              onTimestampTap: (dur) =>
                  unawaited(ref.read(audioHandlerProvider).seek(dur)),
            ),
          ],
        );

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Text(
              ep.title,
              style: TextStyle(
                color: widget.fg,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              [
                ep.artist,
                ?dateText,
                if (ep.duration > Duration.zero) formatDuration(ep.duration),
              ].join(' • '),
              style: TextStyle(color: widget.fgMuted, fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (liquidGlass)
              LiquidGlassCard(
                enabled: true,
                enableBlur: false,
                padding: const EdgeInsets.all(14),
                child: notesBody,
              )
            else
              notesBody,
          ],
        );
      },
    );
  }

  Widget _buildAudiobookInfo() {
    final liquidGlass = watchLiquidGlassUi(ref);
    return FutureBuilder<AudiobookDetails?>(
      future: _bookDetailsFuture,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final l10n = l10nOf(context);
        final details = snap.data;
        final meta = <(String, String)>[
          (l10n.infoBookLabel, widget.track.album ?? widget.track.title),
          (l10n.infoAuthorLabel, widget.track.artist),
          if (details != null && details.narrators.isNotEmpty)
            (l10n.infoNarratorsLabel, details.narrators.join(', ')),
          if (details?.publisher != null)
            (l10n.infoPublisherLabel, details!.publisher!),
          if (details?.book.year != null)
            (l10n.infoYearLabel, '${details!.book.year}'),
          if (details?.language != null)
            (l10n.infoLanguageLabel, details!.language!),
          if (widget.track.duration > Duration.zero)
            (l10n.infoDurationLabel, formatDuration(widget.track.duration)),
          if (details != null && details.sizeBytes > 0)
            (
              l10n.infoSizeLabel,
              '${(details.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB',
            ),
        ];

        final metaRows = Column(
          children: [
            for (final (k, v) in meta)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: Text(
                        k,
                        style: TextStyle(
                          color: widget.fgMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: Text(
                        v,
                        style: TextStyle(
                          color: widget.fg,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );

        final descBody =
            (details?.overview != null && details!.overview!.trim().isNotEmpty)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.infoDescriptionHeading,
                    style: TextStyle(
                      color: widget.fg,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    details.overview!,
                    style: TextStyle(
                      color: widget.fg,
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ],
              )
            : null;

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            if (liquidGlass)
              LiquidGlassCard(
                enabled: true,
                enableBlur: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                child: metaRows,
              )
            else
              metaRows,
            if (descBody != null) ...[
              const SizedBox(height: 16),
              if (liquidGlass)
                LiquidGlassCard(
                  enabled: true,
                  enableBlur: false,
                  padding: const EdgeInsets.all(14),
                  child: descBody,
                )
              else
                descBody,
            ],
          ],
        );
      },
    );
  }
}
