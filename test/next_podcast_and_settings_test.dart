import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';

AudioTrack _ep({
  required String id,
  required String show,
  required int day,
  String? title,
}) {
  return AudioTrack(
    id: id,
    title: title ?? 'Ep $id',
    artist: show,
    album: show,
    kind: MediaKind.podcast,
    source: MediaSource.podcast,
    publishedAt: DateTime.utc(2026, 1, day),
  );
}

void main() {
  group('selectNextPodcastEpisode', () {
    test(
      'picks next chronological episode from same show (17 -> 18, not 25)',
      () {
        final completed = _ep(id: '17', show: 'Show A', day: 17);
        final inbox = [
          _ep(id: '25', show: 'Show A', day: 25),
          _ep(id: '18', show: 'Show A', day: 18),
          _ep(id: '19', show: 'Show A', day: 19),
          _ep(id: '1', show: 'Show B', day: 1),
        ];
        final next = selectNextPodcastEpisode(
          completed: completed,
          inboxEpisodes: inbox,
          isPlayed: (_) => false,
        );
        expect(next?.id, '18');
      },
    );

    test(
      'skips missing episode and picks next available in inbox (17 -> 19)',
      () {
        final completed = _ep(id: '17', show: 'Show A', day: 17);
        final inbox = [
          _ep(id: '25', show: 'Show A', day: 25),
          _ep(id: '19', show: 'Show A', day: 19),
          _ep(id: '5', show: 'Show A', day: 5),
        ];
        final next = selectNextPodcastEpisode(
          completed: completed,
          inboxEpisodes: inbox,
          isPlayed: (_) => false,
        );
        expect(next?.id, '19');
      },
    );

    test(
      'wraps to oldest inbox episode from same show when no newer exists',
      () {
        final completed = _ep(id: '25', show: 'Show A', day: 25);
        final inbox = [
          _ep(id: '12', show: 'Show A', day: 12),
          _ep(id: '4', show: 'Show A', day: 4),
          _ep(id: '1', show: 'Show B', day: 1),
        ];
        final next = selectNextPodcastEpisode(
          completed: completed,
          inboxEpisodes: inbox,
          isPlayed: (_) => false,
        );
        expect(next?.id, '4');
      },
    );

    test(
      'falls back to oldest episode in overall inbox when show has none left',
      () {
        final completed = _ep(id: '25', show: 'Show A', day: 25);
        final inbox = [
          _ep(id: '20', show: 'Show B', day: 20),
          _ep(id: '3', show: 'Show C', day: 3),
          _ep(id: '9', show: 'Show B', day: 9),
        ];
        final next = selectNextPodcastEpisode(
          completed: completed,
          inboxEpisodes: inbox,
          isPlayed: (_) => false,
        );
        expect(next?.id, '3');
      },
    );

    test('excludes played episodes and returns null when inbox is empty', () {
      final completed = _ep(id: '17', show: 'Show A', day: 17);
      final inbox = [_ep(id: '18', show: 'Show A', day: 18)];
      final next = selectNextPodcastEpisode(
        completed: completed,
        inboxEpisodes: inbox,
        isPlayed: (id) => id == '18',
      );
      expect(next, isNull);
    });
  });

  group('AppSettings.autoDownloadPodcastInbox', () {
    test('defaults to true and round-trips through JSON', () {
      const defaults = AppSettings();
      expect(defaults.autoDownloadPodcastInbox, isTrue);

      final disabled = defaults.copyWith(autoDownloadPodcastInbox: false);
      expect(disabled.autoDownloadPodcastInbox, isFalse);

      final json = disabled.toJson();
      expect(json['autoDownloadPodcastInbox'], isFalse);

      final restored = AppSettings.fromJson(json);
      expect(restored.autoDownloadPodcastInbox, isFalse);
      expect(restored, equals(disabled));
    });
  });
}
