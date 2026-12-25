import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/podcasts/ad_skip_service.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

void main() {
  group('AdSkipService pure helpers', () {
    test(
      'cosineSimilarity handles identical, orthogonal, and empty vectors',
      () {
        expect(
          AdSkipService.cosineSimilarity([1, 2, 3], [1, 2, 3]),
          closeTo(1.0, 1e-6),
        );
        expect(
          AdSkipService.cosineSimilarity([1, 0, 0], [0, 1, 0]),
          closeTo(0.0, 1e-6),
        );
        expect(AdSkipService.cosineSimilarity([], []), 0.0);
        expect(AdSkipService.cosineSimilarity([0, 0], [1, 1]), 0.0);
      },
    );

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
      final parsed = AdSkipService.parseGeminiAdJson(
        raw,
        maxDurationMs: 300000,
      );
      expect(parsed.length, 2);
      expect(parsed[0].startMs, 12000);
      expect(parsed[0].endMs, 55000);
      expect(parsed[0].source, 'gemini_nano');
      expect(parsed[1].startMs, 180000);
      expect(parsed[1].endMs, 240000);
    });

    test('parseGeminiAdJson returns empty on malformed output', () {
      expect(
        AdSkipService.parseGeminiAdJson('no json here', maxDurationMs: 60000),
        isEmpty,
      );
      expect(
        AdSkipService.parseGeminiAdJson('[invalid]', maxDurationMs: 60000),
        isEmpty,
      );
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

    test(
      'detectHeuristicAdRanges catches sponsor phrases in transcript cues',
      () {
        const cues = [
          TranscriptCue(
            startTime: Duration(seconds: 5),
            text: 'Welcome back to the show everyone.',
          ),
          TranscriptCue(
            startTime: Duration(seconds: 60),
            text:
                'This episode is brought to you by NordVPN, use code JANTHINA.',
          ),
        ];
        final hits = AdSkipService.detectHeuristicAdRanges(cues);
        expect(hits.length, 1);
        expect(hits.first.startMs, 60000);
        expect(hits.first.source, 'heuristic');
      },
    );

    test(
      'buildFewShotPrompt includes confirmed and false-positive examples',
      () {
        final prompt = AdSkipService.buildFewShotPrompt(
          cues: const [
            TranscriptCue(startTime: Duration.zero, text: 'Hello listeners'),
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
      },
    );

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

    test(
      'detectTranscriptGapAds catches spoken DAI gaps and ignores silence',
      () {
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
      },
    );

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

    test(
      'buildCandidateChunks overlaps trailing cues across consecutive chunks',
      () {
        final cues = List<TranscriptCue>.generate(
          40,
          (i) => TranscriptCue(
            startTime: Duration(seconds: i * 10),
            text: 'Cue $i ${'word ' * 35}',
          ),
        );
        final chunks = AdSkipService.buildCandidateChunks(
          cues,
          maxChunkChars: 1200,
          overlapChars: 400,
          maxChunks: 20,
        );
        expect(chunks.length, greaterThanOrEqualTo(2));
        for (var i = 0; i < chunks.length - 1; i++) {
          final tail = chunks[i].last;
          expect(
            chunks[i + 1].any(
              (c) => c.startTime == tail.startTime && c.text == tail.text,
            ),
            isTrue,
            reason: 'Chunk ${i + 1} should overlap tail cue of chunk $i',
          );
        }
      },
    );

    test('matchAnchorToRss matches fuzzy speech and rejects unmatched DAI ads', () {
      const cues = [
        TranscriptCue(
          startTime: Duration.zero,
          text: 'Welcome back to Linux Unplugged where we talk about NixOS builds.',
        ),
        TranscriptCue(
          startTime: Duration(seconds: 15),
          text: 'Chris and Brent explore homelab storage servers and ZFS snapshots.',
        ),
        TranscriptCue(
          startTime: Duration(seconds: 40),
          text: 'Later we review the Fedora desktop release and Wayland improvements.',
        ),
      ];
      final hit = AdSkipService.matchAnchorToRss(
        'welcome back to linux unplugged talking about nix os builds homelab storage',
        45000,
        cues,
      );
      expect(hit, isNotNull);
      expect(hit!.rssMs, 0);
      expect(hit.offsetMs, 45000);

      final miss = AdSkipService.matchAnchorToRss(
        'try delicious meal kits delivered fresh weekly to your front doorstep',
        10000,
        cues,
      );
      expect(miss, isNull);
    });

    test('remapRssCues applies pre-roll shift and mid-roll DAI step jump', () {
      const cues = [
        TranscriptCue(startTime: Duration(seconds: 10), text: 'Intro'),
        TranscriptCue(startTime: Duration(seconds: 100), text: 'Before DAI'),
        TranscriptCue(startTime: Duration(seconds: 600), text: 'After DAI'),
        TranscriptCue(startTime: Duration(seconds: 700), text: 'Outro'),
      ];
      const anchors = [
        AnchorMatch(audioMs: 55000, rssMs: 10000, score: 0.8), // +45s pre-roll
        AnchorMatch(
          audioMs: 735000,
          rssMs: 600000,
          score: 0.8,
        ), // +135s after mid-roll (+90s)
      ];
      final remapped = AdSkipService.remapRssCues(cues, anchors);
      expect(remapped[0].startTime.inMilliseconds, 55000); // +45s
      expect(
        remapped[1].startTime.inMilliseconds,
        145000,
      ); // +45s (before midpoint)
      expect(remapped[2].startTime.inMilliseconds, 735000); // +135s
      expect(remapped[3].startTime.inMilliseconds, 835000); // +135s
    });

    test('remapRssCues handles long pre-roll boundary anchor and mid-roll DAI edges', () {
      const cues = [
        TranscriptCue(startTime: Duration.zero, text: 'Show start'),
        TranscriptCue(
          startTime: Duration(seconds: 100),
          text: 'Before mid-roll',
        ),
        TranscriptCue(
          startTime: Duration(seconds: 800),
          text: 'Right before break',
        ),
        TranscriptCue(startTime: Duration(seconds: 900), text: 'After break'),
      ];
      const anchors = [
        AnchorMatch(
          audioMs: 165000,
          rssMs: 0,
          score: 1.0,
        ), // +165s long pre-roll
        AnchorMatch(
          audioMs: 1015000,
          rssMs: 850000,
          score: 1.0,
        ), // pre-edge (+165s)
        AnchorMatch(
          audioMs: 1103000,
          rssMs: 850000,
          score: 1.0,
        ), // post-edge (+253s)
      ];
      final remapped = AdSkipService.remapRssCues(cues, anchors);
      expect(remapped[0].startTime.inMilliseconds, 165000);
      expect(remapped[1].startTime.inMilliseconds, 265000);
      expect(remapped[2].startTime.inMilliseconds, 965000);
      expect(remapped[3].startTime.inMilliseconds, 1153000);
    });

    test('encodeAnchors / decodeAnchors round-trip and remapTimestamp', () {
      const anchors = [
        AnchorMatch(audioMs: 165000, rssMs: 0, score: 1.0),
        AnchorMatch(audioMs: 1015000, rssMs: 850000, score: 1.0),
        AnchorMatch(audioMs: 1103000, rssMs: 850001, score: 1.0),
      ];
      final encoded = AdSkipService.encodeAnchors(anchors);
      final decoded = AdSkipService.decodeAnchors(encoded);
      expect(decoded.length, 3);
      expect(
        AdSkipService.remapTimestamp(
          const Duration(seconds: 60),
          decoded,
        ).inMilliseconds,
        225000,
      );
      expect(
        AdSkipService.remapTimestamp(
          const Duration(seconds: 900),
          decoded,
        ).inMilliseconds,
        1152999,
      );
      expect(AdSkipService.decodeAnchors('45s:+45s'), isEmpty);
    });
  });

  group('Drift v7 ad-skip & local transcript persistence', () {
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
        PodcastShowPriorsCompanion.insert(feedUrl: 'feed1', updatedAt: 1),
      );
      expect((await libraryDb.getShowPrior('feed1'))?.feedUrl, 'feed1');

      await libraryDb.upsertLocalTranscript(
        episodeId: 'ep1',
        source: 'rss_remapped',
        offsetSummary: '45s:+45s',
        cues: const [
          TranscriptCue(
            startTime: Duration(seconds: 45),
            text: 'Remapped cue one',
            speaker: 'Chris',
          ),
        ],
      );
      final local = await libraryDb.getLocalTranscript('ep1');
      expect(local, isNotNull);
      expect(local!.source, 'rss_remapped');
      final decoded = LibraryDb.decodeTranscriptCues(local.cuesJson);
      expect(decoded.length, 1);
      expect(decoded.first.startTime.inMilliseconds, 45000);
      expect(decoded.first.speaker, 'Chris');

      await libraryDb.clearAllAdSkipData();
      expect(await libraryDb.getAdSegments('ep1'), isEmpty);
      expect(await libraryDb.getAllAdFingerprints(), isEmpty);
      expect(await libraryDb.getShowPrior('feed1'), isNull);
      expect(await libraryDb.getLocalTranscript('ep1'), isNull);
    });
  });
}
