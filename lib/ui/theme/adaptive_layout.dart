import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Shared maximum width for modal bottom sheets on tablets & landscape screens.
const BoxConstraints kModalSheetConstraints = BoxConstraints(maxWidth: 440);

/// Returns [kModalSheetConstraints] on landscape or wide portrait layouts,
/// and `null` on phone portrait so sheets stay full-width.
BoxConstraints? modalSheetConstraints(BuildContext context) {
  final layout = AdaptiveLayout.of(context);
  return (layout.isLandscape || layout.isWidePortrait)
      ? kModalSheetConstraints
      : null;
}

/// Responsive layout classification driven by window dimensions (never device type)
/// so split-screen, foldables, and phone/tablet rotations adapt smoothly.
class AdaptiveLayout {
  const AdaptiveLayout(this.size);

  factory AdaptiveLayout.of(BuildContext context) {
    return AdaptiveLayout(MediaQuery.sizeOf(context));
  }

  final Size size;

  bool get isLandscape => size.width > size.height;
  bool get isShortLandscape => isLandscape && size.height < 500;
  bool get isWidePortrait => !isLandscape && size.width >= 600;
  bool get isTabletLandscape => isLandscape && size.height >= 500;
  bool get isTablet => isWidePortrait || isTabletLandscape;

  /// Width of the right-side compact NavigationRail in landscape.
  double get railWidth => isShortLandscape ? 64.0 : 76.0;

  /// Mini-player height (slimmer in short phone landscape).
  double get miniPlayerHeight => isShortLandscape ? 56.0 : 68.0;

  /// Clamped horizontal carousel item width computed from available container width.
  /// Matches [speedDialLayout] tile sizes on tablet widths so every Home shelf aligns.
  static double shelfItemWidth(
    double maxWidth, {
    bool isBook = false,
    double horizontalPadding = 32,
    double spacing = 20,
  }) {
    if (maxWidth >= 900) {
      return ((maxWidth - 32 - 40) / 6).clamp(110.0, 160.0);
    }
    if (maxWidth >= 600) {
      return ((maxWidth - 32 - 32) / 5).clamp(110.0, 160.0);
    }
    final raw = (maxWidth - horizontalPadding - spacing) / 3.05;
    return raw.clamp(110.0, 148.0);
  }

  /// Responsive Speed Dial / For You grid layout.
  static ({int columns, int rows, double tileSize, bool singleRowScroll})
      speedDialLayout(
    double maxWidth,
    AdaptiveLayout layout, {
    double gap = 8,
    double horizontalPadding = 32,
  }) {
    if (layout.isShortLandscape) {
      return (columns: 0, rows: 1, tileSize: 112.0, singleRowScroll: true);
    }
    final inner = math.max(120.0, maxWidth - horizontalPadding);
    if (layout.isTabletLandscape || maxWidth >= 900) {
      final raw = (inner - gap * 5) / 6;
      return (
        columns: 6,
        rows: 2,
        tileSize: raw.clamp(110.0, 160.0),
        singleRowScroll: false,
      );
    }
    if (layout.isWidePortrait || maxWidth >= 600) {
      final raw = (inner - gap * 4) / 5;
      return (
        columns: 5,
        rows: 2,
        tileSize: raw.clamp(110.0, 160.0),
        singleRowScroll: false,
      );
    }
    final raw = (inner - gap * 2) / 3;
    return (
      columns: 3,
      rows: 3,
      tileSize: raw.clamp(72.0, 180.0),
      singleRowScroll: false,
    );
  }

  /// Responsive Library / Requests grid metrics with explicit `mainAxisExtent`
  /// so 2-line titles + subtitles never overflow on any screen size.
  static ({int crossAxisCount, double tileWidth, double mainAxisExtent})
      libraryGridMetrics(
    double maxWidth, {
    double spacing = 12,
    bool bookAspect = false,
    double textAllowance = 68,
  }) {
    final safeWidth = math.max(180.0, maxWidth);
    final cols = ((safeWidth + spacing) / (180 + spacing)).ceil().clamp(3, 6);
    final tileWidth = (safeWidth - spacing * (cols - 1)) / cols;
    final tileHeight = bookAspect ? tileWidth * 1.5 : tileWidth;
    return (
      crossAxisCount: cols,
      tileWidth: tileWidth,
      mainAxisExtent: tileHeight + textAllowance,
    );
  }
}
