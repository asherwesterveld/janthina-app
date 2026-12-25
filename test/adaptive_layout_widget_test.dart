import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/ui/theme/adaptive_layout.dart';
import 'package:janthina/ui/theme/app_theme.dart';

void main() {
  test('AppTheme.buildTheme builds Janthina brand & Material You themes', () {
    final brandDark = AppTheme.buildTheme(null);
    final brandLight = AppTheme.buildTheme(null, brightness: Brightness.light);
    expect(brandDark.brightness, Brightness.dark);
    expect(brandDark.colorScheme.primary, AppTheme.brandVioletDark);
    expect(brandDark.colorScheme.secondary, AppTheme.brandBlueDark);
    expect(brandLight.brightness, Brightness.light);
    expect(brandLight.colorScheme.primary, AppTheme.brandVioletLight);
    expect(brandLight.colorScheme.secondary, AppTheme.brandBlueLight);

    const seed = Color(0xFF2E7D32);
    final myDark = AppTheme.buildTheme(seed, useMaterialYou: true);
    final myLight = AppTheme.buildTheme(
      seed,
      brightness: Brightness.light,
      useMaterialYou: true,
    );
    expect(myDark.brightness, Brightness.dark);
    expect(myLight.brightness, Brightness.light);
  });

  test('AdaptiveLayout aligns tablet shelf and Speed Dial tile sizes', () {
    const cases = [
      (size: Size(390, 844), tablet: false),
      (size: Size(844, 390), tablet: false),
      (size: Size(820, 1180), tablet: true),
      (size: Size(1180, 820), tablet: true),
    ];

    for (final c in cases) {
      final layout = AdaptiveLayout(c.size);
      final contentW =
          c.size.width - (layout.isLandscape ? layout.railWidth : 0);
      final shelfW = AdaptiveLayout.shelfItemWidth(contentW);
      final sd = AdaptiveLayout.speedDialLayout(contentW, layout);
      expect(shelfW, greaterThan(0));
      if (c.tablet) {
        expect(sd.tileSize, closeTo(shelfW, 0.01));
      }
    }
  });

  test(
    'AppSettings synced JSON contract includes core recommendation keys',
    () {
      const settings = AppSettings(
        useMaterialYou: true,
        themeMode: AppThemeMode.dark,
        liquidGlassUi: true,
        autoRewindSeconds: 10,
        autoDeletePlayedPodcasts: false,
        kidsSpeedDialQuota: 3,
        christmasStartDay: 15,
        christmasEndMonth: 1,
        christmasEndDay: 6,
        showAudiobooks: false,
        enableExternalLyrics: false,
        enableExternalDiscovery: false,
      );
      final payload = settings.toSyncedJson();
      expect(
        payload.keys,
        containsAll([
          'autoRewindSeconds',
          'autoDeletePlayedPodcasts',
          'kidsSpeedDialQuota',
          'christmasStartMonth',
          'christmasStartDay',
          'christmasEndMonth',
          'christmasEndDay',
          'showMusic',
          'showAudiobooks',
          'showPodcasts',
          'enableExternalLyrics',
          'enableExternalDiscovery',
        ]),
      );
      expect(payload.containsKey('themeMode'), isFalse);
      expect(payload.containsKey('useMaterialYou'), isFalse);
      expect(payload.containsKey('liquidGlassUi'), isFalse);
      final merged = const AppSettings().mergeSyncedJson(payload);
      expect(merged.useMaterialYou, isFalse);
      expect(merged.themeMode, AppThemeMode.system);
      expect(merged.liquidGlassUi, isFalse);
      expect(merged.kidsSpeedDialQuota, 3);
      expect(merged.showAudiobooks, isFalse);
      expect(merged.enableExternalLyrics, isFalse);
      expect(merged.enableExternalDiscovery, isFalse);
    },
  );
}
