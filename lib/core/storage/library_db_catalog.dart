part of 'library_db.dart';

mixin _LibraryDbCatalogMixin on _LibraryDbCore {
  // Screen writes must not reset an in-flight sweep's mark on conflict.
  Value<int> _sweepMark(int generation) =>
      generation == 0 ? const Value.absent() : Value(generation);

  Future<void> upsertAlbums(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _LibraryDbCore._nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.albums, [
        for (final a in items)
          AlbumsCompanion.insert(
            id: a.id,
            serverId: Value(serverId),
            title: a.title,
            artist: a.artist,
            artistId: Value(a.artistId),
            artworkUrl: Value(a.artworkUrl),
            year: Value(a.year),
            kind: a.kind.name,
            source: Value(a.source.name),
            trackCount: Value(a.trackCount),
            durationMs: Value(a.duration.inMilliseconds),
            resumeMs: Value(a.resumePosition.inMilliseconds),
            syncGeneration: _sweepMark(syncGeneration),
            updatedAt: Value(now),
          ),
      ]);
    });
  }

  Future<void> replaceAudiobooks(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.albums,
      )..where((t) => t.kind.equals(MediaKind.audiobook.name))).go();
      if (items.isEmpty) return;
      final now = _LibraryDbCore._nowMs();
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.albums, [
          for (final a in items)
            AlbumsCompanion.insert(
              id: a.id,
              serverId: Value(serverId),
              title: a.title,
              artist: a.artist,
              artistId: Value(a.artistId),
              artworkUrl: Value(a.artworkUrl),
              year: Value(a.year),
              kind: a.kind.name,
              source: Value(a.source.name),
              trackCount: Value(a.trackCount),
              durationMs: Value(a.duration.inMilliseconds),
              resumeMs: Value(a.resumePosition.inMilliseconds),
              syncGeneration: Value(syncGeneration),
              updatedAt: Value(now),
            ),
        ]);
      });
    });
  }

  Future<int> pruneStaleAlbums(int syncGeneration, {required MediaKind kind}) {
    return (_db.delete(_db.albums)..where(
          (t) =>
              t.kind.equals(kind.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration),
        ))
        .go();
  }

  Future<List<AlbumItem>> getAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows =
        await (_db.select(_db.albums)
              ..where((t) => t.kind.equals(kind.name))
              ..orderBy([
                (t) => OrderingTerm.asc(t.title.collate(Collate.noCase)),
              ])
              ..limit(limit, offset: offset))
            .get();
    return rows.map(_albumFromRow).toList();
  }

  Stream<List<AlbumItem>> watchAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
  }) {
    return (_db.select(_db.albums)
          ..where((t) => t.kind.equals(kind.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_albumFromRow).toList());
  }

  // --- Artists ---

  Future<void> upsertArtists(
    List<ArtistItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _LibraryDbCore._nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.artists, [
        for (final a in items)
          ArtistsCompanion.insert(
            id: a.id,
            serverId: Value(serverId),
            name: a.name,
            artworkUrl: Value(a.artworkUrl),
            source: Value(a.source.name),
            albumCount: Value(a.albumCount),
            syncGeneration: _sweepMark(syncGeneration),
            updatedAt: Value(now),
          ),
      ]);
    });
  }

  Future<int> pruneStaleArtists(int syncGeneration) {
    return (_db.delete(
      _db.artists,
    )..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration))).go();
  }

  Future<List<ArtistItem>> getArtists({
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows =
        await (_db.select(_db.artists)
              ..orderBy([
                (t) => OrderingTerm.asc(t.name.collate(Collate.noCase)),
              ])
              ..limit(limit, offset: offset))
            .get();
    return rows.map(_artistFromRow).toList();
  }

  Stream<List<ArtistItem>> watchArtists({int limit = 5000}) {
    return (_db.select(_db.artists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_artistFromRow).toList());
  }

  // --- Playlists ---

  Future<void> upsertPlaylists(
    List<PlaylistItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _LibraryDbCore._nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.playlists, [
        for (final p in items)
          PlaylistsCompanion.insert(
            id: p.id,
            serverId: Value(serverId),
            name: p.name,
            artworkUrl: Value(p.artworkUrl),
            trackCount: Value(p.trackCount),
            durationMs: Value(p.duration.inMilliseconds),
            syncGeneration: _sweepMark(syncGeneration),
            updatedAt: Value(now),
          ),
      ]);
    });
  }

  Future<int> pruneStalePlaylists(int syncGeneration) {
    return (_db.delete(
      _db.playlists,
    )..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration))).go();
  }

  Future<List<PlaylistItem>> getPlaylists() async {
    final rows =
        await (_db.select(_db.playlists)..orderBy([
              (t) => OrderingTerm.asc(t.name.collate(Collate.noCase)),
            ]))
            .get();
    return rows.map(_playlistFromRow).toList();
  }

  Stream<List<PlaylistItem>> watchPlaylists() {
    return (_db.select(_db.playlists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
        .watch()
        .map((rows) => rows.map(_playlistFromRow).toList());
  }

  // --- Tracks ---

  Future<void> upsertTracks(
    List<AudioTrack> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _LibraryDbCore._nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.tracks, [
        for (final t in items)
          TracksCompanion.insert(
            id: t.id,
            serverId: Value(serverId),
            title: t.title,
            artist: t.artist,
            album: Value(t.album),
            albumId: Value(t.albumId),
            artistId: Value(t.artistId),
            source: Value(t.source.name),
            externalUrl: Value(t.externalUrl),
            artworkUrl: Value(t.artworkUrl),
            durationMs: Value(t.duration.inMilliseconds),
            resumeMs: Value(t.resumePosition.inMilliseconds),
            kind: t.kind.name,
            isFavorite: Value(t.isFavorite),
            trackNumber: Value(t.trackNumber),
            normalizationGain: Value(t.normalizationGain),
            syncGeneration: _sweepMark(syncGeneration),
            updatedAt: Value(now),
          ),
      ]);
    });
  }

  Future<int> pruneStaleTracks(int syncGeneration) {
    return (_db.delete(_db.tracks)..where(
          (t) =>
              t.kind.equals(MediaKind.music.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration),
        ))
        .go();
  }

  Future<List<AudioTrack>> getTracks({
    int limit = 100,
    int offset = 0,
    Map<String, String> headers = const {},
  }) async {
    final rows =
        await (_db.select(_db.tracks)
              ..where((t) => t.kind.equals(MediaKind.music.name))
              ..orderBy([
                (t) => OrderingTerm.asc(t.title.collate(Collate.noCase)),
              ])
              ..limit(limit, offset: offset))
            .get();
    return rows.map(_trackFromRow).toList();
  }

  Stream<List<AudioTrack>> watchTracks({int limit = 5000}) {
    return (_db.select(_db.tracks)
          ..where((t) => t.kind.equals(MediaKind.music.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_trackFromRow).toList());
  }

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    Map<String, String> headers = const {},
  }) async {
    final rows =
        await (_db.select(_db.tracks)
              ..where((t) => t.albumId.equals(albumId))
              ..orderBy([
                (t) => OrderingTerm.asc(t.trackNumber),
                (t) => OrderingTerm.asc(t.title.collate(Collate.noCase)),
              ]))
            .get();
    return rows.map(_trackFromRow).toList();
  }

  // --- Search ---

  Future<SearchResults> searchLocal(
    String query, {
    Map<String, String> headers = const {},
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const SearchResults();
    final pattern = '%$q%';

    final songRows =
        await (_db.select(_db.tracks)
              ..where(
                (t) =>
                    t.title.like(pattern) |
                    t.artist.like(pattern) |
                    t.album.like(pattern),
              )
              ..limit(25))
            .get();

    final albumRows =
        await (_db.select(_db.albums)
              ..where(
                (t) =>
                    (t.title.like(pattern) | t.artist.like(pattern)) &
                    t.kind.equals(MediaKind.music.name),
              )
              ..limit(20))
            .get();

    final bookRows =
        await (_db.select(_db.albums)
              ..where(
                (t) =>
                    (t.title.like(pattern) | t.artist.like(pattern)) &
                    t.kind.equals(MediaKind.audiobook.name),
              )
              ..limit(20))
            .get();

    final artistRows =
        await (_db.select(_db.artists)
              ..where((t) => t.name.like(pattern))
              ..limit(20))
            .get();

    return SearchResults(
      songs: songRows.map(_trackFromRow).toList(),
      albums: albumRows.map(_albumFromRow).toList(),
      artists: artistRows.map(_artistFromRow).toList(),
      audiobooks: bookRows.map(_albumFromRow).toList(),
    );
  }
}
