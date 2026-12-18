import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../api/jellyfin_client.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';

T? _jsonVal<T>(Map<String, dynamic> map, String camel, String pascal) {
  final raw = map[camel] ?? map[pascal];
  if (raw is T) return raw;
  return null;
}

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
      podcastSync: _jsonVal<bool>(json, 'podcastSync', 'PodcastSync') ?? false,
      smartMixes: _jsonVal<bool>(json, 'smartMixes', 'SmartMixes') ?? false,
      preferencesSync:
          _jsonVal<bool>(json, 'preferencesSync', 'PreferencesSync') ?? false,
      mediaRequests:
          _jsonVal<bool>(json, 'mediaRequests', 'MediaRequests') ?? false,
      audioMuse: _jsonVal<bool>(json, 'audioMuse', 'AudioMuse') ?? false,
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
    this.apiVersion = 1,
    required this.serverTimeMs,
    required this.features,
  });

  final String version;
  final int apiVersion;
  final int serverTimeMs;
  final PluginFeatures features;

  factory PluginCapabilities.fromJson(Map<String, dynamic> json) {
    return PluginCapabilities(
      version: _jsonVal<String>(json, 'version', 'Version') ?? '0.0.0',
      apiVersion:
          _jsonVal<num>(json, 'apiVersion', 'ApiVersion')?.toInt() ?? 1,
      serverTimeMs:
          _jsonVal<num>(json, 'serverTimeMs', 'ServerTimeMs')?.toInt() ?? 0,
      features: PluginFeatures.fromJson(
        _jsonVal<Map<String, dynamic>>(json, 'features', 'Features') ??
            const {},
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
    this.notes,
    this.username,
    required this.status,
    required this.createdAt,
    this.updatedAt = 0,
  });

  final String id;
  final String title;
  final String artist;
  final String? album;
  final String kind;
  final String? externalId;
  final String? sourceUrl;
  final String? notes;
  final String? username;
  final String status;
  final int createdAt;
  final int updatedAt;

  bool get isFulfilled => status.toLowerCase() == 'fulfilled';

  factory MediaRequestItem.fromJson(Map<String, dynamic> json) {
    final created = _jsonVal<num>(json, 'createdAt', 'CreatedAt')?.toInt() ?? 0;
    return MediaRequestItem(
      id: _jsonVal<String>(json, 'id', 'Id') ?? '',
      title: _jsonVal<String>(json, 'title', 'Title') ?? '',
      artist: _jsonVal<String>(json, 'artist', 'Artist') ?? '',
      album: _jsonVal<String>(json, 'album', 'Album'),
      kind: _jsonVal<String>(json, 'kind', 'Kind') ?? 'music',
      externalId: _jsonVal<String>(json, 'externalId', 'ExternalId'),
      sourceUrl: _jsonVal<String>(json, 'sourceUrl', 'SourceUrl'),
      notes: _jsonVal<String>(json, 'notes', 'Notes'),
      username: _jsonVal<String>(json, 'username', 'Username'),
      status: _jsonVal<String>(json, 'status', 'Status') ?? 'pending',
      createdAt: created,
      updatedAt:
          _jsonVal<num>(json, 'updatedAt', 'UpdatedAt')?.toInt() ?? created,
    );
  }
}

class SmartMixResult {
  const SmartMixResult({
    required this.name,
    required this.mixType,
    required this.source,
    required this.tracks,
  });

  final String name;
  final String mixType;
  final String source;
  final List<AudioTrack> tracks;
}

class MixCardItem {
  const MixCardItem({
    required this.id,
    required this.endpoint,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.accentHex,
    this.artworkUrl,
    this.previewArtworkUrls = const [],
  });

  final String id;
  final String endpoint;
  final String title;
  final String subtitle;
  final String category;
  final String accentHex;
  final String? artworkUrl;
  final List<String> previewArtworkUrls;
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
    if (!jellyfin.isAuthenticated || url == null) {
      debugPrint('Janthina plugin detect skipped: not authenticated');
      return null;
    }
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/capabilities',
        options: _options(receiveTimeout: const Duration(seconds: 5)),
      );
      final data = res.data;
      final pluginName =
          data == null ? null : _jsonVal<String>(data, 'pluginName', 'PluginName');
      if (data == null || pluginName != 'Janthina') {
        debugPrint(
          'Janthina plugin detect unexpected payload from $url/Janthina/capabilities: $data',
        );
        return null;
      }
      final caps = PluginCapabilities.fromJson(data);
      debugPrint(
        'Janthina plugin detected: v${caps.version} (${caps.features.activeLabels.join(', ')})',
      );
      return caps;
    } on DioException catch (e) {
      debugPrint(
        'Janthina plugin detect failed (${e.response?.statusCode ?? e.type}): ${e.message}',
      );
      return null;
    } catch (e) {
      debugPrint('Janthina plugin detect parse error: $e');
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

      final remoteSubs =
          _jsonVal<List<dynamic>>(data, 'subscriptions', 'Subscriptions') ??
              const [];
      for (final raw in remoteSubs.whereType<Map<String, dynamic>>()) {
        final feedUrl =
            (_jsonVal<String>(raw, 'feedUrl', 'FeedUrl') ?? '').trim();
        if (feedUrl.isEmpty) continue;
        final isDeleted =
            _jsonVal<bool>(raw, 'isDeleted', 'IsDeleted') ?? false;
        final remoteTs =
            _jsonVal<num>(raw, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0;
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
                title: _jsonVal<String>(raw, 'title', 'Title') ?? 'Podcast',
                author: _jsonVal<String>(raw, 'author', 'Author') ?? '',
                artworkUrl: _jsonVal<String>(raw, 'artworkUrl', 'ArtworkUrl'),
                description:
                    _jsonVal<String>(raw, 'description', 'Description'),
              ),
              autoDownload:
                  _jsonVal<bool>(raw, 'autoDownload', 'AutoDownload') ?? false,
              autoAddToInbox:
                  _jsonVal<bool>(raw, 'autoAddToInbox', 'AutoAddToInbox') ??
                      true,
              defaultSpeed:
                  (_jsonVal<num>(raw, 'defaultSpeed', 'DefaultSpeed')
                              ?.toDouble() ??
                          1.0)
                      .clamp(0.5, 3.0),
              updatedAt: remoteTs,
            );
          }
        }
      }

      final remoteStates =
          _jsonVal<List<dynamic>>(data, 'episodeStates', 'EpisodeStates') ??
              const [];
      for (final raw in remoteStates.whereType<Map<String, dynamic>>()) {
        final epId =
            (_jsonVal<String>(raw, 'episodeId', 'EpisodeId') ?? '').trim();
        if (epId.isEmpty) continue;
        final remoteTs =
            _jsonVal<num>(raw, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0;
        await db.upsertEpisodeStateFromSync(
          episodeId: epId,
          played: _jsonVal<bool>(raw, 'played', 'Played') ?? false,
          inboxState:
              _jsonVal<num>(raw, 'inboxState', 'InboxState')?.toInt() ?? 0,
          updatedAt: remoteTs,
        );
        final posMs =
            _jsonVal<num>(raw, 'positionMs', 'PositionMs')?.toInt() ?? 0;
        if (posMs > 0) {
          await db.saveResumePositionIfNewer(
            epId,
            Duration(milliseconds: posMs),
            remoteTs,
          );
        }
      }

      final serverTime =
          _jsonVal<num>(data, 'serverTimeMs', 'ServerTimeMs')?.toInt() ?? 0;
      if (serverTime > 0) {
        await storage.setLastPodcastSyncMs(serverTime);
      }
      debugPrint(
        'Janthina plugin podcast sync complete (${remoteSubs.length} subs, ${remoteStates.length} states)',
      );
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
      final serverTs = serverData == null
          ? 0
          : (_jsonVal<num>(serverData, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0);
      final serverJson = serverData == null
          ? '{}'
          : (_jsonVal<String>(serverData, 'json', 'Json') ?? '{}');

      if (serverTs > localTs && serverJson.isNotEmpty && serverJson != '{}') {
        final decoded = jsonDecode(serverJson);
        if (decoded is Map<String, dynamic> && decoded.isNotEmpty) {
          final merged = localSettings.mergeSyncedJson(decoded);
          await storage.saveSettings(merged, updatedAtMs: serverTs);
          return merged;
        }
      }

      final pushTs =
          localTs > 0 ? localTs : DateTime.now().millisecondsSinceEpoch;
      await jellyfin.dio.put<Map<String, dynamic>>(
        '$url/Janthina/preferences',
        data: {
          'json': jsonEncode(localSettings.toSyncedJson()),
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
    String? notes,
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
        'notes': ?notes,
      },
      options: _options(),
    );
    final data = res.data;
    if (data == null) return null;
    return MediaRequestItem.fromJson(data);
  }

  Future<MediaRequestItem?> updateMediaRequest(
    String id, {
    String? title,
    String? artist,
    String? album,
    String? kind,
    String? notes,
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final res = await jellyfin.dio.put<Map<String, dynamic>>(
      '$url/Janthina/requests/$id',
      data: {
        'title': ?title,
        'artist': ?artist,
        'album': ?album,
        'kind': ?kind,
        'notes': ?notes,
      },
      options: _options(),
    );
    final data = res.data;
    if (data == null) return null;
    return MediaRequestItem.fromJson(data);
  }

  Future<List<MediaRequestItem>> syncMediaRequestsWithSheet() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return const [];
    final res = await jellyfin.dio.post<List<dynamic>>(
      '$url/Janthina/requests/sync-sheet',
      options: _options(),
    );
    final list = res.data ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(MediaRequestItem.fromJson)
        .toList();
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

  Future<List<MixCardItem>> getMixCatalog() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return const [];
    final res = await jellyfin.dio.get<List<dynamic>>(
      '$url/Janthina/mixes/catalog',
      options: _options(),
    );
    final list = res.data ?? const [];
    return list.whereType<Map<String, dynamic>>().map((raw) {
      final artId = _jsonVal<String>(raw, 'artworkItemId', 'ArtworkItemId');
      final rawPreviews = _jsonVal<List<dynamic>>(
            raw,
            'previewArtworkIds',
            'PreviewArtworkIds',
          ) ??
          const [];
      final previewUrls = [
        for (final p in rawPreviews)
          if (p is String && p.isNotEmpty) ?jellyfin.artworkUrl(p),
      ];
      return MixCardItem(
        id: _jsonVal<String>(raw, 'id', 'Id') ?? '',
        endpoint: _jsonVal<String>(raw, 'endpoint', 'Endpoint') ?? 'supermix',
        title: _jsonVal<String>(raw, 'title', 'Title') ?? 'Mix',
        subtitle: _jsonVal<String>(raw, 'subtitle', 'Subtitle') ?? '',
        category: _jsonVal<String>(raw, 'category', 'Category') ?? 'core',
        accentHex: _jsonVal<String>(raw, 'accentHex', 'AccentHex') ?? '#5B4B8A',
        artworkUrl: artId != null ? jellyfin.artworkUrl(artId) : null,
        previewArtworkUrls: previewUrls,
      );
    }).toList();
  }

  Future<List<String>?> syncFollowedArtists(List<String> localArtists) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final localTs = storage.getFollowedArtistsUpdatedAt();
    try {
      final getRes = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/artists/followed',
        options: _options(),
      );
      final data = getRes.data;
      final serverTs = data == null
          ? 0
          : (_jsonVal<num>(data, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0);
      final serverList = data == null
          ? const <String>[]
          : (_jsonVal<List<dynamic>>(data, 'artists', 'Artists') ?? const [])
              .whereType<String>()
              .toList();

      if (serverTs > localTs && serverList.isNotEmpty) {
        await storage.saveFollowedArtists(serverList, updatedAtMs: serverTs);
        return serverList;
      }

      final pushTs =
          localTs > 0 ? localTs : DateTime.now().millisecondsSinceEpoch;
      await jellyfin.dio.put<Map<String, dynamic>>(
        '$url/Janthina/artists/followed',
        data: {'artists': localArtists, 'updatedAt': pushTs},
        options: _options(),
      );
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Set<String>> getDislikedTrackIds() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return const {};
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/dislikes',
        options: _options(),
      );
      final data = res.data;
      if (data == null) return const {};
      final raw = _jsonVal<List<dynamic>>(data, 'itemIds', 'ItemIds') ?? const [];
      return raw.whereType<String>().toSet();
    } catch (_) {
      return const {};
    }
  }

  Future<void> setTrackDisliked(String itemId, bool disliked) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return;
    try {
      if (disliked) {
        await jellyfin.dio.post<void>(
          '$url/Janthina/dislikes/$itemId',
          options: _options(),
        );
      } else {
        await jellyfin.dio.delete<void>(
          '$url/Janthina/dislikes/$itemId',
          options: _options(),
        );
      }
    } catch (_) {}
  }

  Future<SmartMixResult?> getSmartMix(String endpoint, {int limit = 50}) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final clean = endpoint.startsWith('/') ? endpoint.substring(1) : endpoint;
    final sep = clean.contains('?') ? '&' : '?';
    final res = await jellyfin.dio.get<Map<String, dynamic>>(
      '$url/Janthina/mixes/$clean${sep}limit=$limit',
      options: _options(),
    );
    final data = res.data;
    if (data == null) return null;
    return _parseSmartMix(data);
  }

  Future<SmartMixResult?> getInstantMix(
    String seedItemId, {
    int limit = 40,
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final res = await jellyfin.dio.get<Map<String, dynamic>>(
      '$url/Janthina/mixes/instant',
      queryParameters: {'seedItemId': seedItemId, 'limit': limit},
      options: _options(),
    );
    final data = res.data;
    if (data == null) return null;
    return _parseSmartMix(data);
  }

  SmartMixResult _parseSmartMix(Map<String, dynamic> data) {
    final rawItems =
        _jsonVal<List<dynamic>>(data, 'items', 'Items') ?? const [];
    final tracks = <AudioTrack>[];
    for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
      final id = _jsonVal<String>(raw, 'id', 'Id') ?? '';
      if (id.isEmpty) continue;
      final albumId = _jsonVal<String>(raw, 'albumId', 'AlbumId');
      final artistId = _jsonVal<String>(raw, 'artistId', 'ArtistId');
      final ticks =
          _jsonVal<num>(raw, 'runTimeTicks', 'RunTimeTicks')?.toInt() ?? 0;
      tracks.add(
        AudioTrack(
          id: id,
          title: _jsonVal<String>(raw, 'title', 'Title') ?? 'Track',
          artist: _jsonVal<String>(raw, 'artist', 'Artist') ?? '',
          album: _jsonVal<String>(raw, 'album', 'Album'),
          albumId: albumId,
          artistId: artistId,
          artworkUrl: jellyfin.artworkUrl(albumId ?? id),
          duration: Duration(microseconds: ticks ~/ 10),
          kind: MediaKind.music,
        ),
      );
    }
    return SmartMixResult(
      name: _jsonVal<String>(data, 'name', 'Name') ?? 'Mix',
      mixType: _jsonVal<String>(data, 'mixType', 'MixType') ?? '',
      source: _jsonVal<String>(data, 'source', 'Source') ?? 'jellyfin',
      tracks: tracks,
    );
  }
}
