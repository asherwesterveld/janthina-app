import 'dart:convert';
import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';

class AppStorage {
  AppStorage(this._prefs, {FlutterSecureStorage? secureStorage})
      : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;

  static const _sessionKey = 'jf_session_v1';
  static const _accessTokenKey = 'jf_access_token_v1';
  static const _deviceIdKey = 'janthina_device_id_v1';
  static const _lastFullWarmSyncKey = 'last_full_warm_sync_ms_v1';

  JellyfinSession? _cachedSession;
  AppSettings? _cachedSettings;

  /// Returns a stable per-install device ID, generating one on first call.
  String getOrCreateDeviceId() {
    final existing = _prefs.getString(_deviceIdKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final id = 'janthina-$hex';
    _prefs.setString(_deviceIdKey, id);
    return id;
  }

  static const _audiobookSpeedKey = 'speed_audiobook_v1';
  static const _podcastSpeedKey = 'speed_podcast_v1';
  static const _settingsKey = 'app_settings_v1';
  static const _settingsUpdatedAtKey = 'app_settings_updated_at_v1';
  static const _lastPodcastSyncKey = 'plugin_last_podcast_sync_v1';
  static const _lastWarmSyncKey = 'last_warm_sync_ms_v1';
  static const _musicLibIdKey = 'jf_music_lib_id_v1';
  static const _audiobookLibIdKey = 'jf_books_lib_id_v1';
  static const _homeFeedCacheKey = 'home_feed_cache_v1';
  static const _deletedPodcastsKey = 'plugin_deleted_podcasts_v1';
  static const _followedArtistsKey = 'followed_artists_v1';
  static const _followedArtistsUpdatedAtKey = 'followed_artists_updated_at_v1';
  static const _dislikedTrackIdsKey = 'disliked_track_ids_v1';
  static const _recentSearchQueriesKey = 'recent_search_queries_v1';
  static const _recentSearchSelectionsKey = 'recent_search_selections_v1';
  static const _pinnedItemsKey = 'pinned_items_v1';
  static const _lastPlaybackStateKey = 'last_playback_state_v1';

  List<PinnedItem> loadPinnedItems() {
    final raw = _prefs.getStringList(_pinnedItemsKey) ?? const [];
    final out = <PinnedItem>[];
    for (final s in raw) {
      try {
        final decoded = jsonDecode(s);
        if (decoded is Map<String, dynamic>) {
          final item = PinnedItem.fromJson(decoded);
          if (item.id.isNotEmpty) out.add(item);
        }
      } catch (_) {}
    }
    return out;
  }

  Future<void> savePinnedItems(List<PinnedItem> items) async {
    final encoded = items.map((e) => jsonEncode(e.toJson())).toList();
    await _prefs.setStringList(_pinnedItemsKey, encoded);
  }

  Set<String> loadDislikedTrackIds() =>
      (_prefs.getStringList(_dislikedTrackIdsKey) ?? const []).toSet();

  Future<void> saveDislikedTrackIds(Set<String> ids) async {
    await _prefs.setStringList(_dislikedTrackIdsKey, ids.toList());
  }

  List<String> loadFollowedArtists() =>
      _prefs.getStringList(_followedArtistsKey) ?? const [];

  int getFollowedArtistsUpdatedAt() =>
      _prefs.getInt(_followedArtistsUpdatedAtKey) ?? 0;

  Future<void> saveFollowedArtists(
    List<String> artists, {
    int? updatedAtMs,
  }) async {
    await _prefs.setStringList(_followedArtistsKey, artists);
    await _prefs.setInt(
      _followedArtistsUpdatedAtKey,
      updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  AppSettings loadSettings() {
    final cached = _cachedSettings;
    if (cached != null) return cached;
    final raw = _prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) {
      return _cachedSettings = const AppSettings();
    }
    try {
      return _cachedSettings =
          AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return _cachedSettings = const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings, {int? updatedAtMs}) async {
    _cachedSettings = settings;
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    await _prefs.setInt(
      _settingsUpdatedAtKey,
      updatedAtMs ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  int getSettingsUpdatedAt() => _prefs.getInt(_settingsUpdatedAtKey) ?? 0;

  int getLastPodcastSyncMs() => _prefs.getInt(_lastPodcastSyncKey) ?? 0;

  int getLastWarmSyncMs() => _prefs.getInt(_lastWarmSyncKey) ?? 0;

  Future<void> setLastWarmSyncMs(int ms) => _prefs.setInt(_lastWarmSyncKey, ms);

  int getLastFullWarmSyncMs() => _prefs.getInt(_lastFullWarmSyncKey) ?? 0;

  Future<void> setLastFullWarmSyncMs(int ms) =>
      _prefs.setInt(_lastFullWarmSyncKey, ms);

  ({String? musicId, String? audiobookId}) loadCachedLibraryIds() => (
        musicId: _prefs.getString(_musicLibIdKey),
        audiobookId: _prefs.getString(_audiobookLibIdKey),
      );

  Future<void> saveCachedLibraryIds({
    String? musicId,
    String? audiobookId,
  }) async {
    if (musicId != null && musicId.isNotEmpty) {
      await _prefs.setString(_musicLibIdKey, musicId);
    }
    if (audiobookId != null && audiobookId.isNotEmpty) {
      await _prefs.setString(_audiobookLibIdKey, audiobookId);
    }
  }

  HomeFeedData? loadCachedHomeFeed() {
    final raw = _prefs.getString(_homeFeedCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final data = HomeFeedData.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      return data.isEmpty ? null : data;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedHomeFeed(HomeFeedData data) async {
    if (data.isEmpty) return;
    await _prefs.setString(_homeFeedCacheKey, jsonEncode(data.toJson()));
  }

  Future<void> setLastPodcastSyncMs(int ms) async {
    await _prefs.setInt(_lastPodcastSyncKey, ms);
  }

  Map<String, int> getDeletedPodcastTombstones() {
    final raw = _prefs.getString(_deletedPodcastsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Future<void> recordDeletedPodcast(String feedUrl, int deletedAtMs) async {
    final map = getDeletedPodcastTombstones();
    map[feedUrl] = deletedAtMs;
    await _prefs.setString(_deletedPodcastsKey, jsonEncode(map));
  }

  Future<void> clearDeletedPodcast(String feedUrl) async {
    final map = getDeletedPodcastTombstones();
    if (map.remove(feedUrl) != null) {
      await _prefs.setString(_deletedPodcastsKey, jsonEncode(map));
    }
  }

  Future<void> clearPluginSyncState() async {
    await _prefs.remove(_lastPodcastSyncKey);
  }

  Future<JellyfinSession?> loadSessionAsync() async {
    final raw = _prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) {
      _cachedSession = null;
      return null;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      String? token;
      try {
        token = await _secureStorage.read(key: _accessTokenKey);
      } catch (_) {
        token = null;
      }
      final legacyToken = (map['accessToken'] as String?) ?? '';
      if ((token == null || token.isEmpty) && legacyToken.isNotEmpty) {
        token = legacyToken;
        try {
          await _secureStorage.write(key: _accessTokenKey, value: legacyToken);
        } catch (_) {}
        final scrubbed = Map<String, dynamic>.from(map)..['accessToken'] = '';
        await _prefs.setString(_sessionKey, jsonEncode(scrubbed));
      }
      if (token == null || token.isEmpty) {
        _cachedSession = null;
        return null;
      }
      final merged = Map<String, dynamic>.from(map)..['accessToken'] = token;
      final session = JellyfinSession.fromJson(merged);
      _cachedSession = session;
      return session;
    } catch (_) {
      _cachedSession = null;
      return null;
    }
  }

  JellyfinSession? loadSession() {
    if (_cachedSession != null) return _cachedSession;
    final raw = _prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final token = (map['accessToken'] as String?) ?? '';
      if (token.isEmpty) return null;
      final session = JellyfinSession.fromJson(map);
      _cachedSession = session;
      return session;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(JellyfinSession session) async {
    _cachedSession = session;
    await _secureStorage.write(
      key: _accessTokenKey,
      value: session.accessToken,
    );
    final scrubbed = Map<String, dynamic>.from(session.toJson())
      ..['accessToken'] = '';
    await _prefs.setString(_sessionKey, jsonEncode(scrubbed));
  }

  Future<void> clearSession() async {
    _cachedSession = null;
    try {
      await _secureStorage.delete(key: _accessTokenKey);
    } catch (_) {}
    await _prefs.remove(_sessionKey);
  }

  double getSpeed(MediaKind kind) {
    return switch (kind) {
      MediaKind.music => 1.0,
      MediaKind.audiobook => _prefs.getDouble(_audiobookSpeedKey) ?? 1.0,
      MediaKind.podcast => _prefs.getDouble(_podcastSpeedKey) ?? 1.0,
    };
  }

  Future<void> saveSpeed(MediaKind kind, double speed) async {
    if (kind == MediaKind.audiobook) {
      await _prefs.setDouble(_audiobookSpeedKey, speed);
    } else if (kind == MediaKind.podcast) {
      await _prefs.setDouble(_podcastSpeedKey, speed);
    }
  }

  List<String> loadRecentSearchQueries() =>
      _prefs.getStringList(_recentSearchQueriesKey) ?? const [];

  Future<void> addRecentSearchQuery(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('http://') ||
        trimmed.startsWith('https://')) {
      return;
    }
    final lower = trimmed.toLowerCase();
    final existing = loadRecentSearchQueries()
        .where((q) => q.toLowerCase() != lower)
        .toList();
    final next = [trimmed, ...existing];
    if (next.length > 15) next.removeRange(15, next.length);
    await _prefs.setStringList(_recentSearchQueriesKey, next);
  }

  Future<void> removeRecentSearchQuery(String query) async {
    final lower = query.trim().toLowerCase();
    final next = loadRecentSearchQueries()
        .where((q) => q.toLowerCase() != lower)
        .toList();
    await _prefs.setStringList(_recentSearchQueriesKey, next);
  }

  Future<void> clearRecentSearchQueries() async {
    await _prefs.remove(_recentSearchQueriesKey);
  }

  List<RecentSearchSelection> loadRecentSearchSelections() {
    final rawList = _prefs.getStringList(_recentSearchSelectionsKey);
    if (rawList == null || rawList.isEmpty) return const [];
    final out = <RecentSearchSelection>[];
    for (final raw in rawList) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final item = RecentSearchSelection.fromJson(decoded);
        if (item.id.isNotEmpty) out.add(item);
      } catch (_) {}
    }
    return out;
  }

  Future<void> addRecentSearchSelection(RecentSearchSelection item) async {
    if (item.id.isEmpty) return;
    final existing = loadRecentSearchSelections()
        .where((s) => !(s.kind == item.kind && s.id == item.id))
        .toList();
    final next = [item, ...existing];
    if (next.length > 15) next.removeRange(15, next.length);
    await _prefs.setStringList(
      _recentSearchSelectionsKey,
      next.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  Future<void> removeRecentSearchSelection(
    RecentSelectionKind kind,
    String id,
  ) async {
    final next = loadRecentSearchSelections()
        .where((s) => !(s.kind == kind && s.id == id))
        .toList();
    await _prefs.setStringList(
      _recentSearchSelectionsKey,
      next.map((e) => jsonEncode(e.toJson())).toList(),
    );
  }

  Future<void> clearRecentSearchSelections() async {
    await _prefs.remove(_recentSearchSelectionsKey);
  }

  static const _excludedRecsKey = 'excluded_recommendations_v1';
  static const _telemetryQueueKey = 'telemetry_queue_v1';

  Set<String> loadExcludedRecommendationIds() =>
      (_prefs.getStringList(_excludedRecsKey) ?? const []).toSet();

  Future<void> saveExcludedRecommendationIds(Set<String> ids) async {
    await _prefs.setStringList(_excludedRecsKey, ids.toList());
  }

  List<Map<String, dynamic>> loadPendingTelemetryEvents() {
    final raw = _prefs.getStringList(_telemetryQueueKey) ?? const [];
    final out = <Map<String, dynamic>>[];
    for (final s in raw) {
      try {
        final d = jsonDecode(s);
        if (d is Map<String, dynamic>) out.add(d);
      } catch (_) {}
    }
    return out;
  }

  Future<void> queueTelemetryEvent({
    required String eventType,
    String? itemId,
    String? payloadJson,
  }) async {
    final list = _prefs.getStringList(_telemetryQueueKey)?.toList() ?? [];
    list.add(jsonEncode({
      'eventType': eventType,
      'itemId': itemId,
      'payloadJson': payloadJson,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    }));
    if (list.length > 200) {
      list.removeRange(0, list.length - 200);
    }
    await _prefs.setStringList(_telemetryQueueKey, list);
  }

  Future<void> clearPendingTelemetryEvents() async {
    await _prefs.remove(_telemetryQueueKey);
  }

  Future<void> saveLastPlaybackState({
    required List<AudioTrack> queue,
    required int currentIndex,
    required int positionMs,
  }) async {
    if (queue.isEmpty || currentIndex < 0 || currentIndex >= queue.length) {
      await _prefs.remove(_lastPlaybackStateKey);
      return;
    }
    var trimmedQueue = queue;
    var trimmedIndex = currentIndex;
    if (queue.length > 100) {
      final start = (currentIndex - 20).clamp(0, queue.length - 100);
      trimmedQueue = queue.sublist(start, start + 100);
      trimmedIndex = currentIndex - start;
    }
    final payload = {
      'queue': trimmedQueue.map((t) => t.toJson()).toList(),
      'currentIndex': trimmedIndex,
      'positionMs': positionMs < 0 ? 0 : positionMs,
    };
    await _prefs.setString(_lastPlaybackStateKey, jsonEncode(payload));
  }

  ({List<AudioTrack> queue, int currentIndex, Duration position})?
      loadLastPlaybackState() {
    final raw = _prefs.getString(_lastPlaybackStateKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final qRaw = decoded['queue'];
      if (qRaw is! List || qRaw.isEmpty) return null;
      final parsed = <AudioTrack>[];
      for (final item in qRaw) {
        if (item is Map<String, dynamic>) {
          parsed.add(AudioTrack.fromJson(item));
        }
      }
      if (parsed.isEmpty) return null;
      final idx =
          ((decoded['currentIndex'] as num?)?.toInt() ?? 0).clamp(0, parsed.length - 1);
      final posMs = (decoded['positionMs'] as num?)?.toInt() ?? 0;
      return (
        queue: parsed,
        currentIndex: idx,
        position: Duration(milliseconds: posMs < 0 ? 0 : posMs),
      );
    } catch (_) {
      return null;
    }
  }
}
