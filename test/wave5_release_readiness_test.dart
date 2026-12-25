import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/utils/url_utils.dart';

void main() {
  group('isSafeHttpUrl', () {
    test('accepts valid http and https URLs', () {
      expect(isSafeHttpUrl('https://janthina.app'), isTrue);
      expect(
        isSafeHttpUrl('https://janthina.app/plugin-manifest.json'),
        isTrue,
      );
      expect(isSafeHttpUrl('http://192.168.1.5:8096/feed.xml'), isTrue);
      expect(isSafeHttpUrl('  https://example.com/rss  '), isTrue);
    });

    test('rejects unsafe, empty, or malformed URLs', () {
      expect(isSafeHttpUrl(''), isFalse);
      expect(isSafeHttpUrl('   '), isFalse);
      expect(isSafeHttpUrl('javascript:alert(1)'), isFalse);
      expect(isSafeHttpUrl('file:///etc/passwd'), isFalse);
      expect(isSafeHttpUrl('intent://scan/#Intent;end'), isFalse);
      expect(isSafeHttpUrl('https://'), isFalse);
      expect(isSafeHttpUrl('not a url'), isFalse);
    });
  });

  group('AppSettings Wave 5 media & privacy toggles', () {
    test('round-trips media and privacy fields via toJson/fromJson', () {
      const settings = AppSettings(
        showMusic: false,
        showPodcasts: false,
        enableExternalLyrics: false,
        enableExternalDiscovery: false,
      );
      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.showMusic, isFalse);
      expect(restored.showAudiobooks, isTrue);
      expect(restored.showPodcasts, isFalse);
      expect(restored.enableExternalLyrics, isFalse);
      expect(restored.enableExternalDiscovery, isFalse);
      expect(restored, settings);
    });

    test('mergeSyncedJson keeps Appearance device-local', () {
      const local = AppSettings(
        themeMode: AppThemeMode.light,
        liquidGlassUi: true,
      );
      final synced = local.toSyncedJson();
      expect(synced.containsKey('themeMode'), isFalse);
      expect(synced.containsKey('useMaterialYou'), isFalse);
      expect(synced.containsKey('liquidGlassUi'), isFalse);

      final merged = local.mergeSyncedJson({
        'themeMode': 'dark',
        'useMaterialYou': true,
        'liquidGlassUi': false,
        'showAudiobooks': false,
        'enableExternalLyrics': false,
      });
      expect(merged.themeMode, AppThemeMode.light);
      expect(merged.useMaterialYou, isFalse);
      expect(merged.liquidGlassUi, isTrue);
      expect(merged.showAudiobooks, isFalse);
      expect(merged.enableExternalLyrics, isFalse);
    });

    test('mergeSyncedJson refuses to disable all three media types', () {
      const local = AppSettings(showAudiobooks: false);
      final merged = local.mergeSyncedJson({
        'showMusic': false,
        'showAudiobooks': false,
        'showPodcasts': false,
      });
      expect(merged.showMusic, isTrue);
      expect(merged.showAudiobooks, isFalse);
      expect(merged.showPodcasts, isTrue);
    });
  });
}
