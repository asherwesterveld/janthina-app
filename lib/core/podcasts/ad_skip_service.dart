import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logging/app_logger.dart';
import '../models/media_models.dart';
import '../storage/app_database.dart';
import '../storage/library_db.dart';
import 'podcast_service.dart';

/// Represents a detected or user-marked ad range before persistence.
class AdRange {
  const AdRange({
    required this.startMs,
    required this.endMs,
    this.snippet = '',
    this.source = 'gemini_nano',
    this.confidence = 1.0,
  });

  final int startMs;
  final int endMs;
  final String snippet;
  final String source;
  final double confidence;
}

/// Diagnostic breakdown returned by [AdSkipService.analyzeEpisodeDetailed].
class AdAnalysisReport {
  const AdAnalysisReport({
    required this.segments,
    required this.hadLocalFile,
    required this.transcriptCueCount,
    required this.sponsorsExtracted,
    required this.aiCoreStatus,
    required this.chunksSentToGemini,
    required this.geminiHits,
    required this.fingerprintHits,
    required this.transcriptGapHits,
    required this.heuristicHits,
    required this.elapsedMs,
    this.notes = const [],
  });

  final List<PodcastAdSegment> segments;
  final bool hadLocalFile;
  final int transcriptCueCount;
  final List<String> sponsorsExtracted;
  final String aiCoreStatus;
  final int chunksSentToGemini;
  final int geminiHits;
  final int fingerprintHits;
  final int transcriptGapHits;
  final int heuristicHits;
  final int elapsedMs;
  final List<String> notes;

  String get shortSummary {
    final count = segments.length;
    final parts = <String>[
      count == 0 ? '0 ads' : '$count ad${count == 1 ? '' : 's'}',
      '$transcriptCueCount cues',
      if (chunksSentToGemini > 0) '$chunksSentToGemini NPU chunks',
      '${(elapsedMs / 1000).toStringAsFixed(1)}s',
    ];
    return parts.join(' • ');
  }

  String toDiagnosticText() {
    final sb = StringBuffer()
      ..writeln('Result: ${segments.length} saved ad segment(s)')
      ..writeln('Audio file scanned: ${hadLocalFile ? 'Yes (MediaCodec)' : 'No (not downloaded)'}')
      ..writeln('RSS transcript cues: $transcriptCueCount')
      ..writeln('Show-notes sponsors: ${sponsorsExtracted.isEmpty ? 'None found' : sponsorsExtracted.join(', ')}')
      ..writeln('Gemini Nano (AICore): $aiCoreStatus ($chunksSentToGemini chunks sent)')
      ..writeln(
        'Hits: fingerprint=$fingerprintHits, transcript_gap=$transcriptGapHits, '
        'gemini_nano=$geminiHits, heuristic=$heuristicHits',
      )
      ..writeln('Elapsed: ${elapsedMs}ms');
    if (notes.isNotEmpty) {
      sb.writeln('\nNotes:');
      for (final n in notes) {
        sb.writeln('• $n');
      }
    }
    return sb.toString().trim();
  }
}

/// On-device Pixel AI + local feedback-loop smart podcast ad-skipping engine.
///
/// Pipeline:
/// 1. Fast Pass (Local Fingerprint Bank): matches 32-bin energy signatures
///    against confirmed ads/intros/outros across all shows.
/// 2. Boundary & DAI Transcript-Gap Pass: uses MediaCodec RMS/ZCR envelopes to
///    locate silence/music shifts and spoken-audio gaps missing from RSS
///    transcripts (common for Dynamic Ad Insertion).
/// 3. NPU Pass (Gemini Nano via Android AICore): sends full-episode candidate
///    transcript chunks with show-notes sponsors and per-show few-shot examples
///    (with keyword + sponsor heuristic fallback).
/// 4. Feedback Loop: Undo Skip / Mark as Ad / rapid +30s scrubs update local
///    Drift tables so accuracy improves per show over time.
class AdSkipService {
  AdSkipService({
    required this.libraryDb,
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('app.janthina.player/ad_skip');

  final LibraryDb libraryDb;
  final MethodChannel _channel;
  VoidCallback? onSegmentsUpdated;

  static const _sponsorPatterns = <String>[
    'brought to you by',
    'sponsored by',
    'sponsor of today',
    'our sponsor',
    'thanks to our sponsor',
    'this episode is supported by',
    'promo code',
    'use code',
    'offer code',
    'special offer',
    'check out our sponsor',
    'head to ',
    'free shipping',
    'percent off',
    '% off',
    'squarespace',
    'betterhelp',
    'athletic greens',
    'ag1',
    'nordvpn',
    'factor meals',
    'liquid iv',
    'shopify.com/',
    'hellofresh',
  ];

  void startListening() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onChargingAnalysisReady') {
        await consumePendingChargingResults();
      }
    });
    unawaited(consumePendingChargingResults());
  }

  Future<String> checkAiCoreStatus() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'unavailable';
    }
    try {
      return (await _channel.invokeMethod<String>('checkAiCoreStatus')) ??
          'unavailable';
    } catch (_) {
      return 'unavailable';
    }
  }

  Future<bool> downloadAiCoreModel() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return (await _channel.invokeMethod<bool>('downloadAiCoreModel')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<String> testGeminiNano() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'error:Unsupported:Android only';
    }
    try {
      return (await _channel.invokeMethod<String>('testGeminiNano')) ??
          'error:Empty:No response';
    } catch (e) {
      return 'error:${e.runtimeType}:$e';
    }
  }

  Future<void> onPodcastDownloaded(
    AudioTrack episode,
    String localPath, {
    required bool chargingOnly,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    if (chargingOnly) {
      try {
        await _channel.invokeMethod<bool>('scheduleChargingAnalysis', {
          'episodeId': episode.id,
          'feedUrl': episode.albumId ?? episode.artist,
          'filePath': localPath,
        });
      } catch (_) {}
      return;
    }
    await analyzeEpisode(episode, localFilePath: localPath, forceImmediate: true);
  }

  Future<void> consumePendingChargingResults() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>(
        'consumePendingResults',
      );
      if (raw == null || raw.isEmpty) return;
      for (final item in raw.whereType<Map<dynamic, dynamic>>()) {
        final episodeId = (item['episodeId'] as String?) ?? '';
        final feedUrl = (item['feedUrl'] as String?) ?? '';
        final analysisJson = (item['analysisJson'] as String?) ?? '';
        if (episodeId.isEmpty || analysisJson.isEmpty) continue;
        final decoded = jsonDecode(analysisJson);
        if (decoded is Map<String, dynamic>) {
          await _processNativeAnalysis(
            episodeId: episodeId,
            feedUrl: feedUrl,
            analysis: decoded,
          );
        }
      }
      onSegmentsUpdated?.call();
    } catch (_) {}
  }

  Future<List<PodcastAdSegment>> analyzeEpisode(
    AudioTrack episode, {
    String? localFilePath,
    List<TranscriptCue>? cues,
    String? description,
    bool forceImmediate = false,
  }) async {
    final report = await analyzeEpisodeDetailed(
      episode,
      localFilePath: localFilePath,
      cues: cues,
      description: description,
      forceImmediate: forceImmediate,
    );
    return report.segments;
  }

  Future<AdAnalysisReport> analyzeEpisodeDetailed(
    AudioTrack episode, {
    String? localFilePath,
    List<TranscriptCue>? cues,
    String? description,
    bool forceImmediate = false,
  }) async {
    final sw = Stopwatch()..start();
    final feedUrl = episode.albumId ?? episode.artist;
    final detected = <AdRange>[];
    final notes = <String>[];
    var durationMs = episode.duration.inMilliseconds;
    final sponsors = extractSponsorsFromShowNotes(description);
    final effectiveCues = cues ?? const <TranscriptCue>[];
    var fpHitCount = 0;
    var gapHitCount = 0;
    var geminiHitCount = 0;
    var heuristicHitCount = 0;
    var chunksSent = 0;
    var aiStatus = 'not_checked';
    var hadLocalFile = false;
    var rmsPer5Sec = const <double>[];

    // Stage 1 & 2: Native audio boundary + fingerprint + RMS envelope pass
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        localFilePath != null &&
        localFilePath.isNotEmpty) {
      hadLocalFile = true;
      try {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'analyzeAudioFile',
          {'filePath': localFilePath},
        );
        if (raw != null) {
          final map = Map<String, dynamic>.from(raw);
          durationMs = (map['durationMs'] as num?)?.toInt() ?? durationMs;
          final rawRms = (map['rmsPer5Sec'] as List<dynamic>?) ?? const [];
          rmsPer5Sec = rawRms.whereType<num>().map((n) => n.toDouble()).toList();
          final fpHits = await _matchFingerprints(map);
          fpHitCount = fpHits.length;
          detected.addAll(fpHits);
          await _updateShowPriorBoundaries(feedUrl, map);
          final silCount = ((map['silenceBoundariesMs'] as List<dynamic>?) ?? const []).length;
          final musCount = ((map['musicBoundariesMs'] as List<dynamic>?) ?? const []).length;
          notes.add(
            'Audio envelope: ${rmsPer5Sec.length}x5s buckets, '
            '$silCount silence gaps, $musCount music shifts',
          );
        } else {
          notes.add('Native audio scan returned null for downloaded file');
        }
      } catch (e) {
        notes.add('Native audio scan error: $e');
      }
    } else {
      notes.add('Episode not downloaded locally — skipped audio/fingerprint scan');
    }

    // Stage 2b: Dynamic Ad Insertion (DAI) transcript-gap detection & drift diagnostic
    if (effectiveCues.isNotEmpty) {
      final lastCueMs = effectiveCues.last.startTime.inMilliseconds;
      if (durationMs > 0 && durationMs - lastCueMs >= 20000) {
        final driftSec = (durationMs - lastCueMs) ~/ 1000;
        notes.add(
          'DAI drift detected: audio is +${driftSec}s longer than RSS transcript',
        );
      }
      if (rmsPer5Sec.isNotEmpty) {
        final gapHits = detectTranscriptGapAds(
          cues: effectiveCues,
          rmsPer5Sec: rmsPer5Sec,
          durationMs: durationMs,
        );
        gapHitCount = gapHits.length;
        detected.addAll(gapHits);
        if (gapHits.isNotEmpty) {
          notes.add('DAI check found ${gapHits.length} spoken gap(s) missing from transcript');
        }
      }
    }

    // Stage 3: Full-episode chunked Gemini Nano NPU pass + sponsor heuristic fallback
    if (effectiveCues.isNotEmpty) {
      final examples = await libraryDb.getShowAdExamples(feedUrl);
      final prior = await libraryDb.getShowPrior(feedUrl);
      aiStatus = await checkAiCoreStatus();
      final maxDur = durationMs > 0 ? durationMs : 4 * 3600 * 1000;

      if (aiStatus == 'available') {
        final chunks = buildCandidateChunks(
          effectiveCues,
          sponsors: sponsors,
        );
        for (var i = 0; i < chunks.length; i++) {
          final prompt = buildFewShotPrompt(
            cues: chunks[i],
            confirmedExamples: examples.confirmed,
            falsePositiveExamples: examples.falsePositives,
            sponsors: sponsors,
            prior: prior,
            durationMs: durationMs,
          );
          chunksSent++;
          try {
            final response = await _channel.invokeMethod<String>(
              'analyzeTranscriptWithGeminiNano',
              {'prompt': prompt},
            );
            if (response != null && response.trim().isNotEmpty) {
              final parsed = parseGeminiAdJson(
                response,
                maxDurationMs: maxDur,
              );
              geminiHitCount += parsed.length;
              detected.addAll(parsed);
              if (parsed.isEmpty) {
                final preview = response.replaceAll('\n', ' ');
                final short = preview.length > 90
                    ? '${preview.substring(0, 90)}...'
                    : preview;
                notes.add('Chunk ${i + 1}: 0 hits ("$short")');
              } else {
                notes.add('Chunk ${i + 1}: ${parsed.length} hit(s)');
              }
            } else {
              notes.add('Chunk ${i + 1}: empty Gemini Nano response');
            }
          } catch (e) {
            notes.add('Chunk ${i + 1} error: $e');
          }
        }
      } else {
        notes.add('Gemini Nano unavailable ($aiStatus) — used heuristics only');
      }

      final heuristicHits = detectHeuristicAdRanges(
        effectiveCues,
        extraSponsors: sponsors,
      );
      heuristicHitCount = heuristicHits.length;
      detected.addAll(heuristicHits);
      if (heuristicHits.isNotEmpty) {
        notes.add('Keyword/sponsor heuristic found ${heuristicHits.length} candidate(s)');
      }
    } else {
      aiStatus = await checkAiCoreStatus();
      notes.add('No RSS <podcast:transcript> available for this episode');
    }

    final merged = mergeAdRanges(detected);
    if (merged.isNotEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final companions = [
        for (final r in merged)
          PodcastAdSegmentsCompanion.insert(
            id: '${episode.id}:${r.startMs}-${r.endMs}',
            episodeId: episode.id,
            feedUrl: feedUrl,
            startMs: r.startMs,
            endMs: r.endMs,
            source: r.source,
            confidence: Value(r.confidence),
            snippet: Value(r.snippet),
            createdAt: now,
          ),
      ];
      await libraryDb.upsertAdSegments(companions);
      if (durationMs > 0) {
        await _updateShowPriorFromRanges(feedUrl, merged, durationMs);
      }
      onSegmentsUpdated?.call();
    }

    sw.stop();
    final saved = await libraryDb.getAdSegments(episode.id);
    final report = AdAnalysisReport(
      segments: saved,
      hadLocalFile: hadLocalFile,
      transcriptCueCount: effectiveCues.length,
      sponsorsExtracted: sponsors,
      aiCoreStatus: aiStatus,
      chunksSentToGemini: chunksSent,
      geminiHits: geminiHitCount,
      fingerprintHits: fpHitCount,
      transcriptGapHits: gapHitCount,
      heuristicHits: heuristicHitCount,
      elapsedMs: sw.elapsedMilliseconds,
      notes: notes,
    );
    AppLogger.instance.log(
      'AdSkip [${episode.title}]: ${report.shortSummary} | '
      'sponsors=${sponsors.length} | fp=$fpHitCount gap=$gapHitCount '
      'nano=$geminiHitCount heur=$heuristicHitCount',
    );
    return report;
  }

  Future<void> _processNativeAnalysis({
    required String episodeId,
    required String feedUrl,
    required Map<String, dynamic> analysis,
  }) async {
    final fpHits = await _matchFingerprints(analysis);
    await _updateShowPriorBoundaries(feedUrl, analysis);
    if (fpHits.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final merged = mergeAdRanges(fpHits);
    await libraryDb.upsertAdSegments([
      for (final r in merged)
        PodcastAdSegmentsCompanion.insert(
          id: '$episodeId:${r.startMs}-${r.endMs}',
          episodeId: episodeId,
          feedUrl: feedUrl,
          startMs: r.startMs,
          endMs: r.endMs,
          source: r.source,
          confidence: Value(r.confidence),
          snippet: Value(r.snippet),
          createdAt: now,
        ),
    ]);
  }

  Future<List<AdRange>> _matchFingerprints(Map<String, dynamic> analysis) async {
    final bank = await libraryDb.getAllAdFingerprints();
    if (bank.isEmpty) return const [];
    final rawWindows = (analysis['windows'] as List<dynamic>?) ?? const [];
    final hits = <AdRange>[];
    for (final w in rawWindows.whereType<Map<dynamic, dynamic>>()) {
      final startMs = (w['startMs'] as num?)?.toInt() ?? 0;
      final endMs = (w['endMs'] as num?)?.toInt() ?? 0;
      final rawSig = (w['signature'] as List<dynamic>?) ?? const [];
      final sig = rawSig.whereType<num>().map((n) => n.toDouble()).toList();
      if (sig.isEmpty || endMs <= startMs) continue;

      for (final fp in bank) {
        final decoded = jsonDecode(fp.signatureJson);
        if (decoded is! List) continue;
        final fpVec = decoded.whereType<num>().map((n) => n.toDouble()).toList();
        final sim = cosineSimilarity(sig, fpVec);
        if (sim >= 0.90) {
          hits.add(
            AdRange(
              startMs: startMs,
              endMs: math.max(endMs, startMs + fp.durationMs),
              source: 'fingerprint',
              confidence: sim,
              snippet: 'Matched known ${fp.label}',
            ),
          );
          unawaited(libraryDb.incrementFingerprintHit(fp.id));
          break;
        }
      }
    }
    return hits;
  }

  Future<void> _updateShowPriorBoundaries(
    String feedUrl,
    Map<String, dynamic> analysis,
  ) async {
    if (feedUrl.isEmpty) return;
    final silenceCount =
        ((analysis['silenceBoundariesMs'] as List<dynamic>?) ?? const []).length;
    final musicCount =
        ((analysis['musicBoundariesMs'] as List<dynamic>?) ?? const []).length;
    final existing = await libraryDb.getShowPrior(feedUrl);
    await libraryDb.upsertShowPrior(
      PodcastShowPriorsCompanion.insert(
        feedUrl: feedUrl,
        avgIntroMs: Value(existing?.avgIntroMs ?? 0),
        avgOutroMs: Value(existing?.avgOutroMs ?? 0),
        adZonesJson: Value(existing?.adZonesJson ?? '[]'),
        musicBoundaryCount: Value((existing?.musicBoundaryCount ?? 0) + musicCount),
        silenceBoundaryCount:
            Value((existing?.silenceBoundaryCount ?? 0) + silenceCount),
        sampleCount: Value((existing?.sampleCount ?? 0) + 1),
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> _updateShowPriorFromRanges(
    String feedUrl,
    List<AdRange> ranges,
    int durationMs,
  ) async {
    if (feedUrl.isEmpty || durationMs <= 0 || ranges.isEmpty) return;
    final existing = await libraryDb.getShowPrior(feedUrl);
    final zones = <List<double>>[];
    try {
      final decoded = jsonDecode(existing?.adZonesJson ?? '[]');
      if (decoded is List) {
        for (final z in decoded) {
          if (z is List && z.length == 2) {
            zones.add([
              (z[0] as num).toDouble(),
              (z[1] as num).toDouble(),
            ]);
          }
        }
      }
    } catch (_) {}

    var introMs = existing?.avgIntroMs ?? 0;
    var outroMs = existing?.avgOutroMs ?? 0;
    for (final r in ranges) {
      if (r.startMs < 30000 && r.endMs > introMs) {
        introMs = introMs == 0 ? r.endMs : ((introMs + r.endMs) ~/ 2);
      } else if (r.endMs > durationMs - 60000) {
        final len = durationMs - r.startMs;
        outroMs = outroMs == 0 ? len : ((outroMs + len) ~/ 2);
      } else {
        final sPct = (r.startMs / durationMs).clamp(0.0, 1.0);
        final ePct = (r.endMs / durationMs).clamp(0.0, 1.0);
        zones.add([sPct, ePct]);
      }
    }
    if (zones.length > 20) {
      zones.removeRange(0, zones.length - 20);
    }
    await libraryDb.upsertShowPrior(
      PodcastShowPriorsCompanion.insert(
        feedUrl: feedUrl,
        avgIntroMs: Value(introMs),
        avgOutroMs: Value(outroMs),
        adZonesJson: Value(jsonEncode(zones)),
        musicBoundaryCount: Value(existing?.musicBoundaryCount ?? 0),
        silenceBoundaryCount: Value(existing?.silenceBoundaryCount ?? 0),
        sampleCount: Value((existing?.sampleCount ?? 0) + 1),
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  /// Explicit user feedback: user tapped "Undo Skip" (false positive).
  Future<void> recordUndoSkip({
    required String segmentId,
    required AudioTrack episode,
    required int startMs,
    required int endMs,
    required String snippet,
  }) async {
    final feedUrl = episode.albumId ?? episode.artist;
    await libraryDb.setAdSegmentStatus(segmentId, 'undone');
    await libraryDb.addAdExample(
      id: 'fp:${episode.id}:$startMs-$endMs',
      feedUrl: feedUrl,
      episodeId: episode.id,
      isAd: false,
      snippet: snippet,
      startMs: startMs,
      endMs: endMs,
    );
    onSegmentsUpdated?.call();
  }

  /// Explicit ("Mark as Ad") or implicit (rapid +30s scrubs) feedback.
  Future<void> markAsAd({
    required AudioTrack episode,
    required int startMs,
    required int endMs,
    String snippet = '',
    String? localFilePath,
    String source = 'user_marked',
  }) async {
    if (endMs <= startMs) return;
    final feedUrl = episode.albumId ?? episode.artist;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = '${episode.id}:$startMs-$endMs';

    await libraryDb.upsertAdSegments([
      PodcastAdSegmentsCompanion.insert(
        id: id,
        episodeId: episode.id,
        feedUrl: feedUrl,
        startMs: startMs,
        endMs: endMs,
        source: source,
        confidence: const Value(1.0),
        status: const Value('confirmed'),
        snippet: Value(snippet),
        createdAt: now,
      ),
    ]);

    await libraryDb.addAdExample(
      id: 'ad:${episode.id}:$startMs-$endMs',
      feedUrl: feedUrl,
      episodeId: episode.id,
      isAd: true,
      snippet: snippet.isEmpty ? 'User-marked ad segment' : snippet,
      startMs: startMs,
      endMs: endMs,
    );

    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        localFilePath != null &&
        localFilePath.isNotEmpty) {
      try {
        final rawSig = await _channel.invokeMethod<List<dynamic>>(
          'extractFingerprint',
          {
            'filePath': localFilePath,
            'startMs': startMs,
            'endMs': endMs,
          },
        );
        final sig = (rawSig ?? const [])
            .whereType<num>()
            .map((n) => n.toDouble())
            .toList();
        if (sig.isNotEmpty) {
          final label = startMs < 30000
              ? 'intro'
              : (episode.duration.inMilliseconds > 0 &&
                      endMs > episode.duration.inMilliseconds - 60000
                  ? 'outro'
                  : 'ad');
          await libraryDb.upsertAdFingerprint(
            id: 'fp:${episode.id}:$startMs-$endMs',
            feedUrl: feedUrl,
            episodeId: episode.id,
            label: label,
            durationMs: endMs - startMs,
            signatureJson: jsonEncode(sig),
          );
        }
      } catch (_) {}
    }

    if (episode.duration.inMilliseconds > 0) {
      await _updateShowPriorFromRanges(
        feedUrl,
        [AdRange(startMs: startMs, endMs: endMs, source: source)],
        episode.duration.inMilliseconds,
      );
    }
    onSegmentsUpdated?.call();
  }

  // ---- Pure-Dart testable helpers ----

  static double cosineSimilarity(List<double> a, List<double> b) {
    final len = math.min(a.length, b.length);
    if (len == 0) return 0.0;
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < len; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA < 1e-12 || normB < 1e-12) return 0.0;
    return dot / (math.sqrt(normA) * math.sqrt(normB));
  }

  /// Extracts sponsor names (e.g. "Managed Nebula", "Quince") from show notes.
  static List<String> extractSponsorsFromShowNotes(String? description) {
    if (description == null || description.trim().isEmpty) return const [];
    final plain = description
        .replaceAll(RegExp(r'<br\s*/?>|</p>|</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&nbsp;', ' ');
    final sponsors = <String>{};
    const stopHeadings = <String>[
      'links',
      'show notes',
      'chapters',
      'support ',
      'contact',
      'feedback',
      'follow',
      'music',
      'credits',
      'timestamps',
      'episode links',
    ];
    final sectionMatch = RegExp(
      r'(?:sponsored by|our sponsors?|supported by|sponsors)\s*:?',
      caseSensitive: false,
    ).firstMatch(plain);
    if (sectionMatch != null) {
      final tail = plain.substring(sectionMatch.end);
      for (final rawLine in tail.split('\n')) {
        final line = rawLine.trim();
        if (line.isEmpty) {
          if (sponsors.isNotEmpty) break;
          continue;
        }
        final lowerLine = line.toLowerCase();
        if (stopHeadings.any((h) => lowerLine == h || lowerLine == '$h:' || lowerLine.startsWith(h))) {
          break;
        }
        final isBullet = line.startsWith('•') ||
            line.startsWith('-') ||
            line.startsWith('*') ||
            RegExp(r'^[A-Z][\w\s&.\-]{1,36}\s*[\(:—-]').hasMatch(line);
        if (!isBullet && sponsors.isNotEmpty) break;
        final cleaned = line
            .replaceFirst(RegExp(r'^[•\-*\d.)]+\s*'), '')
            .split(RegExp(r'\s*(?:\(|:|—|–|\s-\s)'))
            .first
            .trim();
        if (cleaned.length >= 2 &&
            cleaned.length <= 40 &&
            !cleaned.toLowerCase().startsWith('http') &&
            !stopHeadings.any((h) => cleaned.toLowerCase().startsWith(h))) {
          sponsors.add(cleaned);
        }
        if (sponsors.length >= 8) break;
      }
    }
    return sponsors.toList();
  }

  /// Detects spoken audio windows missing from an RSS transcript (likely DAI ads).
  static List<AdRange> detectTranscriptGapAds({
    required List<TranscriptCue> cues,
    required List<double> rmsPer5Sec,
    required int durationMs,
    double speechRmsThreshold = 0.025,
  }) {
    if (cues.isEmpty || rmsPer5Sec.isEmpty) return const [];
    bool hasSpeechEnergy(int startMs, int endMs) {
      final startBucket = (startMs ~/ 5000).clamp(0, rmsPer5Sec.length - 1);
      final endBucket = (endMs ~/ 5000).clamp(0, rmsPer5Sec.length - 1);
      var active = 0;
      var total = 0;
      for (var b = startBucket; b <= endBucket; b++) {
        total++;
        if (rmsPer5Sec[b] >= speechRmsThreshold) active++;
      }
      return total > 0 && active / total >= 0.4;
    }

    final hits = <AdRange>[];
    final firstStart = cues.first.startTime.inMilliseconds;
    if (firstStart >= 20000 && hasSpeechEnergy(0, firstStart)) {
      hits.add(
        AdRange(
          startMs: 0,
          endMs: firstStart,
          source: 'transcript_gap',
          confidence: 0.78,
          snippet: 'Pre-roll audio missing from RSS transcript (likely DAI ad)',
        ),
      );
    }
    for (var i = 0; i + 1 < cues.length; i++) {
      final gapStart = cues[i].startTime.inMilliseconds + 8000;
      final gapEnd = cues[i + 1].startTime.inMilliseconds;
      if (gapEnd - gapStart >= 25000 && hasSpeechEnergy(gapStart, gapEnd)) {
        hits.add(
          AdRange(
            startMs: gapStart,
            endMs: gapEnd,
            source: 'transcript_gap',
            confidence: 0.75,
            snippet: 'Spoken audio missing from RSS transcript (likely DAI ad)',
          ),
        );
      }
    }
    return mergeAdRanges(hits);
  }

  /// Splits a long transcript into high-signal chunks covering intro, sponsor
  /// mentions, middle samples, and outro so Gemini Nano scans the whole episode.
  static List<List<TranscriptCue>> buildCandidateChunks(
    List<TranscriptCue> cues, {
    List<String> sponsors = const [],
    int maxChunkChars = 4200,
    int maxChunks = 10,
  }) {
    if (cues.isEmpty) return const [];
    final allChunks = <List<TranscriptCue>>[];
    var cur = <TranscriptCue>[];
    var chars = 0;
    for (final cue in cues) {
      final len = cue.text.length + 14;
      if (cur.isNotEmpty && chars + len > maxChunkChars) {
        allChunks.add(cur);
        cur = <TranscriptCue>[];
        chars = 0;
      }
      cur.add(cue);
      chars += len;
    }
    if (cur.isNotEmpty) allChunks.add(cur);
    if (allChunks.length <= maxChunks) return allChunks;

    final selected = <int>{0, allChunks.length - 1};
    final lowerSponsors = sponsors.map((s) => s.toLowerCase()).toList();
    for (var i = 1; i < allChunks.length - 1 && selected.length < maxChunks; i++) {
      final text = allChunks[i].map((c) => c.text.toLowerCase()).join(' ');
      if (lowerSponsors.any(text.contains) ||
          _sponsorPatterns.any(text.contains)) {
        selected.add(i);
      }
    }
    final remaining = maxChunks - selected.length;
    if (remaining > 0) {
      final step = allChunks.length / (remaining + 1);
      for (var k = 1; k <= remaining; k++) {
        selected.add((k * step).floor().clamp(0, allChunks.length - 1));
      }
    }
    final sorted = selected.toList()..sort();
    return [for (final idx in sorted) allChunks[idx]];
  }

  static String buildFewShotPrompt({
    required List<TranscriptCue> cues,
    required List<PodcastAdExample> confirmedExamples,
    required List<PodcastAdExample> falsePositiveExamples,
    List<String> sponsors = const [],
    PodcastShowPrior? prior,
    int durationMs = 0,
  }) {
    final sb = StringBuffer()
      ..writeln(
        'Identify ONLY full paid podcast ad reads / sponsor breaks (15+ seconds long).',
      )
      ..writeln(
        'Return the FULL span from opening cue to closing cue. Ignore casual topic mentions, listener boosts/donations, and community events.',
      )
      ..writeln(
        'Return ONLY a JSON array: [{"startMs": int, "endMs": int, "snippet": "short quote"}].',
      )
      ..writeln('If there are no paid ads, return [].');

    if (sponsors.isNotEmpty) {
      sb.writeln('Known sponsors listed in episode show notes: ${sponsors.join(', ')}.');
    }
    if (prior != null && prior.sampleCount > 0) {
      sb.writeln(
        'Show priors: avgIntroMs=${prior.avgIntroMs}, avgOutroMs=${prior.avgOutroMs}, adZones=${prior.adZonesJson}.',
      );
    }
    if (confirmedExamples.isNotEmpty) {
      sb.writeln('Confirmed ad examples from this show:');
      for (final ex in confirmedExamples) {
        sb.writeln('- AD: "${ex.snippet}" (${ex.startMs}-${ex.endMs}ms)');
      }
    }
    if (falsePositiveExamples.isNotEmpty) {
      sb.writeln('False positives (NOT ads) from this show:');
      for (final ex in falsePositiveExamples) {
        sb.writeln('- NOT_AD: "${ex.snippet}" (${ex.startMs}-${ex.endMs}ms)');
      }
    }
    sb.writeln('Timestamped transcript:');
    var chars = 0;
    for (final cue in cues) {
      final line = '[${cue.startTime.inMilliseconds}] ${cue.text}';
      if (chars + line.length > 6000) break;
      sb.writeln(line);
      chars += line.length;
    }
    return sb.toString();
  }

  static List<AdRange> parseGeminiAdJson(
    String rawResponse, {
    required int maxDurationMs,
  }) {
    var cleaned = rawResponse.trim();
    cleaned = cleaned
        .replaceAll(RegExp(r'^```json\s*', caseSensitive: false), '')
        .replaceAll(RegExp(r'^```\s*'), '')
        .replaceAll(RegExp(r'\s*```$'), '')
        .trim();
    final startIdx = cleaned.indexOf('[');
    final endIdx = cleaned.lastIndexOf(']');
    if (startIdx < 0 || endIdx <= startIdx) return const [];
    final slice = cleaned.substring(startIdx, endIdx + 1);
    try {
      final decoded = jsonDecode(slice);
      if (decoded is! List) return const [];
      final out = <AdRange>[];
      for (final item in decoded.whereType<Map<String, dynamic>>()) {
        final s = ((item['startMs'] as num?)?.toInt() ?? 0).clamp(0, maxDurationMs);
        final e = ((item['endMs'] as num?)?.toInt() ?? 0).clamp(0, maxDurationMs);
        if (e - s < 15000) continue;
        out.add(
          AdRange(
            startMs: s,
            endMs: e,
            snippet: (item['snippet'] as String?) ?? '',
            confidence: 0.85,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  static List<AdRange> detectHeuristicAdRanges(
    List<TranscriptCue> cues, {
    List<String> extraSponsors = const [],
  }) {
    final lowerSponsors = extraSponsors
        .map((s) => s.toLowerCase())
        .where((s) => s.length >= 3)
        .toList();
    final ranges = <AdRange>[];
    for (var i = 0; i < cues.length; i++) {
      final cue = cues[i];
      final lower = cue.text.toLowerCase();
      if (_sponsorPatterns.any(lower.contains) ||
          lowerSponsors.any(lower.contains)) {
        final start = cue.startTime.inMilliseconds;
        final nextStart = i + 1 < cues.length
            ? cues[i + 1].startTime.inMilliseconds
            : start + 30000;
        final end = math.max(nextStart, start + 30000);
        ranges.add(
          AdRange(
            startMs: start,
            endMs: end,
            snippet: cue.text.length > 140 ? cue.text.substring(0, 140) : cue.text,
            source: 'heuristic',
            confidence: 0.65,
          ),
        );
      }
    }
    return mergeAdRanges(ranges);
  }

  static List<AdRange> mergeAdRanges(
    List<AdRange> ranges, {
    int gapToleranceMs = 5000,
  }) {
    if (ranges.isEmpty) return const [];
    final sorted = List<AdRange>.from(ranges)
      ..sort((a, b) => a.startMs.compareTo(b.startMs));
    final merged = <AdRange>[sorted.first];
    for (var i = 1; i < sorted.length; i++) {
      final cur = sorted[i];
      final prev = merged.last;
      if (cur.startMs <= prev.endMs + gapToleranceMs) {
        merged[merged.length - 1] = AdRange(
          startMs: prev.startMs,
          endMs: math.max(prev.endMs, cur.endMs),
          snippet: prev.snippet.isNotEmpty ? prev.snippet : cur.snippet,
          source: prev.confidence >= cur.confidence ? prev.source : cur.source,
          confidence: math.max(prev.confidence, cur.confidence),
        );
      } else {
        merged.add(cur);
      }
    }
    return merged;
  }
}
