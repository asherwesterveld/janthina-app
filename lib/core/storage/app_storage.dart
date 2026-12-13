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
  static const _podcastSettingsKey = 'podcast_show_settings_v1';
  static const _inboxHiddenKey = 'podcast_inbox_hidden_v1';
  static const _inboxAddedKey = 'podcast_inbox_added_v1';
  static const _playedIdsKey = 'played_episodes_v1';

  JellyfinSession? _cachedSession;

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

  Map<String, dynamic> loadShowSettings(String feedUrl) {
    final raw = _prefs.getString(_podcastSettingsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return Map<String, dynamic>.from(
        (map[feedUrl] as Map<String, dynamic>?) ?? const {},
      );
    } catch (_) {
      return {};
    }
  }

  Future<void> saveShowSettings(
    String feedUrl, {
    bool? autoDownload,
    bool? autoAddToInbox,
    double? defaultSpeed,
  }) async {
    final raw = _prefs.getString(_podcastSettingsKey);
    final all = (raw != null && raw.isNotEmpty)
        ? (jsonDecode(raw) as Map<String, dynamic>)
        : <String, dynamic>{};
    final current = Map<String, dynamic>.from(
      (all[feedUrl] as Map<String, dynamic>?) ?? const {},
    );
    if (autoDownload != null) current['autoDownload'] = autoDownload;
    if (autoAddToInbox != null) current['autoAddToInbox'] = autoAddToInbox;
    if (defaultSpeed != null) current['defaultSpeed'] = defaultSpeed;
    all[feedUrl] = current;
    await _prefs.setString(_podcastSettingsKey, jsonEncode(all));
  }

  Set<String> loadInboxHidden() =>
      (_prefs.getStringList(_inboxHiddenKey) ?? const []).toSet();

  Set<String> loadInboxPinned() =>
      (_prefs.getStringList(_inboxAddedKey) ?? const []).toSet();

  Future<void> setEpisodeInInbox(String episodeId, bool inInbox) async {
    final hidden = loadInboxHidden();
    final pinned = loadInboxPinned();
    if (inInbox) {
      hidden.remove(episodeId);
      pinned.add(episodeId);
    } else {
      pinned.remove(episodeId);
      hidden.add(episodeId);
    }
    await _prefs.setStringList(_inboxHiddenKey, hidden.toList());
    await _prefs.setStringList(_inboxAddedKey, pinned.toList());
  }

  static const _audiobookSpeedKey = 'speed_audiobook_v1';
  static const _podcastSpeedKey = 'speed_podcast_v1';
  static const _settingsKey = 'app_settings_v1';

  Set<String> loadPlayedIds() {
    return (_prefs.getStringList(_playedIdsKey) ?? const []).toSet();
  }

  Future<void> setPlayed(String id, bool played) async {
    final set = loadPlayedIds();
    if (played) {
      set.add(id);
    } else {
      set.remove(id);
    }
    await _prefs.setStringList(_playedIdsKey, set.toList());
  }

  AppSettings loadSettings() {
    final raw = _prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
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
}
