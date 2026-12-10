import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/media_models.dart';

class LibraryDb {
  LibraryDb._(this._db);

  final Database _db;

  static Future<LibraryDb> open() async {
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'janthina_library_v1.db');
    final db = await openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE albums (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            artist_id TEXT,
            artwork_url TEXT,
            year INTEGER,
            kind TEXT NOT NULL,
            track_count INTEGER,
            duration_ms INTEGER NOT NULL DEFAULT 0,
            resume_ms INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE artists (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            artwork_url TEXT,
            album_count INTEGER
          )
        ''');
        await db.execute('''
          CREATE TABLE playlists (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            artwork_url TEXT,
            track_count INTEGER,
            duration_ms INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE tracks (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            album TEXT,
            album_id TEXT,
            artist_id TEXT,
            stream_url TEXT NOT NULL,
            fallback_stream_url TEXT,
            artwork_url TEXT,
            duration_ms INTEGER NOT NULL DEFAULT 0,
            resume_ms INTEGER NOT NULL DEFAULT 0,
            kind TEXT NOT NULL,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            track_number INTEGER,
            normalization_gain REAL
          )
        ''');
        await db.execute('CREATE INDEX idx_tracks_album ON tracks(album_id)');
        await db.execute('CREATE INDEX idx_tracks_title ON tracks(title)');
        await db.execute('CREATE INDEX idx_albums_kind ON albums(kind, title)');
        await _createSyncTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createSyncTables(db);
        }
      },
    );
    return LibraryDb._(db);
  }

  static Future<void> _createSyncTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS podcasts (
        feed_url TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        author TEXT NOT NULL,
        artwork_url TEXT,
        description TEXT,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS resume_positions (
        track_id TEXT PRIMARY KEY,
        position_ms INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bookmarks (
        id TEXT PRIMARY KEY,
        track_id TEXT NOT NULL,
        position_ms INTEGER NOT NULL,
        note TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_bookmarks_track ON bookmarks(track_id)',
    );
  }

  Future<void> upsertPodcast(PodcastShow show) async {
    await _db.insert(
      'podcasts',
      {
        'feed_url': show.feedUrl,
        'title': show.title,
        'author': show.author,
        'artwork_url': show.artworkUrl,
        'description': show.description,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePodcast(String feedUrl) async {
    await _db.delete('podcasts', where: 'feed_url = ?', whereArgs: [feedUrl]);
  }

  Future<List<PodcastShow>> getPodcasts() async {
    final rows = await _db.query('podcasts', orderBy: 'updated_at DESC');
    return rows
        .map(
          (r) => PodcastShow(
            feedUrl: r['feed_url'] as String,
            title: r['title'] as String,
            author: r['author'] as String,
            artworkUrl: r['artwork_url'] as String?,
            description: r['description'] as String?,
          ),
        )
        .toList();
  }

  Future<void> saveResumePosition(String trackId, Duration position) async {
    await _db.insert(
      'resume_positions',
      {
        'track_id': trackId,
        'position_ms': position.inMilliseconds,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Duration> getResumePosition(String trackId) async {
    final rows = await _db.query(
      'resume_positions',
      where: 'track_id = ?',
      whereArgs: [trackId],
      limit: 1,
    );
    if (rows.isEmpty) return Duration.zero;
    return Duration(milliseconds: (rows.first['position_ms'] as int?) ?? 0);
  }

  Future<Map<String, Duration>> getAllResumePositions() async {
    final rows = await _db.query('resume_positions');
    return {
      for (final r in rows)
        r['track_id'] as String: Duration(
          milliseconds: (r['position_ms'] as int?) ?? 0,
        ),
    };
  }

  Future<void> saveBookmark({
    required String id,
    required String trackId,
    required Duration position,
    required String note,
  }) async {
    await _db.insert(
      'bookmarks',
      {
        'id': id,
        'track_id': trackId,
        'position_ms': position.inMilliseconds,
        'note': note,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getBookmarks(String trackId) async {
    final rows = await _db.query(
      'bookmarks',
      where: 'track_id = ?',
      whereArgs: [trackId],
      orderBy: 'position_ms ASC',
    );
    return rows
        .map(
          (r) => {
            'id': r['id'],
            'positionMs': r['position_ms'],
            'note': r['note'],
          },
        )
        .toList();
  }

  Future<void> deleteBookmark(String id) async {
    await _db.delete('bookmarks', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearAll() async {
    await _db.transaction((txn) async {
      await txn.delete('albums');
      await txn.delete('artists');
      await txn.delete('playlists');
      await txn.delete('tracks');
    });
  }

  Future<void> upsertAlbums(List<AlbumItem> items) async {
    if (items.isEmpty) return;
    final batch = _db.batch();
    for (final a in items) {
      batch.insert(
        'albums',
        {
          'id': a.id,
          'title': a.title,
          'artist': a.artist,
          'artist_id': a.artistId,
          'artwork_url': a.artworkUrl,
          'year': a.year,
          'kind': a.kind.name,
          'track_count': a.trackCount,
          'duration_ms': a.duration.inMilliseconds,
          'resume_ms': a.resumePosition.inMilliseconds,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> replaceAudiobooks(List<AlbumItem> items) async {
    await _db.transaction((txn) async {
      await txn.delete(
        'albums',
        where: 'kind = ?',
        whereArgs: [MediaKind.audiobook.name],
      );
      if (items.isEmpty) return;
      final batch = txn.batch();
      for (final a in items) {
        batch.insert(
          'albums',
          {
            'id': a.id,
            'title': a.title,
            'artist': a.artist,
            'artist_id': a.artistId,
            'artwork_url': a.artworkUrl,
            'year': a.year,
            'kind': a.kind.name,
            'track_count': a.trackCount,
            'duration_ms': a.duration.inMilliseconds,
            'resume_ms': a.resumePosition.inMilliseconds,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }

  Future<List<AlbumItem>> getAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows = await _db.query(
      'albums',
      where: 'kind = ?',
      whereArgs: [kind.name],
      orderBy: 'title COLLATE NOCASE ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(_rowToAlbum).toList();
  }

  Future<void> upsertArtists(List<ArtistItem> items) async {
    if (items.isEmpty) return;
    final batch = _db.batch();
    for (final a in items) {
      batch.insert(
        'artists',
        {
          'id': a.id,
          'name': a.name,
          'artwork_url': a.artworkUrl,
          'album_count': a.albumCount,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<ArtistItem>> getArtists({int limit = 5000, int offset = 0}) async {
    final rows = await _db.query(
      'artists',
      orderBy: 'name COLLATE NOCASE ASC',
      limit: limit,
      offset: offset,
    );
    return rows
        .map(
          (r) => ArtistItem(
            id: r['id'] as String,
            name: r['name'] as String,
            artworkUrl: r['artwork_url'] as String?,
            albumCount: r['album_count'] as int?,
          ),
        )
        .toList();
  }

  Future<void> upsertPlaylists(List<PlaylistItem> items) async {
    if (items.isEmpty) return;
    final batch = _db.batch();
    for (final pl in items) {
      batch.insert(
        'playlists',
        {
          'id': pl.id,
          'name': pl.name,
          'artwork_url': pl.artworkUrl,
          'track_count': pl.trackCount,
          'duration_ms': pl.duration.inMilliseconds,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<PlaylistItem>> getPlaylists() async {
    final rows = await _db.query(
      'playlists',
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows
        .map(
          (r) => PlaylistItem(
            id: r['id'] as String,
            name: r['name'] as String,
            artworkUrl: r['artwork_url'] as String?,
            trackCount: r['track_count'] as int?,
            duration: Duration(milliseconds: (r['duration_ms'] as int?) ?? 0),
          ),
        )
        .toList();
  }

  Future<void> upsertTracks(List<AudioTrack> items) async {
    if (items.isEmpty) return;
    final batch = _db.batch();
    for (final t in items) {
      batch.insert(
        'tracks',
        {
          'id': t.id,
          'title': t.title,
          'artist': t.artist,
          'album': t.album,
          'album_id': t.albumId,
          'artist_id': t.artistId,
          'stream_url': t.streamUrl,
          'fallback_stream_url': t.fallbackStreamUrl,
          'artwork_url': t.artworkUrl,
          'duration_ms': t.duration.inMilliseconds,
          'resume_ms': t.resumePosition.inMilliseconds,
          'kind': t.kind.name,
          'is_favorite': t.isFavorite ? 1 : 0,
          'track_number': t.trackNumber,
          'normalization_gain': t.normalizationGain,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<AudioTrack>> getTracks({
    int limit = 100,
    int offset = 0,
    Map<String, String> headers = const {},
  }) async {
    final rows = await _db.query(
      'tracks',
      where: 'kind = ?',
      whereArgs: [MediaKind.music.name],
      orderBy: 'title COLLATE NOCASE ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map((r) => _rowToTrack(r, headers)).toList();
  }

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    Map<String, String> headers = const {},
  }) async {
    final rows = await _db.query(
      'tracks',
      where: 'album_id = ?',
      whereArgs: [albumId],
      orderBy: 'track_number ASC, title COLLATE NOCASE ASC',
    );
    return rows.map((r) => _rowToTrack(r, headers)).toList();
  }

  Future<SearchResults> searchLocal(
    String query, {
    Map<String, String> headers = const {},
  }) async {
    final pattern = '%${query.trim()}%';
    final trackRows = await _db.query(
      'tracks',
      where: 'title LIKE ? OR artist LIKE ? OR album LIKE ?',
      whereArgs: [pattern, pattern, pattern],
      limit: 20,
    );
    final albumRows = await _db.query(
      'albums',
      where: '(title LIKE ? OR artist LIKE ?) AND kind = ?',
      whereArgs: [pattern, pattern, MediaKind.music.name],
      limit: 15,
    );
    final bookRows = await _db.query(
      'albums',
      where: '(title LIKE ? OR artist LIKE ?) AND kind = ?',
      whereArgs: [pattern, pattern, MediaKind.audiobook.name],
      limit: 10,
    );
    final artistRows = await _db.query(
      'artists',
      where: 'name LIKE ?',
      whereArgs: [pattern],
      limit: 15,
    );

    return SearchResults(
      songs: trackRows.map((r) => _rowToTrack(r, headers)).toList(),
      albums: albumRows.map(_rowToAlbum).toList(),
      audiobooks: bookRows.map(_rowToAlbum).toList(),
      artists: artistRows
          .map(
            (r) => ArtistItem(
              id: r['id'] as String,
              name: r['name'] as String,
              artworkUrl: r['artwork_url'] as String?,
              albumCount: r['album_count'] as int?,
            ),
          )
          .toList(),
    );
  }

  AlbumItem _rowToAlbum(Map<String, Object?> r) {
    return AlbumItem(
      id: r['id'] as String,
      title: r['title'] as String,
      artist: r['artist'] as String,
      artistId: r['artist_id'] as String?,
      artworkUrl: r['artwork_url'] as String?,
      year: r['year'] as int?,
      kind: MediaKind.values.firstWhere(
        (k) => k.name == r['kind'],
        orElse: () => MediaKind.music,
      ),
      trackCount: r['track_count'] as int?,
      duration: Duration(milliseconds: (r['duration_ms'] as int?) ?? 0),
      resumePosition: Duration(milliseconds: (r['resume_ms'] as int?) ?? 0),
    );
  }

  AudioTrack _rowToTrack(Map<String, Object?> r, Map<String, String> headers) {
    return AudioTrack(
      id: r['id'] as String,
      title: r['title'] as String,
      artist: r['artist'] as String,
      album: r['album'] as String?,
      albumId: r['album_id'] as String?,
      artistId: r['artist_id'] as String?,
      streamUrl: r['stream_url'] as String,
      fallbackStreamUrl: r['fallback_stream_url'] as String?,
      artworkUrl: r['artwork_url'] as String?,
      duration: Duration(milliseconds: (r['duration_ms'] as int?) ?? 0),
      resumePosition: Duration(milliseconds: (r['resume_ms'] as int?) ?? 0),
      kind: MediaKind.values.firstWhere(
        (k) => k.name == r['kind'],
        orElse: () => MediaKind.music,
      ),
      isFavorite: (r['is_favorite'] as int?) == 1,
      trackNumber: r['track_number'] as int?,
      normalizationGain: (r['normalization_gain'] as num?)?.toDouble(),
      headers: headers,
    );
  }
}
