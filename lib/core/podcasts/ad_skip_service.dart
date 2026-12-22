import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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

/// On-device Pixel AI + local feedback-loop smart podcast ad-skipping engine.
///
/// Pipeline:
/// 1. Fast Pass (Local Fingerprint Bank): matches 32-bin energy signatures
///    against confirmed ads/intros/outros across all shows.
/// 2. Boundary & Prior Pass: uses MediaCodec silence/music shifts + per-show
///    priors to pick high-probability windows.
/// 3. NPU Pass (Gemini Nano via Android AICore): classifies candidate
///    transcript chunks with per-show few-shot examples (with keyword fallback
///    when AICore is unavailable).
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
    'promo code',
    'use code',
    'offer code',
    'special offer',
    'check out our sponsor',
    'this episode is supported by',
    'thanks to our sponsor',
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
    bool forceImmediate = false,
  }) async {
    final feedUrl = episode.albumId ?? episode.artist;
    final detected = <AdRange>[];
    var durationMs = episode.duration.inMilliseconds;

    // Stage 1 & 2: Native audio boundary + fingerprint window pass
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        localFilePath != null &&
        localFilePath.isNotEmpty) {
      try {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'analyzeAudioFile',
          {'filePath': localFilePath},
        );
        if (raw != null) {
          final map = Map<String, dynamic>.from(raw);
          durationMs = (map['durationMs'] as num?)?.toInt() ?? durationMs;
          final fpHits = await _matchFingerprints(map);
          detected.addAll(fpHits);
          await _updateShowPriorBoundaries(feedUrl, map);
        }
      } catch (_) {}
    }

    // Stage 3: Gemini Nano NPU pass on transcript cues (or keyword heuristic fallback)
    if (cues != null && cues.isNotEmpty) {
      final examples = await libraryDb.getShowAdExamples(feedUrl);
      final prior = await libraryDb.getShowPrior(feedUrl);
      final aiStatus = await checkAiCoreStatus();
      List<AdRange> transcriptRanges = const [];
      if (aiStatus == 'available') {
        final prompt = buildFewShotPrompt(
          cues: cues,
          confirmedExamples: examples.confirmed,
          falsePositiveExamples: examples.falsePositives,
          prior: prior,
          durationMs: durationMs,
        );
        try {
          final response = await _channel.invokeMethod<String>(
            'analyzeTranscriptWithGeminiNano',
            {'prompt': prompt},
          );
          if (response != null && response.isNotEmpty) {
            transcriptRanges = parseGeminiAdJson(
              response,
              maxDurationMs: durationMs > 0 ? durationMs : 4 * 3600 * 1000,
            );
          }
        } catch (_) {}
      }
      if (transcriptRanges.isEmpty) {
        transcriptRanges = detectHeuristicAdRanges(cues);
      }
      detected.addAll(transcriptRanges);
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
    return libraryDb.getAdSegments(episode.id);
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

  static String buildFewShotPrompt({
    required List<TranscriptCue> cues,
    required List<PodcastAdExample> confirmedExamples,
    required List<PodcastAdExample> falsePositiveExamples,
    PodcastShowPrior? prior,
    int durationMs = 0,
  }) {
    final sb = StringBuffer()
      ..writeln(
        'Identify podcast ad reads, sponsor messages, and promo-code breaks.',
      )
      ..writeln(
        'Return ONLY a JSON array of objects: [{"startMs": int, "endMs": int, "snippet": "short quote"}].',
      )
      ..writeln('If there are no ads, return [].');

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
        if (e - s < 5000) continue;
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

  static List<AdRange> detectHeuristicAdRanges(List<TranscriptCue> cues) {
    final ranges = <AdRange>[];
    for (var i = 0; i < cues.length; i++) {
      final cue = cues[i];
      final lower = cue.text.toLowerCase();
      if (_sponsorPatterns.any(lower.contains)) {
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
