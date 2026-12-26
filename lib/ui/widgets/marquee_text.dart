import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/logging/app_logger.dart';
import '../theme/app_theme.dart';

class MarqueeText extends StatefulWidget {
  const MarqueeText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _disposed = false;
  int _runToken = 0;

  @override
  void initState() {
    super.initState();
    _scheduleLoop();
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _runToken++;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0);
      }
      _scheduleLoop();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _runToken++;
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scheduleLoop() {
    final token = ++_runToken;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_runLoop(token));
    });
  }

  Future<void> _runLoop(int token) async {
    while (!_disposed && token == _runToken) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (_disposed || token != _runToken || !_scrollCtrl.hasClients) return;
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      if (maxExtent <= 2) return;

      final ms = (maxExtent / 32 * 1000).round().clamp(1200, 12000);
      try {
        await _scrollCtrl.animateTo(
          maxExtent,
          duration: Duration(milliseconds: ms),
          curve: Curves.linear,
        );
      } catch (e) {
        AppLogger.instance.log(
          'MarqueeText scroll interrupted: $e',
          level: 'D',
        );
        return;
      }
      if (_disposed || token != _runToken) return;
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (_disposed || token != _runToken || !_scrollCtrl.hasClients) return;
      _scrollCtrl.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout();

        if (painter.width <= constraints.maxWidth) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        return ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            stops: [0.0, 0.92, 1.0],
            colors: [
              AppTheme.mediaOverlayFg,
              AppTheme.mediaOverlayFg,
              AppTheme.transparent,
            ],
          ).createShader(bounds),
          blendMode: BlendMode.dstIn,
          child: SingleChildScrollView(
            controller: _scrollCtrl,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(widget.text, maxLines: 1, style: widget.style),
            ),
          ),
        );
      },
    );
  }
}
