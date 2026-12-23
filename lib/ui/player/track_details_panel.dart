import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/downloads/download_manager.dart';
import '../../core/models/app_settings.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

const _losslessCodecs = <String>{
  'flac',
  'alac',
  'wav',
  'pcm',
  'aiff',
  'ape',
  'wv',
  'dsd',
  'mlp',
  'truehd',
};

/// Classifies an audio track's source quality from Jellyfin metadata.
String? classifyAudioQuality(TrackFileDetails? details) {
  final rawCodec = details?.codec?.trim().toLowerCase() ?? '';
  if (rawCodec.isEmpty) return null;
  final isLossless =
      _losslessCodecs.contains(rawCodec) || rawCodec.startsWith('pcm');
  if (isLossless) {
    final bitDepth = details?.bitDepth ?? 0;
    final sampleRate = details?.sampleRateHz ?? 0;
    return (bitDepth >= 24 || sampleRate > 48000)
        ? 'Hi-Res Lossless'
        : 'Lossless';
  }
  return 'Lossy';
}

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
    if (widget.track.isUnowned || widget.track.source != MediaSource.jellyfin) {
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

  String _deliveryBadgeLabel({
    required bool castConnected,
    required bool isDownloaded,
    required bool isTranscoding,
  }) {
    if (castConnected) {
      return widget.track.kind == MediaKind.audiobook
          ? 'Cast • Transcode'
          : 'Cast • Direct Play';
    }
    if (isDownloaded) return 'Local File';
    if (widget.track.source == MediaSource.jellyfin) {
      return isTranscoding ? 'Transcode' : 'Direct Play';
    }
    if (widget.track.source == MediaSource.podcast) return 'RSS Stream';
    return '30s Preview';
  }

  String _playbackMode({
    required bool castConnected,
    required DownloadedItem? dl,
    required StreamingQuality quality,
  }) {
    if (castConnected) {
      return widget.track.kind == MediaKind.audiobook
          ? 'Cast (Transcode)'
          : 'Cast (Direct Play)';
    }
    if (dl != null) {
      return dl.isSmart
          ? 'Local File (Smart Download)'
          : 'Local File (Downloaded)';
    }
    if (widget.track.source == MediaSource.jellyfin) {
      return quality == StreamingQuality.original
          ? 'Direct Play (Original)'
          : 'Transcode (${quality.label})';
    }
    if (widget.track.source == MediaSource.podcast) {
      return 'Direct Stream (RSS)';
    }
    return '30s Preview';
  }

  String? _buildQualitySummary(
    TrackFileDetails? d, {
    required bool isTranscoding,
  }) {
    final tier = classifyAudioQuality(d);
    if (tier == null) return null;
    final parts = <String>[];
    if (d?.bitDepth != null && d?.sampleRateHz != null) {
      parts.add(
        '${d!.bitDepth}-bit / ${(d.sampleRateHz! / 1000).toStringAsFixed(1)} kHz',
      );
    } else if (d?.sampleRateHz != null) {
      parts.add('${(d!.sampleRateHz! / 1000).toStringAsFixed(1)} kHz');
    } else if (d?.bitrateKbps != null) {
      parts.add('${d!.bitrateKbps} kbps');
    }
    final detail = parts.isEmpty ? tier : '$tier • ${parts.join(' • ')}';
    return isTranscoding ? '$detail (Transcoding)' : detail;
  }

  Widget _badgePill(String label, {required bool highlight}) {
    final base = highlight ? (widget.accent ?? widget.fg) : widget.fg;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: base.withValues(alpha: highlight ? 0.18 : 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: base.withValues(alpha: highlight ? 0.5 : 0.2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: base,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dl = ref.watch(
      downloadsProvider.select((s) => s.items[widget.track.id]),
    );
    final settings = ref.watch(settingsProvider);
    final castConnected = ref.watch(castStateProvider.select((s) => s.isConnected));
    final isTranscoding = (castConnected &&
            widget.track.kind == MediaKind.audiobook) ||
        (!castConnected &&
            dl == null &&
            widget.track.source == MediaSource.jellyfin &&
            settings.streamingQuality != StreamingQuality.original);

    final playbackMode = _playbackMode(
      castConnected: castConnected,
      dl: dl,
      quality: settings.streamingQuality,
    );

    final rows = <(String, String)>[
      ('Title', widget.track.title),
      ('Artist', widget.track.artist),
      if (widget.track.album != null) ('Album', widget.track.album!),
      if (widget.track.duration > Duration.zero)
        ('Duration', formatDuration(widget.track.duration)),
      ('Playback', playbackMode),
      if (widget.track.normalizationGain != null)
        (
          'ReplayGain',
          '${widget.track.normalizationGain! >= 0 ? '+' : ''}${widget.track.normalizationGain!.toStringAsFixed(1)} dB (${settings.replayGainEnabled ? 'Active' : 'Off'})',
        ),
    ];

    return FutureBuilder<TrackFileDetails?>(
      future: _future,
      builder: (context, snap) {
        final d = snap.data;
        final qualityTier = classifyAudioQuality(d);
        final qualitySummary = _buildQualitySummary(
          d,
          isTranscoding: isTranscoding,
        );
        final badges = <(String, bool)>[
          (
            _deliveryBadgeLabel(
              castConnected: castConnected,
              isDownloaded: dl != null,
              isTranscoding: isTranscoding,
            ),
            !isTranscoding,
          ),
          if (qualityTier != null)
            (
              d?.codec != null
                  ? '$qualityTier • ${d!.codec!.toUpperCase()}'
                  : qualityTier,
              qualityTier != 'Lossy',
            ),
          if (d?.bitrateKbps != null && qualityTier == 'Lossy')
            ('${d!.bitrateKbps} kbps', false),
        ];

        final extraRows = <(String, String)>[
          if (qualitySummary != null) ('Quality', qualitySummary),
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
        final showBadgeStrip = badges.isNotEmpty;
        final itemCount = allRows.length +
            (showBadgeStrip ? 1 : 0) +
            (snap.connectionState == ConnectionState.waiting ? 1 : 0);

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: itemCount,
          separatorBuilder: (_, i) {
            if (showBadgeStrip && i == 0) return const SizedBox(height: 8);
            return Divider(
              height: 12,
              color: widget.fgMuted.withValues(alpha: 0.16),
            );
          },
          itemBuilder: (_, i) {
            if (showBadgeStrip && i == 0) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final (label, highlight) in badges)
                      _badgePill(label, highlight: highlight),
                  ],
                ),
              );
            }
            final rowIdx = showBadgeStrip ? i - 1 : i;
            if (rowIdx >= allRows.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final (label, value) = allRows[rowIdx];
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
