import 'dart:async';
import '../api/jellyfin_client.dart';
import '../models/media_models.dart';
import 'app_storage.dart';
import 'library_db.dart';

class LibraryRepository {
  LibraryRepository({
    required this.jellyfin,
    required this.db,
    this.storage,
  });

  final JellyfinClient jellyfin;
  final LibraryDb db;
  final AppStorage? storage;

  Future<void> _fetchAllPages<T>(
    Future<List<T>> Function(int startIndex, int limit) fetcher,
    Future<void> Function(List<T> items) upsert, {
    int pageSize = 250,
  }) async {
    var startIndex = 0;
    while (true) {
      final batch = await fetcher(startIndex, pageSize);
      if (batch.isEmpty) break;
      await upsert(batch);
      if (batch.length < pageSize) break;
      startIndex += pageSize;
    }
  }

  Stream<List<AlbumItem>> watchAlbums() => db.watchAlbums();
  Stream<List<ArtistItem>> watchArtists() => db.watchArtists();
  Stream<List<AudioTrack>> watchSongs() => db.watchTracks();
  Stream<List<PlaylistItem>> watchPlaylists() => db.watchPlaylists();
  Stream<List<AlbumItem>> watchAudiobooks() =>
      db.watchAlbums(kind: MediaKind.audiobook);

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    MediaKind kind = MediaKind.music,
  }) async {
    final fresh = await jellyfin.getAlbumTracks(albumId, kind: kind);
    unawaited(db.upsertTracks(fresh));
    return fresh;
  }

  Future<List<AudioTrack>> getCachedAlbumTracks(String albumId) {
    return db.getAlbumTracks(albumId);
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
    final cached = await db.getTracks(limit: 10000);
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

  Future<void> _syncAudiobooks(List<AlbumItem> books, int gen) async {
    await db.upsertAlbums(books, syncGeneration: gen);
    await db.pruneStaleAlbums(gen, kind: MediaKind.audiobook);
  }

  Future<List<AlbumItem>> getAudiobooks({int limit = 200}) async {
    final cached = await db.getAlbums(kind: MediaKind.audiobook, limit: 1000);
    if (cached.isNotEmpty) {
      final gen = DateTime.now().millisecondsSinceEpoch;
      unawaited(
        jellyfin
            .getAudiobooks(limit: limit)
            .then((books) => _syncAudiobooks(books, gen))
            .catchError((_) {}),
      );
      return cached;
    }
    final gen = DateTime.now().millisecondsSinceEpoch;
    final fresh = await jellyfin.getAudiobooks(limit: limit);
    await _syncAudiobooks(fresh, gen);
    return fresh;
  }

  Future<void> warmSync({bool force = false}) async {
    if (!jellyfin.isAuthenticated) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var hasCachedAlbums = false;
    if (!force && storage != null) {
      final lastMs = storage!.getLastWarmSyncMs();
      final ageMs = nowMs - lastMs;
      if (lastMs > 0 && ageMs < const Duration(hours: 2).inMilliseconds) {
        final existing = await db.getAlbums(limit: 1);
        if (existing.isNotEmpty) return;
      }
      hasCachedAlbums = (await db.getAlbums(limit: 1)).isNotEmpty;
    }

    final lastFullMs = storage?.getLastFullWarmSyncMs() ?? 0;
    final needsFullSweep = force ||
        !hasCachedAlbums ||
        lastFullMs == 0 ||
        (nowMs - lastFullMs) >= const Duration(hours: 24).inMilliseconds;

    final gen = nowMs;
    try {
      if (!needsFullSweep) {
        // Lightweight incremental sync: fetch most recently added albums & tracks
        // without scanning/pruning the entire library.
        final recentAlbums = await jellyfin.getAlbums(
          sortBy: 'DateCreated',
          sortOrder: 'Descending',
          limit: 200,
        );
        await db.upsertAlbums(recentAlbums, syncGeneration: gen);

        final recentSongs = await jellyfin.getSongs(
          sortBy: 'DateCreated',
          sortOrder: 'Descending',
          limit: 200,
        );
        await db.upsertTracks(recentSongs, syncGeneration: gen);

        final playlists = await jellyfin.getPlaylists(limit: 200);
        await db.upsertPlaylists(playlists, syncGeneration: gen);

        await storage?.setLastWarmSyncMs(DateTime.now().millisecondsSinceEpoch);
        return;
      }

      await _fetchAllPages<AlbumItem>(
        (start, limit) => jellyfin.getAlbums(startIndex: start, limit: limit),
        (batch) => db.upsertAlbums(batch, syncGeneration: gen),
      );
      await db.pruneStaleAlbums(gen, kind: MediaKind.music);

      await _fetchAllPages<ArtistItem>(
        (start, limit) => jellyfin.getArtists(startIndex: start, limit: limit),
        (batch) => db.upsertArtists(batch, syncGeneration: gen),
      );
      await db.pruneStaleArtists(gen);

      final playlists = await jellyfin.getPlaylists(limit: 200);
      await db.upsertPlaylists(playlists, syncGeneration: gen);
      await db.pruneStalePlaylists(gen);

      final books = await jellyfin.getAudiobooks(limit: 500);
      await _syncAudiobooks(books, gen);

      await _fetchAllPages<AudioTrack>(
        (start, limit) => jellyfin.getSongs(startIndex: start, limit: limit),
        (batch) => db.upsertTracks(batch, syncGeneration: gen),
        pageSize: 300,
      );
      await db.pruneStaleTracks(gen);
      final doneMs = DateTime.now().millisecondsSinceEpoch;
      await storage?.setLastWarmSyncMs(doneMs);
      await storage?.setLastFullWarmSyncMs(doneMs);
    } catch (_) {}
  }
}
