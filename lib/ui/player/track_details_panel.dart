import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

class TrackDetailsPanel extends ConsumerStatefulWidget {
  const TrackDetailsPanel({
    super.key,
    required this.track,
    required this.fg,
    required this.fgMuted,
    this.accent,
    this.onOpenArtist,
    this.onOpenAlbum,
  });

  final AudioTrack track;
  final Color fg;
  final Color fgMuted;
  final Color? accent;
  final VoidCallback? onOpenArtist;
  final VoidCallback? onOpenAlbum;

  @override
  ConsumerState<TrackDetailsPanel> createState() => _TrackDetailsPanelState();
}

class _TrackDetailsPanelState extends ConsumerState<TrackDetailsPanel> {
  Future<TrackFileDetails?>? _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant TrackDetailsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _load();
    }
  }

  void _load() {
    if (widget.track.isUnowned) {
      _future = Future.value();
    } else {
      _future =
          ref.read(jellyfinClientProvider).getTrackFileDetails(widget.track.id);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  @override
  Widget build(BuildContext context) {
    final dl = ref.watch(
      downloadsProvider.select((s) => s.items[widget.track.id]),
    );
    final rows = <(String, String)>[
      ('Title', widget.track.title),
      ('Artist', widget.track.artist),
      if (widget.track.album != null) ('Album', widget.track.album!),
      if (widget.track.duration > Duration.zero)
        ('Duration', formatDuration(widget.track.duration)),
      ('Source', dl != null ? 'Downloaded (Offline)' : widget.track.source.name),
    ];

    return FutureBuilder<TrackFileDetails?>(
      future: _future,
      builder: (context, snap) {
        final d = snap.data;
        final extraRows = <(String, String)>[
          if (d?.year != null) ('Year', '${d!.year}'),
          if (d != null && d.genres.isNotEmpty)
            ('Genres', d.genres.join(', ')),
          if (d?.trackNumber != null)
            (
              'Track',
              d!.discNumber != null
                  ? 'Disc ${d.discNumber} • #${d.trackNumber}'
                  : '#${d.trackNumber}',
            ),
          if (d?.codec != null) ('Codec', d!.codec!.toUpperCase()),
          if (d?.container != null) ('Container', d!.container!.toUpperCase()),
          if (d?.bitrateKbps != null) ('Bitrate', '${d!.bitrateKbps} kbps'),
          if (d?.sampleRateHz != null)
            (
              'Sample Rate',
              '${(d!.sampleRateHz! / 1000).toStringAsFixed(1)} kHz',
            ),
          if (d?.bitDepth != null) ('Bit Depth', '${d!.bitDepth}-bit'),
          if (d?.channels != null) ('Channels', '${d!.channels}'),
          if (d?.fileSizeBytes != null)
            ('File Size', _formatBytes(d!.fileSizeBytes!)),
          if (d != null && d.playCount > 0) ('Plays', '${d.playCount}'),
        ];

        final allRows = [...rows, ...extraRows];
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: allRows.length +
              (snap.connectionState == ConnectionState.waiting ? 1 : 0),
          separatorBuilder: (_, _) => Divider(
            height: 12,
            color: widget.fgMuted.withValues(alpha: 0.16),
          ),
          itemBuilder: (_, i) {
            if (i >= allRows.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final (label, value) = allRows[i];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 104,
                    child: Text(
                      label,
                      style: TextStyle(
                        color: widget.fgMuted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    child: (label == 'Artist' && widget.onOpenArtist != null) ||
                            (label == 'Album' && widget.onOpenAlbum != null)
                        ? InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: label == 'Artist'
                                ? widget.onOpenArtist
                                : widget.onOpenAlbum,
                            child: Text(
                              value,
                              style: TextStyle(
                                color: widget.accent ?? widget.fg,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          )
                        : SelectableText(
                            value,
                            style: TextStyle(
                              color: widget.fg,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
