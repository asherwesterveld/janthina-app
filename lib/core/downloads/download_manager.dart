import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../api/stream_resolver.dart';
import '../logging/app_logger.dart';
import '../models/media_models.dart';
import '../storage/app_database.dart' show DownloadsCompanion;
import '../storage/library_db.dart';
import '../storage/account_scope.dart';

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
      downloadedAt:
          DateTime.tryParse(json['downloadedAt'] as String? ?? '') ??
          DateTime.now(),
      isSmart: (json['isSmart'] as bool?) ?? false,
    );
  }
}

class DownloadsState {
  const DownloadsState({this.items = const {}, this.progress = const {}});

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
    this.scope = AccountScope.device,
    this.streamResolver,
    this.activeTrackIdProvider,
    Dio? dio,
  }) : _smartDio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 120),
             ),
           );

  final AccountScope scope;
  bool _detached = false;
  final bool _registered = false;

  Future<void> detach() async {
    if (_detached) return;
    _detached = true;
    if (_registered) {
      FileDownloader().unregisterCallbacks(callback: _onTaskStatus);
      FileDownloader().unregisterCallbacks(callback: _onTaskProgress);
    }
    for (final token in _cancelTokens.values.toList()) {
      token.cancel('Detached');
    }
    _cancelTokens.clear();
    _inFlightKinds.clear();
    _smartDio.close(force: true);
    final tasks = {
      ..._inFlight.keys,
      ...progress.keys,
    }.map(scope.taskId).toList();
    for (final pending in _inFlight.values) {
      pending.complete();
    }
    _inFlight.clear();
    stateNotifier.value = const DownloadsState();
    progressNotifier.value = const {};
    if (_registered && tasks.isNotEmpty) {
      try {
        await FileDownloader().cancelTasksWithIds(tasks);
      } catch (e) {
        // A late completion can only be reconciled by its owning profile.
        AppLogger.instance.log(
          'Download cancelTasksWithIds failed: $e',
          level: 'D',
        );
      }
    }
  }

  final LibraryDb _db;
  final String _docsDirPath;
  StreamResolver? streamResolver;
  String? Function()? activeTrackIdProvider;

  final ValueNotifier<DownloadsState> stateNotifier =
      ValueNotifier<DownloadsState>(const DownloadsState());
  final ValueNotifier<Map<String, double>> progressNotifier =
      ValueNotifier<Map<String, double>>(const {});
  static const String smartDownloadGroup = 'smart_downloads';

  final Map<String, Completer<void>> _inFlight = {};
  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, MediaKind> _inFlightKinds = {};
  final Map<String, DateTime> _lastProgressEmit = {};
  int _clearGeneration = 0;
  final Dio _smartDio;

  DownloadsState get state => stateNotifier.value;
  Map<String, double> get progress => progressNotifier.value;
  void Function(DownloadedItem item, String localPath)?
  onPodcastDownloadCompleted;

  @visibleForTesting
  DownloadManager.forTesting(
    this._db,
    this._docsDirPath, {
    this.scope = AccountScope.device,
    this.streamResolver,
    this.activeTrackIdProvider,
    Dio? dio,
  }) : _smartDio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 120),
             ),
           );

  @visibleForTesting
  Future<void> loadForTesting() => _load();

  @visibleForTesting
  Future<void> enforceCapForTesting(int maxCapMb) => _enforceCap(maxCapMb);

  static Future<DownloadManager> open(
    LibraryDb db, {
    AccountScope scope = AccountScope.device,
    StreamResolver? streamResolver,
    String? Function()? activeTrackIdProvider,
  }) async {
    final dir = await getApplicationDocumentsDirectory();
    final mgr = DownloadManager._(
      db,
      dir.path,
      scope: scope,
      streamResolver: streamResolver,
      activeTrackIdProvider: activeTrackIdProvider,
    );
    await mgr._load();
    await mgr._initBackgroundDownloader();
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
      if (!scope.ownsPath(row.relativePath)) continue;
      final absPath = p.join(_docsDirPath, row.relativePath);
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
    }
    stateNotifier.value = DownloadsState(items: map);
    if (map.isNotEmpty) {
      unawaited(_verifyFilesInBackground(map));
    }
  }

  Future<void> _verifyFilesInBackground(
    Map<String, DownloadedItem> loaded,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 2));
    if (_detached) return;
    final missingIds = <String>[];
    for (final entry in loaded.entries) {
      if (!await File(entry.value.localPath).exists()) {
        missingIds.add(entry.key);
      }
    }
    if (_detached || missingIds.isEmpty) return;
    await _db.deleteDownloadRecords(missingIds);
    if (_detached) return;
    final nextItems = Map<String, DownloadedItem>.from(state.items);
    var changed = false;
    for (final id in missingIds) {
      if (nextItems.remove(id) != null) changed = true;
    }
    if (changed) {
      stateNotifier.value = DownloadsState(
        items: nextItems,
        progress: state.progress,
      );
    }

    // Never infer that unindexed files are safe to delete. They may be
    // awaiting a native completion callback or legacy recovery.
  }

  Future<void> _initBackgroundDownloader() async {
    // All manual & smart downloads stream directly via Dio; skip unused
    // background_downloader initialization to speed up cold start.
    return;
  }

  void _onTaskProgress(TaskProgressUpdate update) {
    if (_detached) return;
    final meta = scope.downloadMeta(update.task.taskId, update.task.metaData);
    if (meta == null) return;
    final trackId = meta['trackId'] as String;
    if (update.progress >= 0 && update.progress <= 1) {
      _setProgress(trackId, update.progress.clamp(0.01, 0.99));
    }
  }

  void _onTaskStatus(TaskStatusUpdate update) {
    if (_detached) return;
    final meta = scope.downloadMeta(update.task.taskId, update.task.metaData);
    if (meta == null) return;
    final trackId = meta['trackId'] as String;
    if (update.status == TaskStatus.complete) {
      unawaited(
        _finalizeFromMeta(meta).then((_) async {
          if (_detached) return;
          try {
            await FileDownloader().database.deleteRecordWithId(
              update.task.taskId,
            );
          } catch (e) {
            AppLogger.instance.log(
              'Download database deleteRecordWithId failed: $e',
              level: 'D',
            );
          }
          _inFlight.remove(trackId)?.complete();
        }),
      );
      return;
    }
    if (update.status.isFinalState) {
      _clearProgress(trackId);
      final relPath = meta['relativePath'] as String?;
      if (relPath != null) {
        final f = File(p.join(_docsDirPath, relPath));
        if (f.existsSync()) {
          unawaited(
            f.delete().catchError((Object e) {
              AppLogger.instance.log(
                'Download failed partial delete failed: $e',
                level: 'D',
              );
              return f;
            }),
          );
        }
      }
      unawaited(
        FileDownloader().database
            .deleteRecordWithId(update.task.taskId)
            .catchError((Object e) {
              AppLogger.instance.log(
                'Download database cleanup failed: $e',
                level: 'D',
              );
            }),
      );
      _inFlight.remove(trackId)?.complete();
    }
  }

  Future<void> _finalizeFromMeta(
    Map<String, dynamic> meta, {
    CancelToken? cancelToken,
    int? clearGen,
  }) async {
    final trackId = meta['trackId'] as String?;
    final relPath = meta['relativePath'] as String?;
    if (trackId == null || relPath == null) {
      if (trackId != null) _clearProgress(trackId);
      return;
    }
    bool aborted() =>
        _detached ||
        (cancelToken?.isCancelled ?? false) ||
        (clearGen != null && _clearGeneration != clearGen);
    final filePath = p.join(_docsDirPath, relPath);
    final file = File(filePath);
    if (aborted()) {
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (e) {
          AppLogger.instance.log(
            'Download aborted file delete failed: $e',
            level: 'D',
          );
        }
      }
      _clearProgress(trackId);
      return;
    }
    if (!file.existsSync()) {
      _clearProgress(trackId);
      return;
    }
    final size = await file.length();
    if (aborted()) {
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (e) {
          AppLogger.instance.log(
            'Download aborted file delete failed: $e',
            level: 'D',
          );
        }
      }
      _clearProgress(trackId);
      return;
    }
    final now = DateTime.now();
    final kind = MediaKind.values.firstWhere(
      (k) => k.name == meta['kind'],
      orElse: () => MediaKind.music,
    );
    final record = DownloadedItem(
      trackId: trackId,
      title: (meta['title'] as String?) ?? trackId,
      artist: (meta['artist'] as String?) ?? '',
      album: meta['album'] as String?,
      albumId: meta['albumId'] as String?,
      artistId: meta['artistId'] as String?,
      artworkUrl: meta['artworkUrl'] as String?,
      localPath: filePath,
      relativePath: relPath,
      sizeBytes: size,
      kind: kind,
      durationMs: (meta['durationMs'] as num?)?.toInt() ?? 0,
      downloadedAt: now,
      isSmart: (meta['isSmart'] as bool?) ?? false,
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

    if (aborted()) {
      if (!_detached) {
        await _db.deleteDownloadRecord(trackId);
      }
      if (file.existsSync()) {
        try {
          await file.delete();
        } catch (e) {
          AppLogger.instance.log(
            'Download aborted file delete failed: $e',
            level: 'D',
          );
        }
      }
      _clearProgress(trackId);
      return;
    }
    final nextItems = Map<String, DownloadedItem>.from(state.items)
      ..[trackId] = record;
    _clearProgress(trackId);
    stateNotifier.value = DownloadsState(items: nextItems);
    final maxCapMb = (meta['maxCapMb'] as num?)?.toInt() ?? 2048;
    await _enforceCap(maxCapMb);
    if (record.kind == MediaKind.podcast) {
      final fullPath = getLocalPath(record.trackId);
      if (fullPath != null) {
        onPodcastDownloadCompleted?.call(record, fullPath);
      }
    }
  }

  void _clearProgress(String trackId) {
    _lastProgressEmit.remove(trackId);
    if (!progressNotifier.value.containsKey(trackId)) return;
    final nextProg = Map<String, double>.from(progressNotifier.value)
      ..remove(trackId);
    progressNotifier.value = nextProg;
  }

  /// The index may outlive a file (including during startup verification).
  String? getLocalPath(String trackId) {
    final path = state.items[trackId]?.localPath;
    return !_detached && path != null && File(path).existsSync() ? path : null;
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
    if (_detached ||
        state.isDownloaded(track.id) ||
        progressNotifier.value.containsKey(track.id)) {
      return;
    }

    final resolved =
        streamResolver?.resolve(track, target: StreamTarget.download) ??
        ResolvedStream(url: track.externalUrl ?? '');
    if (resolved.url.isEmpty) {
      AppLogger.instance.log(
        'No download URL resolved for ${track.title}',
        level: 'W',
      );
      return;
    }

    final dlDir = Directory(p.join(_docsDirPath, scope.directory));
    if (!dlDir.existsSync()) {
      await dlDir.create(recursive: true);
    }
    final safeId = _safeFilename(track.id);
    final ext = inferExtension(resolved.url, track.kind);
    final filename = '$safeId$ext';
    final relativePath = p.join(scope.directory, filename);
    final filePath = p.join(_docsDirPath, relativePath);

    if (_detached) return;
    _setProgress(track.id, 0.01);

    final metaMap = <String, dynamic>{
      'trackId': track.id,
      'title': track.title,
      'artist': track.artist,
      'album': track.album,
      'albumId': track.albumId,
      'artistId': track.artistId,
      'artworkUrl': track.artworkUrl,
      'relativePath': relativePath,
      'kind': track.kind.name,
      'durationMs': track.duration.inMilliseconds,
      'isSmart': isSmart,
      'maxCapMb': maxCapMb,
    };

    // Stream all downloads directly via Dio with a per-track CancelToken so
    // manual downloads never get silently dropped by Android WorkManager.
    final partFile = File('$filePath.part');
    final finalFile = File(filePath);
    final cancelToken = CancelToken();
    final clearGen = _clearGeneration;
    _cancelTokens[track.id] = cancelToken;
    _inFlightKinds[track.id] = track.kind;
    try {
      await _smartDio.download(
        resolved.url,
        partFile.path,
        cancelToken: cancelToken,
        options: Options(headers: resolved.headers),
        onReceiveProgress: (received, total) {
          if (_detached || cancelToken.isCancelled || total <= 0) return;
          _setProgress(track.id, (received / total).clamp(0.01, 0.99));
        },
      );
      if (_detached ||
          cancelToken.isCancelled ||
          _clearGeneration != clearGen) {
        if (partFile.existsSync()) await partFile.delete();
        _clearProgress(track.id);
        return;
      }
      if (finalFile.existsSync()) await finalFile.delete();
      await partFile.rename(finalFile.path);
      await _finalizeFromMeta(
        metaMap,
        cancelToken: cancelToken,
        clearGen: clearGen,
      );
    } on DioException catch (e) {
      if (_detached) return;
      if (e.type != DioExceptionType.cancel) {
        AppLogger.instance.log('Download failed for ${track.title}: $e');
      }
      _clearProgress(track.id);
      if (partFile.existsSync()) {
        try {
          await partFile.delete();
        } catch (e) {
          AppLogger.instance.log(
            'Download part cleanup failed after DioException: $e',
            level: 'D',
          );
        }
      }
    } catch (e) {
      if (_detached) return;
      AppLogger.instance.log('Download failed for ${track.title}: $e');
      _clearProgress(track.id);
      if (partFile.existsSync()) {
        try {
          await partFile.delete();
        } catch (delErr) {
          AppLogger.instance.log(
            'Download part cleanup failed: $delErr',
            level: 'D',
          );
        }
      }
    } finally {
      if (identical(_cancelTokens[track.id], cancelToken)) {
        _cancelTokens.remove(track.id);
      }
      _inFlightKinds.remove(track.id);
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
    if (_detached) return;
    final wasActive =
        _cancelTokens.containsKey(trackId) ||
        progressNotifier.value.containsKey(trackId);
    await cancelDownload(trackId);
    if (_detached) return;
    final item = state.items[trackId];
    if (item == null) {
      if (wasActive) {
        await _db.deleteDownloadRecord(trackId);
      }
      return;
    }
    final f = File(item.localPath);
    if (f.existsSync()) {
      await f.delete();
    }
    await _db.deleteDownloadRecord(trackId);
    if (_detached) return;
    final nextItems = Map<String, DownloadedItem>.from(state.items)
      ..remove(trackId);
    stateNotifier.value = DownloadsState(items: nextItems);
  }

  Future<void> cancelDownload(String trackId) async {
    if (_detached) return;
    _cancelTokens.remove(trackId)?.cancel('Cancelled by user');
    _clearProgress(trackId);
    _inFlight.remove(trackId)?.complete();
    if (!_registered) return;
    try {
      await FileDownloader().cancelTaskWithId(scope.taskId(trackId));
    } catch (e) {
      AppLogger.instance.log(
        'cancelDownload cancelTaskWithId failed: $e',
        level: 'D',
      );
    }
    try {
      await FileDownloader().database.deleteRecordWithId(scope.taskId(trackId));
    } catch (e) {
      AppLogger.instance.log(
        'cancelDownload deleteRecordWithId failed: $e',
        level: 'D',
      );
    }
  }

  Future<void> cancelDownloads(Iterable<String> trackIds) async {
    for (final id in trackIds) {
      await cancelDownload(id);
    }
  }

  /// Promotes a smart download to a permanent manual download so it is never
  /// auto-evicted by storage cap pressure.
  Future<void> promoteToManual(String trackId) async {
    if (_detached) return;
    final existing = state.items[trackId];
    if (existing == null || !existing.isSmart) return;
    final promoted = DownloadedItem(
      trackId: existing.trackId,
      title: existing.title,
      artist: existing.artist,
      album: existing.album,
      albumId: existing.albumId,
      artistId: existing.artistId,
      artworkUrl: existing.artworkUrl,
      relativePath: existing.relativePath,
      localPath: existing.localPath,
      sizeBytes: existing.sizeBytes,
      kind: existing.kind,
      durationMs: existing.durationMs,
      downloadedAt: existing.downloadedAt,
    );
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await _db.upsertDownload(
      DownloadsCompanion.insert(
        trackId: promoted.trackId,
        title: promoted.title,
        artist: promoted.artist,
        album: Value(promoted.album),
        albumId: Value(promoted.albumId),
        artistId: Value(promoted.artistId),
        artworkUrl: Value(promoted.artworkUrl),
        relativePath: promoted.relativePath,
        sizeBytes: promoted.sizeBytes,
        kind: promoted.kind.name,
        durationMs: Value(promoted.durationMs),
        isSmart: const Value(false),
        downloadedAt: promoted.downloadedAt.millisecondsSinceEpoch,
        updatedAt: nowMs,
      ),
    );
    if (_detached) return;
    final nextItems = Map<String, DownloadedItem>.from(state.items)
      ..[trackId] = promoted;
    stateNotifier.value = DownloadsState(items: nextItems);
  }

  /// Deletes only Jellyfin downloads (music/audiobooks), preserving podcasts.
  Future<void> clearJellyfinDownloads() async {
    if (_detached) return;
    final activeIds = _inFlightKinds.entries
        .where((e) => e.value != MediaKind.podcast)
        .map((e) => e.key)
        .toList();
    await cancelDownloads(activeIds);
    if (_detached) return;
    final ids = state.items.values
        .where((e) => e.kind != MediaKind.podcast)
        .map((e) => e.trackId)
        .toList();
    for (final id in ids) {
      await deleteDownload(id);
    }
  }

  Future<void> clearAll() async {
    if (_detached) return;
    _clearGeneration++;
    final activeIds = {
      ..._cancelTokens.keys,
      ..._inFlight.keys,
      ...progressNotifier.value.keys,
    }.toList();
    await cancelDownloads(activeIds);
    if (_detached) return;
    for (final item in state.items.values) {
      final f = File(item.localPath);
      if (f.existsSync()) {
        await f.delete();
      }
    }
    await _db.clearDownloadRecords();
    _lastProgressEmit.clear();
    progressNotifier.value = const {};
    stateNotifier.value = const DownloadsState();
  }

  Future<void> _enforceCap(int maxCapMb) async {
    if (maxCapMb <= 0) return;
    final capBytes = maxCapMb * 1024 * 1024;
    if (state.totalBytes <= capBytes) return;
    final activeId = activeTrackIdProvider?.call();
    // Evict only smart downloads: oldest smart music first, then oldest smart
    // podcasts. Never evict manual downloads or the currently playing track.
    final smartSorted = state.items.values.where((e) => e.isSmart).toList()
      ..sort((a, b) {
        final aPod = a.kind == MediaKind.podcast ? 1 : 0;
        final bPod = b.kind == MediaKind.podcast ? 1 : 0;
        if (aPod != bPod) return aPod.compareTo(bPod);
        return a.downloadedAt.compareTo(b.downloadedAt);
      });
    for (final oldest in smartSorted) {
      if (state.totalBytes <= capBytes) break;
      if (activeId != null && oldest.trackId == activeId) continue;
      await deleteDownload(oldest.trackId);
    }
  }

  void _setProgress(String trackId, double value) {
    final now = DateTime.now();
    final prevAt = _lastProgressEmit[trackId];
    final prevVal = progressNotifier.value[trackId];
    if (prevAt != null &&
        prevVal != null &&
        value < 0.99 &&
        (value - prevVal).abs() < 0.1 &&
        now.difference(prevAt) < const Duration(milliseconds: 250)) {
      return;
    }
    _lastProgressEmit[trackId] = now;
    final nextProg = Map<String, double>.from(progressNotifier.value)
      ..[trackId] = value;
    progressNotifier.value = nextProg;
  }
}
