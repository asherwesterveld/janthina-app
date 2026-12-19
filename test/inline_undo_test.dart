import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/ui/widgets/inline_undo_row.dart';

void main() {
  group('LibraryDb whole-item bookmarks', () {
    late AppDatabase rawDb;
    late LibraryDb db;

    setUp(() {
      rawDb = AppDatabase(NativeDatabase.memory());
      db = LibraryDb.forTesting(rawDb);
    });

    tearDown(() async {
      await rawDb.close();
    });

    test('toggleWholeItemBookmark creates and removes whole-item sentinel', () async {
      expect(await db.hasWholeItemBookmark('book_1'), isFalse);

      final added = await db.toggleWholeItemBookmark('book_1');
      expect(added, isTrue);
      expect(await db.hasWholeItemBookmark('book_1'), isTrue);

      final all = await db.getAllBookmarks();
      expect(all, hasLength(1));
      expect(all.first.positionMs, LibraryDb.wholeItemPositionMs);

      final removed = await db.toggleWholeItemBookmark('book_1');
      expect(removed, isFalse);
      expect(await db.hasWholeItemBookmark('book_1'), isFalse);
    });
  });

  group('SwipeWithInlineUndo', () {
    testWidgets('left swipe shows UNDO and auto-commits after 5 seconds', (
      tester,
    ) async {
      var committed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SwipeWithInlineUndo(
                  key: const ValueKey('item_1'),
                  undoLabel: 'Removed item',
                  onCommit: () => committed++,
                  child: const SizedBox(
                    height: 56,
                    child: Center(child: Text('Row 1')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Row 1'), const Offset(-450, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.text('UNDO'), findsOneWidget);
      expect(committed, 0);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(committed, 1);
    });

    testWidgets('tapping UNDO cancels pending commit and restores row', (
      tester,
    ) async {
      var committed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SwipeWithInlineUndo(
                  key: const ValueKey('item_2'),
                  undoLabel: 'Removed item',
                  onCommit: () => committed++,
                  child: const SizedBox(
                    height: 56,
                    child: Center(child: Text('Row 2')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Row 2'), const Offset(-450, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.text('UNDO'));
      await tester.pumpAndSettle();

      expect(find.text('Row 2'), findsOneWidget);
      await tester.pump(const Duration(seconds: 6));
      expect(committed, 0);
    });

    testWidgets('disposing during active 5s timer commits immediately', (
      tester,
    ) async {
      var committed = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                SwipeWithInlineUndo(
                  key: const ValueKey('item_3'),
                  undoLabel: 'Removed item',
                  onCommit: () => committed++,
                  child: const SizedBox(
                    height: 56,
                    child: Center(child: Text('Row 3')),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      await tester.drag(find.text('Row 3'), const Offset(-450, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(committed, 0);

      // Navigate away / unmount widget before 5 seconds elapse.
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      expect(committed, 1);
    });
  });
}
