import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logging/app_logger.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../models/recommendation_exclusion.dart';
import 'account_scope.dart';

typedef SavedPlayback = ({
  List<AudioTrack> queue,
  int currentIndex,
  Duration position,
});

class AppStorage {
  AppStorage(
    this._prefs, {
    FlutterSecureStorage? secureStorage,
    JellyfinSession? session,
  }) : scope = AccountScope.of(session),
       _credentials = _prefs.getString(_sessionKey),
       _cachedSession = session,
       _secureStorage = secureStorage ?? const FlutterSecureStorage();

  // Never retarget an existing object: late writes must stay in the old profile.
  final AccountScope scope;

  final SharedPreferences _prefs;
  final FlutterSecureStorage _secureStorage;

  static const _sessionKey = 'jf_session_v1';
  static const _accessTokenKey = 'jf_access_token_v1';
  static const _deviceIdKey = 'janthina_device_id_v1';
  String get _lastFullWarmSyncKey => scope.key('last_full_warm_sync_ms_v1');

  // Serialize the shared login pointer and secure-token operations. A profile
  // alone is not an ownership check: the same user can sign in again.
  static Future<void> _pending = Future.value();
  static Future<T> _credentialsOp<T>(Future<T> Function() action) {
    final result = _pending.then((_) => action());
    _pending = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  String? _credentials;
  bool _revoked = false;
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
    unawaited(_prefs.setString(_deviceIdKey, id));
    return id;
  }

  String get _audiobookSpeedKey => scope.key('speed_audiobook_v1');
  String get _podcastSpeedKey => scope.key('speed_podcast_v1');
  String get _settingsKey => scope.key('app_settings_v1');
  String get _settingsUpdatedAtKey => scope.key('app_settings_updated_at_v1');
  String get _lastPodcastSyncKey => scope.key('plugin_last_podcast_sync_v1');
  String get _lastWarmSyncKey => scope.key('last_warm_sync_ms_v1');
  String get _musicLibIdKey => scope.key('jf_music_lib_id_v1');
  String get _audiobookLibIdKey => scope.key('jf_books_lib_id_v1');
  String get _homeFeedCacheKey => scope.key('home_feed_cache_v1');
  String get _deletedPodcastsKey => scope.key('plugin_deleted_podcasts_v1');
  String get _adSkipDisabledFeedsKey => scope.key('ad_skip_disabled_feeds_v1');
  String get _followedArtistsKey => scope.key('followed_artists_v1');
  String get _followedArtistsUpdatedAtKey =>
      scope.key('followed_artists_updated_at_v1');
  String get _dislikedTrackIdsKey => scope.key('disliked_track_ids_v1');
  String get _recentSearchQueriesKey => scope.key('recent_search_queries_v1');
  String get _recentSearchSelectionsKey =>
      scope.key('recent_search_selections_v1');
  String get _pinnedItemsKey => scope.key('pinned_items_v1');
  String get _lastPlaybackStateKey => scope.key('last_playback_state_v1');
  String get _welcomeBannerDismissedKey =>
      scope.key('welcome_banner_dismissed_v1');
  String _continueKey(MediaKind kind) => scope.key('continue_${kind.name}_v1');
  final _continueRevision = ValueNotifier(0);
  Listenable get continueChanges => _continueRevision;

  bool loadWelcomeBannerDismissed() =>
      _prefs.getBool(_welcomeBannerDismissedKey) ?? false;

  Future<void> saveWelcomeBannerDismissed(bool dismissed) async {
    await _prefs.setBool(_welcomeBannerDismissedKey, dismissed);
  }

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
      } catch (e) {
        AppLogger.instance.log(
          'AppStorage loadPinnedItems decode failed: $e',
          level: 'D',
        );
      }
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
      return _cachedSettings = AppSettings.defaultsForPlatform();
    }
    try {
      return _cachedSettings = AppSettings.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadSettings parse failed: $e',
        level: 'W',
      );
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
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadCachedHomeFeed parse failed: $e',
        level: 'D',
      );
      return null;
    }
  }

  Future<void> saveCachedHomeFeed(HomeFeedData data) async {
    if (data.isEmpty) return;
    await _prefs.setString(_homeFeedCacheKey, jsonEncode(data.toJson()));
  }

  // Download metadata only carries the primary artist. A changed set of
  // excluded credits makes older selections unsafe to reuse offline.
  String get artistExclusionKey =>
      (loadRecommendationExclusions()
              .where((entry) => entry.kind == 'artist' || entry.kind == null)
              .map((entry) => entry.id)
              .toList()
            ..sort())
          .join(':');

  String _speedDialKey(String? mood) =>
      scope.key('speed_dial_v1.${mood ?? 'all'}');

  Map<String, dynamic>? loadCachedSpeedDial(String? mood, String options) {
    final raw = _prefs.getString(_speedDialKey(mood));
    if (raw == null) return null;
    try {
      final entry = jsonDecode(raw) as Map<String, dynamic>;
      if (entry['options'] != options ||
          entry['artists'] != artistExclusionKey) {
        return null;
      }
      return entry['response'] as Map<String, dynamic>;
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadCachedSpeedDial parse failed: $e',
        level: 'D',
      );
      return null;
    }
  }

  Future<void> saveCachedSpeedDial(
    String? mood,
    String options,
    Map<String, dynamic> response,
  ) async {
    await _prefs.setString(
      _speedDialKey(mood),
      jsonEncode({
        'artists': artistExclusionKey,
        'options': options,
        'response': response,
      }),
    );
  }

  String get _mixCatalogCacheKey => scope.key('mix_catalog_v1');

  List<Map<String, dynamic>>? loadCachedMixCatalog() {
    final raw = _prefs.getString(_mixCatalogCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadCachedMixCatalog parse failed: $e',
        level: 'D',
      );
      return null;
    }
  }

  Future<void> saveCachedMixCatalog(List<Map<String, dynamic>> items) async {
    await _prefs.setString(_mixCatalogCacheKey, jsonEncode(items));
  }

  String get _newReleasesCacheKey => scope.key('new_releases_v1');

  List<Map<String, dynamic>>? loadCachedNewReleases(String seedKey) {
    final raw = _prefs.getString(_newReleasesCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final entry = jsonDecode(raw) as Map<String, dynamic>;
      if (entry['seed'] != seedKey) return null;
      final list = entry['items'] as List<dynamic>;
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList();
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadCachedNewReleases parse failed: $e',
        level: 'D',
      );
      return null;
    }
  }

  Future<void> saveCachedNewReleases(
    String seedKey,
    List<Map<String, dynamic>> items,
  ) async {
    await _prefs.setString(
      _newReleasesCacheKey,
      jsonEncode({'seed': seedKey, 'items': items}),
    );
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
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage getDeletedPodcastTombstones parse failed: $e',
        level: 'W',
      );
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

  Set<String> getAdSkipDisabledFeeds() {
    final list = _prefs.getStringList(_adSkipDisabledFeedsKey);
    return list == null ? <String>{} : list.toSet();
  }

  bool isAdSkipDisabledForFeed(String feedUrl) {
    if (feedUrl.isEmpty) return false;
    return getAdSkipDisabledFeeds().contains(feedUrl);
  }

  Future<void> setAdSkipDisabledForFeed(String feedUrl, bool disabled) async {
    if (feedUrl.isEmpty) return;
    final set = getAdSkipDisabledFeeds();
    if (disabled) {
      set.add(feedUrl);
    } else {
      set.remove(feedUrl);
    }
    await _prefs.setStringList(_adSkipDisabledFeedsKey, set.toList());
  }

  /// Read credentials before opening *any* user database or starting background
  /// work. Unowned pre-profile data is deliberately not claimed by this login.
  static Future<AppStorage> restore(
    SharedPreferences prefs, {
    FlutterSecureStorage? secureStorage,
  }) => _credentialsOp(() => _restore(prefs, secureStorage));

  static Future<AppStorage> _restore(
    SharedPreferences prefs,
    FlutterSecureStorage? secureStorage,
  ) async {
    final secure = secureStorage ?? const FlutterSecureStorage();
    final guest = AppStorage(prefs, secureStorage: secure);
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return guest;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final identity = JellyfinSession.fromJson({...map, 'accessToken': ''});
      final owner = AccountScope.of(identity);
      final legacy = !map.containsKey('profile');
      if (!legacy && map['profile'] != owner.id) return guest;
      final key = legacy ? _accessTokenKey : owner.key(_accessTokenKey);
      final token =
          await secure.read(key: key) ??
          (legacy ? map['accessToken'] as String? : null);
      if (token == null || token.isEmpty) return guest;
      final session = JellyfinSession.fromJson({...map, 'accessToken': token});
      final storage = AppStorage(
        prefs,
        secureStorage: secure,
        session: session,
      );
      if (legacy) {
        await storage._saveSession(session);
        try {
          await secure.delete(key: _accessTokenKey);
        } catch (e) {
          AppLogger.instance.log(
            'AppStorage legacy token delete failed: $e',
            level: 'D',
          );
        }
      }
      return storage;
    } catch (e) {
      // Unavailable keychain or malformed metadata must not expose a profile.
      AppLogger.instance.log('AppStorage restore failed: $e', level: 'W');
      return guest;
    }
  }

  JellyfinSession? loadSession() => _cachedSession;

  AppStorage forSession(JellyfinSession? session) {
    // Authenticate may have taken minutes. Don't adopt a newer login pointer
    // as the expected one when creating the replacement profile.
    if (session != null &&
        (_revoked || _credentials != _prefs.getString(_sessionKey))) {
      throw StateError('This sign-in is no longer current');
    }
    return AppStorage(_prefs, secureStorage: _secureStorage, session: session);
  }

  Future<void> saveSession(JellyfinSession session) =>
      _credentialsOp(() => _saveSession(session));

  Future<void> _saveSession(JellyfinSession session) async {
    if (_revoked ||
        _credentials != _prefs.getString(_sessionKey) ||
        scope.id != AccountScope.of(session).id ||
        session.accessToken.isEmpty) {
      throw StateError(
        'Cannot bind credentials to a stale or different profile',
      );
    }
    final rng = Random.secure();
    final raw = jsonEncode({
      ...session.toJson(),
      'accessToken': '',
      'profile': scope.id,
      'login': base64Url.encode(
        List<int>.generate(16, (_) => rng.nextInt(256)),
      ),
    });
    await _secureStorage.write(
      key: scope.key(_accessTokenKey),
      value: session.accessToken,
    );
    if (!await _prefs.setString(_sessionKey, raw)) {
      throw StateError('Could not persist this login');
    }
    _credentials = raw;
    _cachedSession = session;
  }

  Future<void> clearSession() {
    _cachedSession = null;
    _revoked = true;
    return _credentialsOp(() async {
      final raw = _prefs.getString(_sessionKey);
      if (scope == AccountScope.device ||
          raw == null ||
          raw != _credentials ||
          (jsonDecode(raw) as Map<String, dynamic>)['profile'] != scope.id) {
        return;
      }
      final cleared = await _prefs.remove(_sessionKey);
      try {
        await _secureStorage.delete(key: scope.key(_accessTokenKey));
      } catch (e) {
        AppLogger.instance.log(
          'AppStorage clearSession token delete failed: $e',
          level: 'W',
        );
        if (!cleared) rethrow;
      }
    });
  }

  static const _legacyV1CleanedKey = 'legacy_v1_cleaned';

  /// One-time cleanup of obsolete v1 sqflite database files after Drift migration.
  Future<void> cleanupLegacyArtifacts() async {
    if (kIsWeb || _prefs.getBool(_legacyV1CleanedKey) == true) return;
    try {
      final support = await getApplicationSupportDirectory();
      final dbDir = Directory(p.join(support.parent.path, 'databases'));
      if (dbDir.existsSync()) {
        for (final suffix in ['', '-journal', '-wal', '-shm']) {
          final file = File(
            p.join(dbDir.path, 'janthina_library_v1.db$suffix'),
          );
          if (file.existsSync()) {
            await file.delete();
          }
        }
      }
      await _prefs.setBool(_legacyV1CleanedKey, true);
    } catch (e) {
      // Non-fatal: retry next launch if needed.
      AppLogger.instance.log(
        'AppStorage cleanupLegacyArtifacts failed: $e',
        level: 'D',
      );
    }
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
      } catch (e) {
        AppLogger.instance.log(
          'AppStorage loadRecentSearchSelections parse failed: $e',
          level: 'D',
        );
      }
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

  String get _excludedRecsKey => scope.key('excluded_recommendations_v1');
  String get _telemetryQueueKey => scope.key('telemetry_queue_v1');

  Set<RecommendationExclusion> loadRecommendationExclusions() {
    final entries = <RecommendationExclusion>{};
    for (final value
        in _prefs.getStringList(_excludedRecsKey) ?? const <String>[]) {
      // Legacy values are bare IDs, with no way to reconstruct their kind.
      final parts = value.split(':');
      final entry = parseExclusion(
        parts.last,
        parts.length == 1 ? null : parts.first,
      );
      if (entry != null) entries.add(entry);
    }
    return entries;
  }

  Set<String> loadExcludedRecommendationIds() =>
      loadRecommendationExclusions().map((entry) => entry.id).toSet();

  Future<void> saveExcludedRecommendationIds(Set<String> ids) async {
    if (!await _prefs.setStringList(_excludedRecsKey, ids.toList())) {
      throw StateError('Failed to persist recommendation exclusions');
    }
  }

  Future<void> saveRecommendationExclusions(
    Set<RecommendationExclusion> entries,
  ) => saveExcludedRecommendationIds({
    for (final e in entries) e.kind == null ? e.id : '${e.kind}:${e.id}',
  });

  List<Map<String, dynamic>> loadPendingTelemetryEvents() {
    final raw = _prefs.getStringList(_telemetryQueueKey) ?? const [];
    final out = <Map<String, dynamic>>[];
    for (final s in raw) {
      try {
        final d = jsonDecode(s);
        if (d is Map<String, dynamic>) out.add(d);
      } catch (e) {
        AppLogger.instance.log(
          'AppStorage loadPendingTelemetryEvents parse failed: $e',
          level: 'D',
        );
      }
    }
    return out;
  }

  Future<void> queueTelemetryEvent({
    required String eventType,
    String? itemId,
    String? payloadJson,
  }) async {
    final list = _prefs.getStringList(_telemetryQueueKey)?.toList() ?? [];
    list.add(
      jsonEncode({
        'eventType': eventType,
        'itemId': itemId,
        'payloadJson': payloadJson,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      }),
    );
    if (list.length > 200) {
      list.removeRange(0, list.length - 200);
    }
    await _prefs.setStringList(_telemetryQueueKey, list);
  }

  Future<void> clearPendingTelemetryEvents() async {
    await _prefs.remove(_telemetryQueueKey);
  }

  Map<String, dynamic> _playbackTrack(AudioTrack track) {
    final data = track.toJson();
    for (final field in ['artworkUrl', 'externalUrl']) {
      final url = data[field] as String?;
      if (url == null) continue;
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.userInfo.isNotEmpty ||
          uri.queryParameters.keys.any(
            (key) => const {
              'api_key',
              'apikey',
              'access_token',
              'token',
              'x-emby-token',
              'authorization',
            }.contains(key.toLowerCase()),
          )) {
        data.remove(field);
      }
    }
    return data;
  }

  static const _recentMusicQueuesKey = 'recent_music_queues_v1';

  Future<void> saveLastPlaybackState({
    required List<AudioTrack> queue,
    required int currentIndex,
    required int positionMs,
    String? queueId,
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
      'queue': trimmedQueue.map(_playbackTrack).toList(),
      'currentIndex': trimmedIndex,
      'positionMs': positionMs < 0 ? 0 : positionMs,
    };
    final encoded = jsonEncode(payload);
    final writes = <Future<bool>>[
      _prefs.setString(_lastPlaybackStateKey, encoded),
      _prefs.setString(_continueKey(queue[currentIndex].kind), encoded),
    ];
    final current = queue[currentIndex];
    if (current.kind == MediaKind.music) {
      final queueKey = (queueId != null && queueId.isNotEmpty)
          ? queueId
          : '${trimmedQueue.first.id}_${trimmedQueue.length}';
      final existing = _loadRawRecentMusicQueues()
          .where((entry) => entry['key'] != queueKey)
          .toList();
      final updated = <Map<String, dynamic>>[
        {
          'key': queueKey,
          'updatedAtMs': DateTime.now().millisecondsSinceEpoch,
          ...payload,
        },
        ...existing,
      ].take(3).toList();
      writes.add(_prefs.setString(_recentMusicQueuesKey, jsonEncode(updated)));
    }
    await Future.wait(writes);
    _continueRevision.value++;
  }

  List<Map<String, dynamic>> _loadRawRecentMusicQueues() {
    final raw = _prefs.getString(_recentMusicQueuesKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List<dynamic>) return const [];
      return decoded.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage _loadRawRecentMusicQueues parse failed: $e',
        level: 'D',
      );
      return const [];
    }
  }

  List<({String queueId, SavedPlayback playback, int updatedAtMs})>
  loadRecentMusicQueues() {
    final out = <({String queueId, SavedPlayback playback, int updatedAtMs})>[];
    for (final map in _loadRawRecentMusicQueues()) {
      try {
        final qRaw = map['queue'];
        if (qRaw is! List<dynamic> || qRaw.isEmpty) continue;
        final parsed = <AudioTrack>[
          for (final item in qRaw)
            if (item is Map<String, dynamic>) AudioTrack.fromJson(item),
        ];
        if (parsed.isEmpty) continue;
        final idx = ((map['currentIndex'] as num?)?.toInt() ?? 0).clamp(
          0,
          parsed.length - 1,
        );
        final posMs = (map['positionMs'] as num?)?.toInt() ?? 0;
        final updatedAtMs = (map['updatedAtMs'] as num?)?.toInt() ?? 0;
        final rawKey = map['key'] as String?;
        final queueId = (rawKey != null && rawKey.isNotEmpty)
            ? rawKey
            : '${parsed.first.id}_${parsed.length}';
        out.add((
          queueId: queueId,
          playback: (
            queue: parsed,
            currentIndex: idx,
            position: Duration(milliseconds: posMs < 0 ? 0 : posMs),
          ),
          updatedAtMs: updatedAtMs,
        ));
      } catch (e) {
        AppLogger.instance.log(
          'AppStorage loadRecentMusicQueues item parse failed: $e',
          level: 'D',
        );
      }
    }
    return out;
  }

  SavedPlayback? loadLastPlaybackState() =>
      _loadPlayback(_lastPlaybackStateKey);

  Future<void> clearContinueListening(MediaKind kind, String trackId) async {
    // Check both pointers before yielding: another queue may already be active.
    final removals = <Future<bool>>[];
    for (final key in [_continueKey(kind), _lastPlaybackStateKey]) {
      final saved = _loadPlayback(key);
      if (saved == null) continue;
      final current = saved.queue[saved.currentIndex];
      if (current.kind == kind && current.id == trackId) {
        removals.add(_prefs.remove(key));
      }
    }
    if (kind == MediaKind.music) {
      final recent = _loadRawRecentMusicQueues();
      final filtered = recent.where((entry) {
        final qRaw = entry['queue'];
        final idx = (entry['currentIndex'] as num?)?.toInt() ?? 0;
        if (qRaw is! List<dynamic> || idx < 0 || idx >= qRaw.length) {
          return true;
        }
        // Only remove a music queue entry when its final track finished.
        if (idx < qRaw.length - 1) return true;
        final item = qRaw[idx];
        if (item is! Map<String, dynamic>) return true;
        return item['id'] != trackId;
      }).toList();
      if (filtered.length != recent.length) {
        if (filtered.isEmpty) {
          removals.add(_prefs.remove(_recentMusicQueuesKey));
        } else {
          removals.add(
            _prefs.setString(_recentMusicQueuesKey, jsonEncode(filtered)),
          );
        }
      }
    }
    if (removals.isEmpty) return;
    await Future.wait(removals);
    _continueRevision.value++;
  }

  SavedPlayback? loadContinueListening(MediaKind kind) {
    final saved = _loadPlayback(_continueKey(kind));
    if (saved == null) return null;
    final track = saved.queue[saved.currentIndex];
    if (track.kind != kind ||
        track.id.isEmpty ||
        (track.duration > Duration.zero && saved.position >= track.duration)) {
      return null;
    }
    return saved;
  }

  static const _librarySortsKey = 'library_sorts_by_category_v1';
  static const _libraryGridsKey = 'library_grids_by_category_v1';

  Map<String, String> loadLibrarySorts() {
    final raw = _prefs.getString(_librarySortsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final e in decoded.entries)
          if (e.value is String) e.key: e.value as String,
      };
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadLibrarySorts parse failed: $e',
        level: 'D',
      );
      return {};
    }
  }

  Future<void> saveLibrarySort(String categoryKey, String sortName) async {
    final map = loadLibrarySorts();
    map[categoryKey] = sortName;
    await _prefs.setString(_librarySortsKey, jsonEncode(map));
  }

  Map<String, bool> loadLibraryGridModes() {
    final raw = _prefs.getString(_libraryGridsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return {};
      return {
        for (final e in decoded.entries)
          if (e.value is bool) e.key: e.value as bool,
      };
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage loadLibraryGridModes parse failed: $e',
        level: 'D',
      );
      return {};
    }
  }

  static const _recentFavoriteIdsKey = 'recent_favorite_ids_v1';

  List<String> loadRecentFavoriteIds() {
    final list = _prefs.getStringList(_recentFavoriteIdsKey);
    if (list == null || list.isEmpty) return const [];
    return List<String>.unmodifiable(list);
  }

  List<Map<String, dynamic>> loadRawRecentMusicQueues() =>
      _loadRawRecentMusicQueues();

  Future<void> replaceRecentMusicQueues(
    List<Map<String, dynamic>> entries,
  ) async {
    final trimmed = entries.take(3).toList();
    if (trimmed.isEmpty) {
      await _prefs.remove(_recentMusicQueuesKey);
    } else {
      await _prefs.setString(_recentMusicQueuesKey, jsonEncode(trimmed));
    }
    _continueRevision.value++;
  }

  static const _notifiedNewReleasesKey = 'notified_new_releases_v1';
  static const _seededNewReleasesKey = 'seeded_new_releases_v1';
  static const _notifiedFulfilledRequestsKey = 'notified_fulfilled_requests_v1';
  static const _seededFulfilledRequestsKey = 'seeded_fulfilled_requests_v1';

  bool get hasSeededNewReleaseAlerts =>
      _prefs.getBool(_seededNewReleasesKey) ?? false;

  Set<String> loadNotifiedNewReleaseIds() =>
      (_prefs.getStringList(_notifiedNewReleasesKey) ?? const []).toSet();

  Future<void> markNewReleasesNotified(Iterable<String> ids) async {
    final merged = <String>{...loadNotifiedNewReleaseIds(), ...ids}.toList();
    final trimmed = merged.length > 300
        ? merged.sublist(merged.length - 300)
        : merged;
    await Future.wait([
      _prefs.setStringList(_notifiedNewReleasesKey, trimmed),
      _prefs.setBool(_seededNewReleasesKey, true),
    ]);
  }

  bool get hasSeededRequestAlerts =>
      _prefs.getBool(_seededFulfilledRequestsKey) ?? false;

  Set<String> loadNotifiedFulfilledRequestIds() =>
      (_prefs.getStringList(_notifiedFulfilledRequestsKey) ?? const []).toSet();

  Future<void> markFulfilledRequestsNotified(Iterable<String> ids) async {
    final merged = <String>{
      ...loadNotifiedFulfilledRequestIds(),
      ...ids,
    }.toList();
    final trimmed = merged.length > 300
        ? merged.sublist(merged.length - 300)
        : merged;
    await Future.wait([
      _prefs.setStringList(_notifiedFulfilledRequestsKey, trimmed),
      _prefs.setBool(_seededFulfilledRequestsKey, true),
    ]);
  }

  Future<void> recordRecentFavorite(String itemId, bool isFavorite) async {
    if (itemId.isEmpty) return;
    final current = List<String>.from(
      _prefs.getStringList(_recentFavoriteIdsKey) ?? const [],
    )..remove(itemId);
    if (isFavorite) {
      current.insert(0, itemId);
    }
    final trimmed = current.length > 200 ? current.sublist(0, 200) : current;
    await _prefs.setStringList(_recentFavoriteIdsKey, trimmed);
  }

  Future<void> saveLibraryGridMode(String categoryKey, bool isGrid) async {
    final map = loadLibraryGridModes();
    map[categoryKey] = isGrid;
    await _prefs.setString(_libraryGridsKey, jsonEncode(map));
  }

  SavedPlayback? _loadPlayback(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final qRaw = decoded['queue'];
      if (qRaw is! List<dynamic> || qRaw.isEmpty) return null;
      final parsed = <AudioTrack>[];
      for (final item in qRaw) {
        if (item is Map<String, dynamic>) {
          parsed.add(AudioTrack.fromJson(item));
        }
      }
      if (parsed.isEmpty) return null;
      final idx = ((decoded['currentIndex'] as num?)?.toInt() ?? 0).clamp(
        0,
        parsed.length - 1,
      );
      final posMs = (decoded['positionMs'] as num?)?.toInt() ?? 0;
      return (
        queue: parsed,
        currentIndex: idx,
        position: Duration(milliseconds: posMs < 0 ? 0 : posMs),
      );
    } catch (e) {
      AppLogger.instance.log(
        'AppStorage _loadPlayback parse failed: $e',
        level: 'D',
      );
      return null;
    }
  }
}
