import 'dart:convert';
import 'dart:io';
import 'package:background_downloader/background_downloader.dart';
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
    this.streamResolver,
    this.activeTrackIdProvider,
  });

  final LibraryDb _db;
  final String _docsDirPath;
  StreamResolver? streamResolver;
  String? Function()? activeTrackIdProvider;

  final ValueNotifier<DownloadsState> stateNotifier =
      ValueNotifier<DownloadsState>(const DownloadsState());

  DownloadsState get state => stateNotifier.value;

  static Future<DownloadManager> open(
    LibraryDb db, {
    StreamResolver? streamResolver,
    String? Function()? activeTrackIdProvider,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final mgr = DownloadManager._(
      db,
      dir.path,
      streamResolver: streamResolver,
      activeTrackIdProvider: activeTrackIdProvider,
    );
    await mgr._load();
    return mgr;
  }

  void setStreamResolver(StreamResolver resolver) {
    streamResolver = resolver;
  }

  void setActiveTrackIdProvider(String? Function() provider) {
    activeTrackIdProvider = provider;
  }

  static const _knownAudioExts = {
    '.mp3',
    '.m4b',
    '.m4a',
    '.flac',
    '.ogg',
    '.opus',
    '.wav',
    '.aac',
    '.webm',
  };

  /// Infers a real audio container extension from [url], falling back to a
  /// sensible default for [kind].
  static String inferExtension(String url, MediaKind kind) {
    final parsed = Uri.tryParse(url);
    final path = (parsed?.path ?? url).toLowerCase();
    final dotIdx = path.lastIndexOf('.');
    if (dotIdx >= 0) {
      final candidate = path.substring(dotIdx);
      if (_knownAudioExts.contains(candidate)) return candidate;
    }
    return kind == MediaKind.audiobook ? '.m4b' : '.mp3';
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

    final resolved = streamResolver?.resolve(
          track,
          target: StreamTarget.download,
        ) ??
        ResolvedStream(url: track.externalUrl ?? '');
    if (resolved.url.isEmpty) {
      debugPrint('No download URL resolved for ${track.title}');
      return;
    }

    final dlDir = Directory(p.join(_docsDirPath, 'downloads'));
    if (!dlDir.existsSync()) {
      await dlDir.create(recursive: true);
    }
    final safeId = _safeFilename(track.id);
    final ext = inferExtension(resolved.url, track.kind);
    final filename = '$safeId$ext';
    final relativePath = p.join('downloads', filename);
    final filePath = p.join(_docsDirPath, relativePath);

    _setProgress(track.id, 0.01);
    try {
      final task = DownloadTask(
        url: resolved.url,
        headers: resolved.headers,
        filename: filename,
        directory: 'downloads',
        updates: Updates.statusAndProgress,
        allowPause: true,
        displayName: track.title,
      );
      final result = await FileDownloader().download(
        task,
        onProgress: (progress) {
          if (progress >= 0 && progress <= 1) {
            _setProgress(track.id, progress.clamp(0.01, 0.99));
          }
        },
      );
      if (result.status != TaskStatus.complete) {
        throw StateError('Download ended with status ${result.status}');
      }

      final file = File(filePath);
      final size = file.existsSync() ? await file.length() : 0;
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

  /// Deletes only Jellyfin downloads (music/audiobooks), preserving podcasts.
  Future<void> clearJellyfinDownloads() async {
    final ids = state.items.values
        .where((e) => e.kind != MediaKind.podcast)
        .map((e) => e.trackId)
        .toList();
    for (final id in ids) {
      await deleteDownload(id);
    }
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
    final activeId = activeTrackIdProvider?.call();
    // Evict smart downloads (oldest first) before manual downloads, and never
    // delete the file currently being played.
    final sorted = state.items.values.toList()
      ..sort((a, b) {
        if (a.isSmart != b.isSmart) return a.isSmart ? -1 : 1;
        return a.downloadedAt.compareTo(b.downloadedAt);
      });
    for (final oldest in sorted) {
      if (state.totalBytes <= capBytes) break;
      if (activeId != null && oldest.trackId == activeId) continue;
      await deleteDownload(oldest.trackId);
    }
  }

  void _setProgress(String trackId, double value) {
    final nextProg = Map<String, double>.from(state.progress)..[trackId] = value;
    stateNotifier.value = DownloadsState(items: state.items, progress: nextProg);
  }
}
