import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Single-pass GPU progressive 4-edge blur & 1D edge-extension bleed powered
/// by `shaders/progressive_bleed.frag` via Impeller's `ImageFilter.shader`.
///
/// Falls back cleanly to rendering [child] directly on unsupported platforms
/// or while the fragment program is loading (or in headless widget tests).
class ProgressiveBleedArtwork extends StatefulWidget {
  const ProgressiveBleedArtwork({
    super.key,
    required this.normalizedArtRect,
    required this.bgColor,
    required this.isLight,
    required this.strength,
    required this.child,
  });

  /// Artwork rectangle normalized to `[0, 1]` relative to this widget's size.
  final Rect normalizedArtRect;
  final Color bgColor;
  final bool isLight;
  final double strength;
  final Widget child;

  @override
  State<ProgressiveBleedArtwork> createState() =>
      _ProgressiveBleedArtworkState();
}

class _ProgressiveBleedArtworkState extends State<ProgressiveBleedArtwork> {
  static ui.FragmentProgram? _cachedProgram;
  static bool _loadAttempted = false;

  @override
  void initState() {
    super.initState();
    _ensureLoaded();
  }

  void _ensureLoaded() {
    if (_loadAttempted || _cachedProgram != null) return;
    _loadAttempted = true;
    unawaited(
      ui.FragmentProgram.fromAsset('shaders/progressive_bleed.frag')
          .then((program) {
            _cachedProgram = program;
            if (mounted) setState(() {});
          })
          .catchError((Object _) {
            // Silently fall back when running under Skia / headless tests.
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final program = _cachedProgram;
    final strength = widget.strength.clamp(0.0, 1.0);
    if (!ui.ImageFilter.isShaderFilterSupported ||
        program == null ||
        strength <= 0.01) {
      return widget.child;
    }

    final shader = program.fragmentShader();
    final r = widget.normalizedArtRect;
    shader
      ..setFloat(2, r.left.clamp(0.0, 1.0))
      ..setFloat(3, r.top.clamp(0.0, 1.0))
      ..setFloat(4, r.width.clamp(0.001, 1.0))
      ..setFloat(5, r.height.clamp(0.001, 1.0))
      ..setFloat(6, widget.bgColor.r)
      ..setFloat(7, widget.bgColor.g)
      ..setFloat(8, widget.bgColor.b)
      ..setFloat(9, widget.isLight ? 1.0 : 0.0)
      ..setFloat(10, strength);

    return ImageFiltered(
      imageFilter: ui.ImageFilter.shader(shader),
      child: widget.child,
    );
  }
}
