import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/app_settings.dart';
import '../../core/providers/app_providers.dart';
import '../theme/app_theme.dart';

/// Safely reads `settingsProvider.select((s) => s.liquidGlassUi)` via `ref.watch`,
/// falling back to [AppSettings.defaultLiquidGlassUi] when `appStorageProvider`
/// is not overridden in isolated widget tests.
bool watchLiquidGlassUi(WidgetRef ref) {
  try {
    return ref.watch(settingsProvider.select((s) => s.liquidGlassUi));
  } catch (_) {
    return AppSettings.defaultLiquidGlassUi;
  }
}

/// Safely reads `settingsProvider.select((s) => s.liquidGlassUi)` via `ref.read`,
/// falling back to [AppSettings.defaultLiquidGlassUi] when `appStorageProvider`
/// is not overridden in isolated widget tests.
bool readLiquidGlassUi(WidgetRef ref) {
  try {
    return ref.read(settingsProvider.select((s) => s.liquidGlassUi));
  } catch (_) {
    return AppSettings.defaultLiquidGlassUi;
  }
}

/// Safely reads `settingsProvider.select((s) => s.liquidGlassUi)` from a
/// [BuildContext], falling back to [AppSettings.defaultLiquidGlassUi] when
/// `ProviderScope` or `appStorageProvider` is omitted in isolated tests.
bool readLiquidGlassUiFromContext(BuildContext context) {
  try {
    return ProviderScope.containerOf(
      context,
      listen: false,
    ).read(settingsProvider.select((s) => s.liquidGlassUi));
  } catch (_) {
    return AppSettings.defaultLiquidGlassUi;
  }
}

/// Returns a WCAG AA-compliant foreground color for primary/selected text and
/// icons rendered over tinted [LiquidGlassSurface] controls.
///
/// In dark mode this is always [Colors.white]. In light mode (and even more
/// aggressively in `highContrast`, where glass body opacity rises to 0.88–0.94),
/// the accent hue is darkened so contrast against the tinted translucent glass
/// stays comfortably above `5.0:1`.
Color liquidGlassPrimaryForeground(
  BuildContext context, {
  Color? accentColor,
}) {
  final theme = Theme.of(context);
  if (theme.brightness == Brightness.dark) {
    return Colors.white;
  }
  final highContrast = MediaQuery.highContrastOf(context);
  final base = accentColor ?? theme.colorScheme.primary;
  var fg = Color.lerp(base, Colors.black, highContrast ? 0.45 : 0.32)!;
  if (fg.computeLuminance() > 0.09) {
    for (var step = 0; step < 10 && fg.computeLuminance() > 0.09; step++) {
      fg = Color.lerp(fg, Colors.black, 0.15)!;
    }
  }
  return fg;
}

/// Controls whether descendant [LiquidGlassSurface] widgets apply real-time
/// [BackdropFilter] blurs. Modal sheets, dialogs, and expanded drawers wrap
/// children in `LiquidGlassBlurScope(enabled: false)` so nested surfaces render
/// translucent sheen and specular rims without redundant GPU blur passes.
class LiquidGlassBlurScope extends InheritedWidget {
  const LiquidGlassBlurScope({
    super.key,
    required this.enabled,
    required super.child,
  });

  final bool enabled;

  static bool of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<LiquidGlassBlurScope>();
    return scope?.enabled ?? true;
  }

  @override
  bool updateShouldNotify(LiquidGlassBlurScope oldWidget) =>
      oldWidget.enabled != enabled;
}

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
    this.enableBlur = true,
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
  final bool enableBlur;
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

    final shouldBlur =
        enableBlur && LiquidGlassBlurScope.of(context) && !highContrast;

    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: borderRadius, boxShadow: shadows),
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: clipBehavior,
        child: shouldBlur
            ? BackdropFilter(filter: imageFilter, child: content)
            : content,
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
    this.onLongPress,
    this.scaleOnPress = 0.95,
    this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleOnPress;
  final BorderRadius? borderRadius;

  @override
  State<LiquidGlassInteractive> createState() => _LiquidGlassInteractiveState();
}

class _LiquidGlassInteractiveState extends State<LiquidGlassInteractive> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.onTap != null || widget.onLongPress != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: !active ? null : (_) => setState(() => _pressed = true),
      onTapUp: !active ? null : (_) => setState(() => _pressed = false),
      onTapCancel: !active ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.scaleOnPress : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 220),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Floating inset Liquid Glass modal sheet wrapper used by bottom sheets
/// when `liquidGlassUi` is enabled.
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
      padding: EdgeInsets.fromLTRB(
        10,
        0,
        10,
        bottomInset > 0 ? bottomInset + 6 : 12,
      ),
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
            Flexible(
              child: LiquidGlassBlurScope(enabled: false, child: child),
            ),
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
    this.icon,
    this.locked = false,
    this.enabled = true,
    this.enableBlur = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontalPadding;
  final double verticalPadding;
  final IconData? icon;
  final bool locked;
  final bool enabled;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveIcon = icon ?? (locked ? Icons.lock_outline_rounded : null);

    if (!enabled) {
      final fg = locked
          ? scheme.onSurfaceVariant.withValues(alpha: 0.60)
          : (selected ? scheme.onPrimary : scheme.onSurface);
      return ChoiceChip(
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (effectiveIcon != null) ...[
              Icon(effectiveIcon, size: 16, color: fg),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: scheme.primary,
        labelStyle: TextStyle(
          color: fg,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        onSelected: (_) => onTap(),
      );
    }

    final fg = locked
        ? scheme.onSurfaceVariant.withValues(alpha: 0.58)
        : (selected
              ? liquidGlassPrimaryForeground(context)
              : scheme.onSurface);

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
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: LiquidGlassSurface(
              variant: LiquidGlassVariant.clear,
              radius: 999,
              enableBlur: enableBlur,
              tintColor: selected ? scheme.primary : null,
              tintOpacity: selected ? 0.42 : null,
              borderColor: locked
                  ? scheme.outline.withValues(alpha: isDark ? 0.24 : 0.22)
                  : (selected
                        ? scheme.primary.withValues(
                            alpha: isDark ? 0.65 : 0.55,
                          )
                        : (isDark ? Colors.white : Colors.black).withValues(
                            alpha: isDark ? 0.13 : 0.10,
                          )),
              borderWidth: selected ? 1.2 : 0.65,
              enableShadow: selected && !locked,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 24),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                  if (effectiveIcon != null) ...[
                    Icon(effectiveIcon, size: 16, color: fg),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: fg,
                      ),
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
    this.bare = false,
    this.bareWidth,
    this.iconSize = 20,
    this.visualSize = 40,
    this.iconColor,
    this.variant = LiquidGlassVariant.clear,
    this.enableBlur = true,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool active;
  /// When true, omits the circular [LiquidGlassSurface] wrapper so the button
  /// sits cleanly inside a [LiquidGlassActionGroup].
  final bool bare;
  /// Optional horizontal footprint when [bare] is true (defaults to [visualSize]).
  final double? bareWidth;
  final double iconSize;
  final double visualSize;
  final Color? iconColor;
  final LiquidGlassVariant variant;
  final bool enableBlur;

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
        iconColor ??
        (active ? liquidGlassPrimaryForeground(context) : scheme.onSurface);
    final iconWidget = Icon(
      icon,
      size: iconSize,
      color: onPressed == null ? fg.withValues(alpha: 0.4) : fg,
    );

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
          child: bare
              ? SizedBox(
                  width: bareWidth ?? visualSize,
                  height: visualSize,
                  child: Center(child: iconWidget),
                )
              : SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: LiquidGlassSurface(
                      variant: variant,
                      radius: visualSize / 2,
                      enableBlur: enableBlur,
                      tintColor: active ? scheme.primary : null,
                      tintOpacity: active ? 0.36 : null,
                      borderColor: active
                          ? scheme.primary.withValues(alpha: 0.60)
                          : null,
                      borderWidth: active ? 1.2 : 0.9,
                      child: SizedBox(
                        width: visualSize,
                        height: visualSize,
                        child: iconWidget,
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// Groups 2+ related compact actions (e.g. `Download | Open | Cast` or
/// `List/Grid | +`) inside a single shared Liquid Glass pill with subtle
/// internal hairline dividers.
class LiquidGlassActionGroup extends StatelessWidget {
  const LiquidGlassActionGroup({
    super.key,
    required this.enabled,
    required this.children,
    this.height = 40,
    this.spacing = 0,
    this.variant = LiquidGlassVariant.clear,
    this.enableBlur = true,
  });

  final bool enabled;
  final List<Widget> children;
  final double height;
  final double spacing;
  final LiquidGlassVariant variant;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    if (!enabled) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 && spacing > 0) SizedBox(width: spacing),
            children[i],
          ],
        ],
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = (isDark ? Colors.white : Colors.black).withValues(
      alpha: isDark ? 0.14 : 0.10,
    );
    return LiquidGlassSurface(
      variant: variant,
      radius: 999,
      enableBlur: enableBlur,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: LiquidGlassBlurScope(
        enabled: false,
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  Container(width: 0.8, height: 18, color: dividerColor),
                if (i > 0 && spacing > 0) SizedBox(width: spacing),
                children[i],
              ],
            ],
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
            stops: const [0.0, 0.36, 0.72, 1.0],
            colors: [
              surface.withValues(alpha: 0.96),
              surface.withValues(alpha: 0.86),
              surface.withValues(alpha: 0.38),
              surface.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Visual style variants for [LiquidGlassButton].
enum LiquidGlassButtonStyle { primary, tonal, outlined }

/// Capsule Liquid Glass button replacing Material [FilledButton],
/// `FilledButton.tonal`, and [OutlinedButton] when `enabled` is true.
class LiquidGlassButton extends StatelessWidget {
  const LiquidGlassButton({
    super.key,
    required this.enabled,
    required this.label,
    this.icon,
    this.onPressed,
    this.style = LiquidGlassButtonStyle.primary,
    this.expand = false,
    this.enableBlur = true,
    this.padding,
    this.accentColor,
    this.radius,
  });

  final bool enabled;
  final Widget label;
  final Widget? icon;
  final VoidCallback? onPressed;
  final LiquidGlassButtonStyle style;
  final bool expand;
  final bool enableBlur;
  final EdgeInsetsGeometry? padding;
  final Color? accentColor;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      final styleOverride = ButtonStyle(
        padding: padding != null ? WidgetStatePropertyAll(padding) : null,
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        backgroundColor:
            (style == LiquidGlassButtonStyle.primary && accentColor != null)
            ? WidgetStatePropertyAll(accentColor)
            : null,
        foregroundColor:
            (style == LiquidGlassButtonStyle.outlined && accentColor != null)
            ? WidgetStatePropertyAll(accentColor)
            : null,
        shape: radius != null
            ? WidgetStatePropertyAll(
                RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(radius!),
                ),
              )
            : null,
      );
      final Widget btn = switch (style) {
        LiquidGlassButtonStyle.primary =>
          icon != null
              ? FilledButton.icon(
                  onPressed: onPressed,
                  style: styleOverride,
                  icon: icon!,
                  label: label,
                )
              : FilledButton(
                  onPressed: onPressed,
                  style: styleOverride,
                  child: label,
                ),
        LiquidGlassButtonStyle.tonal =>
          icon != null
              ? FilledButton.tonalIcon(
                  onPressed: onPressed,
                  style: styleOverride,
                  icon: icon!,
                  label: label,
                )
              : FilledButton.tonal(
                  onPressed: onPressed,
                  style: styleOverride,
                  child: label,
                ),
        LiquidGlassButtonStyle.outlined =>
          icon != null
              ? OutlinedButton.icon(
                  onPressed: onPressed,
                  style: styleOverride,
                  icon: icon!,
                  label: label,
                )
              : OutlinedButton(
                  onPressed: onPressed,
                  style: styleOverride,
                  child: label,
                ),
      };
      return expand ? SizedBox(width: double.infinity, child: btn) : btn;
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveAccent = accentColor ?? scheme.primary;
    final isInteractive = onPressed != null;

    final baseFg = switch (style) {
      LiquidGlassButtonStyle.primary => liquidGlassPrimaryForeground(
        context,
        accentColor: effectiveAccent,
      ),
      LiquidGlassButtonStyle.tonal => scheme.onSurface,
      LiquidGlassButtonStyle.outlined => accentColor ?? scheme.onSurface,
    };
    final effectiveFg = isInteractive
        ? baseFg
        : baseFg.withValues(alpha: 0.42);

    final variant = style == LiquidGlassButtonStyle.outlined
        ? LiquidGlassVariant.clear
        : LiquidGlassVariant.regular;
    final tintColor = switch (style) {
      LiquidGlassButtonStyle.primary => effectiveAccent,
      LiquidGlassButtonStyle.tonal => effectiveAccent,
      LiquidGlassButtonStyle.outlined => null,
    };
    final tintOpacity = switch (style) {
      LiquidGlassButtonStyle.primary => isInteractive ? 0.30 : 0.10,
      LiquidGlassButtonStyle.tonal => isInteractive ? 0.14 : 0.06,
      LiquidGlassButtonStyle.outlined => null,
    };
    final borderColor = switch (style) {
      LiquidGlassButtonStyle.primary => effectiveAccent.withValues(
        alpha: isInteractive ? (isDark ? 0.56 : 0.48) : 0.20,
      ),
      LiquidGlassButtonStyle.tonal => accentColor?.withValues(
        alpha: isInteractive ? 0.38 : 0.18,
      ),
      LiquidGlassButtonStyle.outlined => (accentColor ?? scheme.outline)
          .withValues(alpha: isInteractive ? (isDark ? 0.44 : 0.36) : 0.18),
    };

    final surface = LiquidGlassSurface(
      variant: variant,
      radius: radius ?? 999,
      enableBlur: enableBlur,
      tintColor: tintColor,
      tintOpacity: tintOpacity,
      borderColor: borderColor,
      borderWidth: style == LiquidGlassButtonStyle.primary ? 1.1 : 1.0,
      enableShadow: isInteractive && style != LiquidGlassButtonStyle.outlined,
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            IconTheme.merge(
              data: IconThemeData(color: effectiveFg, size: 18),
              child: icon!,
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: effectiveFg,
              ),
              child: label,
            ),
          ),
        ],
      ),
    );

    final Widget body = expand
        ? SizedBox(
            width: double.infinity,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: surface,
            ),
          )
        : ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: surface,
            ),
          );

    return Semantics(
      button: true,
      enabled: isInteractive,
      child: LiquidGlassInteractive(
        onTap: !isInteractive
            ? null
            : () {
                unawaited(HapticFeedback.selectionClick());
                onPressed!();
              },
        child: isInteractive ? body : Opacity(opacity: 0.72, child: body),
      ),
    );
  }
}

/// Liquid Glass card surface replacing Material [Card] and flat container
/// panels when `enabled` is true.
class LiquidGlassCard extends StatelessWidget {
  const LiquidGlassCard({
    super.key,
    required this.enabled,
    required this.child,
    this.radius = 16,
    this.padding = EdgeInsets.zero,
    this.margin = EdgeInsets.zero,
    this.tintColor,
    this.tintOpacity,
    this.onTap,
    this.onLongPress,
    this.variant = LiquidGlassVariant.clear,
    this.enableBlur = true,
    this.fallbackColor,
  });

  final bool enabled;
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? tintColor;
  final double? tintOpacity;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final LiquidGlassVariant variant;
  final bool enableBlur;
  final Color? fallbackColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (!enabled) {
      final padded = Padding(padding: padding, child: child);
      return Card(
        margin: margin,
        color: fallbackColor ?? scheme.surfaceContainerHigh,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
        child: (onTap != null || onLongPress != null)
            ? InkWell(onTap: onTap, onLongPress: onLongPress, child: padded)
            : padded,
      );
    }

    final interactive = onTap != null || onLongPress != null;
    final glass = Padding(
      padding: margin,
      child: LiquidGlassSurface(
        variant: variant,
        radius: radius,
        tintColor: tintColor,
        tintOpacity: tintOpacity,
        enableBlur: enableBlur,
        padding: padding,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );

    if (!interactive) return glass;

    return Semantics(
      button: onTap != null,
      child: LiquidGlassInteractive(
        scaleOnPress: 0.98,
        onTap: onTap,
        onLongPress: onLongPress,
        child: glass,
      ),
    );
  }
}

/// Segment descriptor for [LiquidGlassSegmentedControl].
class LiquidGlassSegment<T> {
  const LiquidGlassSegment({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Sliding capsule Liquid Glass segmented control replacing Material
/// [SegmentedButton] when `enabled` is true.
class LiquidGlassSegmentedControl<T> extends StatelessWidget {
  const LiquidGlassSegmentedControl({
    super.key,
    required this.enabled,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.enableBlur = true,
  });

  final bool enabled;
  final List<LiquidGlassSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();

    if (!enabled) {
      return SegmentedButton<T>(
        showSelectedIcon: false,
        segments: [
          for (final seg in segments)
            ButtonSegment<T>(
              value: seg.value,
              label: Text(
                seg.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              icon: seg.icon != null ? Icon(seg.icon) : null,
            ),
        ],
        selected: {selected},
        onSelectionChanged: (next) {
          if (next.isNotEmpty) onChanged(next.first);
        },
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedFg = liquidGlassPrimaryForeground(context);
    final selectedIdx = segments.indexWhere((s) => s.value == selected);
    final alignX = segments.length <= 1 || selectedIdx < 0
        ? 0.0
        : -1.0 + 2.0 * selectedIdx / (segments.length - 1);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: LiquidGlassSurface(
        radius: 999,
        enableBlur: enableBlur,
        padding: const EdgeInsets.all(4),
        child: IntrinsicHeight(
          child: Stack(
            children: [
              if (selectedIdx >= 0)
                Positioned.fill(
                  child: AnimatedAlign(
                    alignment: Alignment(alignX, 0),
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: FractionallySizedBox(
                      widthFactor: 1.0 / segments.length,
                      heightFactor: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          color: (isDark ? Colors.white : scheme.primary)
                              .withValues(alpha: isDark ? 0.16 : 0.14),
                          border: Border.all(
                            color: (isDark ? Colors.white : scheme.primary)
                                .withValues(alpha: isDark ? 0.28 : 0.30),
                            width: 0.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final seg in segments)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: seg.value == selected,
                        label: seg.label,
                        child: LiquidGlassInteractive(
                          scaleOnPress: 0.96,
                          onTap: () {
                            if (seg.value != selected) {
                              unawaited(HapticFeedback.selectionClick());
                              onChanged(seg.value);
                            }
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (seg.icon != null) ...[
                                    Icon(
                                      seg.icon,
                                      size: 16,
                                      color: seg.value == selected
                                          ? selectedFg
                                          : scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      seg.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: seg.value == selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: seg.value == selected
                                            ? selectedFg
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liquid Glass modal dialog replacing Material [AlertDialog] when `enabled`
/// is true. Automatically wraps content in [LiquidGlassBlurScope] (`enabled: false`)
/// and supports 200% text scaling + open soft keyboards cleanly.
class LiquidGlassDialog extends StatelessWidget {
  const LiquidGlassDialog({
    super.key,
    required this.enabled,
    this.title,
    this.content,
    this.actions = const [],
    this.insetPadding,
    this.contentPadding,
  });

  final bool enabled;
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;
  final EdgeInsets? insetPadding;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return AlertDialog(
        title: title,
        content: content,
        actions: actions,
        insetPadding: insetPadding,
        contentPadding: contentPadding,
      );
    }

    final textTheme = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding:
          insetPadding ??
          const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Center(
        widthFactor: 1.0,
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: LiquidGlassSurface(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
            child: LiquidGlassBlurScope(
              enabled: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[
                    DefaultTextStyle.merge(
                      style: (textTheme.headlineSmall ?? const TextStyle())
                          .copyWith(fontSize: 20, fontWeight: FontWeight.w700),
                      child: title!,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (content != null)
                    Flexible(
                      child: SingleChildScrollView(
                        padding: contentPadding ?? EdgeInsets.zero,
                        child: DefaultTextStyle.merge(
                          style: textTheme.bodyMedium ?? const TextStyle(),
                          child: content!,
                        ),
                      ),
                    ),
                  if (actions.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: 8,
                      overflowSpacing: 8,
                      children: actions,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Floating Liquid Glass action button supporting regular, small, and extended
/// layouts when `enabled` is true, and delegating to Material
/// [FloatingActionButton] when `enabled` is false.
class LiquidGlassFloatingActionButton extends StatelessWidget {
  const LiquidGlassFloatingActionButton({
    super.key,
    required this.enabled,
    required this.onPressed,
    required this.icon,
    this.label,
    this.tooltip,
    this.small = false,
    this.heroTag,
  });

  final bool enabled;
  final VoidCallback? onPressed;
  final Widget icon;
  final Widget? label;
  final String? tooltip;
  final bool small;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      if (label != null) {
        return FloatingActionButton.extended(
          heroTag: heroTag,
          onPressed: onPressed,
          tooltip: tooltip,
          icon: icon,
          label: label!,
        );
      }
      if (small) {
        return FloatingActionButton.small(
          heroTag: heroTag,
          onPressed: onPressed,
          tooltip: tooltip,
          child: icon,
        );
      }
      return FloatingActionButton(
        heroTag: heroTag,
        onPressed: onPressed,
        tooltip: tooltip,
        child: icon,
      );
    }

    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isInteractive = onPressed != null;
    final baseFg = liquidGlassPrimaryForeground(context);
    final fg = isInteractive ? baseFg : baseFg.withValues(alpha: 0.42);
    final borderColor = scheme.primary.withValues(
      alpha: isInteractive ? (isDark ? 0.56 : 0.48) : 0.20,
    );

    final Widget surface = label != null
        ? ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 52),
            child: LiquidGlassSurface(
              radius: 999,
              tintColor: scheme.primary,
              tintOpacity: 0.28,
              borderColor: borderColor,
              borderWidth: 1.1,
              enableShadow: isInteractive,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconTheme.merge(
                    data: IconThemeData(color: fg, size: 20),
                    child: icon,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: DefaultTextStyle.merge(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                      child: label!,
                    ),
                  ),
                ],
              ),
            ),
          )
        : SizedBox(
            width: small ? 48 : 56,
            height: small ? 48 : 56,
            child: LiquidGlassSurface(
              radius: 999,
              tintColor: scheme.primary,
              tintOpacity: 0.28,
              borderColor: borderColor,
              borderWidth: 1.1,
              enableShadow: isInteractive,
              child: Center(
                child: IconTheme.merge(
                  data: IconThemeData(color: fg, size: small ? 20 : 24),
                  child: icon,
                ),
              ),
            ),
          );

    final interactive = Semantics(
      button: true,
      enabled: isInteractive,
      label: tooltip,
      child: LiquidGlassInteractive(
        scaleOnPress: 0.93,
        onTap: !isInteractive
            ? null
            : () {
                unawaited(HapticFeedback.selectionClick());
                onPressed!();
              },
        child: surface,
      ),
    );

    if (tooltip != null && tooltip!.isNotEmpty) {
      return Tooltip(message: tooltip!, child: interactive);
    }
    return interactive;
  }
}

/// Shared [AppBar] builder applying Liquid Glass top-edge fade, transparent
/// chrome, and [LiquidGlassBackButton] when [liquidGlass] is true.
PreferredSizeWidget buildLiquidGlassAppBar(
  BuildContext context, {
  required bool liquidGlass,
  Widget? title,
  List<Widget>? actions,
  Widget? leading,
  bool automaticallyImplyLeading = true,
  PreferredSizeWidget? bottom,
  bool centerTitle = false,
  double? titleSpacing,
}) {
  if (!liquidGlass) {
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      bottom: bottom,
      centerTitle: centerTitle,
      titleSpacing: titleSpacing,
    );
  }

  final impliesDismissal =
      ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
  final effectiveLeading =
      leading ??
      (automaticallyImplyLeading && impliesDismissal
          ? const LiquidGlassBackButton(enabled: true)
          : null);

  return AppBar(
    backgroundColor: AppTheme.transparent,
    surfaceTintColor: AppTheme.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    flexibleSpace: const LiquidGlassTopEdgeFade(),
    title: title,
    actions: actions,
    leading: effectiveLeading,
    automaticallyImplyLeading: automaticallyImplyLeading,
    bottom: bottom,
    centerTitle: centerTitle,
    titleSpacing: titleSpacing,
  );
}

/// Builds a [SnackBar] styled as a translucent [LiquidGlassSurface] banner with
/// any action button rendered inside the glass pill when [liquidGlass] is true.
SnackBar buildLiquidGlassSnackBar(
  BuildContext context, {
  required bool liquidGlass,
  required String message,
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
  SnackBarBehavior? behavior,
  EdgeInsetsGeometry? margin,
}) {
  final hasAction = actionLabel != null && onAction != null;
  if (!liquidGlass) {
    return SnackBar(
      content: Text(message),
      duration: duration,
      behavior: margin != null ? SnackBarBehavior.floating : behavior,
      margin: margin,
      action: hasAction
          ? SnackBarAction(label: actionLabel, onPressed: onAction)
          : null,
    );
  }

  final scheme = Theme.of(context).colorScheme;
  final actionFg = liquidGlassPrimaryForeground(context);
  return SnackBar(
    backgroundColor: AppTheme.transparent,
    elevation: 0,
    padding: EdgeInsets.zero,
    duration: duration,
    behavior: margin != null
        ? SnackBarBehavior.floating
        : (behavior ?? SnackBarBehavior.floating),
    margin: margin,
    content: LiquidGlassSurface(
      radius: 18,
      padding: EdgeInsets.fromLTRB(
        16,
        hasAction ? 6 : 12,
        hasAction ? 8 : 16,
        hasAction ? 6 : 12,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(message, style: TextStyle(color: scheme.onSurface)),
          ),
          if (hasAction)
            Builder(
              builder: (btnContext) => TextButton(
                onPressed: () {
                  ScaffoldMessenger.maybeOf(btnContext)?.hideCurrentSnackBar();
                  onAction();
                },
                style: TextButton.styleFrom(
                  foregroundColor: actionFg,
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: Text(actionLabel),
              ),
            ),
        ],
      ),
    ),
  );
}
