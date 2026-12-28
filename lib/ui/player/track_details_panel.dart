import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/downloads/download_manager.dart';
import '../../core/models/app_settings.dart';
import '../../core/models/media_models.dart';
import '../../core/providers/app_providers.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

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
      _future = ref
          .read(jellyfinClientProvider)
          .getTrackFileDetails(widget.track.id);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).round()} KB';
  }

  String _deliveryBadgeLabel(
    AppLocalizations l10n, {
    required bool castConnected,
    required bool isDownloaded,
    required bool isTranscoding,
  }) {
    if (castConnected) {
      return widget.track.kind == MediaKind.audiobook
          ? l10n.detailsDeliveryCastTranscode
          : l10n.detailsDeliveryCastDirectPlay;
    }
    if (isDownloaded) return l10n.detailsDeliveryLocalFile;
    if (widget.track.source == MediaSource.jellyfin) {
      return isTranscoding
          ? l10n.detailsDeliveryTranscode
          : l10n.detailsDeliveryDirectPlay;
    }
    if (widget.track.source == MediaSource.podcast) {
      return l10n.detailsDeliveryRssStream;
    }
    return l10n.detailsDeliveryPreview30s;
  }

  String _playbackMode(
    AppLocalizations l10n, {
    required bool castConnected,
    required DownloadedItem? dl,
    required StreamingQuality quality,
  }) {
    if (castConnected) {
      return widget.track.kind == MediaKind.audiobook
          ? l10n.detailsPlaybackCastTranscode
          : l10n.detailsPlaybackCastDirectPlay;
    }
    if (dl != null) {
      return dl.isSmart
          ? l10n.detailsPlaybackLocalSmart
          : l10n.detailsPlaybackLocalDownloaded;
    }
    if (widget.track.source == MediaSource.jellyfin) {
      return quality == StreamingQuality.original
          ? l10n.detailsPlaybackDirectOriginal
          : l10n.detailsPlaybackTranscodeQuality(quality.label);
    }
    if (widget.track.source == MediaSource.podcast) {
      return l10n.detailsPlaybackDirectRss;
    }
    return l10n.detailsDeliveryPreview30s;
  }

  String? _buildQualitySummary(
    AppLocalizations l10n,
    TrackFileDetails? d, {
    required bool isTranscoding,
  }) {
    final tier = classifyAudioQuality(d);
    if (tier == null) return null;
    final tierLabel = switch (tier) {
      'Hi-Res Lossless' => l10n.detailsQualityHiResLossless,
      'Lossless' => l10n.detailsQualityLossless,
      _ => l10n.detailsQualityLossy,
    };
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
    final detail = parts.isEmpty
        ? tierLabel
        : '$tierLabel • ${parts.join(' • ')}';
    return isTranscoding ? l10n.detailsQualityTranscoding(detail) : detail;
  }

  Widget _badgePill(
    String label, {
    required bool highlight,
    required bool liquidGlass,
  }) {
    final base = highlight ? (widget.accent ?? widget.fg) : widget.fg;
    if (liquidGlass) {
      return LiquidGlassSurface(
        enableBlur: false,
        variant: LiquidGlassVariant.clear,
        radius: 999,
        tintColor: highlight ? base : null,
        tintOpacity: highlight ? 0.24 : null,
        borderColor: highlight ? base.withValues(alpha: 0.55) : null,
        enableShadow: false,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
    final l10n = l10nOf(context);
    final dl = ref.watch(
      downloadsProvider.select((s) => s.items[widget.track.id]),
    );
    final settings = ref.watch(settingsProvider);
    final isMetered = ref.watch(isMeteredNetworkProvider);
    final effectiveQuality = isMetered
        ? settings.meteredStreamingQuality
        : settings.streamingQuality;
    final liquidGlass = watchLiquidGlassUi(ref);
    final castConnected = ref.watch(
      castStateProvider.select((s) => s.isConnected),
    );
    final isTranscoding =
        (castConnected && widget.track.kind == MediaKind.audiobook) ||
        (!castConnected &&
            dl == null &&
            widget.track.source == MediaSource.jellyfin &&
            effectiveQuality != StreamingQuality.original);

    final playbackMode = _playbackMode(
      l10n,
      castConnected: castConnected,
      dl: dl,
      quality: effectiveQuality,
    );

    final rows = <(String, String)>[
      (l10n.detailsTitleLabel, widget.track.title),
      (l10n.detailsArtistLabel, widget.track.artist),
      if (widget.track.album != null)
        (l10n.detailsAlbumLabel, widget.track.album!),
      if (widget.track.duration > Duration.zero)
        (l10n.infoDurationLabel, formatDuration(widget.track.duration)),
      (l10n.detailsPlaybackLabel, playbackMode),
      if (widget.track.normalizationGain != null)
        (
          l10n.detailsReplayGainLabel,
          l10n.detailsReplayGainValue(
            '${widget.track.normalizationGain! >= 0 ? '+' : ''}${widget.track.normalizationGain!.toStringAsFixed(1)}',
            settings.replayGainEnabled
                ? l10n.detailsActiveState
                : l10n.detailsOffState,
          ),
        ),
    ];

    return FutureBuilder<TrackFileDetails?>(
      future: _future,
      builder: (context, snap) {
        final d = snap.data;
        final qualityTier = classifyAudioQuality(d);
        final qualityLabel = switch (qualityTier) {
          'Hi-Res Lossless' => l10n.detailsQualityHiResLossless,
          'Lossless' => l10n.detailsQualityLossless,
          'Lossy' => l10n.detailsQualityLossy,
          _ => null,
        };
        final qualitySummary = _buildQualitySummary(
          l10n,
          d,
          isTranscoding: isTranscoding,
        );
        final badges = <(String, bool)>[
          (
            _deliveryBadgeLabel(
              l10n,
              castConnected: castConnected,
              isDownloaded: dl != null,
              isTranscoding: isTranscoding,
            ),
            !isTranscoding,
          ),
          if (qualityLabel != null)
            (
              d?.codec != null
                  ? '$qualityLabel • ${d!.codec!.toUpperCase()}'
                  : qualityLabel,
              qualityTier != 'Lossy',
            ),
          if (d?.bitrateKbps != null && qualityTier == 'Lossy')
            ('${d!.bitrateKbps} kbps', false),
        ];

        final extraRows = <(String, String)>[
          if (qualitySummary != null)
            (l10n.detailsQualityLabel, qualitySummary),
          if (d?.year != null) (l10n.infoYearLabel, '${d!.year}'),
          if (d != null && d.genres.isNotEmpty)
            (l10n.detailsGenresLabel, d.genres.join(', ')),
          if (d?.trackNumber != null)
            (
              l10n.detailsTrackLabel,
              d!.discNumber != null
                  ? l10n.detailsDiscTrack(d.discNumber!, d.trackNumber!)
                  : '#${d.trackNumber}',
            ),
          if (d?.codec != null)
            (l10n.detailsCodecLabel, d!.codec!.toUpperCase()),
          if (d?.container != null)
            (l10n.detailsContainerLabel, d!.container!.toUpperCase()),
          if (d?.bitrateKbps != null)
            (l10n.detailsBitrateLabel, '${d!.bitrateKbps} kbps'),
          if (d?.sampleRateHz != null)
            (
              l10n.detailsSampleRateLabel,
              '${(d!.sampleRateHz! / 1000).toStringAsFixed(1)} kHz',
            ),
          if (d?.bitDepth != null)
            (l10n.detailsBitDepthLabel, '${d!.bitDepth}-bit'),
          if (d?.channels != null)
            (l10n.detailsChannelsLabel, '${d!.channels}'),
          if (d?.fileSizeBytes != null)
            (l10n.detailsFileSizeLabel, _formatBytes(d!.fileSizeBytes!)),
          if (d != null && d.playCount > 0)
            (l10n.detailsPlaysLabel, '${d.playCount}'),
        ];

        final allRows = [...rows, ...extraRows];
        final showBadgeStrip = badges.isNotEmpty;
        final isLoadingDetails = snap.connectionState == ConnectionState.waiting;

        Widget buildRow(String label, String value) {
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
                  child:
                      (label == l10n.detailsArtistLabel &&
                              widget.onOpenArtist != null) ||
                          (label == l10n.detailsAlbumLabel &&
                              widget.onOpenAlbum != null)
                      ? Semantics(
                          button: true,
                          label: l10n.detailsOpenFieldSemantics(label, value),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(4),
                            onTap: label == l10n.detailsArtistLabel
                                ? widget.onOpenArtist
                                : widget.onOpenAlbum,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                value,
                                style: TextStyle(
                                  color: widget.accent ?? widget.fg,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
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
        }

        if (liquidGlass) {
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              if (showBadgeStrip)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final (label, highlight) in badges)
                        _badgePill(
                          label,
                          highlight: highlight,
                          liquidGlass: true,
                        ),
                    ],
                  ),
                ),
              LiquidGlassCard(
                enabled: true,
                enableBlur: false,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < allRows.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 12,
                          color: widget.fgMuted.withValues(alpha: 0.14),
                        ),
                      buildRow(allRows[i].$1, allRows[i].$2),
                    ],
                  ],
                ),
              ),
              if (isLoadingDetails)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          );
        }

        final itemCount =
            allRows.length +
            (showBadgeStrip ? 1 : 0) +
            (isLoadingDetails ? 1 : 0);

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
                      _badgePill(
                        label,
                        highlight: highlight,
                        liquidGlass: false,
                      ),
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
            return buildRow(label, value);
          },
        );
      },
    );
  }
}
