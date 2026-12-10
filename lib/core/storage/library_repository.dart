import 'dart:async';
import '../api/jellyfin_client.dart';
import '../models/media_models.dart';
import 'library_db.dart';

class LibraryRepository {
  LibraryRepository({required this.jellyfin, required this.db});

  final JellyfinClient jellyfin;
  final LibraryDb db;

  Future<void> _fetchAllPages<T>(
    Future<List<T>> Function(int startIndex, int limit) fetcher,
    Future<void> Function(List<T> items) upsert, {
    int pageSize = 250,
    int maxPages = 40,
  }) async {
    var startIndex = 0;
    for (var page = 0; page < maxPages; page++) {
      final batch = await fetcher(startIndex, pageSize);
      if (batch.isEmpty) break;
      await upsert(batch);
      if (batch.length < pageSize) break;
      startIndex += pageSize;
    }
  }

  Future<List<AlbumItem>> getAlbums({int limit = 500}) async {
    final cached = await db.getAlbums();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin.getAlbums(limit: limit).then(db.upsertAlbums).catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getAlbums(limit: limit);
    unawaited(db.upsertAlbums(fresh));
    return fresh;
  }

  Future<List<ArtistItem>> getArtists({int limit = 1000}) async {
    final cached = await db.getArtists();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getArtists(limit: limit)
            .then(db.upsertArtists)
            .catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getArtists(limit: limit);
    unawaited(db.upsertArtists(fresh));
    return fresh;
  }

  Future<List<AudioTrack>> getSongs({int limit = 300}) async {
    final cached =
        await db.getTracks(limit: 10000, headers: jellyfin.streamHeaders);
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin.getSongs(limit: limit).then(db.upsertTracks).catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getSongs(limit: 120);
    unawaited(db.upsertTracks(fresh));
    return fresh;
  }

  Future<List<PlaylistItem>> getPlaylists({int limit = 100}) async {
    final cached = await db.getPlaylists();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getPlaylists(limit: limit)
            .then(db.upsertPlaylists)
            .catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getPlaylists(limit: limit);
    unawaited(db.upsertPlaylists(fresh));
    return fresh;
  }

  Future<List<AlbumItem>> getAudiobooks({int limit = 200}) async {
    final cached = await db.getAlbums(kind: MediaKind.audiobook, limit: 1000);
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getAudiobooks(limit: limit)
            .then(db.replaceAudiobooks)
            .catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getAudiobooks(limit: limit);
    unawaited(db.replaceAudiobooks(fresh));
    return fresh;
  }

  Future<void> warmSync() async {
    if (!jellyfin.isAuthenticated) return;
    try {
      await _fetchAllPages<AlbumItem>(
        (start, limit) => jellyfin.getAlbums(startIndex: start, limit: limit),
        db.upsertAlbums,
      );
      await _fetchAllPages<ArtistItem>(
        (start, limit) => jellyfin.getArtists(startIndex: start, limit: limit),
        db.upsertArtists,
      );
      final playlists = await jellyfin.getPlaylists(limit: 100);
      await db.upsertPlaylists(playlists);
      final books = await jellyfin.getAudiobooks(limit: 200);
      await db.replaceAudiobooks(books);
      await _fetchAllPages<AudioTrack>(
        (start, limit) => jellyfin.getSongs(startIndex: start, limit: limit),
        db.upsertTracks,
        pageSize: 300,
      );
    } catch (_) {}
  }
}
