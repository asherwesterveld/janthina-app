import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/podcasts/ad_skip_service.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

void main() {
  group('AdSkipService pure helpers', () {
    test('cosineSimilarity handles identical, orthogonal, and empty vectors', () {
      expect(AdSkipService.cosineSimilarity([1, 2, 3], [1, 2, 3]), closeTo(1.0, 1e-6));
      expect(AdSkipService.cosineSimilarity([1, 0, 0], [0, 1, 0]), closeTo(0.0, 1e-6));
      expect(AdSkipService.cosineSimilarity([], []), 0.0);
      expect(AdSkipService.cosineSimilarity([0, 0], [1, 1]), 0.0);
    });

    test('parseGeminiAdJson parses clean and markdown-fenced JSON and drops short spans', () {
      const raw = '''
```json
[
  {"startMs": 12000, "endMs": 55000, "snippet": "Brought to you by Squarespace"},
  {"startMs": 90000, "endMs": 98000, "snippet": "8s boost false positive"},
  {"startMs": 180000, "endMs": 240000, "snippet": "Use code TEST"}
]
```
''';
      final parsed = AdSkipService.parseGeminiAdJson(raw, maxDurationMs: 300000);
      expect(parsed.length, 2);
      expect(parsed[0].startMs, 12000);
      expect(parsed[0].endMs, 55000);
      expect(parsed[0].source, 'gemini_nano');
      expect(parsed[1].startMs, 180000);
      expect(parsed[1].endMs, 240000);
    });

    test('parseGeminiAdJson returns empty on malformed output', () {
      expect(AdSkipService.parseGeminiAdJson('no json here', maxDurationMs: 60000), isEmpty);
      expect(AdSkipService.parseGeminiAdJson('[invalid]', maxDurationMs: 60000), isEmpty);
    });

    test('mergeAdRanges merges overlapping and nearby ranges', () {
      final merged = AdSkipService.mergeAdRanges(const [
        AdRange(startMs: 10000, endMs: 30000, snippet: 'A', confidence: 0.7),
        AdRange(startMs: 33000, endMs: 60000, snippet: 'B', confidence: 0.9),
        AdRange(startMs: 120000, endMs: 150000, snippet: 'C', confidence: 0.8),
      ]);
      expect(merged.length, 2);
      expect(merged[0].startMs, 10000);
      expect(merged[0].endMs, 60000);
      expect(merged[0].confidence, 0.9);
      expect(merged[1].startMs, 120000);
    });

    test('detectHeuristicAdRanges catches sponsor phrases in transcript cues', () {
      const cues = [
        TranscriptCue(
          startTime: Duration(seconds: 5),
          text: 'Welcome back to the show everyone.',
        ),
        TranscriptCue(
          startTime: Duration(seconds: 60),
          text: 'This episode is brought to you by NordVPN, use code JANTHINA.',
        ),
      ];
      final hits = AdSkipService.detectHeuristicAdRanges(cues);
      expect(hits.length, 1);
      expect(hits.first.startMs, 60000);
      expect(hits.first.source, 'heuristic');
    });

    test('buildFewShotPrompt includes confirmed and false-positive examples', () {
      final prompt = AdSkipService.buildFewShotPrompt(
        cues: const [
          TranscriptCue(
            startTime: Duration.zero,
            text: 'Hello listeners',
          ),
        ],
        confirmedExamples: const [
          PodcastAdExample(
            id: '1',
            feedUrl: 'https://example.com/feed',
            episodeId: 'ep1',
            isAd: true,
            snippet: 'Sponsored by Acme',
            startMs: 10000,
            endMs: 40000,
            createdAt: 0,
          ),
        ],
        falsePositiveExamples: const [
          PodcastAdExample(
            id: '2',
            feedUrl: 'https://example.com/feed',
            episodeId: 'ep1',
            isAd: false,
            snippet: 'Host joking about coffee',
            startMs: 60000,
            endMs: 80000,
            createdAt: 0,
          ),
        ],
      );
      expect(prompt, contains('AD: "Sponsored by Acme"'));
      expect(prompt, contains('NOT_AD: "Host joking about coffee"'));
      expect(prompt, contains('[0] Hello listeners'));
    });

    test('extractSponsorsFromShowNotes parses LINUX Unplugged sponsor block and stops at Links', () {
      const notes = '''
We get together to remember some of our favorite moments over the years.

Sponsored By:
• Managed Nebula (https://defined.net/unplugged) : Meet Managed Nebula.
• Quince (https://www.quince.com) : Quality essentials, use code linuxunplugged.

Links:
• LinuxFest Northwest 2027 (https://linuxfestnorthwest.org)
Support LINUX Unplugged (https://jupitersignal.memberful.com/checkout)
''';
      final sponsors = AdSkipService.extractSponsorsFromShowNotes(notes);
      expect(sponsors, equals(['Managed Nebula', 'Quince']));
    });

    test('detectTranscriptGapAds catches spoken DAI gaps and ignores silence', () {
      const cues = [
        TranscriptCue(startTime: Duration(seconds: 40), text: 'Welcome'),
        TranscriptCue(startTime: Duration(seconds: 50), text: 'Topic one'),
        TranscriptCue(startTime: Duration(seconds: 100), text: 'Topic two'),
      ];
      // 24 x 5s buckets (0..120s). Pre-roll 0-40s has speech (0.06).
      // Mid-roll gap 58-100s is silent (0.005) so should NOT trigger.
      final rms = List<double>.generate(24, (b) => b < 8 ? 0.06 : 0.005);
      final hits = AdSkipService.detectTranscriptGapAds(
        cues: cues,
        rmsPer5Sec: rms,
        durationMs: 120000,
      );
      expect(hits.length, 1);
      expect(hits.first.startMs, 0);
      expect(hits.first.endMs, 40000);
      expect(hits.first.source, 'transcript_gap');
    });

    test('buildCandidateChunks splits long transcripts and keeps intro/sponsor/outro', () {
      final cues = List<TranscriptCue>.generate(
        220,
        (i) => TranscriptCue(
          startTime: Duration(seconds: i * 20),
          text: i == 110
              ? 'This segment is sponsored by Quince with free shipping ${'a' * 120}'
              : 'Normal discussion line number $i ${'word ' * 25}',
        ),
      );
      final chunks = AdSkipService.buildCandidateChunks(
        cues,
        sponsors: const ['Quince'],
        maxChunks: 6,
      );
      expect(chunks.length, lessThanOrEqualTo(6));
      expect(chunks.first.first.startTime, Duration.zero);
      expect(chunks.last.last.startTime, cues.last.startTime);
      expect(
        chunks.any((ch) => ch.any((c) => c.text.contains('Quince'))),
        isTrue,
      );
    });
  });

  group('Drift v6 ad-skip persistence', () {
    late AppDatabase db;
    late LibraryDb libraryDb;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      libraryDb = LibraryDb.forTesting(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('round-trips segments, examples, fingerprints, and priors', () async {
      await libraryDb.upsertAdSegments([
        PodcastAdSegmentsCompanion.insert(
          id: 'ep1:10000-40000',
          episodeId: 'ep1',
          feedUrl: 'feed1',
          startMs: 10000,
          endMs: 40000,
          source: 'gemini_nano',
          createdAt: 1,
        ),
      ]);
      final segs = await libraryDb.getAdSegments('ep1');
      expect(segs.length, 1);
      expect(segs.first.status, 'active');

      await libraryDb.setAdSegmentStatus('ep1:10000-40000', 'undone');
      expect((await libraryDb.getAdSegments('ep1')).first.status, 'undone');

      await libraryDb.addAdExample(
        id: 'ex1',
        feedUrl: 'feed1',
        episodeId: 'ep1',
        isAd: true,
        snippet: 'Buy now',
        startMs: 10000,
        endMs: 40000,
      );
      await libraryDb.addAdExample(
        id: 'ex2',
        feedUrl: 'feed1',
        episodeId: 'ep1',
        isAd: false,
        snippet: 'Not an ad',
        startMs: 50000,
        endMs: 70000,
      );
      final ex = await libraryDb.getShowAdExamples('feed1');
      expect(ex.confirmed.length, 1);
      expect(ex.falsePositives.length, 1);

      await libraryDb.upsertAdFingerprint(
        id: 'fp1',
        feedUrl: 'feed1',
        episodeId: 'ep1',
        label: 'ad',
        durationMs: 30000,
        signatureJson: '[0.5, 0.5, 0.5, 0.5]',
      );
      await libraryDb.incrementFingerprintHit('fp1');
      final fps = await libraryDb.getAllAdFingerprints();
      expect(fps.length, 1);
      expect(fps.first.hitCount, 2);

      await libraryDb.upsertShowPrior(
        PodcastShowPriorsCompanion.insert(
          feedUrl: 'feed1',
          updatedAt: 1,
        ),
      );
      expect((await libraryDb.getShowPrior('feed1'))?.feedUrl, 'feed1');

      await libraryDb.clearAllAdSkipData();
      expect(await libraryDb.getAdSegments('ep1'), isEmpty);
      expect(await libraryDb.getAllAdFingerprints(), isEmpty);
      expect(await libraryDb.getShowPrior('feed1'), isNull);
    });
  });
}
