import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('AppSettings Sprint 6 fields', () {
    test('round-trips kidsSpeedDialQuota and Christmas window', () {
      const s = AppSettings(
        kidsSpeedDialQuota: 3,
        christmasStartDay: 15,
        christmasEndMonth: 1,
        christmasEndDay: 6,
      );
      final json = s.toJson();
      final decoded = AppSettings.fromJson(json);
      expect(decoded.kidsSpeedDialQuota, 3);
      expect(decoded.christmasWindowParam, '1115-0106');
      expect(decoded.isChristmasWindowActive(DateTime(2026, 12, 31)), isTrue);
      expect(decoded.isChristmasWindowActive(DateTime(2027, 1, 3)), isTrue);
      expect(decoded.isChristmasWindowActive(DateTime(2027, 2)), isFalse);
    });
  });

  group('SpeedDialResponse offline filter', () {
    test('hides mixes with fewer than 5 downloaded tracks', () {
      const resp = SpeedDialResponse(
        tiles: [
          SpeedDialTile(
            id: 'mix_small',
            tileType: 'mix',
            title: 'Small Mix',
            subtitle: '',
            trackIds: ['1', '2', '3', '4'],
          ),
          SpeedDialTile(
            id: 'mix_ok',
            tileType: 'mix',
            title: 'OK Mix',
            subtitle: '',
            trackIds: ['1', '2', '3', '4', '5', '6'],
          ),
          SpeedDialTile(
            id: 'song_ok',
            tileType: 'song',
            title: 'Downloaded Song',
            subtitle: '',
            trackIds: ['1'],
          ),
        ],
      );

      final filtered = resp.filterForOffline({'1', '2', '3', '4', '5'});
      expect(filtered.map((t) => t.id).toList(), ['mix_ok', 'song_ok']);
    });
  });

  group('MixDebugReport JSON parsing', () {
    test('parses Funnel, IncludedTracks, and DroppedCandidates', () {
      final report = MixDebugReport.fromJson({
        'recipe': 'Chill',
        'lane': 'adult',
        'activeTags': ['adult'],
        'audioMuseQuery': 'chill calm music',
        'generationTimeMs': 42,
        'fetchedCount': 200,
        'filteredCount': 80,
        'selectedCount': 25,
        'includedTracks': [
          {
            'itemId': 'abc',
            'title': 'Track A',
            'artist': 'Artist A',
            'score': 0.87,
            'clapSim': 0.9,
            'affinity': 0.8,
            'recency': 0.5,
            'context': 0.2,
            'slice': 'Core 85%',
          },
        ],
        'droppedCandidates': [
          {
            'itemId': 'xyz',
            'title': 'Jingle Bells',
            'artist': 'Holiday Band',
            'reason': 'Tag: christmas (out of window)',
          },
        ],
      });

      expect(report.recipe, 'Chill');
      expect(report.fetchedCount, 200);
      expect(report.selectedCount, 25);
      expect(report.includedTracks.single.title, 'Track A');
      expect(
        report.droppedCandidates.single.reason,
        'Tag: christmas (out of window)',
      );
    });
  });

  group('AppStorage telemetry queue', () {
    test('queues, loads, and clears telemetry events', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);

      expect(storage.loadPendingTelemetryEvents(), isEmpty);

      await storage.queueTelemetryEvent(
        eventType: 'early_skip',
        itemId: 'track_1',
        payloadJson: '{"elapsedSeconds":12,"durationSeconds":200}',
      );
      await storage.queueTelemetryEvent(
        eventType: 'speed_dial_impression',
        itemId: 'mix_supermix',
      );

      final pending = storage.loadPendingTelemetryEvents();
      expect(pending, hasLength(2));
      expect(pending[0]['eventType'], 'early_skip');
      expect(pending[0]['itemId'], 'track_1');
      expect(pending[1]['eventType'], 'speed_dial_impression');

      await storage.clearPendingTelemetryEvents();
      expect(storage.loadPendingTelemetryEvents(), isEmpty);
    });
  });
}
