import 'package:drift/drift.dart';
import '../models/media_models.dart';
import 'app_database.dart';

class LibraryDb {
  LibraryDb._(this._db);

  final AppDatabase _db;

  static Future<LibraryDb> open() async {
    return LibraryDb._(AppDatabase());
  }

  factory LibraryDb.forTesting(AppDatabase db) => LibraryDb._(db);

  Future<void> close() => _db.close();

  static int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  static MediaKind _parseKind(String raw) => MediaKind.values.firstWhere(
        (k) => k.name == raw,
        orElse: () => MediaKind.music,
      );

  static MediaSource _parseSource(String raw) => MediaSource.values.firstWhere(
        (s) => s.name == raw,
        orElse: () => MediaSource.jellyfin,
      );

  AlbumItem _albumFromRow(Album r) => AlbumItem(
        id: r.id,
        title: r.title,
        artist: r.artist,
        source: _parseSource(r.source),
        artistId: r.artistId,
        artworkUrl: r.artworkUrl,
        year: r.year,
        kind: _parseKind(r.kind),
        trackCount: r.trackCount,
        duration: Duration(milliseconds: r.durationMs),
        resumePosition: Duration(milliseconds: r.resumeMs),
      );

  ArtistItem _artistFromRow(Artist r) => ArtistItem(
        id: r.id,
        name: r.name,
        source: _parseSource(r.source),
        artworkUrl: r.artworkUrl,
        albumCount: r.albumCount,
      );

  PlaylistItem _playlistFromRow(Playlist r) => PlaylistItem(
        id: r.id,
        name: r.name,
        artworkUrl: r.artworkUrl,
        trackCount: r.trackCount,
        duration: Duration(milliseconds: r.durationMs),
      );

  AudioTrack _trackFromRow(Track r) => AudioTrack(
        id: r.id,
        title: r.title,
        artist: r.artist,
        album: r.album,
        albumId: r.albumId,
        artistId: r.artistId,
        source: _parseSource(r.source),
        externalUrl: r.externalUrl,
        artworkUrl: r.artworkUrl,
        duration: Duration(milliseconds: r.durationMs),
        resumePosition: Duration(milliseconds: r.resumeMs),
        kind: _parseKind(r.kind),
        isFavorite: r.isFavorite,
        trackNumber: r.trackNumber,
        normalizationGain: r.normalizationGain,
      );

  PodcastShow _podcastFromRow(Podcast r) => PodcastShow(
        feedUrl: r.feedUrl,
        title: r.title,
        author: r.author,
        artworkUrl: r.artworkUrl,
        description: r.description,
      );

  // --- Podcasts ---

  Future<void> upsertPodcast(PodcastShow show) async {
    await _db.into(_db.podcasts).insertOnConflictUpdate(
          PodcastsCompanion.insert(
            feedUrl: show.feedUrl,
            title: show.title,
            author: show.author,
            artworkUrl: Value(show.artworkUrl),
            description: Value(show.description),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  Future<void> deletePodcast(String feedUrl) async {
    await (_db.delete(_db.podcasts)
          ..where((t) => t.feedUrl.equals(feedUrl)))
        .go();
  }

  Future<List<PodcastShow>> getPodcasts() async {
    final rows = await (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows.map(_podcastFromRow).toList();
  }

  Stream<List<PodcastShow>> watchPodcasts() {
    return (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch()
        .map((rows) => rows.map(_podcastFromRow).toList());
  }

  // --- Resume positions & Bookmarks ---

  Future<void> saveResumePosition(
    String trackId,
    Duration position, {
    String serverId = '',
  }) async {
    await _db.into(_db.resumePositions).insertOnConflictUpdate(
          ResumePositionsCompanion.insert(
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            updatedAt: _nowMs(),
          ),
        );
  }

  Future<Duration> getResumePosition(String trackId) async {
    final row = await (_db.select(_db.resumePositions)
          ..where((t) => t.trackId.equals(trackId))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return Duration.zero;
    return Duration(milliseconds: row.positionMs);
  }

  Future<Map<String, Duration>> getAllResumePositions() async {
    final rows = await _db.select(_db.resumePositions).get();
    return {
      for (final r in rows) r.trackId: Duration(milliseconds: r.positionMs),
    };
  }

  Future<void> saveBookmark({
    required String id,
    required String trackId,
    required Duration position,
    required String note,
    String serverId = '',
  }) async {
    await _db.into(_db.bookmarks).insertOnConflictUpdate(
          BookmarksCompanion.insert(
            id: id,
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            note: note,
            createdAt: _nowMs(),
          ),
        );
  }

  Future<List<Map<String, dynamic>>> getBookmarks(String trackId) async {
    final rows = await (_db.select(_db.bookmarks)
          ..where((t) => t.trackId.equals(trackId))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .get();
    return rows
        .map(
          (r) => {
            'id': r.id,
            'positionMs': r.positionMs,
            'note': r.note,
          },
        )
        .toList();
  }

  Future<void> deleteBookmark(String id) async {
    await (_db.delete(_db.bookmarks)..where((t) => t.id.equals(id))).go();
  }

  // --- Downloads ---

  Future<List<Download>> getDownloads() async {
    return (_db.select(_db.downloads)
          ..orderBy([(t) => OrderingTerm.desc(t.downloadedAt)]))
        .get();
  }

  Future<void> upsertDownload(DownloadsCompanion entry) async {
    await _db.into(_db.downloads).insertOnConflictUpdate(entry);
  }

  Future<void> deleteDownloadRecord(String trackId) async {
    await (_db.delete(_db.downloads)..where((t) => t.trackId.equals(trackId)))
        .go();
  }

  Future<void> clearDownloadRecords() async {
    await _db.delete(_db.downloads).go();
  }

  // --- Library Clear ---

  Future<void> clearAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.albums).go();
      await _db.delete(_db.artists).go();
      await _db.delete(_db.playlists).go();
      await _db.delete(_db.tracks).go();
    });
  }

  /// Clears Jellyfin resume positions and bookmarks while preserving podcast
  /// state (prefixed with `pod:`).
  Future<void> clearJellyfinUserState() async {
    await _db.transaction(() async {
      await (_db.delete(_db.resumePositions)
            ..where((t) => t.trackId.like('pod:%').not()))
          .go();
      await (_db.delete(_db.bookmarks)
            ..where((t) => t.trackId.like('pod:%').not()))
          .go();
    });
  }

  // --- Albums & Audiobooks ---

  Future<void> upsertAlbums(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.albums,
        [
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
        ],
      );
    });
  }

  Future<void> replaceAudiobooks(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    await _db.transaction(() async {
      await (_db.delete(_db.albums)
            ..where((t) => t.kind.equals(MediaKind.audiobook.name)))
          .go();
      if (items.isEmpty) return;
      final now = _nowMs();
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          _db.albums,
          [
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
          ],
        );
      });
    });
  }

  Future<int> pruneStaleAlbums(
    int syncGeneration, {
    required MediaKind kind,
  }) {
    return (_db.delete(_db.albums)
          ..where((t) =>
              t.kind.equals(kind.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<AlbumItem>> getAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows = await (_db.select(_db.albums)
          ..where((t) => t.kind.equals(kind.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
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
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.artists,
        [
          for (final a in items)
            ArtistsCompanion.insert(
              id: a.id,
              serverId: Value(serverId),
              name: a.name,
              artworkUrl: Value(a.artworkUrl),
              source: Value(a.source.name),
              albumCount: Value(a.albumCount),
              syncGeneration: Value(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStaleArtists(int syncGeneration) {
    return (_db.delete(_db.artists)
          ..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<ArtistItem>> getArtists({
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows = await (_db.select(_db.artists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))])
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
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.playlists,
        [
          for (final p in items)
            PlaylistsCompanion.insert(
              id: p.id,
              serverId: Value(serverId),
              name: p.name,
              artworkUrl: Value(p.artworkUrl),
              trackCount: Value(p.trackCount),
              durationMs: Value(p.duration.inMilliseconds),
              syncGeneration: Value(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStalePlaylists(int syncGeneration) {
    return (_db.delete(_db.playlists)
          ..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<PlaylistItem>> getPlaylists() async {
    final rows = await (_db.select(_db.playlists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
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
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.tracks,
        [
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
              syncGeneration: Value(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStaleTracks(int syncGeneration) {
    return (_db.delete(_db.tracks)
          ..where((t) =>
              t.kind.equals(MediaKind.music.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<AudioTrack>> getTracks({
    int limit = 100,
    int offset = 0,
    Map<String, String> headers = const {},
  }) async {
    final rows = await (_db.select(_db.tracks)
          ..where((t) => t.kind.equals(MediaKind.music.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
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
    final rows = await (_db.select(_db.tracks)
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

    final songRows = await (_db.select(_db.tracks)
          ..where((t) =>
              t.title.like(pattern) |
              t.artist.like(pattern) |
              t.album.like(pattern))
          ..limit(25))
        .get();

    final albumRows = await (_db.select(_db.albums)
          ..where((t) =>
              (t.title.like(pattern) | t.artist.like(pattern)) &
              t.kind.equals(MediaKind.music.name))
          ..limit(20))
        .get();

    final bookRows = await (_db.select(_db.albums)
          ..where((t) =>
              (t.title.like(pattern) | t.artist.like(pattern)) &
              t.kind.equals(MediaKind.audiobook.name))
          ..limit(20))
        .get();

    final artistRows = await (_db.select(_db.artists)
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
