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

/// Matched anchor point aligning an audio timestamp in the actual MP3
/// against its corresponding cue timestamp in the clean RSS transcript.
class AnchorMatch {
  const AnchorMatch({
    required this.audioMs,
    required this.rssMs,
    required this.score,
    this.spokenText = '',
  });

  final int audioMs;
  final int rssMs;
  final double score;
  final String spokenText;

  int get offsetMs => audioMs - rssMs;
}

/// Diagnostic breakdown returned by [AdSkipService.analyzeEpisodeDetailed].
class AdAnalysisProgress {
  const AdAnalysisProgress({
    required this.episodeId,
    required this.fraction,
    required this.phase,
    required this.startedAt,
  });

  final String episodeId;
  final double fraction;
  final String phase;
  final DateTime startedAt;
}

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
      ..writeln(
        'Audio file scanned: ${hadLocalFile ? 'Yes (MediaCodec)' : 'No (not downloaded)'}',
      )
      ..writeln('RSS transcript cues: $transcriptCueCount')
      ..writeln(
        'Show-notes sponsors: ${sponsorsExtracted.isEmpty ? 'None found' : sponsorsExtracted.join(', ')}',
      )
      ..writeln(
        'Gemini Nano (AICore): $aiCoreStatus ($chunksSentToGemini chunks sent)',
      )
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
  AdSkipService({required this.libraryDb, MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('app.janthina.player/ad_skip');

  /// On-device podcast ad analysis is supported natively on both Android
  /// (MediaCodec + ML Kit GenAI) and iOS (AVAssetReader + Speech + FoundationModels).
  static bool get isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  final LibraryDb libraryDb;
  final MethodChannel _channel;
  VoidCallback? onSegmentsUpdated;
  Future<void> Function({bool ignoreCharging})? onChargingSweepRequested;
  Future<void> Function()? onSmartDownloadRequested;
  final ValueNotifier<bool> sweepRunningNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<AdAnalysisProgress?> analysisProgressNotifier =
      ValueNotifier<AdAnalysisProgress?>(null);
  bool _sweepRunning = false;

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
    if (!isSupportedPlatform) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onChargingAnalysisReady') {
        await consumePendingChargingResults();
      } else if (call.method == 'onChargingSweepDue') {
        await runChargingSweep();
      } else if (call.method == 'onSmartDownloadDue') {
        await runSmartDownloadSweep();
      } else if (call.method == 'onAnalysisProgress') {
        final args = call.arguments;
        final active = analysisProgressNotifier.value;
        if (args is Map<dynamic, dynamic> && active != null) {
          final current = (args['current'] as num?)?.toInt() ?? 0;
          final total = (args['total'] as num?)?.toInt() ?? 0;
          final phase = (args['phase'] as String?) ?? active.phase;
          if (total > 0) {
            final frac = (0.05 + 0.70 * (current / total)).clamp(0.05, 0.75);
            analysisProgressNotifier.value = AdAnalysisProgress(
              episodeId: active.episodeId,
              fraction: frac,
              phase: phase,
              startedAt: active.startedAt,
            );
          }
        }
      }
    });
    unawaited(consumePendingChargingResults());
    unawaited(schedulePeriodicChargingSync());
    unawaited(schedulePeriodicSmartDownloads());
    unawaited(_maybeRunPendingChargingSweep());
    unawaited(_maybeRunPendingSmartDownload());
  }

  Future<bool> isUnmeteredNetwork() async {
    if (!isSupportedPlatform) return true;
    try {
      return await _channel.invokeMethod<bool>('isUnmeteredNetwork') ?? false;
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip isUnmeteredNetwork failed: $e',
        level: 'D',
      );
      return false;
    }
  }

  Future<bool> schedulePeriodicSmartDownloads({bool enabled = true}) async {
    if (!isSupportedPlatform) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'schedulePeriodicSmartDownloads',
            {'enabled': enabled},
          ) ??
          false;
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip schedulePeriodicSmartDownloads failed: $e',
        level: 'W',
      );
      return false;
    }
  }

  Future<void> updateSmartDownloadNotification({
    required String title,
    required String body,
    int current = 0,
    int total = 0,
  }) async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('updateSmartDownloadNotification', {
        'title': title,
        'body': body,
        'current': current,
        'total': total,
      });
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip updateSmartDownloadNotification failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> stopSmartDownloadNotification() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('stopSmartDownloadNotification');
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip stopSmartDownloadNotification failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> showAlertNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('showAlertNotification', {
        'id': id,
        'title': title,
        'body': body,
      });
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip showAlertNotification failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> runSmartDownloadSweep() async {
    try {
      await onSmartDownloadRequested?.call();
    } finally {
      if (isSupportedPlatform) {
        try {
          await _channel.invokeMethod<bool>('notifySmartDownloadComplete');
        } catch (e) {
          AppLogger.instance.log(
            'AdSkip notifySmartDownloadComplete failed: $e',
            level: 'D',
          );
        }
      }
    }
  }

  Future<bool> schedulePeriodicChargingSync() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>(
            'schedulePeriodicChargingSync',
          )) ??
          false;
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip schedulePeriodicChargingSync failed: $e',
        level: 'W',
      );
      return false;
    }
  }

  Future<bool> isCharging() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('isCharging')) ?? false;
    } catch (e) {
      AppLogger.instance.log('AdSkip isCharging failed: $e', level: 'D');
      return false;
    }
  }

  Future<void> updateAnalysisNotification({
    required String title,
    required String body,
    int current = 0,
    int total = 0,
  }) async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('updateAnalysisNotification', {
        'title': title,
        'body': body,
        'current': current,
        'total': total,
      });
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip updateAnalysisNotification failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> stopAnalysisNotification() async {
    if (!isSupportedPlatform) return;
    try {
      await _channel.invokeMethod<bool>('stopAnalysisNotification');
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip stopAnalysisNotification failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> _maybeRunPendingChargingSweep() async {
    try {
      final pending =
          (await _channel.invokeMethod<bool>('consumePendingChargingSweep')) ??
          false;
      if (pending && await isCharging()) {
        await runChargingSweep();
      }
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip _maybeRunPendingChargingSweep failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> _maybeRunPendingSmartDownload() async {
    try {
      final pending =
          (await _channel.invokeMethod<bool>('consumePendingSmartDownload')) ??
          false;
      if (pending) {
        await runSmartDownloadSweep();
      }
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip _maybeRunPendingSmartDownload failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> runChargingSweep({bool ignoreCharging = false}) async {
    if (_sweepRunning) return;
    _sweepRunning = true;
    sweepRunningNotifier.value = true;
    try {
      await onChargingSweepRequested?.call(ignoreCharging: ignoreCharging);
    } finally {
      _sweepRunning = false;
      sweepRunningNotifier.value = false;
      try {
        await _channel.invokeMethod<bool>('notifyChargingSweepComplete');
      } catch (e) {
        AppLogger.instance.log(
          'AdSkip notifyChargingSweepComplete failed: $e',
          level: 'D',
        );
      }
    }
  }

  Future<String> checkAiCoreStatus() async {
    if (!isSupportedPlatform) {
      return 'unavailable';
    }
    try {
      return (await _channel.invokeMethod<String>('checkAiCoreStatus')) ??
          'unavailable';
    } catch (e) {
      AppLogger.instance.log('AdSkip checkAiCoreStatus failed: $e', level: 'D');
      return 'unavailable';
    }
  }

  Future<bool> downloadAiCoreModel() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('downloadAiCoreModel')) ??
          false;
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip downloadAiCoreModel failed: $e',
        level: 'W',
      );
      return false;
    }
  }

  Future<String> testGeminiNano() async {
    if (!isSupportedPlatform) {
      return 'error:Unsupported:Mobile only';
    }
    try {
      return (await _channel.invokeMethod<String>('testGeminiNano')) ??
          'error:Empty:No response';
    } catch (e) {
      return 'error:${e.runtimeType}:$e';
    }
  }

  Future<bool> ensureSpeechPermission() async {
    if (!isSupportedPlatform) return false;
    try {
      return (await _channel.invokeMethod<bool>('ensureSpeechPermission')) ??
          false;
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip ensureSpeechPermission failed: $e',
        level: 'D',
      );
      return false;
    }
  }

  Future<Map<String, dynamic>> checkSpeechStatus() async {
    if (!isSupportedPlatform) {
      return const {
        'available': false,
        'status': 'unsupported',
        'mode': 'none',
      };
    }
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'checkSpeechStatus',
      );
      if (raw == null) {
        return const {'available': false, 'status': 'null', 'mode': 'none'};
      }
      return Map<String, dynamic>.from(raw);
    } catch (e) {
      return {'available': false, 'status': 'error:$e', 'mode': 'none'};
    }
  }

  Future<({bool ok, String text, String mode, int bytes, String? error})>
  transcribeAudioWindowDetailed(
    String filePath, {
    required int startMs,
    int durationMs = 18000,
  }) async {
    if (!isSupportedPlatform) {
      return (
        ok: false,
        text: '',
        mode: 'unsupported',
        bytes: 0,
        error: 'Mobile only',
      );
    }
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'transcribeAudioWindow',
        {'filePath': filePath, 'startMs': startMs, 'durationMs': durationMs},
      );
      if (raw == null) {
        return (
          ok: false,
          text: '',
          mode: 'none',
          bytes: 0,
          error: 'null response',
        );
      }
      final ok = raw['ok'] == true;
      final text = (raw['text'] as String?)?.trim() ?? '';
      final mode = (raw['mode'] as String?) ?? 'none';
      final bytes = (raw['bytes'] as num?)?.toInt() ?? 0;
      final error = raw['error'] as String?;
      if (!ok && text.isEmpty) {
        AppLogger.instance.log(
          'AdSkip STT @ ${startMs ~/ 1000}s failed ($mode, ${bytes}B): $error',
        );
      }
      return (ok: ok, text: text, mode: mode, bytes: bytes, error: error);
    } catch (e) {
      AppLogger.instance.log('AdSkip STT @ ${startMs ~/ 1000}s error: $e');
      return (ok: false, text: '', mode: 'none', bytes: 0, error: '$e');
    }
  }

  Future<String?> transcribeAudioWindow(
    String filePath, {
    required int startMs,
    int durationMs = 18000,
  }) async {
    final res = await transcribeAudioWindowDetailed(
      filePath,
      startMs: startMs,
      durationMs: durationMs,
    );
    if (!res.ok && res.text.isEmpty) return null;
    return res.text;
  }

  Future<void> onPodcastDownloaded(
    AudioTrack episode,
    String localPath, {
    required bool chargingOnly,
  }) async {
    if (!isSupportedPlatform) return;
    if (chargingOnly) {
      try {
        await _channel.invokeMethod<bool>('scheduleChargingAnalysis', {
          'episodeId': episode.id,
          'feedUrl': episode.albumId ?? episode.artist,
          'filePath': localPath,
        });
      } catch (e) {
        AppLogger.instance.log(
          'AdSkip scheduleChargingAnalysis failed: $e',
          level: 'W',
        );
      }
      return;
    }
    await analyzeEpisode(
      episode,
      localFilePath: localPath,
      forceImmediate: true,
    );
  }

  Future<void> consumePendingChargingResults() async {
    if (!isSupportedPlatform) return;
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
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip consumePendingChargingResults failed: $e',
        level: 'W',
      );
    }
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
    bool manageNotification = true,
    String notificationPrefix = '',
  }) async {
    final startedAt = DateTime.now();
    void emitAnalysisProgress(double fraction, String phase) {
      analysisProgressNotifier.value = AdAnalysisProgress(
        episodeId: episode.id,
        fraction: fraction.clamp(0.0, 1.0),
        phase: phase,
        startedAt: startedAt,
      );
    }

    emitAnalysisProgress(0.02, 'Preparing analysis...');
    if (manageNotification) {
      await updateAnalysisNotification(
        title: '${notificationPrefix}Analyzing podcast ads',
        body: episode.title,
      );
    }
    try {
      final sw = Stopwatch()..start();
      final feedUrl = episode.albumId ?? episode.artist;
      final detected = <AdRange>[];
      final notes = <String>[];
      var durationMs = episode.duration.inMilliseconds;
      final sponsors = extractSponsorsFromShowNotes(description);
      var effectiveCues = cues ?? const <TranscriptCue>[];
      var fpHitCount = 0;
      var gapHitCount = 0;
      var geminiHitCount = 0;
      var heuristicHitCount = 0;
      var chunksSent = 0;
      var aiStatus = 'not_checked';
      var hadLocalFile = false;
      var rmsPer5Sec = const <double>[];
      var allBoundariesMs = <int>[];

      // Stage 1 & 2: Native audio boundary + fingerprint + RMS envelope pass
      if (isSupportedPlatform &&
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
            rmsPer5Sec = rawRms
                .whereType<num>()
                .map((n) => n.toDouble())
                .toList();
            final silList =
                ((map['silenceBoundariesMs'] as List<dynamic>?) ?? const [])
                    .whereType<num>()
                    .map((n) => n.toInt())
                    .toList();
            final musList =
                ((map['musicBoundariesMs'] as List<dynamic>?) ?? const [])
                    .whereType<num>()
                    .map((n) => n.toInt())
                    .toList();
            allBoundariesMs = [...silList, ...musList]..sort();
            final fpHits = await _matchFingerprints(map, feedUrl: feedUrl);
            fpHitCount = fpHits.length;
            detected.addAll(fpHits);
            await _updateShowPriorBoundaries(feedUrl, map);
            notes.add(
              'Audio envelope: ${rmsPer5Sec.length}x5s buckets, '
              '${silList.length} silence gaps, ${musList.length} music shifts',
            );
          } else {
            notes.add('Native audio scan returned null for downloaded file');
          }
        } catch (e) {
          notes.add('Native audio scan error: $e');
        }
      } else {
        notes.add(
          'Episode not downloaded locally — skipped audio/fingerprint scan',
        );
      }

      // Stage 2b: On-device Speech Recognition DAI anchor alignment & transcript remapping
      emitAnalysisProgress(0.05, 'Checking audio & transcript...');
      var ranSttStage = false;
      if (hadLocalFile &&
          localFilePath != null &&
          localFilePath.isNotEmpty &&
          durationMs > 0) {
        final speechStatus = await checkSpeechStatus();
        final speechState = (speechStatus['status'] as String?) ?? 'unknown';
        final speechMode = (speechStatus['mode'] as String?) ?? 'none';
        notes.add('On-device STT: $speechState ($speechMode)');

        final canTryStt =
            speechState == 'available' || speechState == 'downloadable';
        final hasSpeechPerm = canTryStt
            ? await ensureSpeechPermission()
            : false;
        if (canTryStt && !hasSpeechPerm) {
          notes.add(
            'Audio permission denied — enable microphone permission to run on-device STT for DAI detection & transcript sync',
          );
        }
        if (canTryStt && hasSpeechPerm && effectiveCues.isNotEmpty) {
          ranSttStage = true;
          emitAnalysisProgress(0.15, 'Aligning transcript...');
          await updateAnalysisNotification(
            title: '${notificationPrefix}Aligning transcript',
            body: episode.title,
          );
          final alignResult = await _alignRssTranscriptWithAudio(
            filePath: localFilePath,
            rssCues: effectiveCues,
            durationMs: durationMs,
            boundariesMs: allBoundariesMs,
          );
          emitAnalysisProgress(0.55, 'Transcript aligned');
          notes.addAll(alignResult.notes);
          if (alignResult.daiRanges.isNotEmpty) {
            gapHitCount += alignResult.daiRanges.length;
            detected.addAll(alignResult.daiRanges);
          }
          if (alignResult.remappedCues != null &&
              alignResult.remappedCues!.isNotEmpty) {
            effectiveCues = alignResult.remappedCues!;
            await libraryDb.upsertLocalTranscript(
              episodeId: episode.id,
              source: 'rss_remapped',
              cues: effectiveCues,
              offsetSummary: alignResult.offsetSummary,
            );
          }
        } else if (canTryStt && hasSpeechPerm && effectiveCues.isEmpty) {
          final cached = await libraryDb.getLocalTranscript(episode.id);
          final cachedCues = cached != null
              ? LibraryDb.decodeTranscriptCues(cached.cuesJson)
              : const <TranscriptCue>[];
          if (cachedCues.isNotEmpty) {
            effectiveCues = cachedCues;
            notes.add(
              'Reused cached on-device transcript (${cachedCues.length} cues)',
            );
          } else {
            ranSttStage = true;
            emitAnalysisProgress(0.06, 'Transcribing audio...');
            final generated = await _generateOnDeviceTranscript(
              filePath: localFilePath,
              durationMs: durationMs,
              episodeTitle: episode.title,
              notificationPrefix: notificationPrefix,
              onProgress: (cur, tot) {
                emitAnalysisProgress(
                  0.05 + 0.70 * (cur / tot),
                  'Transcribing $cur/$tot',
                );
              },
            );
            if (generated.silentSkipped > 0) {
              notes.add('Skipped ${generated.silentSkipped} silent chunk(s)');
            }
            if (generated.cues.isNotEmpty) {
              effectiveCues = generated.cues;
              await libraryDb.upsertLocalTranscript(
                episodeId: episode.id,
                source: 'on_device',
                cues: generated.cues,
                offsetSummary: 'generated:${generated.cues.length}',
              );
              notes.add(
                'Generated on-device transcript (${generated.cues.length} cues)',
              );
            } else {
              final errSuffix = generated.firstError != null
                  ? ': ${generated.firstError}'
                  : '';
              notes.add(
                'On-device transcript generation returned 0 cues$errSuffix',
              );
            }
          }
        }
      }

      // Stage 2c: Fallback RMS transcript-gap diagnostic when no DAI anchors matched
      if (effectiveCues.isNotEmpty) {
        final lastCueMs = effectiveCues.last.startTime.inMilliseconds;
        if (durationMs > 0 && durationMs - lastCueMs >= 20000) {
          final driftSec = (durationMs - lastCueMs) ~/ 1000;
          notes.add(
            'DAI drift remaining: audio is +${driftSec}s longer than transcript',
          );
        }
        if (rmsPer5Sec.isNotEmpty && gapHitCount == 0) {
          final gapHits = detectTranscriptGapAds(
            cues: effectiveCues,
            rmsPer5Sec: rmsPer5Sec,
            durationMs: durationMs,
          );
          gapHitCount += gapHits.length;
          detected.addAll(gapHits);
          if (gapHits.isNotEmpty) {
            notes.add(
              'RMS gap check found ${gapHits.length} spoken gap(s) missing from transcript',
            );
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
          final gemStart = ranSttStage ? 0.75 : 0.15;
          final gemSpan = 0.98 - gemStart;
          for (var i = 0; i < chunks.length; i++) {
            emitAnalysisProgress(
              gemStart + (gemSpan * (i / chunks.length)),
              'Scanning chunk ${i + 1}/${chunks.length}',
            );
            await updateAnalysisNotification(
              title:
                  '${notificationPrefix}Scanning ads ${i + 1}/${chunks.length}',
              body: episode.title,
              current: i + 1,
              total: chunks.length,
            );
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
          notes.add(
            'Gemini Nano unavailable ($aiStatus) — used heuristics only',
          );
        }

        final heuristicHits = detectHeuristicAdRanges(
          effectiveCues,
          extraSponsors: sponsors,
        );
        heuristicHitCount = heuristicHits.length;
        detected.addAll(heuristicHits);
        if (heuristicHits.isNotEmpty) {
          notes.add(
            'Keyword/sponsor heuristic found ${heuristicHits.length} candidate(s)',
          );
        }
      } else {
        aiStatus = await checkAiCoreStatus();
        notes.add('No RSS <podcast:transcript> available for this episode');
      }

      final merged = mergeAdRanges(detected);
      final existingSegs = await libraryDb.getAdSegments(episode.id);
      final protectedRanges = existingSegs
          .map((s) => (startMs: s.startMs, endMs: s.endMs, status: s.status))
          .toList(growable: false);
      final filtered = filterOverlappingProtectedRanges(
        merged,
        protectedRanges,
      );
      await libraryDb.clearAutoAdSegments(episode.id);
      if (filtered.isNotEmpty) {
        final now = DateTime.now().millisecondsSinceEpoch;
        final companions = [
          for (final r in filtered)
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
          await _updateShowPriorFromRanges(feedUrl, filtered, durationMs);
        }
      }
      onSegmentsUpdated?.call();

      sw.stop();
      if (await libraryDb.getLocalTranscript(episode.id) == null) {
        await libraryDb.upsertLocalTranscript(
          episodeId: episode.id,
          source: 'analyzed_clean',
          cues: const [],
          offsetSummary: 'clean',
        );
      }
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
        'AdSkip Report [${episode.title}]:\n${report.toDiagnosticText()}',
      );
      emitAnalysisProgress(1.0, 'Finalizing...');
      return report;
    } finally {
      if (analysisProgressNotifier.value?.episodeId == episode.id) {
        analysisProgressNotifier.value = null;
      }
      if (manageNotification) {
        await stopAnalysisNotification();
      }
    }
  }

  Future<void> _processNativeAnalysis({
    required String episodeId,
    required String feedUrl,
    required Map<String, dynamic> analysis,
  }) async {
    final fpHits = await _matchFingerprints(analysis, feedUrl: feedUrl);
    await _updateShowPriorBoundaries(feedUrl, analysis);
    if (fpHits.isEmpty) return;
    final existingSegs = await libraryDb.getAdSegments(episodeId);
    final protectedRanges = existingSegs
        .map((s) => (startMs: s.startMs, endMs: s.endMs, status: s.status))
        .toList(growable: false);
    final filtered = filterOverlappingProtectedRanges(
      mergeAdRanges(fpHits),
      protectedRanges,
    );
    if (filtered.isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    await libraryDb.upsertAdSegments([
      for (final r in filtered)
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

  Future<List<AdRange>> _matchFingerprints(
    Map<String, dynamic> analysis, {
    required String feedUrl,
  }) async {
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
        if (decoded is! List<dynamic>) continue;
        final fpVec = decoded
            .whereType<num>()
            .map((n) => n.toDouble())
            .toList();
        final sim = fingerprintSimilarity(sig, fpVec);
        final isSameShow = fp.feedUrl == feedUrl;
        final matched = isSameShow
            ? sim >= 0.82
            : (sim >= 0.90 && fp.hitCount >= 2);
        if (matched) {
          hits.add(
            AdRange(
              startMs: startMs,
              endMs: math.max(endMs, startMs + fp.durationMs),
              source: 'fingerprint',
              confidence: sim,
              snippet: 'Matched known ${fp.label} [fp:${fp.id}]',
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
        ((analysis['silenceBoundariesMs'] as List<dynamic>?) ?? const [])
            .length;
    final musicCount =
        ((analysis['musicBoundariesMs'] as List<dynamic>?) ?? const []).length;
    final existing = await libraryDb.getShowPrior(feedUrl);
    await libraryDb.upsertShowPrior(
      PodcastShowPriorsCompanion.insert(
        feedUrl: feedUrl,
        avgIntroMs: Value(existing?.avgIntroMs ?? 0),
        avgOutroMs: Value(existing?.avgOutroMs ?? 0),
        adZonesJson: Value(existing?.adZonesJson ?? '[]'),
        musicBoundaryCount: Value(
          (existing?.musicBoundaryCount ?? 0) + musicCount,
        ),
        silenceBoundaryCount: Value(
          (existing?.silenceBoundaryCount ?? 0) + silenceCount,
        ),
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
      if (decoded is List<dynamic>) {
        for (final z in decoded) {
          if (z is List<dynamic> && z.length == 2) {
            zones.add([(z[0] as num).toDouble(), (z[1] as num).toDouble()]);
          }
        }
      }
    } catch (e) {
      AppLogger.instance.log(
        'AdSkip _updateShowPriorFromRanges parse failed ($feedUrl): $e',
        level: 'D',
      );
    }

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
    final fpMatch = RegExp(r'\[fp:([^\]]+)\]').firstMatch(snippet);
    if (fpMatch != null) {
      await libraryDb.deleteAdFingerprint(fpMatch.group(1)!);
    }
    await libraryDb.deleteAdFingerprint('fp:${episode.id}:$startMs-$endMs');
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

  /// Removes a single cue's `[cueStartMs, cueEndMs)` range from [segment],
  /// preserving any remaining ad portions (left and/or right >= 3s) and
  /// recording a negative learning example for the carved-out cue.
  Future<void> markCueNotAd({
    required PodcastAdSegment segment,
    required AudioTrack episode,
    required int cueStartMs,
    required int cueEndMs,
    required String cueText,
  }) async {
    final feedUrl = episode.albumId ?? episode.artist;
    await libraryDb.setAdSegmentStatus(segment.id, 'undone');

    final clampedStart = cueStartMs.clamp(segment.startMs, segment.endMs);
    final clampedEnd = cueEndMs.clamp(clampedStart, segment.endMs);
    final leftValid = clampedStart - segment.startMs >= 3000;
    final rightValid = segment.endMs - clampedEnd >= 3000;

    if (!leftValid && !rightValid) {
      final fpMatch = RegExp(r'\[fp:([^\]]+)\]').firstMatch(segment.snippet);
      if (fpMatch != null) {
        await libraryDb.deleteAdFingerprint(fpMatch.group(1)!);
      }
      await libraryDb.deleteAdFingerprint(
        'fp:${episode.id}:${segment.startMs}-${segment.endMs}',
      );
    } else {
      final now = DateTime.now().millisecondsSinceEpoch;
      final keptStatus = segment.status == 'confirmed' ? 'confirmed' : 'active';
      final newSegs = <PodcastAdSegmentsCompanion>[];
      if (leftValid) {
        newSegs.add(
          PodcastAdSegmentsCompanion.insert(
            id: '${episode.id}:${segment.startMs}-$clampedStart',
            episodeId: episode.id,
            feedUrl: feedUrl,
            startMs: segment.startMs,
            endMs: clampedStart,
            source: segment.source,
            confidence: Value(segment.confidence),
            status: Value(keptStatus),
            snippet: Value(segment.snippet),
            createdAt: now,
          ),
        );
      }
      if (rightValid) {
        newSegs.add(
          PodcastAdSegmentsCompanion.insert(
            id: '${episode.id}:$clampedEnd-${segment.endMs}',
            episodeId: episode.id,
            feedUrl: feedUrl,
            startMs: clampedEnd,
            endMs: segment.endMs,
            source: segment.source,
            confidence: Value(segment.confidence),
            status: Value(keptStatus),
            snippet: Value(segment.snippet),
            createdAt: now,
          ),
        );
      }
      await libraryDb.upsertAdSegments(newSegs);
    }

    await libraryDb.addAdExample(
      id: 'notad:${episode.id}:$cueStartMs-$cueEndMs',
      feedUrl: feedUrl,
      episodeId: episode.id,
      isAd: false,
      snippet: cueText.length > 160 ? cueText.substring(0, 160) : cueText,
      startMs: cueStartMs,
      endMs: cueEndMs,
    );
    onSegmentsUpdated?.call();
  }

  /// Exports all local ad segments (active, user-confirmed false negatives,
  /// user-dismissed false positives), feedback examples, show priors,
  /// fingerprint metadata, and transcripts as pretty-printed JSON for tuning
  /// prompts, keywords, and boundary rules.
  Future<String> exportAdDataJson({
    bool includeFullTranscripts = false,
  }) async {
    final segments = await libraryDb.getAllAdSegments();
    final examples = await libraryDb.getAllAdExamples();
    final priors = await libraryDb.getAllShowPriors();
    final fingerprints = await libraryDb.getAllAdFingerprints();
    final transcripts = await libraryDb.getAllLocalTranscripts();
    final shows = await libraryDb.getPodcasts();
    final episodes = await libraryDb.getAllCachedPodcastEpisodes();

    final showTitles = {for (final s in shows) s.feedUrl: s.title};
    final epMeta = {
      for (final e in episodes)
        e.id: {
          'title': e.title,
          'feedUrl': e.albumId ?? '',
          'showTitle': showTitles[e.albumId ?? ''] ?? e.artist,
          'durationMs': e.duration.inMilliseconds,
        },
    };

    final activeSegs = <Map<String, dynamic>>[];
    final falseNegatives = <Map<String, dynamic>>[];
    final falsePositives = <Map<String, dynamic>>[];

    Map<String, dynamic> formatSeg(PodcastAdSegment s) => {
      'id': s.id,
      'episodeId': s.episodeId,
      'episodeTitle': epMeta[s.episodeId]?['title'] ?? '',
      'feedUrl': s.feedUrl,
      'showTitle': showTitles[s.feedUrl] ?? '',
      'startMs': s.startMs,
      'endMs': s.endMs,
      'source': s.source,
      'confidence': s.confidence,
      'status': s.status,
      'snippet': s.snippet,
      'createdAt': s.createdAt,
    };

    for (final s in segments) {
      if (s.status == 'confirmed') {
        falseNegatives.add(formatSeg(s));
      } else if (s.status == 'undone') {
        falsePositives.add(formatSeg(s));
      } else {
        activeSegs.add(formatSeg(s));
      }
    }

    final exportedTranscripts = <Map<String, dynamic>>[];
    for (final t in transcripts) {
      final cues = LibraryDb.decodeTranscriptCues(t.cuesJson);
      final epSegs = segments.where((s) => s.episodeId == t.episodeId).toList();
      final selectedCues = includeFullTranscripts
          ? cues
          : cues.where((c) {
              final ms = c.startTime.inMilliseconds;
              return epSegs.any(
                (s) => ms >= s.startMs - 15000 && ms <= s.endMs + 15000,
              );
            }).toList();
      exportedTranscripts.add({
        'episodeId': t.episodeId,
        'episodeTitle': epMeta[t.episodeId]?['title'] ?? '',
        'showTitle': epMeta[t.episodeId]?['showTitle'] ?? '',
        'source': t.source,
        'offsetSummary': t.offsetSummary,
        'totalCues': cues.length,
        'exportedCues': selectedCues.length,
        'cues': [
          for (final c in selectedCues)
            {
              'startMs': c.startTime.inMilliseconds,
              'text': c.text,
              if (c.speaker != null && c.speaker!.isNotEmpty)
                'speaker': c.speaker,
            },
        ],
      });
    }

    final payload = {
      'schemaVersion': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'retainAdHistory': includeFullTranscripts,
      'summary': {
        'shows': shows.length,
        'detectedActive': activeSegs.length,
        'userConfirmedFalseNegatives': falseNegatives.length,
        'userDismissedFalsePositives': falsePositives.length,
        'examples': examples.length,
        'priors': priors.length,
        'fingerprints': fingerprints.length,
        'transcripts': transcripts.length,
      },
      'shows': [
        for (final s in shows) {'feedUrl': s.feedUrl, 'title': s.title},
      ],
      'segments': {
        'detectedActive': activeSegs,
        'userConfirmedFalseNegatives': falseNegatives,
        'userDismissedFalsePositives': falsePositives,
      },
      'examples': [
        for (final e in examples)
          {
            'id': e.id,
            'feedUrl': e.feedUrl,
            'showTitle': showTitles[e.feedUrl] ?? '',
            'episodeId': e.episodeId,
            'isAd': e.isAd,
            'startMs': e.startMs,
            'endMs': e.endMs,
            'snippet': e.snippet,
            'createdAt': e.createdAt,
          },
      ],
      'priors': [
        for (final p in priors)
          {
            'feedUrl': p.feedUrl,
            'showTitle': showTitles[p.feedUrl] ?? '',
            'avgIntroMs': p.avgIntroMs,
            'avgOutroMs': p.avgOutroMs,
            'adZonesJson': p.adZonesJson,
            'sampleCount': p.sampleCount,
          },
      ],
      'fingerprints': [
        for (final f in fingerprints)
          {
            'id': f.id,
            'feedUrl': f.feedUrl,
            'showTitle': showTitles[f.feedUrl] ?? '',
            'episodeId': f.episodeId,
            'label': f.label,
            'durationMs': f.durationMs,
            'hitCount': f.hitCount,
          },
      ],
      'transcripts': exportedTranscripts,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Explicit ("Mark as Ad") feedback. Merges with adjacent/overlapping
  /// `user_marked` segments for the same episode (within 5s) so marking
  /// consecutive transcript cues creates one clean contiguous ad block.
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

    var mergedStart = startMs;
    var mergedEnd = endMs;
    var mergedSnippet = snippet;
    if (source == 'user_marked') {
      final existing = await libraryDb.getAdSegments(episode.id);
      final toRemove = <String>[];
      for (final s in existing) {
        if (s.source != 'user_marked' || s.status == 'undone') continue;
        if (s.startMs <= mergedEnd + 5000 && s.endMs >= mergedStart - 5000) {
          mergedStart = math.min(mergedStart, s.startMs);
          mergedEnd = math.max(mergedEnd, s.endMs);
          if (s.snippet.isNotEmpty && mergedSnippet.isEmpty) {
            mergedSnippet = s.snippet;
          }
          toRemove.add(s.id);
        }
      }
      for (final oldId in toRemove) {
        await libraryDb.setAdSegmentStatus(oldId, 'undone');
      }
    }

    final id = '${episode.id}:$mergedStart-$mergedEnd';

    await libraryDb.upsertAdSegments([
      PodcastAdSegmentsCompanion.insert(
        id: id,
        episodeId: episode.id,
        feedUrl: feedUrl,
        startMs: mergedStart,
        endMs: mergedEnd,
        source: source,
        confidence: const Value(1.0),
        status: const Value('confirmed'),
        snippet: Value(mergedSnippet),
        createdAt: now,
      ),
    ]);

    await libraryDb.addAdExample(
      id: 'ad:${episode.id}:$mergedStart-$mergedEnd',
      feedUrl: feedUrl,
      episodeId: episode.id,
      isAd: true,
      snippet: mergedSnippet.isEmpty
          ? 'User-marked ad segment'
          : mergedSnippet,
      startMs: mergedStart,
      endMs: mergedEnd,
    );

    if (isSupportedPlatform &&
        localFilePath != null &&
        localFilePath.isNotEmpty) {
      try {
        final rawSig = await _channel.invokeMethod<List<dynamic>>(
          'extractFingerprint',
          {'filePath': localFilePath, 'startMs': startMs, 'endMs': endMs},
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
      } catch (e) {
        AppLogger.instance.log(
          'AdSkip extractFingerprint failed (${episode.id}): $e',
          level: 'D',
        );
      }
    }

    if (episode.duration.inMilliseconds > 0) {
      await _updateShowPriorFromRanges(feedUrl, [
        AdRange(startMs: startMs, endMs: endMs, source: source),
      ], episode.duration.inMilliseconds);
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

  /// Mean-centered cosine similarity (Pearson correlation) with a flatness
  /// guard so near-constant speech envelopes never produce false matches.
  static double fingerprintSimilarity(List<double> a, List<double> b) {
    final len = math.min(a.length, b.length);
    if (len < 2) return 0.0;
    var sumA = 0.0;
    var sumB = 0.0;
    for (var i = 0; i < len; i++) {
      sumA += a[i];
      sumB += b[i];
    }
    final meanA = sumA / len;
    final meanB = sumB / len;
    var dot = 0.0;
    var varA = 0.0;
    var varB = 0.0;
    for (var i = 0; i < len; i++) {
      final da = a[i] - meanA;
      final db = b[i] - meanB;
      dot += da * db;
      varA += da * da;
      varB += db * db;
    }
    final stdA = math.sqrt(varA / len);
    final stdB = math.sqrt(varB / len);
    if (stdA < 0.02 || stdB < 0.02) return 0.0;
    final denom = math.sqrt(varA) * math.sqrt(varB);
    if (denom < 1e-12) return 0.0;
    return dot / denom;
  }

  /// Returns true when a segment has high enough confidence (or an explicit
  /// source) to auto-skip. Low-confidence keyword hits show a manual pill.
  static bool shouldAutoSkipSegment({
    required String source,
    required double confidence,
  }) {
    if (confidence >= 0.85) return true;
    return source == 'user_marked' ||
        source == 'user_mark' ||
        source == 'fingerprint' ||
        source == 'transcript_gap';
  }

  /// Filters out auto-detected candidates that overlap previously undone or
  /// user-confirmed segments so re-analysis never resurrects dismissed skips.
  static List<AdRange> filterOverlappingProtectedRanges(
    List<AdRange> candidates,
    List<({int startMs, int endMs, String status})> existing,
  ) {
    final protected = existing
        .where((e) => e.status == 'undone' || e.status == 'confirmed')
        .toList(growable: false);
    if (protected.isEmpty) return candidates;
    return candidates
        .where(
          (r) =>
              !protected.any((p) => r.startMs < p.endMs && r.endMs > p.startMs),
        )
        .toList();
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
        if (stopHeadings.any(
          (h) =>
              lowerLine == h || lowerLine == '$h:' || lowerLine.startsWith(h),
        )) {
          break;
        }
        final isBullet =
            line.startsWith('•') ||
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
    int overlapChars = 600,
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
        final overlap = <TranscriptCue>[];
        var ovChars = 0;
        if (overlapChars > 0 && cur.length > 1) {
          for (var k = cur.length - 1; k >= 1; k--) {
            final c = cur[k];
            final cLen = c.text.length + 14;
            if (overlap.isNotEmpty && ovChars + cLen > overlapChars) break;
            overlap.add(c);
            ovChars += cLen;
          }
        }
        cur = overlap.reversed.toList();
        chars = ovChars;
      }
      cur.add(cue);
      chars += len;
    }
    if (cur.isNotEmpty) allChunks.add(cur);
    if (allChunks.length <= maxChunks) return allChunks;

    final selected = <int>{0, allChunks.length - 1};
    final lowerSponsors = sponsors.map((s) => s.toLowerCase()).toList();
    for (
      var i = 1;
      i < allChunks.length - 1 && selected.length < maxChunks;
      i++
    ) {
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
        'Identify ONLY non-content segments to skip (15+ seconds long):',
      )
      ..writeln(
        '1. Paid podcast ad reads / sponsor breaks,',
      )
      ..writeln(
        '2. Host self-promotions (book pre-orders, merch, newsletter, Patreon/membership plugs), and',
      )
      ..writeln(
        '3. Opening intros, cold-open clip teasers, or trailer montages in the first 3 minutes before the main episode conversation begins.',
      )
      ..writeln(
        'BOUNDARY RULE: endMs MUST be the exact timestamp of the FIRST cue where normal episode content resumes. Do NOT include normal conversation after the ad/intro ends.',
      )
      ..writeln(
        'Ignore casual topic mentions, listener boosts/donations, and community events.',
      )
      ..writeln(
        'Return ONLY a JSON array: [{"startMs": int, "endMs": int, "snippet": "short quote"}].',
      )
      ..writeln('If there are no ads, self-promos, or teasers, return [].');

    if (sponsors.isNotEmpty) {
      sb.writeln(
        'Known sponsors listed in episode show notes: ${sponsors.join(', ')}.',
      );
    }
    if (prior != null && prior.sampleCount > 0) {
      sb.writeln(
        'Show priors: avgIntroMs=${prior.avgIntroMs}, avgOutroMs=${prior.avgOutroMs}, adZones=${prior.adZonesJson}.',
      );
    }
    String truncSnippet(String raw) =>
        raw.length > 160 ? raw.substring(0, 160) : raw;
    if (confirmedExamples.isNotEmpty) {
      sb.writeln('Confirmed ad examples from this show:');
      for (final ex in confirmedExamples.take(3)) {
        sb.writeln(
          '- AD: "${truncSnippet(ex.snippet)}" (${ex.startMs}-${ex.endMs}ms)',
        );
      }
    }
    if (falsePositiveExamples.isNotEmpty) {
      sb.writeln('False positives (NOT ads) from this show:');
      for (final ex in falsePositiveExamples.take(2)) {
        sb.writeln(
          '- NOT_AD: "${truncSnippet(ex.snippet)}" (${ex.startMs}-${ex.endMs}ms)',
        );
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
      if (decoded is! List<dynamic>) return const [];
      final out = <AdRange>[];
      for (final item in decoded.whereType<Map<String, dynamic>>()) {
        final s = ((item['startMs'] as num?)?.toInt() ?? 0).clamp(
          0,
          maxDurationMs,
        );
        final e = ((item['endMs'] as num?)?.toInt() ?? 0).clamp(
          0,
          maxDurationMs,
        );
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
    } catch (e) {
      AppLogger.instance.log('AdSkip parseGeminiAdJson failed: $e', level: 'D');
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
            snippet: cue.text.length > 140
                ? cue.text.substring(0, 140)
                : cue.text,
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

  static const _stopWords = <String>{
    'the',
    'and',
    'for',
    'that',
    'this',
    'with',
    'you',
    'your',
    'are',
    'but',
    'not',
    'have',
    'from',
    'they',
    'was',
    'were',
    'been',
    'will',
    'would',
    'can',
    'could',
    'just',
    'like',
    'about',
    'what',
    'when',
    'where',
    'which',
    'there',
    'their',
    'then',
    'than',
    'into',
    'out',
    'all',
    'also',
    'our',
  };

  static List<String> _normalizeWords(String text) {
    final cleaned = text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
    return cleaned
        .split(RegExp(r'\s+'))
        .where((w) => w.length >= 3 && !_stopWords.contains(w))
        .toList();
  }

  static int _snapToNearestBoundary(
    int targetMs,
    List<int> boundariesMs, {
    int toleranceMs = 10000,
  }) {
    if (boundariesMs.isEmpty) return targetMs;
    var best = targetMs;
    var bestDist = toleranceMs + 1;
    for (final b in boundariesMs) {
      final d = (b - targetMs).abs();
      if (d < bestDist) {
        bestDist = d;
        best = b;
      }
    }
    return bestDist <= toleranceMs ? best : targetMs;
  }

  /// Fuzzy-matches a short spoken transcript snippet from [audioMs] against a
  /// sliding ~25s window in [rssCues]. Returns `null` when no window matches
  /// (indicating spoken audio missing from the RSS transcript, i.e. a DAI ad).
  static AnchorMatch? matchAnchorToRss(
    String spokenText,
    int audioMs,
    List<TranscriptCue> rssCues, {
    int? hintRssMs,
    int searchWindowMs = 600000,
    double minScore = 0.22,
  }) {
    if (rssCues.isEmpty) return null;
    final spokenWords = _normalizeWords(spokenText);
    if (spokenWords.length < 4) return null;
    final spokenSet = spokenWords.toSet();
    final spokenBigrams = <String>{
      for (var i = 0; i + 1 < spokenWords.length; i++)
        '${spokenWords[i]}_${spokenWords[i + 1]}',
    };

    var startIdx = 0;
    var endIdx = rssCues.length;
    if (hintRssMs != null) {
      final minT = hintRssMs - searchWindowMs;
      final maxT = hintRssMs + searchWindowMs;
      while (startIdx < rssCues.length &&
          rssCues[startIdx].startTime.inMilliseconds < minT) {
        startIdx++;
      }
      endIdx = startIdx;
      while (endIdx < rssCues.length &&
          rssCues[endIdx].startTime.inMilliseconds <= maxT) {
        endIdx++;
      }
      if (endIdx <= startIdx) {
        startIdx = 0;
        endIdx = rssCues.length;
      }
    }

    AnchorMatch? best;
    for (var i = startIdx; i < endIdx; i++) {
      final winStartMs = rssCues[i].startTime.inMilliseconds;
      final buf = StringBuffer();
      var j = i;
      while (j < endIdx &&
          rssCues[j].startTime.inMilliseconds - winStartMs <= 25000) {
        buf.write(' ');
        buf.write(rssCues[j].text);
        j++;
      }
      final candWords = _normalizeWords(buf.toString());
      if (candWords.length < 3) continue;
      final candSet = candWords.toSet();
      final wordHits = spokenSet.intersection(candSet).length;
      if (wordHits < 3) continue;

      final containment = wordHits / spokenSet.length;
      var bigramScore = 0.0;
      if (spokenBigrams.isNotEmpty) {
        final candBigrams = <String>{
          for (var k = 0; k + 1 < candWords.length; k++)
            '${candWords[k]}_${candWords[k + 1]}',
        };
        bigramScore =
            spokenBigrams.intersection(candBigrams).length /
            spokenBigrams.length;
      }
      final score = (containment * 0.72) + (bigramScore * 0.28);
      if (score >= minScore && (best == null || score > best.score)) {
        best = AnchorMatch(
          audioMs: audioMs,
          rssMs: winStartMs,
          score: score,
          spokenText: spokenText,
        );
      }
    }
    return best;
  }

  /// Encodes matched audio/RSS anchors as compact JSON for persistence in
  /// `PodcastLocalTranscripts.offsetSummary`.
  static String encodeAnchors(List<AnchorMatch> anchors) {
    final sorted = List<AnchorMatch>.from(anchors)
      ..sort((a, b) {
        final c = a.rssMs.compareTo(b.rssMs);
        return c != 0 ? c : a.audioMs.compareTo(b.audioMs);
      });
    return jsonEncode([
      for (final a in sorted) {'a': a.audioMs, 'r': a.rssMs},
    ]);
  }

  /// Decodes anchors persisted by [encodeAnchors]. Returns empty if legacy format.
  static List<AnchorMatch> decodeAnchors(String offsetSummary) {
    final trimmed = offsetSummary.trim();
    if (!trimmed.startsWith('[')) return const [];
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! List<dynamic>) return const [];
      final out = <AnchorMatch>[];
      for (final item in decoded) {
        if (item is! Map<dynamic, dynamic>) continue;
        final a = (item['a'] as num?)?.toInt();
        final r = (item['r'] as num?)?.toInt();
        if (a == null || r == null) continue;
        out.add(AnchorMatch(audioMs: a, rssMs: r, score: 1.0));
      }
      out.sort((x, y) {
        final c = x.rssMs.compareTo(y.rssMs);
        return c != 0 ? c : x.audioMs.compareTo(y.audioMs);
      });
      return out;
    } catch (e) {
      AppLogger.instance.log('AdSkip decodeAnchors failed: $e', level: 'D');
      return const [];
    }
  }

  /// Remaps a single RSS timestamp (cue or chapter) onto the downloaded MP3
  /// timeline using a piecewise offset map built from [anchors].
  static Duration remapTimestamp(Duration rssTime, List<AnchorMatch> anchors) {
    if (anchors.isEmpty) return rssTime;
    final sorted = List<AnchorMatch>.from(anchors)
      ..sort((a, b) {
        final c = a.rssMs.compareTo(b.rssMs);
        return c != 0 ? c : a.audioMs.compareTo(b.audioMs);
      });
    final rssMs = rssTime.inMilliseconds;
    int offset;
    if (sorted.length == 1 || rssMs <= sorted.first.rssMs) {
      offset = sorted.first.offsetMs;
    } else if (rssMs >= sorted.last.rssMs) {
      offset = sorted.last.offsetMs;
    } else {
      offset = sorted.last.offsetMs;
      for (var i = 0; i + 1 < sorted.length; i++) {
        final a = sorted[i];
        final b = sorted[i + 1];
        if (rssMs >= a.rssMs && rssMs <= b.rssMs) {
          final delta = b.offsetMs - a.offsetMs;
          if (delta.abs() < 10000) {
            final span = (b.rssMs - a.rssMs).clamp(1, 1 << 30);
            final frac = (rssMs - a.rssMs) / span;
            offset = (a.offsetMs + delta * frac).round();
          } else {
            final mid = (a.rssMs + b.rssMs) ~/ 2;
            offset = rssMs < mid ? a.offsetMs : b.offsetMs;
          }
          break;
        }
      }
    }
    return Duration(milliseconds: math.max(0, rssMs + offset));
  }

  /// Remaps every RSS transcript cue timestamp onto the actual downloaded MP3
  /// timeline using a piecewise offset map built from matched audio anchors.
  static List<TranscriptCue> remapRssCues(
    List<TranscriptCue> rssCues,
    List<AnchorMatch> anchors,
  ) {
    if (rssCues.isEmpty || anchors.isEmpty) return rssCues;
    final sorted = List<AnchorMatch>.from(anchors)
      ..sort((a, b) {
        final c = a.rssMs.compareTo(b.rssMs);
        return c != 0 ? c : a.audioMs.compareTo(b.audioMs);
      });
    return [
      for (final c in rssCues)
        TranscriptCue(
          startTime: remapTimestamp(c.startTime, sorted),
          text: c.text,
          speaker: c.speaker,
        ),
    ];
  }

  Future<
    ({
      List<AdRange> daiRanges,
      List<TranscriptCue>? remappedCues,
      String offsetSummary,
      List<String> notes,
    })
  >
  _alignRssTranscriptWithAudio({
    required String filePath,
    required List<TranscriptCue> rssCues,
    required int durationMs,
    required List<int> boundariesMs,
  }) async {
    final notes = <String>[];
    final daiRanges = <AdRange>[];
    final anchors = <AnchorMatch>[];

    String? firstSttError;
    var loggedFirstProbe = false;
    String preview(String s) => s.length > 60 ? '${s.substring(0, 60)}...' : s;

    Future<({AnchorMatch? match, String? text})> probe(
      int audioMs, {
      int windowMs = 18000,
      int? hintRssMs,
    }) async {
      final res = await transcribeAudioWindowDetailed(
        filePath,
        startMs: audioMs,
        durationMs: windowMs,
      );
      if (!loggedFirstProbe) {
        loggedFirstProbe = true;
        notes.add(
          'STT probe @ ${audioMs ~/ 1000}s: mode=${res.mode}, '
          'bytes=${res.bytes}, len=${res.text.length}'
          '${res.error != null ? ", err=${res.error}" : ""}',
        );
      }
      if (!res.ok && res.text.isEmpty) {
        if (firstSttError == null && res.error != null) {
          firstSttError = res.error;
          notes.add(
            'STT error @ ${audioMs ~/ 1000}s (${res.mode}, ${res.bytes}B): '
            '${res.error}',
          );
        }
        return (match: null, text: null);
      }
      final text = res.text;
      if (text.isEmpty) {
        return (match: null, text: '');
      }
      var match = matchAnchorToRss(
        text,
        audioMs,
        rssCues,
        hintRssMs: hintRssMs,
      );
      if (match == null && hintRssMs != null) {
        match = matchAnchorToRss(text, audioMs, rssCues);
      }
      return (match: match, text: text);
    }

    // 1. Pre-roll probes: stop as soon as we lock onto the show content.
    final preRollProbes = [0, 25000, 50000, 75000];
    AnchorMatch? firstMatch;
    final preRollSnippets = <String>[];
    for (final t in preRollProbes) {
      if (t + 10000 >= durationMs) break;
      final res = await probe(t, hintRssMs: t);
      if (res.match != null) {
        firstMatch = res.match;
        anchors.add(res.match!);
        notes.add(
          'Anchor @ ${t ~/ 1000}s → RSS ${res.match!.rssMs ~/ 1000}s '
          '(offset ${res.match!.offsetMs ~/ 1000}s, score ${res.match!.score.toStringAsFixed(2)}) '
          '"${preview(res.text ?? '')}"',
        );
        break;
      } else if (res.text != null && res.text!.isNotEmpty) {
        preRollSnippets.add(res.text!);
        notes.add(
          'Pre-roll @ ${t ~/ 1000}s unmatched (likely DAI): "${preview(res.text!)}"',
        );
      }
    }

    // 2. Body probes every 8 minutes.
    var lastOffset = firstMatch?.offsetMs ?? 0;
    final unmatchedBodyProbes = <({int audioMs, String text})>[];
    const stepMs = 480000;
    for (var t = stepMs; t + 25000 < durationMs; t += stepMs) {
      final res = await probe(t, hintRssMs: t - lastOffset);
      if (res.match != null) {
        anchors.add(res.match!);
        lastOffset = res.match!.offsetMs;
        notes.add(
          'Anchor @ ${t ~/ 1000}s → RSS ${res.match!.rssMs ~/ 1000}s '
          '(offset ${res.match!.offsetMs ~/ 1000}s, score ${res.match!.score.toStringAsFixed(2)})',
        );
      } else if (res.text != null && res.text!.isNotEmpty) {
        unmatchedBodyProbes.add((audioMs: t, text: res.text!));
        notes.add(
          'Body probe @ ${t ~/ 1000}s unmatched (likely DAI): "${preview(res.text!)}"',
        );
      }
    }

    // 2b. Pre-roll DAI (including long pre-rolls > 75s caught by earliest body anchor).
    anchors.sort((a, b) => a.audioMs.compareTo(b.audioMs));
    final refinedAnchors = List<AnchorMatch>.from(anchors);
    final earliestAnchor = anchors.isNotEmpty ? anchors.first : null;
    int plateauMedianOffset(AnchorMatch refAnchor) {
      final vals =
          anchors
              .where((x) => (x.offsetMs - refAnchor.offsetMs).abs() <= 10000)
              .map((x) => x.offsetMs)
              .toList()
            ..sort();
      if (vals.isEmpty) return refAnchor.offsetMs;
      return vals[vals.length ~/ 2];
    }

    if (earliestAnchor != null && earliestAnchor.offsetMs >= 12000) {
      final preOffset = plateauMedianOffset(earliestAnchor);
      final daiEnd = _snapToNearestBoundary(
        math.max(15000, preOffset - 2000),
        boundariesMs,
        toleranceMs: 6000,
      );
      final combinedPre = preRollSnippets.isNotEmpty
          ? preRollSnippets.join(' ')
          : 'Dynamic pre-roll ad (+${daiEnd ~/ 1000}s)';
      daiRanges.add(
        AdRange(
          startMs: 0,
          endMs: daiEnd,
          source: 'dai_transcript_diff',
          confidence: 0.95,
          snippet: combinedPre.length > 600
              ? combinedPre.substring(0, 600)
              : combinedPre,
        ),
      );
      refinedAnchors.add(AnchorMatch(audioMs: daiEnd, rssMs: 0, score: 1.0));
      notes.add(
        'Pre-roll DAI detected: 0s – ${daiEnd ~/ 1000}s (+${daiEnd ~/ 1000}s)',
      );
    }

    // 3. Binary search wherever consecutive anchors show an offset jump >= 15s.
    for (var i = 0; i + 1 < anchors.length; i++) {
      final a = anchors[i];
      final b = anchors[i + 1];
      final rawJumpMs = b.offsetMs - a.offsetMs;
      if (rawJumpMs < 15000) continue;
      final beforeOffset = plateauMedianOffset(a);
      final afterOffset = plateauMedianOffset(b);
      final jumpMs = math.max(15000, afterOffset - beforeOffset);

      notes.add(
        'DAI jump detected (+${jumpMs ~/ 1000}s) between '
        '${a.audioMs ~/ 1000}s and ${b.audioMs ~/ 1000}s — binary searching',
      );
      var lo = a.audioMs;
      var hi = b.audioMs;
      final daiSnippets = <String>[];
      int? uStart;

      // Reuse any unmatched body probe already inside (lo, hi).
      for (final u in unmatchedBodyProbes) {
        if (u.audioMs > lo && u.audioMs < hi) {
          uStart = u.audioMs;
          daiSnippets.add(u.text);
          break;
        }
      }

      // Phase 1: find a confirmed spoken interior unmatched point u (>=4 words),
      // while narrowing lo (confirmed pre-DAI) and hi (confirmed post-DAI).
      if (uStart == null) {
        for (var iter = 0; iter < 4 && hi - lo > 30000; iter++) {
          final mid = (lo + hi) ~/ 2;
          final res = await probe(mid, hintRssMs: mid - a.offsetMs);
          if (res.match != null &&
              (res.match!.offsetMs - a.offsetMs).abs() < 12000) {
            refinedAnchors.add(res.match!);
            lo = mid;
          } else if (res.match != null &&
              (res.match!.offsetMs - b.offsetMs).abs() < 12000) {
            refinedAnchors.add(res.match!);
            hi = mid;
          } else if (res.text != null &&
              _normalizeWords(res.text!).length >= 4) {
            daiSnippets.add(res.text!);
            uStart = mid;
            break;
          } else {
            // Silence/music/short clip — inconclusive; do not shrink lo or hi.
            break;
          }
        }
      }

      // Phase 2: tighten BOTH left edge [lo, edgeHi] and right edge [edgeLo, hi]
      // only moving edges on confirmed match or confirmed spoken (>=4 words) DAI.
      var edgeHi = uStart ?? hi;
      var edgeLo = uStart ?? lo;
      if (uStart != null) {
        for (var iter = 0; iter < 3 && edgeHi - lo > 15000; iter++) {
          final mid = (lo + edgeHi) ~/ 2;
          final res = await probe(mid, hintRssMs: mid - a.offsetMs);
          if (res.match != null &&
              (res.match!.offsetMs - a.offsetMs).abs() < 12000) {
            refinedAnchors.add(res.match!);
            lo = mid;
          } else if (res.text != null &&
              _normalizeWords(res.text!).length >= 4) {
            daiSnippets.insert(0, res.text!);
            edgeHi = mid;
          } else {
            break;
          }
        }
        for (var iter = 0; iter < 3 && hi - edgeLo > 15000; iter++) {
          final mid = (edgeLo + hi) ~/ 2;
          final res = await probe(mid, hintRssMs: mid - b.offsetMs);
          if (res.match != null &&
              (res.match!.offsetMs - b.offsetMs).abs() < 12000) {
            refinedAnchors.add(res.match!);
            hi = mid;
          } else if (res.text != null &&
              _normalizeWords(res.text!).length >= 4) {
            daiSnippets.add(res.text!);
            edgeLo = mid;
          } else {
            break;
          }
        }
      }

      final minStart = lo;
      final maxStart = math.max(lo, hi - jumpMs);
      var rawStart = (hi - lo <= jumpMs + 25000)
          ? (lo + (hi - jumpMs)) ~/ 2
          : (uStart != null ? edgeHi : (lo + hi) ~/ 2);
      rawStart = rawStart.clamp(minStart, maxStart);
      if (uStart != null) {
        final minCover = math.max(minStart, uStart - jumpMs + 5000);
        rawStart = rawStart.clamp(
          minCover,
          math.max(minCover, math.min(uStart, maxStart)),
        );
      }
      final validStartBounds = boundariesMs
          .where(
            (bMs) => bMs >= minStart && bMs <= math.min(maxStart + 6000, hi),
          )
          .toList();
      final snappedStart = _snapToNearestBoundary(
        rawStart,
        validStartBounds,
        toleranceMs: 6000,
      );
      final snappedEnd = _snapToNearestBoundary(
        snappedStart + jumpMs,
        boundariesMs,
        toleranceMs: 5000,
      );
      final finalEnd = math.min(
        hi + 6000,
        math.max(snappedStart + 15000, snappedEnd),
      );
      final combinedMid = daiSnippets.isNotEmpty
          ? daiSnippets.join(' ')
          : 'Dynamic mid-roll ad (+${jumpMs ~/ 1000}s)';
      daiRanges.add(
        AdRange(
          startMs: snappedStart,
          endMs: finalEnd,
          source: 'dai_transcript_diff',
          confidence: 0.92,
          snippet: combinedMid.length > 600
              ? combinedMid.substring(0, 600)
              : combinedMid,
        ),
      );
      // Pin exact before/after boundary anchors so remapRssCues steps right at the DAI.
      final splitRssMs = math.max(0, snappedStart - beforeOffset);
      refinedAnchors.add(
        AnchorMatch(audioMs: snappedStart, rssMs: splitRssMs, score: 1.0),
      );
      refinedAnchors.add(
        AnchorMatch(audioMs: finalEnd, rssMs: splitRssMs + 1, score: 1.0),
      );
      notes.add(
        'Mid-roll DAI pinned: ${snappedStart ~/ 1000}s – ${finalEnd ~/ 1000}s (+${jumpMs ~/ 1000}s)',
      );
    }

    // 4. Post-roll probe near the end of the episode.
    if (durationMs > 90000) {
      final postT = durationMs - 35000;
      final res = await probe(postT, hintRssMs: postT - lastOffset);
      if (res.match == null && res.text != null && res.text!.isNotEmpty) {
        final remappedLastMs =
            rssCues.last.startTime.inMilliseconds + lastOffset;
        if (durationMs - remappedLastMs >= 15000) {
          final start = _snapToNearestBoundary(
            math.max(0, remappedLastMs),
            boundariesMs,
            toleranceMs: 6000,
          );
          daiRanges.add(
            AdRange(
              startMs: start,
              endMs: durationMs,
              source: 'dai_transcript_diff',
              confidence: 0.88,
              snippet: res.text!.length > 600
                  ? res.text!.substring(0, 600)
                  : res.text!,
            ),
          );
          notes.add('Post-roll @ ${postT ~/ 1000}s unmatched (likely DAI)');
        }
      }
    }

    if (refinedAnchors.isEmpty) {
      notes.add('No RSS anchors matched — kept original RSS timestamps');
      return (
        daiRanges: daiRanges,
        remappedCues: null,
        offsetSummary: 'unmatched',
        notes: notes,
      );
    }

    refinedAnchors.sort((a, b) {
      final c = a.rssMs.compareTo(b.rssMs);
      return c != 0 ? c : a.audioMs.compareTo(b.audioMs);
    });
    // Smooth non-synthetic anchors onto their plateau median offset to kill ±4s probe jitter.
    final smoothedAnchors = [
      for (final anchor in refinedAnchors)
        if (anchor.score >= 0.999)
          anchor
        else
          AnchorMatch(
            audioMs: math.max(0, anchor.rssMs + plateauMedianOffset(anchor)),
            rssMs: anchor.rssMs,
            score: anchor.score,
            spokenText: anchor.spokenText,
          ),
    ];
    final remapped = remapRssCues(rssCues, smoothedAnchors);
    final summary = encodeAnchors(smoothedAnchors);
    notes.add(
      'Remapped ${remapped.length} RSS cues using ${smoothedAnchors.length} anchor(s)',
    );
    return (
      daiRanges: daiRanges,
      remappedCues: remapped,
      offsetSummary: summary,
      notes: notes,
    );
  }

  Future<({List<TranscriptCue> cues, String? firstError, int silentSkipped})>
  _generateOnDeviceTranscript({
    required String filePath,
    required int durationMs,
    String episodeTitle = '',
    String notificationPrefix = '',
    int chunkMs = 30000,
    int maxDurationMs = 6 * 60 * 60 * 1000,
    void Function(int current, int total)? onProgress,
  }) async {
    if (isSupportedPlatform) {
      try {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'transcribeAudioFull',
          {
            'filePath': filePath,
            'durationMs': durationMs,
            'chunkMs': chunkMs,
            'maxDurationMs': maxDurationMs,
            'episodeTitle': episodeTitle,
            'notificationPrefix': notificationPrefix,
          },
        );
        if (raw != null) {
          final rawCues = (raw['cues'] as List<dynamic>?) ?? const [];
          final cues = <TranscriptCue>[];
          for (final item in rawCues) {
            if (item is Map<dynamic, dynamic>) {
              final startMs = (item['startMs'] as num?)?.toInt() ?? 0;
              final text = (item['text'] as String?)?.trim() ?? '';
              if (text.isNotEmpty) {
                cues.add(
                  TranscriptCue(
                    startTime: Duration(milliseconds: startMs),
                    text: text,
                  ),
                );
              }
            }
          }
          return (
            cues: cues,
            firstError: raw['firstError'] as String?,
            silentSkipped: (raw['silentSkipped'] as num?)?.toInt() ?? 0,
          );
        }
      } catch (e) {
        AppLogger.instance.log(
          'AdSkip transcribeAudioFull failed: $e',
          level: 'D',
        );
      }
    }

    final limitMs = math.min(durationMs, maxDurationMs);
    final totalChunks = ((limitMs - 3000 + chunkMs - 1) ~/ chunkMs).clamp(
      1,
      9999,
    );
    final cues = <TranscriptCue>[];
    String? firstError;
    var chunkIndex = 0;
    for (var start = 0; start + 3000 < limitMs; start += chunkMs) {
      chunkIndex++;
      onProgress?.call(chunkIndex, totalChunks);
      await updateAnalysisNotification(
        title: '${notificationPrefix}Transcribing $chunkIndex/$totalChunks',
        body: episodeTitle,
        current: chunkIndex,
        total: totalChunks,
      );
      final span = math.min(chunkMs, limitMs - start);
      final res = await transcribeAudioWindowDetailed(
        filePath,
        startMs: start,
        durationMs: span,
      );
      if (!res.ok && res.text.isEmpty) {
        firstError ??= res.error;
      } else if (res.text.trim().isNotEmpty) {
        cues.add(
          TranscriptCue(
            startTime: Duration(milliseconds: start),
            text: res.text.trim(),
          ),
        );
      }
    }
    return (cues: cues, firstError: firstError, silentSkipped: 0);
  }
}
