import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../../core/storage/app_database.dart';
import '../theme/app_theme.dart';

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
      ..color = const Color(0xFFFFCA28).withValues(alpha: 0.92)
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
  });

  final Color fg;
  final Color accent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pos = ref.watch(playbackPositionProvider);
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final totalMs = dur.inMilliseconds;
    final progress =
        totalMs > 0 ? (pos.inMilliseconds / totalMs).clamp(0.0, 1.0) : 0.0;
    return LinearProgressIndicator(
      value: progress,
      minHeight: 2.5,
      backgroundColor: fg.withValues(alpha: 0.1),
      valueColor: AlwaysStoppedAnimation(accent),
    );
  }
}

class FullPlayerSeekBar extends ConsumerStatefulWidget {
  const FullPlayerSeekBar({
    super.key,
    required this.fg,
    required this.fgMuted,
  });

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
    final handler = ref.read(audioHandlerProvider);
    final durationMs = dur.inMilliseconds.toDouble();
    final positionMs = (_scrubValue ?? pos.inMilliseconds.toDouble())
        .clamp(0.0, durationMs > 0 ? durationMs : 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<PodcastAdSegment?>(
          valueListenable: handler.activeManualSkipAdNotifier,
          builder: (context, manualAd, _) {
            return AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: manualAd == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Material(
                          color: Colors.amber.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: handler.skipActiveManualAd,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.amber.withValues(alpha: 0.7),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.fast_forward_rounded,
                                    size: 15,
                                    color: Color(0xFFFFCA28),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Skip Ad',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFFFFCA28),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
            );
          },
        ),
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
                  handler.seek(Duration(milliseconds: v.round()));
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
              Text(
                formatDuration(dur),
                style: TextStyle(fontSize: 12, color: widget.fgMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
