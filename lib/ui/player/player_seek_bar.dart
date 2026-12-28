import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/app_audio_handler.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart';
import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../widgets/liquid_glass.dart';

class _AdSegmentSliderTrackShape extends RoundedRectSliderTrackShape {
  const _AdSegmentSliderTrackShape({
    required this.adSegments,
    required this.durationMs,
  });

  final List<PodcastAdSegment> adSegments;
  final double durationMs;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 2,
  }) {
    super.paint(
      context,
      offset,
      parentBox: parentBox,
      sliderTheme: sliderTheme,
      enableAnimation: enableAnimation,
      textDirection: textDirection,
      thumbCenter: thumbCenter,
      secondaryOffset: secondaryOffset,
      isDiscrete: isDiscrete,
      isEnabled: isEnabled,
      additionalActiveTrackHeight: additionalActiveTrackHeight,
    );
    if (durationMs <= 0 || adSegments.isEmpty) return;

    final trackRect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final paint = Paint()
      ..color = AppTheme.statusAdSkip.withValues(alpha: 0.92)
      ..style = PaintingStyle.fill;
    final radius = Radius.circular(trackRect.height);

    for (final seg in adSegments) {
      if (seg.status != 'active') continue;
      final startFrac = (seg.startMs / durationMs).clamp(0.0, 1.0);
      final endFrac = (seg.endMs / durationMs).clamp(0.0, 1.0);
      if (endFrac <= startFrac) continue;
      final left = trackRect.left + startFrac * trackRect.width;
      final right = trackRect.left + endFrac * trackRect.width;
      final bandRect = Rect.fromLTRB(
        left,
        trackRect.top - 0.8,
        right < left + 3 ? left + 3 : right,
        trackRect.bottom + 0.8,
      );
      context.canvas.drawRRect(
        RRect.fromRectAndRadius(bandRect, radius),
        paint,
      );
    }
  }
}

class MiniPlayerProgressBar extends ConsumerWidget {
  const MiniPlayerProgressBar({
    super.key,
    required this.fg,
    required this.accent,
    this.liquidGlass = false,
  });

  final Color fg;
  final Color accent;
  final bool liquidGlass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playbackPositionProvider);
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final totalMs = dur.inMilliseconds;
    final progress = totalMs > 0
        ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    final bar = LinearProgressIndicator(
      value: progress,
      minHeight: 2.5,
      backgroundColor: fg.withValues(alpha: liquidGlass ? 0.14 : 0.1),
      valueColor: AlwaysStoppedAnimation(accent),
    );
    if (!liquidGlass) return bar;
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: bar,
      ),
    );
  }
}

/// Liquid-fill progress indicator rendered behind the rounded mini-player
/// capsule in Liquid Glass mode so progress conforms seamlessly to pill edges.
class MiniPlayerLiquidProgressFill extends ConsumerWidget {
  const MiniPlayerLiquidProgressFill({super.key, required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playbackPositionProvider);
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final totalMs = dur.inMilliseconds;
    final progress = totalMs > 0
        ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0)
        : 0.0;
    if (progress <= 0.001) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: progress,
        heightFactor: 1.0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accent.withValues(alpha: isDark ? 0.16 : 0.12),
                accent.withValues(alpha: isDark ? 0.30 : 0.22),
              ],
            ),
            border: progress < 0.99
                ? Border(
                    right: BorderSide(
                      color: accent.withValues(alpha: isDark ? 0.45 : 0.35),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class FullPlayerSeekBar extends ConsumerStatefulWidget {
  const FullPlayerSeekBar({super.key, required this.fg, required this.fgMuted});

  final Color fg;
  final Color fgMuted;

  @override
  ConsumerState<FullPlayerSeekBar> createState() => _FullPlayerSeekBarState();
}

class _FullPlayerSeekBarState extends ConsumerState<FullPlayerSeekBar> {
  double? _scrubValue;

  @override
  Widget build(BuildContext context) {
    final pos = ref.watch(playbackPositionProvider);
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final liquidGlass = watchLiquidGlassUi(ref);
    final handler = ref.read(audioHandlerProvider);
    final durationMs = dur.inMilliseconds.toDouble();
    final positionMs = (_scrubValue ?? pos.inMilliseconds.toDouble()).clamp(
      0.0,
      durationMs > 0 ? durationMs : 1.0,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<List<PodcastAdSegment>>(
          valueListenable: handler.activeAdSegmentsNotifier,
          builder: (context, adSegments, _) {
            return SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3.5,
                trackShape: _AdSegmentSliderTrackShape(
                  adSegments: adSegments,
                  durationMs: durationMs,
                ),
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: widget.fg,
                inactiveTrackColor: widget.fg.withValues(alpha: 0.2),
                thumbColor: widget.fg,
              ),
              child: Slider(
                value: positionMs,
                max: durationMs > 0 ? durationMs : 1.0,
                onChanged: (v) => setState(() => _scrubValue = v),
                onChangeEnd: (v) {
                  unawaited(
                    handler.userSeek(Duration(milliseconds: v.round())),
                  );
                  setState(() => _scrubValue = null);
                },
              ),
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDuration(Duration(milliseconds: positionMs.round())),
                style: TextStyle(fontSize: 12, color: widget.fgMuted),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Consumer(
                  builder: (context, ref, _) {
                    final track = ref.watch(
                      playbackProvider.select((s) => s.currentTrack),
                    );
                    final speed = ref.watch(
                      playbackProvider.select((s) => s.speed),
                    );
                    if (track != null &&
                        track.kind.isLongForm &&
                        dur > Duration.zero &&
                        (speed - 1.0).abs() > 0.01) {
                      final rem = effectiveRemainingDuration(
                        Duration(milliseconds: positionMs.round()),
                        dur,
                        speed,
                      );
                      final speedStr = speed == speed.roundToDouble()
                          ? speed.toStringAsFixed(0)
                          : speed
                                .toStringAsFixed(2)
                                .replaceFirst(RegExp(r'0+$'), '');
                      return Text(
                        l10nOf(context).playerRemainingAtSpeed(
                          formatDuration(rem),
                          speedStr,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(fontSize: 11, color: widget.fgMuted),
                      );
                    }
                    return Text(
                      formatDuration(dur),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: 12, color: widget.fgMuted),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        ValueListenableBuilder<({String trackId, Duration position})?>(
          valueListenable: handler.undoSeekNotifier,
          builder: (context, undo, _) {
            final curId = ref.watch(
              playbackProvider.select((s) => s.currentTrack?.id),
            );
            if (undo == null || undo.trackId != curId) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: const EdgeInsets.only(top: 4),
              child: liquidGlass
                  ? LiquidGlassPill(
                      icon: Icons.undo_rounded,
                      label: l10nOf(
                        context,
                      ).playerUndoSeek(formatDuration(undo.position)),
                      selected: false,
                      onTap: () => unawaited(handler.undoLastSeek()),
                    )
                  : ActionChip(
                      avatar: const Icon(Icons.undo_rounded, size: 16),
                      label: Text(
                        l10nOf(
                          context,
                        ).playerUndoSeek(formatDuration(undo.position)),
                      ),
                      onPressed: () => unawaited(handler.undoLastSeek()),
                    ),
            );
          },
        ),
      ],
    );
  }
}
