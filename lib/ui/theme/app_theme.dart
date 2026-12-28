import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppSpacing {
  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double playerBottomClearance = 150.0;

  static const double radiusSm = 8.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusSheet = 20.0;
  static const double radiusPill = 24.0;

  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration animNormal = Duration(milliseconds: 260);
  static const Duration animSlow = Duration(milliseconds: 350);
}

class AppTheme {
  static const Color bgBase = Color(0xFF0B0A11);
  static const Color surfaceDark = Color(0xFF13121C);
  static const Color surfaceElevated = Color(0xFF1B1A29);

  // Signature Janthina Spiral Amethyst (logo 45% #8A64CC) + Jellyfin cyan-blue
  static const Color brandVioletDark = Color(0xFFA788E0);
  static const Color brandBlueDark = Color(0xFF00A4DC);
  static const Color brandVioletLight = Color(0xFF6F49B8);
  static const Color brandBlueLight = Color(0xFF0086B8);

  // Semantic status & badge colors
  static const Color statusSuccess = Color(0xFF10B981);
  static const Color statusInfo = Color(0xFF00A4DC);
  static const Color statusWarning = Color(0xFFF59E0B);
  static const Color statusAdSkip = Color(0xFFFFCA28);
  static const Color statusDanger = Color(0xFFF43F5E);

  // Media overlay, scrim & glass tokens
  static const Color transparent = Colors.transparent;
  static const Color scrimBlack = Colors.black;
  static const Color scrimDark = Color(0xFF141414);
  static const Color scrimDarkElevated = Color(0xFF1F1F1F);
  static const Color scrimDark45 = Colors.black45;
  static const Color scrimDark54 = Colors.black54;
  static const Color scrimDark87 = Colors.black87;
  static const Color scrimGradientMid = Color(0x7A000000);
  static const Color scrimGradientCard = Color(0xD9000000);
  static const Color scrimGradientStrong = Color(0xEB000000);
  static const Color mediaOverlayFg = Colors.white;
  static const Color mediaOverlayFgMuted = Colors.white70;
  static const Color mediaOverlayFgSubtle = Colors.white38;
  static const Color mediaOverlayHandle = Colors.white30;
  static const Color mediaOverlayTrack = Colors.white24;
  static const Color mediaOverlaySurface = Colors.white12;
  static const Color glassTintLight = Colors.white;
  static const Color glassTintDark = Colors.black;

  // Third-party external service brand colors
  static const Map<String, Color> externalServiceColors = {
    'apple_podcasts': Color(0xFF9933CC),
    'castbox': Color(0xFFF55B23),
    'fountain': Color(0xFF21242D),
    'google': Color(0xFF4285F4),
    'overcast': Color(0xFFFC7E0F),
    'pocket_casts': Color(0xFFF43E37),
    'podcast_addict': Color(0xFFF48225),
    'podcast_index': Color(0xFF1F2937),
    'spotify': Color(0xFF1DB954),
    'youtube': Color(0xFFFF0000),
    'amazon': Color(0xFFFF9900),
    'audible': Color(0xFFF7991C),
    'goodreads': Color(0xFF553B08),
    'libby': Color(0xFF00829B),
    'libro_fm': Color(0xFF1A1A1A),
    'storygraph': Color(0xFF1E3A5F),
    'amazon_music': Color(0xFF00A8E1),
    'apple_music': Color(0xFFFA243C),
    'bandcamp': Color(0xFF1DA0C3),
    'deezer': Color(0xFFA238FF),
    'qobuz': Color(0xFF1F242D),
    'soundcloud': Color(0xFFFF5500),
    'tidal': Color(0xFF111111),
  };

  static Color externalServiceColor(String key) =>
      externalServiceColors[key] ?? brandVioletDark;

  static Color progressOverlayColor(ColorScheme scheme) =>
      ThemeData.estimateBrightnessForColor(scheme.primary) == Brightness.dark
      ? mediaOverlayFg
      : scheme.primary;

  static SystemUiOverlayStyle systemOverlayStyleFor(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final iconBrightness = isLight ? Brightness.dark : Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: transparent,
      systemNavigationBarColor: transparent,
      statusBarIconBrightness: iconBrightness,
      systemNavigationBarIconBrightness: iconBrightness,
      statusBarBrightness: isLight ? Brightness.light : Brightness.dark,
    );
  }

  static ThemeData buildTheme(
    Color? dynamicSeed, {
    Color? customAccentColor,
    Color? customSecondaryColor,
    Color? customSurfaceColor,
    Brightness brightness = Brightness.dark,
    bool useMaterialYou = false,
    bool liquidGlass = false,
  }) {
    final isLight = brightness == Brightness.light;
    late Color bg;
    late Color low;
    late Color mid;
    late Color high;
    late Color navBg;
    late ColorScheme scheme;

    final effectiveSeed = (useMaterialYou && dynamicSeed != null)
        ? dynamicSeed
        : customAccentColor;

    if (effectiveSeed != null) {
      final base = ColorScheme.fromSeed(
        seedColor: effectiveSeed,
        brightness: brightness,
      );
      if (isLight) {
        bg = base.surface;
        low = base.surfaceContainerLow;
        mid = base.surfaceContainer;
        high = base.surfaceContainerHigh;
        navBg = base.surfaceContainerLow;
        scheme = base;
      } else {
        bg = const Color(0xFF09090C);
        low = const Color(0xFF131318);
        mid = const Color(0xFF1D1D25);
        high = const Color(0xFF252530);
        navBg = const Color(0xFF101015);
        scheme = base.copyWith(
          surface: bg,
          surfaceContainerLowest: const Color(0xFF060608),
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
          surfaceContainerHighest: const Color(0xFF2F2F3D),
        );
      }
    } else if (isLight) {
      bg = const Color(0xFFFAF9FE);
      low = const Color(0xFFF1EFF9);
      mid = const Color(0xFFE7E3F4);
      high = const Color(0xFFDAD4EC);
      navBg = const Color(0xFFF3F1FA);
      final base = ColorScheme.fromSeed(seedColor: brandVioletLight);
      scheme = base.copyWith(
        primary: brandVioletLight,
        secondary: brandBlueLight,
        surface: bg,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: low,
        surfaceContainer: mid,
        surfaceContainerHigh: high,
        surfaceContainerHighest: const Color(0xFFCCC4E3),
      );
    } else {
      bg = bgBase;
      low = surfaceDark;
      mid = surfaceElevated;
      high = const Color(0xFF252338);
      navBg = const Color(0xFF100F18);
      final base = ColorScheme.fromSeed(
        seedColor: const Color(0xFF8A64CC),
        brightness: Brightness.dark,
      );
      scheme = base.copyWith(
        primary: brandVioletDark,
        secondary: brandBlueDark,
        surface: bg,
        surfaceContainerLowest: const Color(0xFF07060C),
        surfaceContainerLow: low,
        surfaceContainer: mid,
        surfaceContainerHigh: high,
        surfaceContainerHighest: const Color(0xFF312E48),
      );
    }

    if (!useMaterialYou || dynamicSeed == null) {
      if (customSecondaryColor != null) {
        final onSec =
            ThemeData.estimateBrightnessForColor(customSecondaryColor) ==
                Brightness.dark
            ? Colors.white
            : Colors.black;
        scheme = scheme.copyWith(
          secondary: customSecondaryColor,
          onSecondary: onSec,
        );
      }
      if (customSurfaceColor != null) {
        final mix = isLight ? Colors.black : Colors.white;
        bg = customSurfaceColor;
        low = Color.lerp(bg, mix, isLight ? 0.04 : 0.05)!;
        mid = Color.lerp(bg, mix, isLight ? 0.08 : 0.10)!;
        high = Color.lerp(bg, mix, isLight ? 0.13 : 0.16)!;
        navBg = Color.lerp(bg, mix, 0.03)!;
        scheme = scheme.copyWith(
          surface: bg,
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
        );
      }
    }

    final isApple =
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    return ThemeData(
      useMaterial3: true,
      brightness: isLight ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      splashFactory: isApple
          ? NoSplash.splashFactory
          : InkSparkle.splashFactory,
      highlightColor: isApple ? Colors.transparent : null,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemOverlayStyleFor(brightness),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer.withValues(alpha: 0.55),
        height: 56,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: mid,
        selectedColor: scheme.primary,
        showCheckmark: false,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: scheme.onPrimary,
        ),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      cardTheme: CardThemeData(
        color: low,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: liquidGlass
          ? DividerThemeData(
              color: scheme.onSurface.withValues(alpha: 0.08),
              thickness: 0.8,
            )
          : null,
      dialogTheme: liquidGlass
          ? DialogThemeData(
              backgroundColor: scheme.surfaceContainerHigh.withValues(
                alpha: 0.92,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            )
          : null,
      popupMenuTheme: liquidGlass
          ? PopupMenuThemeData(
              color: scheme.surfaceContainerHigh.withValues(alpha: 0.92),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            )
          : null,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: mid,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}

String formatDuration(Duration d) {
  if (d <= Duration.zero) return '0:00';
  final hours = d.inHours;
  final mins = d.inMinutes.remainder(60);
  final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${mins.toString().padLeft(2, '0')}:$secs';
  }
  return '$mins:$secs';
}

String formatHumanDuration(Duration d) {
  if (d <= Duration.zero) return '';
  final hours = d.inHours;
  final mins = d.inMinutes.remainder(60);
  if (hours > 0 && mins > 0) return '$hours hr $mins min';
  if (hours > 0) return '$hours hr';
  if (mins > 0) return '$mins min';
  return '${d.inSeconds} sec';
}
