import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
import '../models/media_models.dart';
import '../plugin/janthina_plugin_client.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';

final radioServiceProvider = Provider<RadioService>((ref) {
  throw StateError('RadioService must be supplied by the account runtime');
});

/// Shared, account-scoped selection for manual radio and autoplay.
class RadioService {
  RadioService({
    required this.jellyfin,
    required this.pluginClient,
    required this.libraryDb,
    required this.storage,
    required this.isDownloaded,
  });

  final JellyfinClient jellyfin;
  final JanthinaPluginClient pluginClient;
  final LibraryDb libraryDb;
  final AppStorage storage;
  final bool Function(String trackId) isDownloaded;

  // Session-only: retain up to 20 seeds, never substitute a different seed.
  final _cache = <String, SmartMixResult>{};
  String? _lastScope;
  final _inFlight = <(String, String), Future<SmartMixResult?>>{};

  String get _scope {
    final settings = storage.loadSettings();
    return '${settings.christmasWindowParam}:${settings.isChristmasWindowActive()}:'
        '${storage.artistExclusionKey}';
  }

  static final _guid = RegExp(
    r'^(?:[a-f0-9]{32}|[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12})$',
    caseSensitive: false,
  );

  static String _idKey(String id) =>
      _guid.hasMatch(id) ? id.replaceAll('-', '').toLowerCase() : id;

  // In memory for this account only. Keep one extra in case the latest
  // completion is also the seed. Never infer completions from queue order.
  final _completed = <String>[];

  void recordCompletion(AudioTrack track) {
    if (track.kind != MediaKind.music ||
        track.source != MediaSource.jellyfin ||
        track.isUnowned ||
        !_guid.hasMatch(track.id)) {
      return;
    }
    final id = _idKey(track.id);
    _completed.remove(id);
    _completed.add(id);
    if (_completed.length > 4) _completed.removeAt(0);
  }

  Future<SmartMixResult?> _fetchOnline(
    String seedId,
    String key,
    String scope,
  ) async {
    _cache.remove(key);
    try {
      final recent = _completed.reversed
          .where((id) => id != key)
          .take(3)
          .toList();
      final result = await pluginClient.getRecommendationRadio(
        seedId,
        recentCompletedIds: recent.reversed.toList(),
      );
      if (scope != _scope) return null;
      if (result != null && result.tracks.isNotEmpty) {
        _cache[key] = result;
        if (_cache.length > 20) _cache.remove(_cache.keys.first);
      }
      return result;
    } catch (e) {
      // Neither legacy Instant Mix nor arbitrary downloads enforce this lane.
      AppLogger.instance.log('Radio fetchOnline failed: $e', level: 'D');
      return null;
    }
  }

  Future<SmartMixResult?> fetchRadio(AudioTrack seed) async {
    if (!jellyfin.isAuthenticated ||
        seed.kind != MediaKind.music ||
        seed.source != MediaSource.jellyfin) {
      return null;
    }
    final key = _idKey(seed.id);
    final scope = _scope;
    if (_lastScope != scope) {
      _cache.clear();
      _lastScope = scope;
    }
    final result = storage.loadSettings().offlineMode
        ? _cache[key]
        : await _inFlight.putIfAbsent(
            (key, scope),
            () => _fetchOnline(seed.id, key, scope).whenComplete(() {
              unawaited(_inFlight.remove((key, scope)));
            }),
          );
    if (result == null || result.tracks.isEmpty) return null;

    // A request can finish after settings or local feedback have changed.
    final Set<String> disliked;
    try {
      disliked = (await libraryDb.getDislikedTrackIds()).map(_idKey).toSet();
    } catch (e) {
      // The account runtime may have closed while radio was loading.
      AppLogger.instance.log('Radio disliked lookup failed: $e', level: 'D');
      return null;
    }
    if (scope != _scope) return null;
    final offline = storage.loadSettings().offlineMode;
    final excluded = storage.loadRecommendationExclusions();
    bool hidden(String kind, String? id) =>
        id != null &&
        (excluded.contains((kind: kind, id: _idKey(id))) ||
            excluded.contains((kind: null, id: _idKey(id))));
    bool blocked(AudioTrack track) =>
        disliked.contains(_idKey(track.id)) ||
        hidden('song', track.id) ||
        hidden('album', track.albumId) ||
        hidden('artist', track.artistId);
    if (blocked(seed)) return null;
    final seen = {key};
    final tracks = [
      for (final track in result.tracks)
        if ((!offline || isDownloaded(track.id)) &&
            !blocked(track) &&
            seen.add(_idKey(track.id)))
          track,
    ];
    if (tracks.isEmpty) return null;
    return SmartMixResult(
      name: result.name,
      mixType: result.mixType,
      source: result.source,
      tracks: tracks,
    );
  }

  Future<List<AudioTrack>> fetchAutoplayTracks(AudioTrack seed) async =>
      (await fetchRadio(seed))?.tracks ?? const [];
}
