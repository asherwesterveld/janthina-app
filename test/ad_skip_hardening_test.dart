import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/ad_skip_service.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

void main() {
  group('AdSkipService hardening', () {
    test(
      'fingerprintSimilarity rejects flat envelopes and matches modulated ones',
      () {
        final flatA = List<double>.filled(32, 0.18);
        final flatB = List<double>.filled(32, 0.18);
        expect(AdSkipService.fingerprintSimilarity(flatA, flatB), 0.0);

        final sigA = List<double>.generate(32, (i) => i.isEven ? 0.25 : 0.08);
        final sigB = List<double>.generate(32, (i) => i.isEven ? 0.24 : 0.09);
        final sigInverted = List<double>.generate(
          32,
          (i) => i.isEven ? 0.08 : 0.25,
        );
        expect(
          AdSkipService.fingerprintSimilarity(sigA, sigB),
          greaterThan(0.95),
        );
        expect(
          AdSkipService.fingerprintSimilarity(sigA, sigInverted),
          lessThan(-0.95),
        );
      },
    );

    test('shouldAutoSkipSegment gates low-confidence heuristic hits to manual pill', () {
      expect(
        AdSkipService.shouldAutoSkipSegment(
          source: 'heuristic',
          confidence: 0.65,
        ),
        isFalse,
      );
      expect(
        AdSkipService.shouldAutoSkipSegment(source: 'gemini', confidence: 0.85),
        isTrue,
      );
      expect(
        AdSkipService.shouldAutoSkipSegment(
          source: 'fingerprint',
          confidence: 0.82,
        ),
        isTrue,
      );
      expect(
        AdSkipService.shouldAutoSkipSegment(
          source: 'transcript_gap',
          confidence: 0.80,
        ),
        isTrue,
      );
      expect(
        AdSkipService.shouldAutoSkipSegment(
          source: 'user_marked',
          confidence: 1.0,
        ),
        isTrue,
      );
    });

    test(
      'filterOverlappingProtectedRanges drops undone/confirmed overlaps only',
      () {
        const candidates = [
          AdRange(startMs: 10000, endMs: 40000),
          AdRange(startMs: 60000, endMs: 90000),
          AdRange(startMs: 120000, endMs: 150000),
        ];
        final existing = [
          (startMs: 25000, endMs: 50000, status: 'undone'),
          (startMs: 130000, endMs: 140000, status: 'confirmed'),
          (startMs: 70000, endMs: 80000, status: 'active'),
        ];
        final filtered = AdSkipService.filterOverlappingProtectedRanges(
          candidates,
          existing,
        );
        expect(filtered.length, 1);
        expect(filtered.first.startMs, 60000);
        expect(filtered.first.endMs, 90000);
      },
    );

    test('buildFewShotPrompt caps confirmed to 3 and false positives to 2', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      PodcastAdExample mkEx(int i, {required bool isAd}) => PodcastAdExample(
        id: 'ex-$i-$isAd',
        feedUrl: 'https://example.com/feed.xml',
        episodeId: 'ep1',
        isAd: isAd,
        snippet: 'Example $i ' * 30,
        startMs: i * 1000,
        endMs: i * 1000 + 30000,
        createdAt: now,
      );
      final prompt = AdSkipService.buildFewShotPrompt(
        cues: const [
          TranscriptCue(
            startTime: Duration(seconds: 5),
            text: 'Welcome to the show',
          ),
        ],
        confirmedExamples: [for (var i = 0; i < 6; i++) mkEx(i, isAd: true)],
        falsePositiveExamples: [
          for (var i = 0; i < 5; i++) mkEx(i, isAd: false),
        ],
      );
      expect('- AD:'.allMatches(prompt).length, 3);
      expect('- NOT_AD:'.allMatches(prompt).length, 2);
    });

    test('recordUndoSkip deletes the offending fingerprint from DB', () async {
      final appDb = AppDatabase(NativeDatabase.memory());
      addTearDown(appDb.close);
      final db = LibraryDb.forTesting(appDb);
      final svc = AdSkipService(libraryDb: db);
      const episode = AudioTrack(
        id: 'ep-1',
        title: 'Episode 1',
        artist: 'My Show',
        albumId: 'https://example.com/feed.xml',
        kind: MediaKind.podcast,
        source: MediaSource.podcast,
        duration: Duration(minutes: 30),
      );
      await db.upsertAdFingerprint(
        id: 'bad-fp-1',
        feedUrl: 'https://example.com/feed.xml',
        episodeId: 'ep-0',
        label: 'ad segment',
        durationMs: 30000,
        signatureJson: '[0.1,0.2,0.3]',
      );
      await db.upsertAdSegments([
        PodcastAdSegmentsCompanion.insert(
          id: 'ep-1:60000-90000',
          episodeId: 'ep-1',
          feedUrl: 'https://example.com/feed.xml',
          startMs: 60000,
          endMs: 90000,
          source: 'fingerprint',
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ]);
      expect(await db.getAllAdFingerprints(), hasLength(1));

      await svc.recordUndoSkip(
        segmentId: 'ep-1:60000-90000',
        episode: episode,
        startMs: 60000,
        endMs: 90000,
        snippet: 'Matched known ad segment [fp:bad-fp-1]',
      );

      expect(await db.getAllAdFingerprints(), isEmpty);
      final segs = await db.getAdSegments('ep-1');
      expect(segs.single.status, 'undone');
    });

    test(
      'buildFewShotPrompt covers intros, self-promos, and strict endMs boundary',
      () {
        final prompt = AdSkipService.buildFewShotPrompt(
          cues: const [
            TranscriptCue(
              startTime: Duration.zero,
              text: 'Coming up on today’s show...',
            ),
          ],
          confirmedExamples: const [],
          falsePositiveExamples: const [],
        );
        expect(prompt, contains('self-promotions'));
        expect(prompt, contains('cold-open clip teasers'));
        expect(prompt, contains('BOUNDARY RULE: endMs MUST'));
      },
    );

    test('markAsAd merges adjacent user_marked segments within 5s', () async {
      final appDb = AppDatabase(NativeDatabase.memory());
      addTearDown(appDb.close);
      final db = LibraryDb.forTesting(appDb);
      final svc = AdSkipService(libraryDb: db);
      const episode = AudioTrack(
        id: 'ep-merge',
        title: 'Episode Merge',
        artist: 'My Show',
        albumId: 'https://example.com/feed.xml',
        kind: MediaKind.podcast,
        source: MediaSource.podcast,
        duration: Duration(minutes: 30),
      );

      await svc.markAsAd(
        episode: episode,
        startMs: 871000, // 14:31
        endMs: 900000, // 15:00
        snippet: 'My new book',
      );
      await svc.markAsAd(
        episode: episode,
        startMs: 900000, // 15:00
        endMs: 930000, // 15:30
        snippet: 'Pre-order now',
      );

      final segs = await db.getAdSegments('ep-merge');
      final confirmed = segs.where((s) => s.status == 'confirmed').toList();
      expect(confirmed, hasLength(1));
      expect(confirmed.single.startMs, 871000);
      expect(confirmed.single.endMs, 930000);
    });
  });
}
