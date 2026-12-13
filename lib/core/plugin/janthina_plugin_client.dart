import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../api/jellyfin_client.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';

class PluginFeatures {
  const PluginFeatures({
    this.podcastSync = false,
    this.smartMixes = false,
    this.preferencesSync = false,
    this.mediaRequests = false,
    this.audioMuse = false,
  });

  final bool podcastSync;
  final bool smartMixes;
  final bool preferencesSync;
  final bool mediaRequests;
  final bool audioMuse;

  factory PluginFeatures.fromJson(Map<String, dynamic> json) {
    return PluginFeatures(
      podcastSync: (json['podcastSync'] as bool?) ?? false,
      smartMixes: (json['smartMixes'] as bool?) ?? false,
      preferencesSync: (json['preferencesSync'] as bool?) ?? false,
      mediaRequests: (json['mediaRequests'] as bool?) ?? false,
      audioMuse: (json['audioMuse'] as bool?) ?? false,
    );
  }

  List<String> get activeLabels => [
        if (podcastSync) 'Podcasts',
        if (preferencesSync) 'Settings',
        if (mediaRequests) 'Requests',
        if (smartMixes) 'Smart Mixes',
        if (audioMuse) 'AudioMuse-AI',
      ];
}

class PluginCapabilities {
  const PluginCapabilities({
    required this.version,
    required this.serverTimeMs,
    required this.features,
  });

  final String version;
  final int serverTimeMs;
  final PluginFeatures features;

  factory PluginCapabilities.fromJson(Map<String, dynamic> json) {
    return PluginCapabilities(
      version: (json['version'] as String?) ?? '0.0.0',
      serverTimeMs: (json['serverTimeMs'] as num?)?.toInt() ?? 0,
      features: PluginFeatures.fromJson(
        (json['features'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class MediaRequestItem {
  const MediaRequestItem({
    required this.id,
    required this.title,
    required this.artist,
    this.album,
    required this.kind,
    this.externalId,
    this.sourceUrl,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String artist;
  final String? album;
  final String kind;
  final String? externalId;
  final String? sourceUrl;
  final String status;
  final int createdAt;

  factory MediaRequestItem.fromJson(Map<String, dynamic> json) {
    return MediaRequestItem(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      album: json['album'] as String?,
      kind: (json['kind'] as String?) ?? 'music',
      externalId: json['externalId'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      status: (json['status'] as String?) ?? 'pending',
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Client for the optional `Jellyfin.Plugin.Janthina` companion plugin.
class JanthinaPluginClient {
  JanthinaPluginClient({
    required this.jellyfin,
    required this.db,
    required this.storage,
  });

  final JellyfinClient jellyfin;
  final LibraryDb db;
  final AppStorage storage;

  String? get _baseUrl => jellyfin.baseUrl;

  Options _options({Duration? receiveTimeout}) {
    final base = jellyfin.authedOptions();
    if (receiveTimeout != null) {
      return base.copyWith(receiveTimeout: receiveTimeout);
    }
    return base;
  }

  /// Auto-detects the companion plugin via `GET /Janthina/capabilities`.
  /// Returns `null` when not installed, unauthenticated, or unreachable.
  Future<PluginCapabilities?> detectCapabilities() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/capabilities',
        options: _options(receiveTimeout: const Duration(seconds: 5)),
      );
      final data = res.data;
      if (data == null || data['pluginName'] != 'Janthina') return null;
      return PluginCapabilities.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// Performs bidirectional LWW sync for podcast subscriptions, per-show
  /// settings, episode states (`played`/`inboxState`), and resume positions.
  Future<bool> syncPodcasts() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return false;

    final sinceMs = storage.getLastPodcastSyncMs();
    final localRows = await db.getPodcastRows();
    final localByUrl = {for (final r in localRows) r.feedUrl: r};
    final tombstones = storage.getDeletedPodcastTombstones();

    final subsPayload = <Map<String, dynamic>>[
      for (final r in localRows)
        {
          'feedUrl': r.feedUrl,
          'title': r.title,
          'author': r.author,
          'artworkUrl': r.artworkUrl,
          'description': r.description,
          'autoDownload': r.autoDownload,
          'autoAddToInbox': r.autoAddToInbox,
          'defaultSpeed': r.defaultSpeed,
          'isDeleted': false,
          'updatedAt': r.updatedAt,
        },
      for (final entry in tombstones.entries)
        if (!localByUrl.containsKey(entry.key))
          {
            'feedUrl': entry.key,
            'title': '',
            'author': '',
            'isDeleted': true,
            'updatedAt': entry.value,
          },
    ];

    final epStates = await db.getEpisodeStates();
    final podResumes = await db.getPodcastResumePositionsWithTimestamps();
    final allEpIds = <String>{...epStates.keys, ...podResumes.keys};

    final epPayload = <Map<String, dynamic>>[];
    for (final epId in allEpIds) {
      final st = epStates[epId];
      final res = podResumes[epId];
      final stTs = st?.updatedAt ?? 0;
      final resTs = res?.updatedAt ?? 0;
      final maxTs = stTs > resTs ? stTs : resTs;
      epPayload.add({
        'episodeId': epId,
        'played': st?.played ?? false,
        'inboxState': st?.inboxState ?? 0,
        'positionMs': res?.position.inMilliseconds ?? 0,
        'updatedAt': maxTs,
      });
    }

    try {
      final res = await jellyfin.dio.post<Map<String, dynamic>>(
        '$url/Janthina/podcasts/sync',
        data: {
          'sinceMs': sinceMs,
          'subscriptions': subsPayload,
          'episodeStates': epPayload,
        },
        options: _options(),
      );
      final data = res.data;
      if (data == null) return false;

      final remoteSubs = (data['subscriptions'] as List<dynamic>?) ?? const [];
      for (final raw in remoteSubs.whereType<Map<String, dynamic>>()) {
        final feedUrl = (raw['feedUrl'] as String?)?.trim() ?? '';
        if (feedUrl.isEmpty) continue;
        final isDeleted = (raw['isDeleted'] as bool?) ?? false;
        final remoteTs = (raw['updatedAt'] as num?)?.toInt() ?? 0;
        final local = localByUrl[feedUrl];

        if (isDeleted) {
          if (local == null || remoteTs >= local.updatedAt) {
            await db.deletePodcast(feedUrl);
            await storage.recordDeletedPodcast(feedUrl, remoteTs);
          }
        } else {
          final tombstoneTs = tombstones[feedUrl] ?? 0;
          if (remoteTs >= tombstoneTs) {
            await storage.clearDeletedPodcast(feedUrl);
            await db.upsertPodcastFromSync(
              show: PodcastShow(
                feedUrl: feedUrl,
                title: (raw['title'] as String?) ?? 'Podcast',
                author: (raw['author'] as String?) ?? '',
                artworkUrl: raw['artworkUrl'] as String?,
                description: raw['description'] as String?,
              ),
              autoDownload: (raw['autoDownload'] as bool?) ?? false,
              autoAddToInbox: (raw['autoAddToInbox'] as bool?) ?? true,
              defaultSpeed: ((raw['defaultSpeed'] as num?)?.toDouble() ?? 1.0)
                  .clamp(0.5, 3.0),
              updatedAt: remoteTs,
            );
          }
        }
      }

      final remoteStates = (data['episodeStates'] as List<dynamic>?) ?? const [];
      for (final raw in remoteStates.whereType<Map<String, dynamic>>()) {
        final epId = (raw['episodeId'] as String?)?.trim() ?? '';
        if (epId.isEmpty) continue;
        final remoteTs = (raw['updatedAt'] as num?)?.toInt() ?? 0;
        await db.upsertEpisodeStateFromSync(
          episodeId: epId,
          played: (raw['played'] as bool?) ?? false,
          inboxState: (raw['inboxState'] as num?)?.toInt() ?? 0,
          updatedAt: remoteTs,
        );
        final posMs = (raw['positionMs'] as num?)?.toInt() ?? 0;
        if (posMs > 0) {
          await db.saveResumePositionIfNewer(
            epId,
            Duration(milliseconds: posMs),
            remoteTs,
          );
        }
      }

      final serverTime = (data['serverTimeMs'] as num?)?.toInt() ?? 0;
      if (serverTime > 0) {
        await storage.setLastPodcastSyncMs(serverTime);
      }
      return true;
    } catch (e) {
      debugPrint('Janthina plugin podcast sync error: $e');
      return false;
    }
  }

  /// Syncs app preferences using LWW, preserving device-local `offlineMode`.
  /// Returns the merged [AppSettings] if the server had newer settings, else `null`.
  Future<AppSettings?> syncPreferences(AppSettings localSettings) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;

    final localTs = storage.getSettingsUpdatedAt();
    try {
      final getRes = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/preferences',
        options: _options(),
      );
      final serverData = getRes.data;
      final serverTs = (serverData?['updatedAt'] as num?)?.toInt() ?? 0;
      final serverJson = (serverData?['json'] as String?) ?? '{}';

      if (serverTs > localTs && serverJson.isNotEmpty && serverJson != '{}') {
        final decoded = jsonDecode(serverJson);
        if (decoded is Map<String, dynamic> && decoded.isNotEmpty) {
          final merged = AppSettings.fromJson(decoded).copyWith(
            offlineMode: localSettings.offlineMode,
          );
          await storage.saveSettings(merged, updatedAtMs: serverTs);
          return merged;
        }
      }

      final pushTs =
          localTs > 0 ? localTs : DateTime.now().millisecondsSinceEpoch;
      await jellyfin.dio.put<Map<String, dynamic>>(
        '$url/Janthina/preferences',
        data: {
          'json': jsonEncode(localSettings.toJson()),
          'updatedAt': pushTs,
        },
        options: _options(),
      );
      return null;
    } catch (e) {
      debugPrint('Janthina plugin preferences sync error: $e');
      return null;
    }
  }

  Future<MediaRequestItem?> submitMediaRequest({
    required String title,
    String artist = '',
    String? album,
    String kind = 'music',
    String? externalId,
    String? sourceUrl,
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final res = await jellyfin.dio.post<Map<String, dynamic>>(
      '$url/Janthina/requests',
      data: {
        'title': title,
        'artist': artist,
        'album': album,
        'kind': kind,
        'externalId': externalId,
        'sourceUrl': sourceUrl,
      },
      options: _options(),
    );
    final data = res.data;
    if (data == null) return null;
    return MediaRequestItem.fromJson(data);
  }

  Future<List<MediaRequestItem>> getMediaRequests() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return const [];
    final res = await jellyfin.dio.get<List<dynamic>>(
      '$url/Janthina/requests',
      options: _options(),
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(MediaRequestItem.fromJson)
        .toList();
  }

  Future<bool> deleteMediaRequest(String id) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return false;
    final res = await jellyfin.dio.delete<void>(
      '$url/Janthina/requests/$id',
      options: _options(),
    );
    final code = res.statusCode ?? 0;
    return code >= 200 && code < 300;
  }
}
