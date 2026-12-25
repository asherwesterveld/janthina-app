import 'dart:async';

import '../api/jellyfin_client.dart';
import '../logging/app_logger.dart';
import '../models/media_models.dart';
import 'app_storage.dart';
import 'library_db.dart';

class LibraryRepository {
  LibraryRepository({required this.jellyfin, required this.db, this.storage});

  final JellyfinClient jellyfin;
  final LibraryDb db;
  final AppStorage? storage;

  String get _serverId => jellyfin.session?.serverUrl ?? '';

  String? _rewrite(String? url) =>
      JellyfinClient.rewriteServerOrigin(url, jellyfin.session?.serverUrl);

  List<AlbumItem> _rewriteAlbums(List<AlbumItem> list) => list
      .map(
        (a) => AlbumItem(
          id: a.id,
          title: a.title,
          artist: a.artist,
          source: a.source,
          artistId: a.artistId,
          artworkUrl: _rewrite(a.artworkUrl),
          year: a.year,
          kind: a.kind,
          trackCount: a.trackCount,
          duration: a.duration,
          resumePosition: a.resumePosition,
          recordType: a.recordType,
          overview: a.overview,
        ),
      )
      .toList();

  List<ArtistItem> _rewriteArtists(List<ArtistItem> list) => list
      .map(
        (a) => ArtistItem(
          id: a.id,
          name: a.name,
          source: a.source,
          artworkUrl: _rewrite(a.artworkUrl),
          albumCount: a.albumCount,
        ),
      )
      .toList();

  List<PlaylistItem> _rewritePlaylists(List<PlaylistItem> list) => list
      .map(
        (p) => PlaylistItem(
          id: p.id,
          name: p.name,
          artworkUrl: _rewrite(p.artworkUrl),
          trackCount: p.trackCount,
          duration: p.duration,
        ),
      )
      .toList();

  List<AudioTrack> _rewriteTracks(List<AudioTrack> list) => list
      .map(
        (t) => AudioTrack(
          id: t.id,
          title: t.title,
          artist: t.artist,
          album: t.album,
          albumId: t.albumId,
          artistId: t.artistId,
          source: t.source,
          externalUrl: t.externalUrl,
          artworkUrl: _rewrite(t.artworkUrl),
          duration: t.duration,
          resumePosition: t.resumePosition,
          kind: t.kind,
          isFavorite: t.isFavorite,
          description: t.description,
          publishedAt: t.publishedAt,
          trackNumber: t.trackNumber,
          normalizationGain: t.normalizationGain,
        ),
      )
      .toList();

  Stream<List<AlbumItem>> watchAlbums() => db.watchAlbums().map(_rewriteAlbums);
  Stream<List<ArtistItem>> watchArtists() =>
      db.watchArtists().map(_rewriteArtists);
  Stream<List<AudioTrack>> watchSongs() => db.watchTracks().map(_rewriteTracks);
  Stream<List<PlaylistItem>> watchPlaylists() =>
      db.watchPlaylists().map(_rewritePlaylists);
  Stream<List<AlbumItem>> watchAudiobooks() =>
      db.watchAlbums(kind: MediaKind.audiobook).map(_rewriteAlbums);

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    MediaKind kind = MediaKind.music,
  }) async {
    final fresh = await jellyfin.getAlbumTracks(albumId, kind: kind);
    unawaited(db.upsertTracks(fresh, serverId: _serverId));
    return fresh;
  }

  Future<List<AudioTrack>> getCachedAlbumTracks(String albumId) async {
    return _rewriteTracks(await db.getAlbumTracks(albumId));
  }

  Future<List<AlbumItem>> getAlbums({int limit = 500}) async {
    final cached = await db.getAlbums();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getAlbums(limit: limit)
            .then((b) => db.upsertAlbums(b, serverId: _serverId))
            .catchError((Object e) {
              AppLogger.instance.log(
                'Background albums refresh failed: $e',
                level: 'D',
              );
            }),
      );
      return _rewriteAlbums(cached);
    }
    final fresh = await jellyfin.getAlbums(limit: limit);
    unawaited(db.upsertAlbums(fresh, serverId: _serverId));
    return fresh;
  }

  Future<List<ArtistItem>> getArtists({int limit = 1000}) async {
    final cached = await db.getArtists();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getArtists(limit: limit)
            .then((b) => db.upsertArtists(b, serverId: _serverId))
            .catchError((Object e) {
              AppLogger.instance.log(
                'Background artists refresh failed: $e',
                level: 'D',
              );
            }),
      );
      return _rewriteArtists(cached);
    }
    final fresh = await jellyfin.getArtists(limit: limit);
    unawaited(db.upsertArtists(fresh, serverId: _serverId));
    return fresh;
  }

  Future<List<AudioTrack>> getSongs({int limit = 300}) async {
    final cached = await db.getTracks(limit: 10000);
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getSongs(limit: limit)
            .then((b) => db.upsertTracks(b, serverId: _serverId))
            .catchError((Object e) {
              AppLogger.instance.log(
                'Background songs refresh failed: $e',
                level: 'D',
              );
            }),
      );
      return _rewriteTracks(cached);
    }
    final fresh = await jellyfin.getSongs(limit: 120);
    unawaited(db.upsertTracks(fresh, serverId: _serverId));
    return fresh;
  }

  Future<List<PlaylistItem>> getPlaylists({int limit = 100}) async {
    final cached = await db.getPlaylists();
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getPlaylists(limit: limit)
            .then((b) => db.upsertPlaylists(b, serverId: _serverId))
            .catchError((Object e) {
              AppLogger.instance.log(
                'Background playlists refresh failed: $e',
                level: 'D',
              );
            }),
      );
      return _rewritePlaylists(cached);
    }
    final fresh = await jellyfin.getPlaylists(limit: limit);
    unawaited(db.upsertPlaylists(fresh, serverId: _serverId));
    return fresh;
  }

  Future<List<AlbumItem>> getAudiobooks({int limit = 200}) async {
    final cached = await db.getAlbums(kind: MediaKind.audiobook, limit: 1000);
    if (cached.isNotEmpty) {
      unawaited(
        jellyfin
            .getAudiobooks(limit: limit)
            .then((books) => db.upsertAlbums(books, serverId: _serverId))
            .catchError((Object e) {
              AppLogger.instance.log(
                'Background audiobooks refresh failed: $e',
                level: 'D',
              );
            }),
      );
      return _rewriteAlbums(cached);
    }
    final fresh = await jellyfin.getAudiobooks(limit: limit);
    await db.upsertAlbums(fresh, serverId: _serverId);
    return fresh;
  }

  Future<void> warmSync({bool force = false}) async {
    if (!jellyfin.isAuthenticated) return;
    final session = jellyfin.session;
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
    final needsFullSweep =
        force ||
        !hasCachedAlbums ||
        lastFullMs == 0 ||
        (nowMs - lastFullMs) >= const Duration(hours: 24).inMilliseconds;

    final gen = nowMs;
    try {
      if (!needsFullSweep) {
        // Lightweight incremental sync: fetch most recently added albums & tracks
        // without scanning/pruning the entire library, while keeping playlists
        // and audiobooks paginated and pruned accurately.
        final recentAlbums = await jellyfin.getAlbums(
          sortBy: 'DateCreated',
          sortOrder: 'Descending',
          limit: 200,
        );
        await db.upsertAlbums(
          recentAlbums,
          syncGeneration: gen,
          serverId: _serverId,
        );

        final recentSongs = await jellyfin.getSongs(
          sortBy: 'DateCreated',
          sortOrder: 'Descending',
          limit: 200,
        );
        await db.upsertTracks(
          recentSongs,
          syncGeneration: gen,
          serverId: _serverId,
        );

        await for (final page in jellyfin.catalogPlaylists()) {
          await db.upsertPlaylists(
            page,
            syncGeneration: gen,
            serverId: _serverId,
          );
        }
        await for (final page in jellyfin.catalogAudiobooks()) {
          await db.upsertAlbums(page, syncGeneration: gen, serverId: _serverId);
        }
        if (!identical(session, jellyfin.session)) return;
        await db.pruneStalePlaylists(gen);
        await db.pruneStaleAlbums(gen, kind: MediaKind.audiobook);

        await storage?.setLastWarmSyncMs(DateTime.now().millisecondsSinceEpoch);
        return;
      }

      await for (final page in jellyfin.catalogAlbums()) {
        await db.upsertAlbums(page, syncGeneration: gen, serverId: _serverId);
      }
      await for (final page in jellyfin.catalogArtists()) {
        await db.upsertArtists(page, syncGeneration: gen, serverId: _serverId);
      }
      await for (final page in jellyfin.catalogPlaylists()) {
        await db.upsertPlaylists(
          page,
          syncGeneration: gen,
          serverId: _serverId,
        );
      }
      await for (final page in jellyfin.catalogAudiobooks()) {
        await db.upsertAlbums(page, syncGeneration: gen, serverId: _serverId);
      }
      await for (final page in jellyfin.catalogSongs()) {
        await db.upsertTracks(page, syncGeneration: gen, serverId: _serverId);
      }
      if (!identical(session, jellyfin.session)) return;
      await db.pruneStaleAlbums(gen, kind: MediaKind.music);
      await db.pruneStaleArtists(gen);
      await db.pruneStalePlaylists(gen);
      await db.pruneStaleAlbums(gen, kind: MediaKind.audiobook);
      await db.pruneStaleTracks(gen);
      final doneMs = DateTime.now().millisecondsSinceEpoch;
      await storage?.setLastWarmSyncMs(doneMs);
      await storage?.setLastFullWarmSyncMs(doneMs);
    } catch (e) {
      AppLogger.instance.log(
        'LibraryRepository warmSync failed: $e',
        level: 'W',
      );
    }
  }
}
