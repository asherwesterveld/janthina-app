import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgBase = Color(0xFF09090C);
  static const Color surfaceDark = Color(0xFF131318);
  static const Color surfaceElevated = Color(0xFF1D1D25);

  static ThemeData buildDarkTheme(Color? dynamicSeed) {
    final baseScheme = ColorScheme.fromSeed(
      seedColor: dynamicSeed ?? const Color(0xFF8B5CF6),
      brightness: Brightness.dark,
    );

    final scheme = baseScheme.copyWith(
      surface: bgBase,
      surfaceContainerLowest: const Color(0xFF060608),
      surfaceContainerLow: surfaceDark,
      surfaceContainer: surfaceElevated,
      surfaceContainerHigh: const Color(0xFF252530),
      surfaceContainerHighest: const Color(0xFF2F2F3D),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: bgBase,
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF101015),
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer.withValues(alpha: 0.45),
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: scheme.primary,
        labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceElevated,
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
