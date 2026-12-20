import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/jellyfin_client.dart';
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
  String? _artistKey;
  final _inFlight = <String, Future<SmartMixResult?>>{};
  static final _guid = RegExp(
    r'^(?:[a-f0-9]{32}|[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12})$',
    caseSensitive: false,
  );

  static String _idKey(String id) =>
      _guid.hasMatch(id) ? id.replaceAll('-', '').toLowerCase() : id;

  Future<SmartMixResult?> _fetchOnline(String seedId, String key, String artists) async {
    _cache.remove(key);
    try {
      final result = await pluginClient.getRecommendationRadio(seedId);
      if (artists != storage.artistExclusionKey) return null;
      if (result != null && result.tracks.isNotEmpty) {
        _cache[key] = result;
        if (_cache.length > 20) _cache.remove(_cache.keys.first);
      }
      return result;
    } catch (_) {
      // Neither legacy Instant Mix nor arbitrary downloads enforce this lane.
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
    final artists = storage.artistExclusionKey;
    if (_artistKey != artists) {
      _cache.clear();
      _artistKey = artists;
    }
    final result = storage.loadSettings().offlineMode
        ? _cache[key]
        : await _inFlight.putIfAbsent(
            key,
            () => _fetchOnline(seed.id, key, artists).whenComplete(() {
              _inFlight.remove(key);
            }),
          );
    if (result == null || result.tracks.isEmpty) return null;

    // A request can finish after settings or local feedback have changed.
    final Set<String> disliked;
    try {
      disliked = (await libraryDb.getDislikedTrackIds()).map(_idKey).toSet();
    } catch (_) {
      // The account runtime may have closed while radio was loading.
      return null;
    }
    if (artists != storage.artistExclusionKey) return null;
    final offline = storage.loadSettings().offlineMode;
    final excluded = storage.loadRecommendationExclusions();
    bool hidden(String kind, String? id) => id != null &&
        (excluded.contains((kind: kind, id: _idKey(id))) ||
         excluded.contains((kind: null, id: _idKey(id))));
    bool blocked(AudioTrack track) => disliked.contains(_idKey(track.id)) ||
        hidden('song', track.id) || hidden('album', track.albumId) ||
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
