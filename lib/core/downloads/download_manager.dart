import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../api/stream_resolver.dart';
import '../models/media_models.dart';
import '../storage/app_database.dart' show DownloadsCompanion;
import '../storage/library_db.dart';

class DownloadedItem {
  const DownloadedItem({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.localPath,
    required this.relativePath,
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
  final String relativePath;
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
        'relativePath': relativePath,
        'sizeBytes': sizeBytes,
        'kind': kind.name,
        'durationMs': durationMs,
        'downloadedAt': downloadedAt.toIso8601String(),
        'isSmart': isSmart,
      };

  factory DownloadedItem.fromJson(Map<String, dynamic> json) {
    final abs = (json['localPath'] as String?) ?? '';
    final rel = (json['relativePath'] as String?) ?? abs;
    return DownloadedItem(
      trackId: json['trackId'] as String,
      title: json['title'] as String,
      artist: json['artist'] as String,
      album: json['album'] as String?,
      albumId: json['albumId'] as String?,
      artistId: json['artistId'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
      localPath: abs,
      relativePath: rel,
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
  DownloadManager._(
    this._db,
    this._docsDirPath, {
    Dio? dio,
    this.streamResolver,
  }) : _dio = dio ??
            Dio(BaseOptions(receiveTimeout: const Duration(minutes: 5)));

  final LibraryDb _db;
  final String _docsDirPath;
  final Dio _dio;
  StreamResolver? streamResolver;

  final ValueNotifier<DownloadsState> stateNotifier =
      ValueNotifier<DownloadsState>(const DownloadsState());

  DownloadsState get state => stateNotifier.value;

  static Future<DownloadManager> open(
    LibraryDb db, {
    Dio? dio,
    StreamResolver? streamResolver,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final mgr = DownloadManager._(
      db,
      dir.path,
      dio: dio,
      streamResolver: streamResolver,
    );
    await mgr._load();
    return mgr;
  }

  void setStreamResolver(StreamResolver resolver) {
    streamResolver = resolver;
  }

  Future<void> _load() async {
    final rows = await _db.getDownloads();
    final map = <String, DownloadedItem>{};
    for (final row in rows) {
      final absPath = p.join(_docsDirPath, row.relativePath);
      if (File(absPath).existsSync()) {
        map[row.trackId] = DownloadedItem(
          trackId: row.trackId,
          title: row.title,
          artist: row.artist,
          album: row.album,
          albumId: row.albumId,
          artistId: row.artistId,
          artworkUrl: row.artworkUrl,
          localPath: absPath,
          relativePath: row.relativePath,
          sizeBytes: row.sizeBytes,
          kind: MediaKind.values.firstWhere(
            (k) => k.name == row.kind,
            orElse: () => MediaKind.music,
          ),
          durationMs: row.durationMs,
          downloadedAt: DateTime.fromMillisecondsSinceEpoch(row.downloadedAt),
          isSmart: row.isSmart,
        );
      } else {
        await _db.deleteDownloadRecord(row.trackId);
      }
    }
    stateNotifier.value = DownloadsState(items: map);
  }

  /// Fast in-memory lookup (file existence is verified once during [open]).
  String? getLocalPath(String trackId) => state.items[trackId]?.localPath;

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

    final dlDir = Directory(p.join(_docsDirPath, 'downloads'));
    if (!dlDir.existsSync()) {
      await dlDir.create(recursive: true);
    }
    final safeId = _safeFilename(track.id);
    final relativePath = p.join('downloads', '$safeId.audio');
    final filePath = p.join(_docsDirPath, relativePath);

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
      final now = DateTime.now();
      final record = DownloadedItem(
        trackId: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        albumId: track.albumId,
        artistId: track.artistId,
        artworkUrl: track.artworkUrl,
        localPath: filePath,
        relativePath: relativePath,
        sizeBytes: size,
        kind: track.kind,
        durationMs: track.duration.inMilliseconds,
        downloadedAt: now,
        isSmart: isSmart,
      );

      await _db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: record.trackId,
          title: record.title,
          artist: record.artist,
          album: Value(record.album),
          albumId: Value(record.albumId),
          artistId: Value(record.artistId),
          artworkUrl: Value(record.artworkUrl),
          relativePath: record.relativePath,
          sizeBytes: record.sizeBytes,
          kind: record.kind.name,
          durationMs: Value(record.durationMs),
          isSmart: Value(record.isSmart),
          downloadedAt: now.millisecondsSinceEpoch,
          updatedAt: now.millisecondsSinceEpoch,
        ),
      );

      final nextItems = Map<String, DownloadedItem>.from(state.items)
        ..[track.id] = record;
      final nextProg = Map<String, double>.from(state.progress)
        ..remove(track.id);
      stateNotifier.value = DownloadsState(items: nextItems, progress: nextProg);
      await _enforceCap(maxCapMb);
    } catch (e) {
      debugPrint('Download failed for ${track.title}: $e');
      final nextProg = Map<String, double>.from(state.progress)
        ..remove(track.id);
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
    await _db.deleteDownloadRecord(trackId);
    final nextItems = Map<String, DownloadedItem>.from(state.items)
      ..remove(trackId);
    stateNotifier.value = DownloadsState(
      items: nextItems,
      progress: state.progress,
    );
  }

  Future<void> clearAll() async {
    for (final item in state.items.values) {
      final f = File(item.localPath);
      if (f.existsSync()) {
        await f.delete();
      }
    }
    await _db.clearDownloadRecords();
    stateNotifier.value = const DownloadsState();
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
