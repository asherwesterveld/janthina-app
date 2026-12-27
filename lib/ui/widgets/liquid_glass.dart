import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Material density variant matching Apple's iOS 26 Liquid Glass HIG.
enum LiquidGlassVariant {
  /// Standard navigation layer material for tab bars, nav rails, toolbars,
  /// floating mini-player accessories, and modal sheets.
  regular,

  /// High-transparency glass reserved for compact controls floating directly
  /// over scrollable content or rich media.
  clear,
}

/// Color saturation boost applied behind Liquid Glass so underlying content
/// refracts vibrantly instead of washing out into flat grey.
const List<double> _kSaturationMatrix = <double>[
  1.22, -0.18, -0.04, 0, 0,
  -0.06, 1.18, -0.12, 0, 0,
  -0.06, -0.18, 1.24, 0, 0,
  0, 0, 0, 1, 0,
];

/// Optical Liquid Glass surface implementing:
/// - Real-time backdrop blur + subtle saturation boost
/// - Dark/light-adaptive translucent body sheen (respecting High Contrast)
/// - Directional beveled specular rim highlight (`_SpecularRimPainter`)
/// - Layered ambient + contact elevation shadows
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.variant = LiquidGlassVariant.regular,
    this.radius = 28,
    this.tintColor,
    this.tintOpacity,
    this.borderColor,
    this.borderWidth = 1.0,
    this.enableShadow = true,
    this.enabled = true,
    this.padding = EdgeInsets.zero,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final LiquidGlassVariant variant;
  final double radius;
  final Color? tintColor;
  final double? tintOpacity;
  final Color? borderColor;
  final double borderWidth;
  final bool enableShadow;
  final bool enabled;
  final EdgeInsetsGeometry padding;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final highContrast = MediaQuery.highContrastOf(context);
    final isRegular = variant == LiquidGlassVariant.regular;
    final borderRadius = BorderRadius.circular(radius);

    final sigma = isRegular ? 26.0 : 16.0;
    final baseBodyAlpha = highContrast
        ? (isRegular ? 0.94 : 0.88)
        : (isDark ? (isRegular ? 0.56 : 0.34) : (isRegular ? 0.68 : 0.44));

    final baseTop = isDark
        ? Color.lerp(
            const Color(0xFF282638),
            tintColor ?? const Color(0xFF323046),
            tintColor != null ? (tintOpacity ?? 0.30) : 0.0,
          )!
        : Color.lerp(
            Colors.white,
            tintColor ?? Colors.white,
            tintColor != null ? (tintOpacity ?? 0.22) : 0.0,
          )!;

    final baseBottom = isDark
        ? Color.lerp(
            const Color(0xFF14131D),
            tintColor ?? const Color(0xFF1A1926),
            tintColor != null ? (tintOpacity ?? 0.22) : 0.0,
          )!
        : Color.lerp(
            const Color(0xFFF3F1F9),
            tintColor ?? const Color(0xFFF3F1F9),
            tintColor != null ? (tintOpacity ?? 0.16) : 0.0,
          )!;

    final bodyGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        baseTop.withValues(alpha: (baseBodyAlpha + 0.08).clamp(0.0, 0.96)),
        baseBottom.withValues(alpha: baseBodyAlpha.clamp(0.0, 0.94)),
      ],
    );

    final imageFilter = (enabled && !highContrast)
        ? ImageFilter.compose(
            outer: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
            inner: const ColorFilter.matrix(_kSaturationMatrix),
          )
        : ImageFilter.blur();

    final shadows = (enableShadow && enabled)
        ? <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark ? (isRegular ? 0.34 : 0.20) : 0.10,
              ),
              blurRadius: isRegular ? 24 : 12,
              offset: Offset(0, isRegular ? 10 : 4),
              spreadRadius: isRegular ? -2 : 0,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
              blurRadius: isRegular ? 6 : 3,
              offset: const Offset(0, 2),
            ),
          ]
        : null;

    final content = CustomPaint(
      foregroundPainter: _SpecularRimPainter(
        radius: radius,
        isDark: isDark,
        highContrast: highContrast,
        borderColor: borderColor,
        borderWidth: borderWidth,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: borderRadius,
          gradient: bodyGradient,
        ),
        child: Padding(padding: padding, child: child),
      ),
    );

    if (!enabled) {
      return DecoratedBox(
        decoration: BoxDecoration(borderRadius: borderRadius),
        child: child,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: clipBehavior,
        child: BackdropFilter(
          enabled: !highContrast,
          filter: imageFilter,
          child: content,
        ),
      ),
    );
  }
}

/// Draws a directional specular rim highlight around a rounded rectangle:
/// brightest at top-left (simulating overhead environmental light),
/// softening around mid-edges, with a secondary bounce highlight at bottom-right.
class _SpecularRimPainter extends CustomPainter {
  const _SpecularRimPainter({
    required this.radius,
    required this.isDark,
    required this.highContrast,
    required this.borderColor,
    required this.borderWidth,
  });

  final double radius;
  final bool isDark;
  final bool highContrast;
  final Color? borderColor;
  final double borderWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = borderWidth / 2;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(inset),
      Radius.circular((radius - inset).clamp(0.0, radius)),
    );

    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth;

    if (borderColor != null) {
      paint.color = borderColor!;
    } else if (highContrast) {
      paint.color = isDark
          ? Colors.white.withValues(alpha: 0.45)
          : Colors.black.withValues(alpha: 0.30);
    } else {
      final topAlpha = isDark ? 0.34 : 0.85;
      final midAlpha = isDark ? 0.08 : 0.28;
      final bottomAlpha = isDark ? 0.18 : 0.55;
      paint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.32, 0.68, 1.0],
        colors: [
          Colors.white.withValues(alpha: topAlpha),
          Colors.white.withValues(alpha: midAlpha),
          Colors.white.withValues(alpha: midAlpha * 0.7),
          Colors.white.withValues(alpha: bottomAlpha),
        ],
      ).createShader(rect);
    }

    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(covariant _SpecularRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.isDark != isDark ||
        oldDelegate.highContrast != highContrast ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderWidth != borderWidth;
  }
}

/// Interactive wrapper providing Liquid Glass's tactile spring compression
/// on press (`0.96` scale + subtle release bounce).
class LiquidGlassInteractive extends StatefulWidget {
  const LiquidGlassInteractive({
    super.key,
    required this.child,
    this.onTap,
    this.scaleOnPress = 0.95,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleOnPress;
  final BorderRadius? borderRadius;

  @override
  State<LiquidGlassInteractive> createState() => _LiquidGlassInteractiveState();
}

class _LiquidGlassInteractiveState extends State<LiquidGlassInteractive> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null
          ? null
          : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.scaleOnPress : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 220),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Floating inset Liquid Glass modal sheet wrapper used by Account, Cast,
/// and Context Menu bottom sheets when `liquidGlassUi` is enabled.
class LiquidGlassSheetContainer extends StatelessWidget {
  const LiquidGlassSheetContainer({
    super.key,
    required this.enabled,
    required this.child,
  });

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomInset > 0 ? bottomInset + 6 : 12),
      child: LiquidGlassSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: (isDark ? Colors.white : Colors.black).withValues(
                  alpha: 0.28,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

/// Floating Liquid Glass pill chip (`radius: 999`, `.clear` material) with
/// spring press, selection haptics, and guaranteed `>=48dp` touch target.
class LiquidGlassPill extends StatelessWidget {
  const LiquidGlassPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.horizontalPadding = 14,
    this.verticalPadding = 7,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontalPadding;
  final double verticalPadding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: LiquidGlassInteractive(
        scaleOnPress: 0.94,
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: LiquidGlassSurface(
              variant: LiquidGlassVariant.clear,
              radius: 999,
              tintColor: selected ? scheme.primary : null,
              tintOpacity: selected ? 0.42 : null,
              borderColor: selected
                  ? scheme.primary.withValues(alpha: isDark ? 0.65 : 0.55)
                  : null,
              borderWidth: selected ? 1.2 : 0.9,
              enableShadow: selected,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? (isDark ? Colors.white : scheme.primary)
                      : scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular floating Liquid Glass icon button (`40×40` visual glass inside a
/// `>=48×48` accessible tap target).
class LiquidGlassIconButton extends StatelessWidget {
  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.enabled = true,
    this.active = false,
    this.iconSize = 20,
    this.visualSize = 40,
    this.iconColor,
    this.variant = LiquidGlassVariant.clear,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool active;
  final double iconSize;
  final double visualSize;
  final Color? iconColor;
  final LiquidGlassVariant variant;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: Icon(icon, size: iconSize, color: iconColor),
        onPressed: onPressed,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final fg =
        iconColor ?? (active ? scheme.primary : scheme.onSurface);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        label: tooltip,
        child: LiquidGlassInteractive(
          scaleOnPress: 0.90,
          onTap: onPressed == null
              ? null
              : () {
                  unawaited(HapticFeedback.selectionClick());
                  onPressed!();
                },
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: LiquidGlassSurface(
                variant: variant,
                radius: visualSize / 2,
                tintColor: active ? scheme.primary : null,
                tintOpacity: active ? 0.36 : null,
                borderColor: active
                    ? scheme.primary.withValues(alpha: 0.60)
                    : null,
                borderWidth: active ? 1.2 : 0.9,
                child: SizedBox(
                  width: visualSize,
                  height: visualSize,
                  child: Icon(
                    icon,
                    size: iconSize,
                    color: onPressed == null ? fg.withValues(alpha: 0.4) : fg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Drop-in AppBar / SliverAppBar back button adopting a circular Liquid Glass
/// chrome and iOS chevron on Apple platforms when `enabled` is true.
class LiquidGlassBackButton extends StatelessWidget {
  const LiquidGlassBackButton({
    super.key,
    required this.enabled,
    this.onPressed,
    this.iconColor,
  });

  final bool enabled;
  final VoidCallback? onPressed;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final isApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    final tooltip = MaterialLocalizations.of(context).backButtonTooltip;
    final action = onPressed ?? () => Navigator.of(context).maybePop();
    if (!enabled) {
      return IconButton(
        tooltip: tooltip,
        icon: Icon(
          isApple ? Icons.arrow_back_ios_new_rounded : Icons.arrow_back_rounded,
          color: iconColor,
        ),
        onPressed: action,
      );
    }
    return LiquidGlassIconButton(
      icon: isApple
          ? Icons.arrow_back_ios_new_rounded
          : Icons.arrow_back_rounded,
      iconSize: isApple ? 18 : 20,
      tooltip: tooltip,
      iconColor: iconColor,
      onPressed: action,
    );
  }
}

/// Subtle non-blocking top-edge fade so scrolled content glides smoothly
/// underneath floating Liquid Glass navigation controls.
class LiquidGlassTopEdgeFade extends StatelessWidget {
  const LiquidGlassTopEdgeFade({super.key});

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.65, 1.0],
            colors: [
              surface.withValues(alpha: 0.82),
              surface.withValues(alpha: 0.34),
              surface.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}
