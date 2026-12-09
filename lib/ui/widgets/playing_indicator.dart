import 'package:flutter/material.dart';

class PlayingBarsIndicator extends StatefulWidget {
  const PlayingBarsIndicator({
    super.key,
    required this.isPlaying,
    this.color,
    this.size = 18,
  });

  final bool isPlaying;
  final Color? color;
  final double size;

  @override
  State<PlayingBarsIndicator> createState() => _PlayingBarsIndicatorState();
}

class _PlayingBarsIndicatorState extends State<PlayingBarsIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    if (widget.isPlaying) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PlayingBarsIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    } else if (!widget.isPlaying && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) {
          final v = widget.isPlaying ? _ctrl.value : 0.25;
          final h1 = widget.size * (0.35 + 0.65 * v);
          final h2 = widget.size * (0.95 - 0.55 * v);
          final h3 = widget.size * (0.45 + 0.5 * (1 - (v - 0.5).abs() * 2));
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _bar(h1, c),
              _bar(h2, c),
              _bar(h3, c),
            ],
          );
        },
      ),
    );
  }

  Widget _bar(double height, Color color) {
    return Container(
      width: widget.size * 0.22,
      height: height.clamp(3.0, widget.size),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}
