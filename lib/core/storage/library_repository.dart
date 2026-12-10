import 'dart:async';
import '../api/jellyfin_client.dart';
import '../models/media_models.dart';
import 'library_db.dart';

class LibraryRepository {
  LibraryRepository({required this.jellyfin, required this.db});

  final JellyfinClient jellyfin;
  final LibraryDb db;

  Future<List<AlbumItem>> getAlbums({int limit = 500}) async {
    final cached = await db.getAlbums(limit: 1000);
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
    final cached = await db.getArtists(limit: 1500);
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
        await db.getTracks(limit: 500, headers: jellyfin.streamHeaders);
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

  Future<List<PlaylistItem>> getPlaylists({int limit = 50}) async {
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

  Future<List<AlbumItem>> getAudiobooks({int limit = 100}) async {
    final cached = await db.getAlbums(kind: MediaKind.audiobook);
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getAudiobooks(limit: limit)
            .then(db.upsertAlbums)
            .catchError((_) {}),
      );
      return cached;
    }
    final fresh = await jellyfin.getAudiobooks(limit: limit);
    unawaited(db.upsertAlbums(fresh));
    return fresh;
  }

  Future<void> warmSync() async {
    if (!jellyfin.isAuthenticated) return;
    try {
      final albums = await jellyfin.getAlbums(limit: 500);
      await db.upsertAlbums(albums);
      final artists = await jellyfin.getArtists(limit: 1000);
      await db.upsertArtists(artists);
      final playlists = await jellyfin.getPlaylists(limit: 80);
      await db.upsertPlaylists(playlists);
      final books = await jellyfin.getAudiobooks(limit: 100);
      await db.upsertAlbums(books);
      final songs = await jellyfin.getSongs(limit: 200);
      await db.upsertTracks(songs);
    } catch (_) {}
  }
}
