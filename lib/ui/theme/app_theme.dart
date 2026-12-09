import 'package:flutter/material.dart';
import '../../core/models/app_settings.dart';

class AppTheme {
  static const Color bgBase = Color(0xFF09090C);
  static const Color surfaceDark = Color(0xFF131318);
  static const Color surfaceElevated = Color(0xFF1D1D25);

  // Gruvbox Dark Hard palette
  static const Color gruvBg0H = Color(0xFF1D2021);
  static const Color gruvBg0 = Color(0xFF282828);
  static const Color gruvBg1 = Color(0xFF3C3836);
  static const Color gruvBg2 = Color(0xFF504945);
  static const Color gruvFg = Color(0xFFEBDBB2);
  static const Color gruvPurple = Color(0xFFD3869B);
  static const Color gruvBlue = Color(0xFF83A598);

  // Gruvbox Light Hard palette
  static const Color gruvLightBg0H = Color(0xFFF9F5D7);
  static const Color gruvLightBg0 = Color(0xFFFBF1C7);
  static const Color gruvLightBg1 = Color(0xFFEBDBB2);
  static const Color gruvLightBg2 = Color(0xFFD5C4A1);
  static const Color gruvLightFg = Color(0xFF282828);
  static const Color gruvLightPurple = Color(0xFF8F3F71);
  static const Color gruvLightBlue = Color(0xFF076678);

  static ThemeData buildTheme(
    Color? dynamicSeed, {
    AppThemePreset preset = AppThemePreset.materialYou,
  }) {
    final isLight = preset.isLight;
    late final Color bg;
    late final Color low;
    late final Color mid;
    late final Color high;
    late final Color navBg;
    late final ColorScheme scheme;

    switch (preset) {
      case AppThemePreset.amoled:
        bg = const Color(0xFF000000);
        low = const Color(0xFF0C0C0E);
        mid = const Color(0xFF16161A);
        high = const Color(0xFF202026);
        navBg = const Color(0xFF08080A);
        final base = ColorScheme.fromSeed(
          seedColor: dynamicSeed ?? const Color(0xFFD3869B),
          brightness: Brightness.dark,
        );
        scheme = base.copyWith(
          surface: bg,
          surfaceContainerLowest: bg,
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
          surfaceContainerHighest: const Color(0xFF2A2A32),
        );
      case AppThemePreset.gruvbox:
        bg = gruvBg0H;
        low = gruvBg0;
        mid = gruvBg1;
        high = gruvBg2;
        navBg = const Color(0xFF1A1C1D);
        final base = ColorScheme.fromSeed(
          seedColor: gruvPurple,
          brightness: Brightness.dark,
        );
        scheme = base.copyWith(
          primary: gruvPurple,
          secondary: gruvBlue,
          surface: bg,
          onSurface: gruvFg,
          surfaceContainerLowest: gruvBg0H,
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
          surfaceContainerHighest: const Color(0xFF665C54),
        );
      case AppThemePreset.gruvboxLight:
        bg = gruvLightBg0H;
        low = gruvLightBg0;
        mid = gruvLightBg1;
        high = gruvLightBg2;
        navBg = gruvLightBg0;
        final base = ColorScheme.fromSeed(
          seedColor: gruvLightPurple,
          brightness: Brightness.light,
        );
        scheme = base.copyWith(
          primary: gruvLightPurple,
          secondary: gruvLightBlue,
          surface: bg,
          onSurface: gruvLightFg,
          surfaceContainerLowest: gruvLightBg0H,
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
          surfaceContainerHighest: const Color(0xFFBDAE93),
        );
      case AppThemePreset.materialYouLight:
        final base = ColorScheme.fromSeed(
          seedColor: dynamicSeed ?? const Color(0xFF8F3F71),
          brightness: Brightness.light,
        );
        bg = base.surface;
        low = base.surfaceContainerLow;
        mid = base.surfaceContainer;
        high = base.surfaceContainerHigh;
        navBg = base.surfaceContainerLow;
        scheme = base;
      case AppThemePreset.materialYou:
        bg = bgBase;
        low = surfaceDark;
        mid = surfaceElevated;
        high = const Color(0xFF252530);
        navBg = const Color(0xFF101015);
        final base = ColorScheme.fromSeed(
          seedColor: dynamicSeed ?? const Color(0xFFD3869B),
          brightness: Brightness.dark,
        );
        scheme = base.copyWith(
          surface: bg,
          surfaceContainerLowest: const Color(0xFF060608),
          surfaceContainerLow: low,
          surfaceContainer: mid,
          surfaceContainerHigh: high,
          surfaceContainerHighest: const Color(0xFF2F2F3D),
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
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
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
