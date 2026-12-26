import 'package:flutter/material.dart';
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

  test('formatHumanDuration formats readable durations', () {
    expect(formatHumanDuration(Duration.zero), '');
    expect(formatHumanDuration(const Duration(seconds: 42)), '42 sec');
    expect(formatHumanDuration(const Duration(minutes: 15)), '15 min');
    expect(formatHumanDuration(const Duration(hours: 2)), '2 hr');
    expect(
      formatHumanDuration(const Duration(hours: 1, minutes: 25)),
      '1 hr 25 min',
    );
  });

  test('AppTheme uses PredictiveBackPageTransitionsBuilder on Android', () {
    final dark = AppTheme.buildTheme(null);
    expect(
      dark.pageTransitionsTheme.builders[TargetPlatform.android],
      isA<PredictiveBackPageTransitionsBuilder>(),
    );
    expect(AppTheme.progressOverlayColor(dark.colorScheme), isA<Color>());
  });

  test('MediaKind identifies long-form media', () {
    expect(MediaKind.music.isLongForm, isFalse);
    expect(MediaKind.audiobook.isLongForm, isTrue);
    expect(MediaKind.podcast.isLongForm, isTrue);
  });
}
