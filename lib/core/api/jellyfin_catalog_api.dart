part of 'jellyfin_client.dart';

mixin _JellyfinCatalogMixin on _JellyfinClientCore, _JellyfinParsersMixin {
  Future<List<AudioTrack>> _fetchTracks({
    String sortBy = 'SortName',
    String sortOrder = 'Ascending',
    int limit = 60,
    int startIndex = 0,
    String? parentId,
    String? filters,
  }) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'IncludeItemTypes': 'Audio',
        'Recursive': true,
        'SortBy': sortBy,
        'SortOrder': sortOrder,
        'StartIndex': startIndex,
        'Limit': limit,
        'EnableTotalRecordCount': false,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
        'ParentId': ?parentId,
        'Filters': ?filters,
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) => _parseTrack(e as Map<String, dynamic>)).toList();
  }

  Future<List<AudioTrack>> getSongs({
    int limit = 100,
    int startIndex = 0,
    String sortBy = 'SortName',
    String sortOrder = 'Ascending',
  }) async {
    await _ensureLibraryIds();
    return _fetchTracks(
      limit: limit,
      startIndex: startIndex,
      sortBy: sortBy,
      sortOrder: sortOrder,
      parentId: _musicLibraryId,
    );
  }

  Future<List<AlbumItem>> getAlbums({
    String sortBy = 'SortName',
    String sortOrder = 'Ascending',
    int limit = 80,
    int startIndex = 0,
  }) async {
    final s = _session;
    if (s == null) return [];
    await _ensureLibraryIds();
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'IncludeItemTypes': 'MusicAlbum',
        'Recursive': true,
        'SortBy': sortBy,
        'SortOrder': sortOrder,
        'StartIndex': startIndex,
        'Limit': limit,
        'EnableTotalRecordCount': false,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
        'ParentId': ?_musicLibraryId,
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) => _parseAlbum(e as Map<String, dynamic>)).toList();
  }

  Future<List<ArtistItem>> getArtists({
    int limit = 80,
    int startIndex = 0,
  }) async {
    final s = _session;
    if (s == null) return [];
    await _ensureLibraryIds();
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Artists/AlbumArtists',
      queryParameters: {
        'UserId': s.userId,
        'StartIndex': startIndex,
        'Limit': limit,
        'SortBy': 'SortName',
        'SortOrder': 'Ascending',
        'EnableTotalRecordCount': false,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
        'ParentId': ?_musicLibraryId,
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.cast<Map<String, dynamic>>().map(_parseArtist).toList();
  }

  Future<List<PlaylistItem>> getPlaylists({int limit = 50}) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'IncludeItemTypes': 'Playlist',
        'Recursive': true,
        'SortBy': 'SortName',
        'Limit': limit,
        'Fields': 'PrimaryImageAspectRatio,ChildCount',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.cast<Map<String, dynamic>>().map(_parsePlaylist).toList();
  }

  // Bounded UI queries are never evidence that a cache row is stale.
  // Only a counted traversal can authorize a full sweep.
  Stream<List<Map<String, dynamic>>> _catalogPages(
    String type, {
    String? parentId,
    String? fields,
  }) async* {
    final s = _session!;
    final artists = type == 'AlbumArtist';
    const limit = 250;
    final seen = <String>{};
    var start = 0;
    int? total;
    do {
      final response = await _dio.get<Map<String, dynamic>>(
        artists
            ? '${s.serverUrl}/Artists/AlbumArtists'
            : '${s.serverUrl}/Users/${s.userId}/Items',
        queryParameters: {
          if (artists) 'UserId': s.userId,
          if (!artists) ...{'IncludeItemTypes': type, 'Recursive': true},
          'ParentId': ?parentId,
          'Fields': ?fields,
          'SortBy': 'SortName',
          'SortOrder': 'Ascending',
          'StartIndex': start,
          'Limit': limit,
          'EnableTotalRecordCount': true,
          'ImageTypeLimit': 1,
          'EnableImageTypes': 'Primary',
        },
        options: _authedOptions(),
      );
      if (!identical(s, _session)) throw StateError('Session changed');
      final data = response.data!;
      final count = data['TotalRecordCount'] as int;
      total ??= count;
      final rows = (data['Items'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      if (count != total ||
          data['StartIndex'] != start ||
          rows.length > limit ||
          start + rows.length > total ||
          (rows.isEmpty && start < total)) {
        throw FormatException('Incomplete $type page at $start');
      }
      for (final row in rows) {
        final id = row['Id'];
        if (id is! String || id.trim().isEmpty || !seen.add(id)) {
          throw FormatException('Invalid or repeated $type ID');
        }
      }
      start += rows.length;
      yield rows;
    } while (start < total);
  }

  Stream<List<AlbumItem>> catalogAlbums() async* {
    await _ensureLibraryIds(strict: true);
    await for (final page in _catalogPages(
      'MusicAlbum',
      parentId: _musicLibraryId,
    )) {
      yield page.map(_parseAlbum).toList();
    }
  }

  Stream<List<ArtistItem>> catalogArtists() => _catalogPages(
    'AlbumArtist',
    parentId: _musicLibraryId,
  ).map((page) => page.map(_parseArtist).toList());

  Stream<List<PlaylistItem>> catalogPlaylists() => _catalogPages(
    'Playlist',
    fields: 'PrimaryImageAspectRatio,ChildCount',
  ).map((page) => page.map(_parsePlaylist).toList());

  Stream<List<AudioTrack>> catalogSongs() => _catalogPages(
    'Audio',
    parentId: _musicLibraryId,
  ).map((page) => page.map(_parseTrack).toList());

  Stream<List<AlbumItem>> catalogAudiobooks() async* {
    await _ensureLibraryIds(strict: true);
    final library = _audiobookLibraryId;
    final albumIds = <String>{};
    const fields = 'PrimaryImageAspectRatio,ChildCount,UserData,People';
    await for (final page in _catalogPages(
      library == null ? 'AudioBook' : 'MusicAlbum',
      parentId: library,
      fields: fields,
    )) {
      if (page.isEmpty) continue;
      final albums = page
          .map((e) => _parseAlbum(e, kind: MediaKind.audiobook))
          .toList();
      albumIds.addAll(albums.map((album) => album.id));
      yield albums;
    }
    // With no dedicated library the first pass already scanned AudioBook.
    // Otherwise a mixed library can contain both albums and chapter folders.
    if (library == null) return;

    // A chapter and its siblings or parent may be on different pages.
    final books = await _catalogPages(
      'AudioBook',
      parentId: library,
      fields: '$fields,ParentId,Path',
    ).expand((page) => page).toList();
    final folders = await _catalogPages(
      'Folder',
      parentId: library,
      fields: 'PrimaryImageAspectRatio,ParentId',
    ).expand((page) => page).toList();
    yield JellyfinClient.resolveAudiobooksFromItems(
      audioBooks: books,
      folders: folders,
      libraryId: library,
      artworkUrlBuilder: artworkUrl,
    ).where((book) => !albumIds.contains(book.id)).toList();
  }

  Future<List<AlbumItem>> getAudiobooks({int limit = 60}) async {
    final s = _session;
    if (s == null) return [];
    await _ensureLibraryIds();
    if (_audiobookLibraryId != null) {
      final albumRes = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items',
        queryParameters: {
          'IncludeItemTypes': 'MusicAlbum',
          'Recursive': true,
          'SortBy': 'SortName',
          'Limit': limit,
          'Fields': 'PrimaryImageAspectRatio,ChildCount,UserData,People',
          'ParentId': _audiobookLibraryId,
        },
        options: _authedOptions(),
      );
      final albumItems = (albumRes.data?['Items'] as List<dynamic>?) ?? [];
      if (albumItems.isNotEmpty) {
        return albumItems
            .map(
              (e) => _parseAlbum(
                e as Map<String, dynamic>,
                kind: MediaKind.audiobook,
              ),
            )
            .toList();
      }

      final (booksRes, foldersRes) = await (
        _dio.get<Map<String, dynamic>>(
          '${s.serverUrl}/Users/${s.userId}/Items',
          queryParameters: {
            'IncludeItemTypes': 'AudioBook',
            'Recursive': true,
            'SortBy': 'SortName',
            'Limit': 500,
            'Fields': 'PrimaryImageAspectRatio,ChildCount,UserData,People,ParentId,Path',
            'ParentId': _audiobookLibraryId,
          },
          options: _authedOptions(),
        ),
        _dio.get<Map<String, dynamic>>(
          '${s.serverUrl}/Users/${s.userId}/Items',
          queryParameters: {
            'IncludeItemTypes': 'Folder',
            'Recursive': true,
            'Limit': 500,
            'Fields': 'PrimaryImageAspectRatio,ParentId',
            'ParentId': _audiobookLibraryId,
          },
          options: _authedOptions(),
        ),
      ).wait;

      final rawBooks = ((booksRes.data?['Items'] as List<dynamic>?) ?? [])
          .cast<Map<String, dynamic>>();
      final rawFolders = ((foldersRes.data?['Items'] as List<dynamic>?) ?? [])
          .cast<Map<String, dynamic>>();

      return JellyfinClient.resolveAudiobooksFromItems(
        audioBooks: rawBooks,
        folders: rawFolders,
        libraryId: _audiobookLibraryId,
        artworkUrlBuilder: artworkUrl,
      ).take(limit).toList();
    }

    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'IncludeItemTypes': 'AudioBook',
        'Recursive': true,
        'SortBy': 'SortName',
        'Limit': limit,
        'Fields': 'PrimaryImageAspectRatio,ChildCount,UserData,People',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items
        .map(
          (e) =>
              _parseAlbum(e as Map<String, dynamic>, kind: MediaKind.audiobook),
        )
        .toList();
  }
}
