import 'dart:convert';

import 'package:dio/dio.dart';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../models/recommendation_exclusion.dart';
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
    this.mixBias = false,
    this.listeningStats = false,
  });

  final bool podcastSync;
  final bool smartMixes;
  final bool preferencesSync;
  final bool mediaRequests;
  final bool audioMuse;
  final bool mixBias;
  final bool listeningStats;

  factory PluginFeatures.fromJson(Map<String, dynamic> json) {
    return PluginFeatures(
      podcastSync: _jsonVal<bool>(json, 'podcastSync', 'PodcastSync') ?? false,
      smartMixes: _jsonVal<bool>(json, 'smartMixes', 'SmartMixes') ?? false,
      preferencesSync:
          _jsonVal<bool>(json, 'preferencesSync', 'PreferencesSync') ?? false,
      mediaRequests:
          _jsonVal<bool>(json, 'mediaRequests', 'MediaRequests') ?? false,
      audioMuse: _jsonVal<bool>(json, 'audioMuse', 'AudioMuse') ?? false,
      mixBias: _jsonVal<bool>(json, 'mixBias', 'MixBias') ?? false,
      listeningStats:
          _jsonVal<bool>(json, 'listeningStats', 'ListeningStats') ?? false,
    );
  }

  List<String> get activeLabels => [
    if (podcastSync) 'Podcasts',
    if (preferencesSync) 'Settings',
    if (mediaRequests) 'Requests',
    if (smartMixes) 'Smart Mixes',
    if (audioMuse) 'AudioMuse-AI',
    if (listeningStats) 'Stats',
  ];
}

class ListeningStatEntry {
  const ListeningStatEntry({
    required this.id,
    required this.name,
    required this.plays,
  });

  final String id;
  final String name;
  final int plays;

  factory ListeningStatEntry.fromJson(Map<String, dynamic> json) =>
      ListeningStatEntry(
        id: (_jsonVal<String>(json, 'id', 'Id')) ?? '',
        name: (_jsonVal<String>(json, 'name', 'Name')) ?? '',
        plays: (_jsonVal<num>(json, 'plays', 'Plays'))?.toInt() ?? 0,
      );
}

class ListeningStatsResult {
  const ListeningStatsResult({
    required this.period,
    required this.isPartialPeriod,
    required this.totalPlays,
    required this.estimatedMinutes,
    required this.topTracks,
    required this.topArtists,
  });

  final String period;
  final bool isPartialPeriod;
  final int totalPlays;
  final int estimatedMinutes;
  final List<ListeningStatEntry> topTracks;
  final List<ListeningStatEntry> topArtists;

  factory ListeningStatsResult.fromJson(Map<String, dynamic> json) {
    List<ListeningStatEntry> parseList(String a, String b) {
      final raw = _jsonVal<List<dynamic>>(json, a, b) ?? const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => ListeningStatEntry.fromJson(Map<String, dynamic>.from(m)))
          .toList(growable: false);
    }

    return ListeningStatsResult(
      period: (_jsonVal<String>(json, 'period', 'Period')) ?? 'month',
      isPartialPeriod:
          _jsonVal<bool>(json, 'isPartialPeriod', 'IsPartialPeriod') ?? false,
      totalPlays:
          (_jsonVal<num>(json, 'totalPlays', 'TotalPlays'))?.toInt() ?? 0,
      estimatedMinutes:
          (_jsonVal<num>(
            json,
            'estimatedMinutes',
            'EstimatedMinutes',
          ))?.toInt() ??
          0,
      topTracks: parseList('topTracks', 'TopTracks'),
      topArtists: parseList('topArtists', 'TopArtists'),
    );
  }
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
      apiVersion: _jsonVal<num>(json, 'apiVersion', 'ApiVersion')?.toInt() ?? 1,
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

/// A mix in one of the plugin's two namespaces. The recommendation route
/// takes an ID, not a server-supplied endpoint.
typedef MixRoute = ({String id, bool recommendation});

class SmartMixResult {
  const SmartMixResult({
    required this.name,
    required this.mixType,
    required this.source,
    required this.tracks,
    this.generatedAtMs,
    this.subtitle,
  });

  final String name;
  final String mixType;
  final String source;
  final List<AudioTrack> tracks;
  final int? generatedAtMs;
  final String? subtitle;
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

  Map<String, dynamic> toJson() => {
    'id': id,
    'endpoint': endpoint,
    'title': title,
    'subtitle': subtitle,
    'category': category,
    'accentHex': accentHex,
    if (artworkUrl != null) 'artworkUrl': artworkUrl,
    'previewArtworkUrls': previewArtworkUrls,
  };

  factory MixCardItem.fromJson(Map<String, dynamic> json) => MixCardItem(
    id: (json['id'] as String?) ?? '',
    endpoint: (json['endpoint'] as String?) ?? '',
    title: (json['title'] as String?) ?? '',
    subtitle: (json['subtitle'] as String?) ?? '',
    category: (json['category'] as String?) ?? 'core',
    accentHex: (json['accentHex'] as String?) ?? '#5B4B8A',
    artworkUrl: json['artworkUrl'] as String?,
    previewArtworkUrls:
        ((json['previewArtworkUrls'] as List<dynamic>?) ?? const [])
            .whereType<String>()
            .toList(),
  );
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
  String sessionMixBias = 'balanced';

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
      AppLogger.instance.log(
        'Janthina plugin detect skipped: not authenticated',
        level: 'D',
      );
      return null;
    }
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/capabilities',
        options: _options(receiveTimeout: const Duration(seconds: 5)),
      );
      final data = res.data;
      final pluginName = data == null
          ? null
          : _jsonVal<String>(data, 'pluginName', 'PluginName');
      if (data == null || pluginName != 'Janthina') {
        AppLogger.instance.log(
          'Janthina plugin detect unexpected payload from $url/Janthina/capabilities: $data',
          level: 'D',
        );
        return null;
      }
      final caps = PluginCapabilities.fromJson(data);
      AppLogger.instance.log(
        'Janthina plugin detected: v${caps.version} (${caps.features.activeLabels.join(', ')})',
        level: 'I',
      );
      return caps;
    } on DioException catch (e) {
      AppLogger.instance.log(
        'Janthina plugin detect failed (${e.response?.statusCode ?? e.type}): ${e.message}',
        level: 'D',
      );
      return null;
    } catch (e) {
      AppLogger.instance.log(
        'Janthina plugin detect parse error: $e',
        level: 'W',
      );
      return null;
    }
  }

  /// Performs bidirectional LWW sync for podcast subscriptions, per-show
  /// settings, episode states (`played`/`inboxState`), and resume positions.
  Future<bool> syncPodcasts() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return false;

    const cursorVersion = 2;
    final sinceMs = await db.podcastSyncCursor(
      cursorVersion,
      storage.getLastPodcastSyncMs(),
    );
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

    final (epStates, clocks) = await db.getEpisodeSyncSnapshot();
    final podResumes = await db.getPodcastResumePositionsWithTimestamps();
    final allEpIds = <String>{...epStates.keys, ...podResumes.keys};

    final epPayload = <Map<String, dynamic>>[];
    for (final epId in allEpIds) {
      final st = epStates[epId];
      final res = podResumes[epId];
      final stTs = st?.updatedAt ?? 0;
      final resTs = res?.updatedAt ?? 0;
      final maxTs = stTs > resTs ? stTs : resTs;
      final playedAt = clocks[epId]?.played ?? stTs;
      final inboxAt = clocks[epId]?.inbox ?? stTs;
      epPayload.add({
        'episodeId': epId,
        if (st != null && playedAt > 0) ...{
          'played': st.played,
          'playedUpdatedAt': playedAt,
        },
        if (st != null && inboxAt > 0) ...{
          'inboxState': st.inboxState,
          'inboxUpdatedAt': inboxAt,
        },
        if (res != null) ...{
          'positionMs': res.position.inMilliseconds,
          'positionUpdatedAt': resTs,
        },
        'updatedAt': maxTs,
      });
    }

    try {
      final res = await jellyfin.dio.post<Map<String, dynamic>>(
        // No fallback: older plugins replace the entire row on sparse writes.
        '$url/Janthina/podcasts/sync/v2',
        data: {
          'cursorVersion': cursorVersion,
          'sinceMs': sinceMs,
          'subscriptions': subsPayload,
          'episodeStates': epPayload,
        },
        options: _options(),
      );
      final data = res.data;
      if (data == null) return false;

      final remoteSubs = _jsonVal<List<dynamic>>(
        data,
        'subscriptions',
        'Subscriptions',
      );
      final remoteStates = _jsonVal<List<dynamic>>(
        data,
        'episodeStates',
        'EpisodeStates',
      );
      final serverTime = _jsonVal<int>(data, 'serverTimeMs', 'ServerTimeMs');
      if (remoteSubs == null ||
          remoteStates == null ||
          serverTime == null ||
          serverTime < 0) {
        return false;
      }
      for (final raw in remoteSubs) {
        if (raw is! Map<String, dynamic>) return false;
        final feedUrl = (_jsonVal<String>(raw, 'feedUrl', 'FeedUrl') ?? '')
            .trim();
        if (feedUrl.isEmpty) return false;
        final isDeleted =
            _jsonVal<bool>(raw, 'isDeleted', 'IsDeleted') ?? false;
        final remoteTs =
            _jsonVal<num>(raw, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0;
        // The user can unsubscribe or re-subscribe while the request is in flight.
        final tombstoneTs = storage.getDeletedPodcastTombstones()[feedUrl];
        if (isDeleted) {
          if ((tombstoneTs == null || remoteTs > tombstoneTs) &&
              await db.deletePodcastFromSync(feedUrl, remoteTs)) {
            await storage.recordDeletedPodcast(feedUrl, remoteTs);
          }
        } else {
          if (tombstoneTs == null || remoteTs > tombstoneTs) {
            await storage.clearDeletedPodcast(feedUrl);
            await db.upsertPodcastFromSync(
              show: PodcastShow(
                feedUrl: feedUrl,
                title: _jsonVal<String>(raw, 'title', 'Title') ?? 'Podcast',
                author: _jsonVal<String>(raw, 'author', 'Author') ?? '',
                artworkUrl: _jsonVal<String>(raw, 'artworkUrl', 'ArtworkUrl'),
                description: _jsonVal<String>(
                  raw,
                  'description',
                  'Description',
                ),
              ),
              autoDownload:
                  _jsonVal<bool>(raw, 'autoDownload', 'AutoDownload') ?? false,
              autoAddToInbox:
                  _jsonVal<bool>(raw, 'autoAddToInbox', 'AutoAddToInbox') ??
                  true,
              defaultSpeed:
                  (_jsonVal<num>(
                            raw,
                            'defaultSpeed',
                            'DefaultSpeed',
                          )?.toDouble() ??
                          1.0)
                      .clamp(0.5, 3.0),
              updatedAt: remoteTs,
            );
          }
        }
      }

      for (final raw in remoteStates) {
        if (raw is! Map<String, dynamic>) return false;
        final epId = (_jsonVal<String>(raw, 'episodeId', 'EpisodeId') ?? '')
            .trim();
        if (epId.isEmpty) return false;
        final remoteTs =
            _jsonVal<num>(raw, 'updatedAt', 'UpdatedAt')?.toInt() ?? 0;
        await db.upsertEpisodeStateFromSync(
          episodeId: epId,
          played: _jsonVal<bool>(raw, 'played', 'Played'),
          playedUpdatedAt: _jsonVal<int>(
            raw,
            'playedUpdatedAt',
            'PlayedUpdatedAt',
          ),
          inboxState: _jsonVal<int>(raw, 'inboxState', 'InboxState'),
          inboxUpdatedAt: _jsonVal<int>(
            raw,
            'inboxUpdatedAt',
            'InboxUpdatedAt',
          ),
          updatedAt: remoteTs,
        );
        final posMs = _jsonVal<int>(raw, 'positionMs', 'PositionMs');
        if (posMs != null && posMs >= 0) {
          await db.saveResumePositionIfNewer(
            epId,
            Duration(milliseconds: posMs),
            _jsonVal<int>(raw, 'positionUpdatedAt', 'PositionUpdatedAt') ??
                remoteTs,
          );
        }
      }

      final version = _jsonVal<int>(data, 'cursorVersion', 'CursorVersion');
      await db.checkpointPodcastSync(
        cursorVersion,
        version == cursorVersion ? serverTime : 0,
      );
      await storage.setLastPodcastSyncMs(serverTime);
      AppLogger.instance.log(
        'Janthina plugin podcast sync complete (${remoteSubs.length} subs, ${remoteStates.length} states)',
        level: 'I',
      );
      return true;
    } catch (e) {
      AppLogger.instance.log(
        'Janthina plugin podcast sync error: $e',
        level: 'W',
      );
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

      final pushTs = localTs > 0
          ? localTs
          : DateTime.now().millisecondsSinceEpoch;
      final outgoing = Map<String, dynamic>.from(localSettings.toSyncedJson());
      if (serverJson.isNotEmpty && serverJson != '{}') {
        try {
          final existing = jsonDecode(serverJson);
          if (existing is Map<String, dynamic> &&
              existing.containsKey('recentMusicQueues')) {
            outgoing['recentMusicQueues'] = existing['recentMusicQueues'];
          }
        } catch (_) {}
      }
      await jellyfin.dio.put<Map<String, dynamic>>(
        '$url/Janthina/preferences',
        data: {
          'json': jsonEncode(outgoing),
          'updatedAt': pushTs,
        },
        options: _options(),
      );
      return null;
    } catch (e) {
      AppLogger.instance.log(
        'Janthina plugin preferences sync error: $e',
        level: 'W',
      );
      return null;
    }
  }

  /// Cross-device music queue continuity synced inside the companion plugin's
  /// existing preferences JSON store so zero server plugin upgrade is required.
  Future<bool> syncMusicQueues() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return false;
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

      final serverMap = <String, dynamic>{};
      if (serverJson.isNotEmpty && serverJson != '{}') {
        final decoded = jsonDecode(serverJson);
        if (decoded is Map<String, dynamic>) {
          serverMap.addAll(decoded);
        }
      }

      final remoteRaw = serverMap['recentMusicQueues'];
      final remoteQueues = remoteRaw is List<dynamic>
          ? remoteRaw.whereType<Map<String, dynamic>>().toList()
          : const <Map<String, dynamic>>[];
      final localQueues = storage.loadRawRecentMusicQueues();

      final byKey = <String, Map<String, dynamic>>{};
      void mergeList(List<Map<String, dynamic>> source) {
        for (final entry in source) {
          final key = entry['key'] as String?;
          if (key == null || key.isEmpty) continue;
          final ts = (entry['updatedAtMs'] as num?)?.toInt() ?? 0;
          final prev = byKey[key];
          final prevTs = (prev?['updatedAtMs'] as num?)?.toInt() ?? -1;
          if (prev == null || ts >= prevTs) {
            final copy = Map<String, dynamic>.from(entry);
            final qRaw = copy['queue'];
            if (qRaw is List<dynamic> && qRaw.length > 50) {
              final idx = ((copy['currentIndex'] as num?)?.toInt() ?? 0).clamp(
                0,
                qRaw.length - 1,
              );
              final start = (idx - 10).clamp(0, qRaw.length - 50);
              copy['queue'] = qRaw.sublist(start, start + 50);
              copy['currentIndex'] = idx - start;
            }
            byKey[key] = copy;
          }
        }
      }

      mergeList(remoteQueues);
      mergeList(localQueues);
      final merged = byKey.values.toList()
        ..sort(
          (a, b) => ((b['updatedAtMs'] as num?)?.toInt() ?? 0).compareTo(
            (a['updatedAtMs'] as num?)?.toInt() ?? 0,
          ),
        );
      final top = merged.take(3).toList();
      final topEncoded = jsonEncode(top);

      if (topEncoded != jsonEncode(localQueues)) {
        await storage.replaceRecentMusicQueues(top);
      }
      if (topEncoded != jsonEncode(remoteQueues)) {
        serverMap['recentMusicQueues'] = top;
        await jellyfin.dio.put<Map<String, dynamic>>(
          '$url/Janthina/preferences',
          data: {
            'json': jsonEncode(serverMap),
            'updatedAt': serverTs,
          },
          options: _options(),
        );
      }
      return true;
    } catch (e) {
      AppLogger.instance.log(
        'Janthina plugin music queue sync error: $e',
        level: 'D',
      );
      return false;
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

  /// Administrator-only operation. Regular app refreshes use getMediaRequests.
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
      final rawPreviews =
          _jsonVal<List<dynamic>>(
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

      final pushTs = localTs > 0
          ? localTs
          : DateTime.now().millisecondsSinceEpoch;
      await jellyfin.dio.put<Map<String, dynamic>>(
        '$url/Janthina/artists/followed',
        data: {'artists': localArtists, 'updatedAt': pushTs},
        options: _options(),
      );
      return null;
    } catch (e) {
      AppLogger.instance.log(
        'Plugin syncFollowedArtists failed: $e',
        level: 'W',
      );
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
      final raw =
          _jsonVal<List<dynamic>>(data, 'itemIds', 'ItemIds') ?? const [];
      return raw.whereType<String>().toSet();
    } catch (e) {
      AppLogger.instance.log(
        'Plugin getDislikedTrackIds failed: $e',
        level: 'W',
      );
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
    } catch (e) {
      AppLogger.instance.log('Plugin setTrackDisliked failed: $e', level: 'W');
    }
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

  Future<SmartMixResult?> getRecommendationMix(
    String mixId, {
    bool refresh = false,
    String? bias,
    List<String>? skipIds,
    List<String>? saveIds,
  }) async {
    final data = await _getRecommendationMix(
      mixId,
      refresh: refresh,
      bias: bias,
      skipIds: skipIds,
      saveIds: saveIds,
    );
    if (data == null) return null;
    final result = _parseSmartMix(data);
    return result.mixType == mixId ? result : null;
  }

  Future<Map<String, dynamic>?> _getRecommendationMix(
    String mixId, {
    bool refresh = false,
    bool debug = false,
    String? bias,
    List<String>? skipIds,
    List<String>? saveIds,
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    if (!RegExp(r'^[a-z0-9]+(?:-[a-z0-9]+)*$').hasMatch(mixId)) {
      throw ArgumentError.value(mixId, 'mixId', 'Expected a recommendation ID');
    }
    final effectiveBias = bias ?? sessionMixBias;
    final res = await jellyfin.dio.get<Map<String, dynamic>>(
      '$url/Janthina/Recommendations/Mix/$mixId',
      queryParameters: {
        'christmasWindow': storage.loadSettings().christmasWindowParam,
        'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        if (refresh) 'refresh': true,
        if (debug) 'debug': true,
        if (effectiveBias != 'balanced') 'bias': effectiveBias,
        if (skipIds != null && skipIds.isNotEmpty) 'skipIds': skipIds.join(','),
        if (saveIds != null && saveIds.isNotEmpty) 'saveIds': saveIds.join(','),
      },
      options: _options(),
    );
    return res.data;
  }

  Future<ListeningStatsResult?> getListeningStats({
    String period = 'month',
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/Stats',
        queryParameters: {'period': period},
        options: _options(),
      );
      final data = res.data;
      if (data == null) return null;
      return ListeningStatsResult.fromJson(data);
    } catch (e) {
      AppLogger.instance.log(
        'Plugin getListeningStats failed: ${AppLogger.summarizeErrorForLog(e)}',
        level: 'W',
      );
      return null;
    }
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

  Future<SmartMixResult?> getRecommendationRadio(
    String seedItemId, {
    int limit = 25,
    List<String> recentCompletedIds = const [],
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    final response = await jellyfin.dio.post<Map<String, dynamic>>(
      '$url/Janthina/Recommendations/Radio',
      data: {
        'seedItemId': seedItemId,
        'limit': limit,
        if (recentCompletedIds.isNotEmpty)
          'recentCompletedIds': recentCompletedIds,
      },
      options: _options(),
    );
    final data = response.data;
    return data == null ? null : _parseSmartMix(data);
  }

  SmartMixResult _parseSmartMix(Map<String, dynamic> data) {
    // Match the compact Jellyfin IDs used by the catalog and download map.
    String? itemId(Map<String, dynamic> raw, String lower, String upper) {
      final value = _jsonVal<String>(raw, lower, upper);
      return value == null ? null : exclusionId(value) ?? value;
    }

    final rawItems =
        _jsonVal<List<dynamic>>(data, 'items', 'Items') ?? const [];
    final tracks = <AudioTrack>[];
    for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
      final id = itemId(raw, 'id', 'Id') ?? '';
      if (id.isEmpty) continue;
      final albumId = itemId(raw, 'albumId', 'AlbumId');
      final artistId = itemId(raw, 'artistId', 'ArtistId');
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
      subtitle: _jsonVal<String>(data, 'subtitle', 'Subtitle'),
      mixType:
          _jsonVal<String>(data, 'mixId', 'MixId') ??
          _jsonVal<String>(data, 'mixType', 'MixType') ??
          '',
      source: _jsonVal<String>(data, 'source', 'Source') ?? 'jellyfin',
      tracks: tracks,
      generatedAtMs: _jsonVal<num>(
        data,
        'generatedAtMs',
        'GeneratedAtMs',
      )?.toInt(),
    );
  }

  // ===========================================================================
  // Sprint 6: Speed Dial, Mix Hub, Exclusions, Telemetry & Explainability
  // ===========================================================================

  Future<SpeedDialResponse?> getSpeedDial({
    String? mood,
    int? kidsQuota,
    String? christmasWindow,
    bool debug = false,
    bool refresh = false,
  }) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/Recommendations/SpeedDial',
        queryParameters: {
          if (mood != null && mood.isNotEmpty) 'mood': mood,
          'kidsQuota': ?kidsQuota,
          'christmasWindow': ?christmasWindow,
          'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
          if (debug) 'debug': true,
          if (refresh) 'refresh': true,
        },
        options: _options(),
      );
      final data = res.data;
      if (data == null) return null;
      return SpeedDialResponse.fromJson(data);
    } catch (e) {
      AppLogger.instance.log('Plugin getSpeedDial failed: $e', level: 'W');
      return null;
    }
  }

  Future<MixHubResponse?> getMixHub({String? christmasWindow}) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/Recommendations/Hub',
        queryParameters: {
          'christmasWindow': ?christmasWindow,
          'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        },
        options: _options(),
      );
      final data = res.data;
      if (data == null) return null;
      return MixHubResponse.fromJson(
        data,
        artworkFor: (id) => jellyfin.artworkUrl(id),
      );
    } catch (e) {
      AppLogger.instance.log('Plugin getMixHub failed: $e', level: 'W');
      return null;
    }
  }

  Future<MixDebugReport?> getMixDebugReport(
    String mixId, {
    required SmartMixResult selection,
  }) async {
    try {
      if (selection.mixType != mixId || selection.tracks.isEmpty) return null;
      final data = await _getRecommendationMix(mixId, debug: true);
      if (data == null) return null;
      final raw = _jsonVal<Map<String, dynamic>>(data, 'debug', 'Debug');
      if (raw == null) return null;
      final explained = _parseSmartMix(data);
      final report = MixDebugReport.fromJson(raw);
      // Never describe another generation, even for the same recipe.
      if (explained.mixType != mixId ||
          explained.generatedAtMs != selection.generatedAtMs ||
          !_sameMixTracks(selection, explained.tracks.map((t) => t.id)) ||
          !_sameMixTracks(
            selection,
            report.includedTracks.map((t) => t.itemId),
          )) {
        return null;
      }
      return report;
    } catch (e) {
      AppLogger.instance.log('Plugin getMixDebugReport failed: $e', level: 'D');
      return null;
    }
  }

  bool _sameMixTracks(SmartMixResult selection, Iterable<String> candidateIds) {
    // Jellyfin serializes Guid items with hyphens; debug DTOs use Guid N.
    String normalized(String id) => id.replaceAll('-', '').toLowerCase();
    final ids = candidateIds.iterator;
    for (final track in selection.tracks) {
      if (!ids.moveNext() || normalized(ids.current) != normalized(track.id)) {
        return false;
      }
    }
    return !ids.moveNext();
  }

  /// Null means unavailable or malformed; an empty snapshot means unhide all.
  Future<Set<RecommendationExclusion>?> getExclusions() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/Exclusions',
        options: _options(),
      );
      final data = res.data;
      if (res.statusCode != 200 || data == null) return null;
      final result = <RecommendationExclusion>{};
      if (data.containsKey('items') || data.containsKey('Items')) {
        final items = _jsonVal<List<dynamic>>(data, 'items', 'Items');
        if (items == null) return null;
        for (final item in items) {
          if (item is! Map<String, dynamic>) return null;
          final id = _jsonVal<String>(item, 'itemId', 'ItemId');
          final kind = _jsonVal<String>(item, 'itemKind', 'ItemKind');
          if (id == null || kind == null) return null;
          final entry = parseExclusion(id, kind);
          if (entry == null) return null;
          result.add(entry);
        }
      } else {
        final ids = _jsonVal<List<dynamic>>(data, 'itemIds', 'ItemIds');
        if (ids == null) return null;
        for (final id in ids) {
          if (id is! String) return null;
          final entry = parseExclusion(id);
          if (entry == null) return null;
          result.add(entry);
        }
      }
      return result;
    } catch (e) {
      AppLogger.instance.log('Plugin getExclusions failed: $e', level: 'W');
      return null;
    }
  }

  Future<Set<String>> getExcludedIds() async =>
      (await getExclusions())?.map((entry) => entry.id).toSet() ?? const {};

  Future<bool> setExcluded(
    String itemId,
    bool excluded, {
    String itemKind = 'song',
  }) async {
    final url = _baseUrl;
    final entry = parseExclusion(itemId, itemKind);
    if (!jellyfin.isAuthenticated || url == null || entry == null) return false;
    final path = '$url/Janthina/Exclusions/${entry.id}';
    final kind = {'itemKind': entry.kind};
    try {
      final res = excluded
          ? await jellyfin.dio.post<Map<String, dynamic>>(
              path,
              data: kind,
              options: _options(),
            )
          : await jellyfin.dio.delete<Map<String, dynamic>>(
              path,
              queryParameters: kind,
              options: _options(),
            );
      final data = res.data;
      if (res.statusCode != 200 || data == null) return false;
      final echoed = _jsonVal<String>(data, 'itemId', 'ItemId');
      final echoedKind = _jsonVal<String>(data, 'itemKind', 'ItemKind');
      return echoed != null &&
          exclusionId(echoed) == entry.id &&
          (echoedKind == null || echoedKind.toLowerCase() == entry.kind) &&
          _jsonVal<bool>(data, 'excluded', 'Excluded') == excluded;
    } catch (e) {
      AppLogger.instance.log('Plugin setExcluded failed: $e', level: 'W');
      return false;
    }
  }

  Future<bool> postTelemetryEvents(List<Map<String, dynamic>> events) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null || events.isEmpty) {
      return false;
    }
    try {
      await jellyfin.dio.post<void>(
        '$url/Janthina/Telemetry/Events',
        data: {'events': events},
        options: _options(),
      );
      return true;
    } catch (e) {
      AppLogger.instance.log(
        'Plugin postTelemetryEvents failed: $e',
        level: 'D',
      );
      return false;
    }
  }

  Future<Map<String, dynamic>?> getAdminConfig() async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.get<Map<String, dynamic>>(
        '$url/Janthina/admin/config',
        options: _options(),
      );
      return res.data;
    } catch (e) {
      AppLogger.instance.log('Plugin getAdminConfig failed: $e', level: 'W');
      return null;
    }
  }

  Future<Map<String, dynamic>?> updateAdminConfig(
    Map<String, dynamic> payload,
  ) async {
    final url = _baseUrl;
    if (!jellyfin.isAuthenticated || url == null) return null;
    try {
      final res = await jellyfin.dio.post<Map<String, dynamic>>(
        '$url/Janthina/admin/config',
        data: payload,
        options: _options(),
      );
      return res.data;
    } catch (e) {
      AppLogger.instance.log('Plugin updateAdminConfig failed: $e', level: 'W');
      return null;
    }
  }
}

class SpeedDialTile {
  const SpeedDialTile({
    required this.id,
    required this.tileType,
    required this.title,
    required this.subtitle,
    this.badge,
    this.lane = 'adult',
    this.score = 0,
    this.endpoint,
    this.mixId,
    this.artworkItemId,
    this.previewArtworkIds = const [],
    this.trackIds = const [],
  });

  final String id;
  final String tileType;
  final String title;
  final String subtitle;
  final String? badge;
  final String lane;
  final double score;
  final String? endpoint;
  final String? mixId;
  final String? artworkItemId;
  final List<String> previewArtworkIds;
  final List<String> trackIds;

  bool get isMix => tileType == 'mix';

  factory SpeedDialTile.fromJson(Map<String, dynamic> j) => SpeedDialTile(
    id: _jsonVal<String>(j, 'id', 'Id') ?? '',
    tileType: _jsonVal<String>(j, 'tileType', 'TileType') ?? 'mix',
    title: _jsonVal<String>(j, 'title', 'Title') ?? '',
    subtitle: _jsonVal<String>(j, 'subtitle', 'Subtitle') ?? '',
    badge: _jsonVal<String>(j, 'badge', 'Badge'),
    lane: _jsonVal<String>(j, 'lane', 'Lane') ?? 'adult',
    score: (_jsonVal<num>(j, 'score', 'Score') ?? 0).toDouble(),
    endpoint: _jsonVal<String>(j, 'endpoint', 'Endpoint'),
    mixId: _jsonVal<String>(j, 'mixId', 'MixId'),
    artworkItemId: _jsonVal<String>(j, 'artworkItemId', 'ArtworkItemId'),
    previewArtworkIds:
        (_jsonVal<List<dynamic>>(j, 'previewArtworkIds', 'PreviewArtworkIds') ??
                const [])
            .whereType<String>()
            .toList(),
    trackIds: (_jsonVal<List<dynamic>>(j, 'trackIds', 'TrackIds') ?? const [])
        .whereType<String>()
        .toList(),
  );
}

class SpeedDialResponse {
  const SpeedDialResponse({
    this.activeMood,
    this.christmasActive = false,
    this.kidsQuota = 2,
    this.fromCache = false,
    this.tiles = const [],
    this.debug,
  });

  final String? activeMood;
  final bool christmasActive;
  final int kidsQuota;
  final bool fromCache;
  final List<SpeedDialTile> tiles;
  final MixDebugReport? debug;

  /// Filters out mixes with fewer than [minOfflineTracks] downloaded tracks when offline.
  List<SpeedDialTile> filterForOffline(
    Set<String> downloadedIds, {
    int minOfflineTracks = 5,
  }) {
    return tiles.where((t) {
      if (t.isMix) {
        final dlCount = t.trackIds.where(downloadedIds.contains).length;
        return dlCount >= minOfflineTracks;
      }
      return t.trackIds.any(downloadedIds.contains);
    }).toList();
  }

  factory SpeedDialResponse.fromJson(Map<String, dynamic> j) {
    final debugRaw = _jsonVal<Map<String, dynamic>>(j, 'debug', 'Debug');
    return SpeedDialResponse(
      activeMood: _jsonVal<String>(j, 'activeMood', 'ActiveMood'),
      christmasActive:
          _jsonVal<bool>(j, 'christmasActive', 'ChristmasActive') ?? false,
      kidsQuota: _jsonVal<num>(j, 'kidsQuota', 'KidsQuota')?.toInt() ?? 2,
      fromCache: _jsonVal<bool>(j, 'fromCache', 'FromCache') ?? false,
      tiles: (_jsonVal<List<dynamic>>(j, 'tiles', 'Tiles') ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SpeedDialTile.fromJson)
          .toList(),
      debug: debugRaw == null ? null : MixDebugReport.fromJson(debugRaw),
    );
  }
}

class MixHubSection {
  const MixHubSection({
    required this.id,
    required this.title,
    required this.mixes,
  });

  final String id;
  final String title;
  final List<MixCardItem> mixes;

  factory MixHubSection.fromJson(
    Map<String, dynamic> j, {
    String? Function(String id)? artworkFor,
  }) => MixHubSection(
    id: _jsonVal<String>(j, 'id', 'Id') ?? '',
    title: _jsonVal<String>(j, 'title', 'Title') ?? '',
    mixes: (_jsonVal<List<dynamic>>(j, 'mixes', 'Mixes') ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((m) {
          final artId = _jsonVal<String>(m, 'artworkItemId', 'ArtworkItemId');
          final prevIds =
              (_jsonVal<List<dynamic>>(
                        m,
                        'previewArtworkIds',
                        'PreviewArtworkIds',
                      ) ??
                      const [])
                  .whereType<String>()
                  .toList();
          return MixCardItem(
            id: _jsonVal<String>(m, 'id', 'Id') ?? '',
            endpoint: _jsonVal<String>(m, 'endpoint', 'Endpoint') ?? '',
            title: _jsonVal<String>(m, 'title', 'Title') ?? '',
            subtitle: _jsonVal<String>(m, 'subtitle', 'Subtitle') ?? '',
            category: _jsonVal<String>(m, 'category', 'Category') ?? 'core',
            accentHex:
                _jsonVal<String>(m, 'accentHex', 'AccentHex') ?? '#5B4B8A',
            artworkUrl: artId != null && artworkFor != null
                ? artworkFor(artId)
                : null,
            previewArtworkUrls: artworkFor != null
                ? prevIds.map(artworkFor).whereType<String>().toList()
                : const [],
          );
        })
        .toList(),
  );
}

class MixHubResponse {
  const MixHubResponse({
    this.christmasActive = false,
    this.sections = const [],
  });

  final bool christmasActive;
  final List<MixHubSection> sections;

  factory MixHubResponse.fromJson(
    Map<String, dynamic> j, {
    String? Function(String id)? artworkFor,
  }) => MixHubResponse(
    christmasActive:
        _jsonVal<bool>(j, 'christmasActive', 'ChristmasActive') ?? false,
    sections: (_jsonVal<List<dynamic>>(j, 'sections', 'Sections') ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((s) => MixHubSection.fromJson(s, artworkFor: artworkFor))
        .toList(),
  );
}

class DebugTrackScore {
  const DebugTrackScore({
    required this.itemId,
    required this.title,
    required this.artist,
    required this.score,
    required this.clapSim,
    required this.affinity,
    required this.recency,
    required this.context,
    required this.slice,
  });

  final String itemId;
  final String title;
  final String artist;
  final double? score;
  final double? clapSim;
  final double? affinity;
  final double? recency;
  final double? context;
  final String slice;

  factory DebugTrackScore.fromJson(Map<String, dynamic> j) => DebugTrackScore(
    itemId: _jsonVal<String>(j, 'itemId', 'ItemId') ?? '',
    title: _jsonVal<String>(j, 'title', 'Title') ?? '',
    artist: _jsonVal<String>(j, 'artist', 'Artist') ?? '',
    score: _jsonVal<num>(j, 'score', 'Score')?.toDouble(),
    clapSim: _jsonVal<num>(j, 'clapSim', 'ClapSim')?.toDouble(),
    affinity: _jsonVal<num>(j, 'affinity', 'Affinity')?.toDouble(),
    recency: _jsonVal<num>(j, 'recency', 'Recency')?.toDouble(),
    context: _jsonVal<num>(j, 'context', 'Context')?.toDouble(),
    slice: _jsonVal<String>(j, 'slice', 'Slice') ?? '',
  );
}

class DebugDroppedCandidate {
  const DebugDroppedCandidate({
    required this.itemId,
    required this.title,
    required this.artist,
    required this.reason,
  });

  final String itemId;
  final String title;
  final String artist;
  final String reason;

  factory DebugDroppedCandidate.fromJson(Map<String, dynamic> j) =>
      DebugDroppedCandidate(
        itemId: _jsonVal<String>(j, 'itemId', 'ItemId') ?? '',
        title: _jsonVal<String>(j, 'title', 'Title') ?? '',
        artist: _jsonVal<String>(j, 'artist', 'Artist') ?? '',
        reason: _jsonVal<String>(j, 'reason', 'Reason') ?? '',
      );
}

class MixDebugReport {
  const MixDebugReport({
    required this.recipe,
    required this.lane,
    this.activeTags = const [],
    this.audioMuseQuery,
    this.generationTimeMs,
    this.fetchedCount,
    this.filteredCount,
    this.selectedCount,
    this.includedTracks = const [],
    this.droppedCandidates = const [],
  });

  final String recipe;
  final String lane;
  final List<String> activeTags;
  final String? audioMuseQuery;
  final int? generationTimeMs;
  final int? fetchedCount;
  final int? filteredCount;
  final int? selectedCount;
  final List<DebugTrackScore> includedTracks;
  final List<DebugDroppedCandidate> droppedCandidates;

  factory MixDebugReport.fromJson(Map<String, dynamic> j) => MixDebugReport(
    recipe: _jsonVal<String>(j, 'recipe', 'Recipe') ?? '',
    lane: _jsonVal<String>(j, 'lane', 'Lane') ?? '',
    activeTags:
        (_jsonVal<List<dynamic>>(j, 'activeTags', 'ActiveTags') ?? const [])
            .whereType<String>()
            .toList(),
    audioMuseQuery: _jsonVal<String>(j, 'audioMuseQuery', 'AudioMuseQuery'),
    generationTimeMs: _jsonVal<num>(
      j,
      'generationTimeMs',
      'GenerationTimeMs',
    )?.toInt(),
    fetchedCount: _jsonVal<num>(j, 'fetchedCount', 'FetchedCount')?.toInt(),
    filteredCount: _jsonVal<num>(j, 'filteredCount', 'FilteredCount')?.toInt(),
    selectedCount: _jsonVal<num>(j, 'selectedCount', 'SelectedCount')?.toInt(),
    includedTracks:
        (_jsonVal<List<dynamic>>(j, 'includedTracks', 'IncludedTracks') ??
                const [])
            .whereType<Map<String, dynamic>>()
            .map(DebugTrackScore.fromJson)
            .toList(),
    droppedCandidates:
        (_jsonVal<List<dynamic>>(j, 'droppedCandidates', 'DroppedCandidates') ??
                const [])
            .whereType<Map<String, dynamic>>()
            .map(DebugDroppedCandidate.fromJson)
            .toList(),
  );
}
