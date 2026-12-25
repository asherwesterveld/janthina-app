import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/ui/theme/app_theme.dart';

void main() {
  test('formatDuration formats minutes and hours cleanly', () {
    expect(formatDuration(const Duration(seconds: 65)), '1:05');
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 9)),
      '1:02:09',
    );
  });

  test('MediaKind identifies long-form media', () {
    expect(MediaKind.music.isLongForm, isFalse);
    expect(MediaKind.audiobook.isLongForm, isTrue);
    expect(MediaKind.podcast.isLongForm, isTrue);
  });
}
