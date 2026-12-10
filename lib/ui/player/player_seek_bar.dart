import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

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
    final pos = ref.watch(playbackProvider.select((s) => s.position));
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
    final pos = ref.watch(playbackProvider.select((s) => s.position));
    final dur = ref.watch(playbackProvider.select((s) => s.duration));
    final handler = ref.read(audioHandlerProvider);
    final durationMs = dur.inMilliseconds.toDouble();
    final positionMs = (_scrubValue ?? pos.inMilliseconds.toDouble())
        .clamp(0.0, durationMs > 0 ? durationMs : 1.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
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
