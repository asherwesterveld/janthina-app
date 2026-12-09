import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';

class AppStorage {
  AppStorage(this._prefs);

  final SharedPreferences _prefs;

  static const _sessionKey = 'jf_session_v1';
  static const _positionsKey = 'longform_positions_v1';
  static const _podcastsKey = 'podcast_subs_v1';
  static const _podcastSettingsKey = 'podcast_show_settings_v1';
  static const _inboxHiddenKey = 'podcast_inbox_hidden_v1';
  static const _inboxAddedKey = 'podcast_inbox_added_v1';
  static const _playedIdsKey = 'played_episodes_v1';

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
  static const _bookmarksKey = 'audiobook_bookmarks_v1';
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

  List<Map<String, dynamic>> loadBookmarks(String itemId) {
    final raw = _prefs.getString(_bookmarksKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded[itemId] as List<dynamic>?) ?? [];
      return list.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> addBookmark(String itemId, Duration position, String note) async {
    final raw = _prefs.getString(_bookmarksKey);
    final decoded = (raw != null && raw.isNotEmpty)
        ? (jsonDecode(raw) as Map<String, dynamic>)
        : <String, dynamic>{};
    final list = List<Map<String, dynamic>>.from(
      ((decoded[itemId] as List<dynamic>?) ?? []).cast<Map<String, dynamic>>(),
    );
    list.add({
      'positionMs': position.inMilliseconds,
      'note': note.isEmpty ? 'Bookmark' : note,
      'createdAt': DateTime.now().toIso8601String(),
    });
    list.sort(
      (a, b) => (a['positionMs'] as int).compareTo(b['positionMs'] as int),
    );
    decoded[itemId] = list;
    await _prefs.setString(_bookmarksKey, jsonEncode(decoded));
  }

  Future<void> removeBookmark(String itemId, int index) async {
    final raw = _prefs.getString(_bookmarksKey);
    if (raw == null || raw.isEmpty) return;
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = List<Map<String, dynamic>>.from(
      ((decoded[itemId] as List<dynamic>?) ?? []).cast<Map<String, dynamic>>(),
    );
    if (index >= 0 && index < list.length) {
      list.removeAt(index);
      decoded[itemId] = list;
      await _prefs.setString(_bookmarksKey, jsonEncode(decoded));
    }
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

  JellyfinSession? loadSession() {
    final raw = _prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return JellyfinSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(JellyfinSession session) async {
    await _prefs.setString(_sessionKey, jsonEncode(session.toJson()));
  }

  Future<void> clearSession() async {
    await _prefs.remove(_sessionKey);
  }

  Map<String, int> loadPositions() {
    final raw = _prefs.getString(_positionsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  Duration getResumePosition(String trackId) {
    final ms = loadPositions()[trackId] ?? 0;
    return Duration(milliseconds: ms);
  }

  Future<void> saveResumePosition(String trackId, Duration position) async {
    final map = loadPositions();
    if (position.inSeconds <= 2) {
      map.remove(trackId);
    } else {
      map[trackId] = position.inMilliseconds;
    }
    await _prefs.setString(_positionsKey, jsonEncode(map));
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

  List<PodcastShow> loadPodcasts() {
    final raw = _prefs.getString(_podcastsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => PodcastShow.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> savePodcasts(List<PodcastShow> shows) async {
    await _prefs.setString(
      _podcastsKey,
      jsonEncode(shows.map((e) => e.toJson()).toList()),
    );
  }
}
