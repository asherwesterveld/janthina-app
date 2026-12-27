import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

void main() {
  group('Listening features helpers', () {
    test(
      'effectiveRemainingDuration scales remaining time by playback speed',
      () {
        expect(
          effectiveRemainingDuration(
            const Duration(minutes: 10),
            const Duration(minutes: 70),
            1.0,
          ),
          const Duration(minutes: 60),
        );
        expect(
          effectiveRemainingDuration(
            const Duration(minutes: 10),
            const Duration(minutes: 70),
            1.5,
          ),
          const Duration(minutes: 40),
        );
        expect(
          effectiveRemainingDuration(
            const Duration(minutes: 10),
            const Duration(minutes: 70),
            2.0,
          ),
          const Duration(minutes: 30),
        );
        expect(
          effectiveRemainingDuration(
            const Duration(minutes: 80),
            const Duration(minutes: 70),
            1.5,
          ),
          Duration.zero,
        );
      },
    );

    test('updateBookmarkNote persists edited label in Drift', () async {
      final appDb = AppDatabase(NativeDatabase.memory());
      addTearDown(appDb.close);
      final db = LibraryDb.forTesting(appDb);

      await db.saveBookmark(
        id: 'bm-1',
        trackId: 'book-1',
        position: const Duration(minutes: 42, seconds: 18),
        note: 'Bookmark at 42:18',
      );
      await db.updateBookmarkNote('bm-1', 'Recipe section');

      final marks = await db.getBookmarks('book-1');
      expect(marks.single['note'], 'Recipe section');
      expect(
        marks.single['positionMs'],
        const Duration(minutes: 42, seconds: 18).inMilliseconds,
      );
    });
  });
}
