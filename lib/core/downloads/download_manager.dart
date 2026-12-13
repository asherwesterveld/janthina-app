import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../api/stream_resolver.dart';
import '../models/media_models.dart';

class DownloadedItem {
  const DownloadedItem({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.localPath,
    required this.sizeBytes,
    required this.kind,
    required this.downloadedAt,
    this.album,
    this.albumId,
    this.artistId,
    this.artworkUrl,
    this.durationMs = 0,
    this.isSmart = false,
  });

  final String trackId;
  final String title;
  final String artist;
  final String? album;
  final String? albumId;
  final String? artistId;
  final String? artworkUrl;
  final String localPath;
  final int sizeBytes;
  final MediaKind kind;
  final int durationMs;
  final DateTime downloadedAt;
  final bool isSmart;

  AudioTrack toAudioTrack() => AudioTrack(
        id: trackId,
        title: title,
        artist: artist,
        album: album,
        albumId: albumId,
        artistId: artistId,
        source: kind == MediaKind.podcast
            ? MediaSource.podcast
            : MediaSource.jellyfin,
        artworkUrl: artworkUrl,
        duration: Duration(milliseconds: durationMs),
        kind: kind,
      );

  Map<String, dynamic> toJson() => {
        'trackId': trackId,
        'title': title,
        'artist': artist,
        'album': album,
        'albumId': albumId,
        'artistId': artistId,
        'artworkUrl': artworkUrl,
        'localPath': localPath,
        'sizeBytes': sizeBytes,
        'kind': kind.name,
        'durationMs': durationMs,
        'downloadedAt': downloadedAt.toIso8601String(),
        'isSmart': isSmart,
      };

  factory DownloadedItem.fromJson(Map<String, dynamic> json) {
    return DownloadedItem(
      trackId: json['trackId'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String,
      album: json['album'] as String?,
      albumId: json['albumId'] as String?,
      artistId: json['artistId'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
      localPath: json['localPath'] as String,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      kind: MediaKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaKind.music,
      ),
      durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
      downloadedAt: DateTime.tryParse(json['downloadedAt'] as String? ?? '') ??
          DateTime.now(),
      isSmart: (json['isSmart'] as bool?) ?? false,
    );
  }
}

class DownloadsState {
  const DownloadsState({
    this.items = const {},
    this.progress = const {},
  });

  final Map<String, DownloadedItem> items;
  final Map<String, double> progress;

  int get totalBytes =>
      items.values.fold<int>(0, (sum, e) => sum + e.sizeBytes);

  String get formattedTotalSize {
    final mb = totalBytes / (1024 * 1024);
    if (mb >= 1024) return '${(mb / 1024).toStringAsFixed(2)} GB';
    return '${mb.toStringAsFixed(1)} MB';
  }

  bool isDownloaded(String trackId) => items.containsKey(trackId);
  bool isDownloading(String trackId) => progress.containsKey(trackId);
}

class DownloadManager {
  DownloadManager(this._prefs, {Dio? dio, this.streamResolver})
      : _dio = dio ?? Dio(BaseOptions(receiveTimeout: const Duration(minutes: 5))) {
    _load();
  }

  final SharedPreferences _prefs;
  final Dio _dio;
  StreamResolver? streamResolver;
  static const _key = 'janthina_downloads_v1';

  void setStreamResolver(StreamResolver resolver) {
    streamResolver = resolver;
  }

  final ValueNotifier<DownloadsState> stateNotifier =
      ValueNotifier<DownloadsState>(const DownloadsState());

  DownloadsState get state => stateNotifier.value;

  void _load() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final map = <String, DownloadedItem>{};
      for (final entry in list) {
        final item = DownloadedItem.fromJson(entry as Map<String, dynamic>);
        if (File(item.localPath).existsSync()) {
          map[item.trackId] = item;
        }
      }
      stateNotifier.value = DownloadsState(items: map);
    } catch (_) {}
  }

  Future<void> _persist() async {
    final list = state.items.values.map((e) => e.toJson()).toList();
    await _prefs.setString(_key, jsonEncode(list));
  }

  String? getLocalPath(String trackId) {
    final item = state.items[trackId];
    if (item == null) return null;
    if (!File(item.localPath).existsSync()) return null;
    return item.localPath;
  }

  static String _safeFilename(String trackId) {
    final sanitized = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (sanitized.length <= 80) return sanitized;
    var hash = 0x811c9dc5;
    for (final b in utf8.encode(trackId)) {
      hash ^= b;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return '${sanitized.substring(0, 60)}_${hash.toRadixString(16).padLeft(8, '0')}';
  }

  Future<void> downloadTrack(
    AudioTrack track, {
    int maxCapMb = 2048,
    bool isSmart = false,
  }) async {
    if (state.isDownloaded(track.id) || state.isDownloading(track.id)) return;

    final dir = await getApplicationDocumentsDirectory();
    final dlDir = Directory(p.join(dir.path, 'downloads'));
    if (!dlDir.existsSync()) {
      await dlDir.create(recursive: true);
    }
    final safeId = _safeFilename(track.id);
    final filePath = p.join(dlDir.path, '$safeId.audio');

    _setProgress(track.id, 0.01);
    try {
      final resolved = streamResolver?.resolve(
            track,
            target: StreamTarget.download,
          ) ??
          ResolvedStream(url: track.externalUrl ?? '');
      if (resolved.url.isEmpty) {
        throw StateError('No download URL resolved for ${track.title}');
      }
      await _dio.download(
        resolved.url,
        filePath,
        options:
            Options(headers: resolved.headers.isEmpty ? null : resolved.headers),
        onReceiveProgress: (received, total) {
          if (total > 0) {
            _setProgress(track.id, (received / total).clamp(0.01, 0.99));
          }
        },
      );
      final file = File(filePath);
      final size = await file.length();
      final record = DownloadedItem(
        trackId: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        albumId: track.albumId,
        artistId: track.artistId,
        artworkUrl: track.artworkUrl,
        localPath: filePath,
        sizeBytes: size,
        kind: track.kind,
        durationMs: track.duration.inMilliseconds,
        downloadedAt: DateTime.now(),
        isSmart: isSmart,
      );

      final nextItems = Map<String, DownloadedItem>.from(state.items)
        ..[track.id] = record;
      final nextProg = Map<String, double>.from(state.progress)..remove(track.id);
      stateNotifier.value = DownloadsState(items: nextItems, progress: nextProg);
      await _enforceCap(maxCapMb);
      await _persist();
    } catch (e) {
      debugPrint('Download failed for ${track.title}: $e');
      final nextProg = Map<String, double>.from(state.progress)..remove(track.id);
      stateNotifier.value = DownloadsState(items: state.items, progress: nextProg);
      final f = File(filePath);
      if (f.existsSync()) {
        await f.delete();
      }
    }
  }

  Future<void> downloadTracks(
    List<AudioTrack> tracks, {
    int maxCapMb = 2048,
    bool isSmart = false,
  }) async {
    for (final t in tracks) {
      await downloadTrack(t, maxCapMb: maxCapMb, isSmart: isSmart);
    }
  }

  Future<void> deleteDownload(String trackId) async {
    final item = state.items[trackId];
    if (item == null) return;
    final f = File(item.localPath);
    if (f.existsSync()) {
      await f.delete();
    }
    final nextItems = Map<String, DownloadedItem>.from(state.items)
      ..remove(trackId);
    stateNotifier.value = DownloadsState(
      items: nextItems,
      progress: state.progress,
    );
    await _persist();
  }

  Future<void> clearAll() async {
    for (final item in state.items.values) {
      final f = File(item.localPath);
      if (f.existsSync()) {
        await f.delete();
      }
    }
    stateNotifier.value = const DownloadsState();
    await _persist();
  }

  Future<void> _enforceCap(int maxCapMb) async {
    if (maxCapMb <= 0) return;
    final capBytes = maxCapMb * 1024 * 1024;
    if (state.totalBytes <= capBytes) return;
    // Evict smart downloads (oldest first) before manual downloads.
    final sorted = state.items.values.toList()
      ..sort((a, b) {
        if (a.isSmart != b.isSmart) return a.isSmart ? -1 : 1;
        return a.downloadedAt.compareTo(b.downloadedAt);
      });
    for (final oldest in sorted) {
      if (state.totalBytes <= capBytes) break;
      await deleteDownload(oldest.trackId);
    }
  }

  void _setProgress(String trackId, double value) {
    final nextProg = Map<String, double>.from(state.progress)..[trackId] = value;
    stateNotifier.value = DownloadsState(items: state.items, progress: nextProg);
  }
}
