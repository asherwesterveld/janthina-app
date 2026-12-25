import 'package:dio/dio.dart';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
import '../models/media_models.dart';

class LyricLine {
  const LyricLine({required this.text, this.start});

  final String text;
  final Duration? start;
}

class LyricsResult {
  const LyricsResult({
    required this.lines,
    required this.isSynced,
    required this.source,
  });

  final List<LyricLine> lines;
  final bool isSynced;
  final String source;
}

class LyricsService {
  LyricsService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 8),
              headers: {'User-Agent': 'Janthina/0.1.0 (https://janthina.app)'},
            ),
          );

  final Dio _dio;
  final Map<String, LyricsResult?> _cache = {};

  Future<LyricsResult?> getLyrics(
    AudioTrack track,
    JellyfinClient jellyfin, {
    bool allowExternalFallback = true,
  }) async {
    if (track.kind != MediaKind.music) return null;
    final cached = _cache[track.id];
    if (cached != null) return cached;
    if (_cache.containsKey(track.id) && allowExternalFallback) return null;

    // 1. Try Jellyfin native lyrics endpoint first
    if (jellyfin.isAuthenticated) {
      final jfLyrics = await jellyfin.getLyrics(track.id);
      if (jfLyrics != null && jfLyrics.lines.isNotEmpty) {
        _cache[track.id] = jfLyrics;
        return jfLyrics;
      }
    }

    if (!allowExternalFallback) {
      return null;
    }

    // 2. Fallback to free LRCLIB API
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://lrclib.net/api/get',
        queryParameters: {
          'track_name': track.title,
          'artist_name': track.artist.split(',').first.trim(),
          if (track.album != null) 'album_name': track.album,
          if (track.duration > Duration.zero)
            'duration': track.duration.inSeconds,
        },
      );
      final data = res.data;
      if (data != null) {
        final synced = data['syncedLyrics'] as String?;
        if (synced != null && synced.trim().isNotEmpty) {
          final parsed = parseLrc(synced);
          if (parsed.isNotEmpty) {
            final result = LyricsResult(
              lines: parsed,
              isSynced: true,
              source: 'LRCLIB',
            );
            _cache[track.id] = result;
            return result;
          }
        }
        final plain = data['plainLyrics'] as String?;
        if (plain != null && plain.trim().isNotEmpty) {
          final result = LyricsResult(
            lines: plain
                .split('\n')
                .map((l) => LyricLine(text: l.trim()))
                .where((l) => l.text.isNotEmpty)
                .toList(),
            isSynced: false,
            source: 'LRCLIB',
          );
          _cache[track.id] = result;
          return result;
        }
      }
    } catch (e) {
      // No lyrics found
      AppLogger.instance.log('LRCLIB lyrics lookup failed: $e', level: 'D');
    }

    _cache[track.id] = null;
    return null;
  }

  static List<LyricLine> parseLrc(String lrc) {
    final regex = RegExp(r'\[(\d+):(\d+)(?:\.(\d+))?\]\s*(.*)');
    final out = <LyricLine>[];
    for (final raw in lrc.split('\n')) {
      final m = regex.firstMatch(raw.trim());
      if (m == null) continue;
      final min = int.parse(m.group(1)!);
      final sec = int.parse(m.group(2)!);
      final fracStr = m.group(3) ?? '0';
      final ms = fracStr.length == 2
          ? int.parse(fracStr) * 10
          : int.parse(fracStr.padRight(3, '0').substring(0, 3));
      final text = m.group(4)?.trim() ?? '';
      if (text.isEmpty) continue;
      out.add(
        LyricLine(
          text: text,
          start: Duration(minutes: min, seconds: sec, milliseconds: ms),
        ),
      );
    }
    return out;
  }
}
