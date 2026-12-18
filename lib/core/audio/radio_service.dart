import '../api/jellyfin_client.dart';
import '../models/media_models.dart';
import '../plugin/janthina_plugin_client.dart';
import '../storage/app_storage.dart';
import '../storage/library_db.dart';

/// Resolves autoplay radio queues and filters out disliked tracks.
class RadioService {
  RadioService({
    required this.jellyfin,
    required this.pluginClient,
    required this.libraryDb,
    required this.storage,
  });

  final JellyfinClient jellyfin;
  final JanthinaPluginClient pluginClient;
  final LibraryDb libraryDb;
  final AppStorage storage;

  Future<List<AudioTrack>> fetchAutoplayTracks(AudioTrack seed) async {
    if (!jellyfin.isAuthenticated || storage.loadSettings().offlineMode) {
      return const [];
    }
    final disliked = await libraryDb.getDislikedTrackIds();
    try {
      final res = await pluginClient.getInstantMix(seed.id);
      if (res != null && res.tracks.isNotEmpty) {
        return res.tracks.where((t) => !disliked.contains(t.id)).toList();
      }
    } catch (_) {}
    try {
      final tracks = await jellyfin.getInstantMix(seed.id);
      return tracks.where((t) => !disliked.contains(t.id)).toList();
    } catch (_) {
      return const [];
    }
  }
}
