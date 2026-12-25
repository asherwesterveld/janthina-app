import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgBase = Color(0xFF0B0A10);
  static const Color surfaceDark = Color(0xFF13121B);
  static const Color surfaceElevated = Color(0xFF1C1A28);

  // Signature Janthina (violet) + Jellyfin (cyan-blue) brand colors
  static const Color brandVioletDark = Color(0xFFB084FF);
  static const Color brandBlueDark = Color(0xFF38BDF8);
  static const Color brandVioletLight = Color(0xFF6D3DF2);
  static const Color brandBlueLight = Color(0xFF0086C9);

  static ThemeData buildTheme(
    Color? dynamicSeed, {
    Brightness brightness = Brightness.dark,
    bool useMaterialYou = false,
  }) {
    final isLight = brightness == Brightness.light;
    late final Color bg;
    late final Color low;
    late final Color mid;
    late final Color high;
    late final Color navBg;
    late final ColorScheme scheme;

    if (useMaterialYou && dynamicSeed != null) {
      final base = ColorScheme.fromSeed(
        seedColor: dynamicSeed,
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
      bg = const Color(0xFFFAF9FD);
      low = const Color(0xFFF2EFF8);
      mid = const Color(0xFFE8E3F3);
      high = const Color(0xFFDCD5EB);
      navBg = const Color(0xFFF4F1FA);
      final base = ColorScheme.fromSeed(
        seedColor: brandVioletLight,
      );
      scheme = base.copyWith(
        primary: brandVioletLight,
        secondary: brandBlueLight,
        surface: bg,
        surfaceContainerLowest: Colors.white,
        surfaceContainerLow: low,
        surfaceContainer: mid,
        surfaceContainerHigh: high,
        surfaceContainerHighest: const Color(0xFFCFC6E3),
      );
    } else {
      bg = bgBase;
      low = surfaceDark;
      mid = surfaceElevated;
      high = const Color(0xFF262336);
      navBg = const Color(0xFF100F17);
      final base = ColorScheme.fromSeed(
        seedColor: const Color(0xFF7C4DFF),
        brightness: Brightness.dark,
      );
      scheme = base.copyWith(
        primary: brandVioletDark,
        secondary: brandBlueDark,
        surface: bg,
        surfaceContainerLowest: const Color(0xFF07060B),
        surfaceContainerLow: low,
        surfaceContainer: mid,
        surfaceContainerHigh: high,
        surfaceContainerHighest: const Color(0xFF322E46),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: isLight ? Brightness.light : Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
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
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: mid,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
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
