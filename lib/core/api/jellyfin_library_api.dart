part of 'jellyfin_client.dart';

mixin _JellyfinLibraryMixin
    on _JellyfinClientCore, _JellyfinParsersMixin, _JellyfinCatalogMixin {
  Future<HomeFeedData> getHomeData() async {
    final s = _session;
    if (s == null) return HomeFeedData.empty;
    await _ensureLibraryIds();

    final (
      quickPicks,
      latestAlbums,
      continueListening,
      audiobooks,
      favorites,
    ) = await (
      _fetchTracks(
        sortBy: 'DatePlayed,PlayCount,SortName',
        sortOrder: 'Descending',
        limit: 16,
        parentId: _musicLibraryId,
      ),
      getAlbums(sortBy: 'DateCreated', sortOrder: 'Descending', limit: 15),
      _fetchResumeItems(),
      getAudiobooks(limit: 12),
      _fetchTracks(
        filters: 'IsFavorite',
        sortBy: 'DatePlayed',
        sortOrder: 'Descending',
        limit: 12,
      ),
    ).wait;

    return HomeFeedData(
      quickPicks: quickPicks,
      latestAlbums: latestAlbums,
      continueListening: continueListening,
      audiobooks: audiobooks,
      favorites: favorites,
    );
  }

  Future<List<AudioTrack>> _fetchResumeItems() async {
    final s = _session;
    if (s == null) return [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items/Resume',
        queryParameters: {
          'IncludeItemTypes': 'AudioBook,Audio',
          'MediaTypes': 'Audio',
          'Limit': 12,
          'Fields': 'PrimaryImageAspectRatio,UserData',
        },
        options: _authedOptions(),
      );
      final items = (res.data?['Items'] as List<dynamic>?) ?? [];
      return items.map((e) {
        final map = e as Map<String, dynamic>;
        return _parseTrack(
          map,
          kind: (map['Type'] == 'AudioBook')
              ? MediaKind.audiobook
              : MediaKind.music,
        );
      }).toList();
    } catch (e) {
      AppLogger.instance.log('_fetchResumeItems failed: $e', level: 'W');
      return [];
    }
  }

  Future<List<AudioTrack>> getFavoriteTracks({int limit = 1000}) async {
    return _fetchTracks(
      filters: 'IsFavorite',
      sortBy: 'DatePlayed,SortName',
      sortOrder: 'Descending',
      limit: limit,
    );
  }

  /// Fetches recently played songs from Jellyfin ordered by most recent play date.
  Future<List<AudioTrack>> getRecentlyPlayed({int limit = 50}) async {
    await _ensureLibraryIds();
    return _fetchTracks(
      filters: 'IsPlayed',
      sortBy: 'DatePlayed',
      sortOrder: 'Descending',
      limit: limit,
      parentId: _musicLibraryId,
    );
  }

  /// Fetches most-played audio tracks from Jellyfin with their UserData play counts.
  Future<List<({AudioTrack track, int playCount})>> getMostPlayedTracks({
    int limit = 25,
  }) async {
    final s = _session;
    if (s == null) return const [];
    await _ensureLibraryIds();
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        if (_musicLibraryId != null) 'ParentId': _musicLibraryId,
        'Filters': 'IsPlayed',
        'IncludeItemTypes': 'Audio',
        'Recursive': true,
        'SortBy': 'PlayCount,DatePlayed',
        'SortOrder': 'Descending',
        'Limit': limit,
        'Fields': 'PrimaryImageAspectRatio,MediaSources,UserData',
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
        'EnableTotalRecordCount': false,
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? const [];
    final out = <({AudioTrack track, int playCount})>[];
    for (final raw in items) {
      final map = raw as Map<String, dynamic>;
      final userData = map['UserData'] as Map<String, dynamic>?;
      final count = (userData?['PlayCount'] as num?)?.toInt() ?? 1;
      if (count <= 0) continue;
      out.add((track: _parseTrack(map), playCount: count));
    }
    return out;
  }

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    MediaKind kind = MediaKind.music,
  }) async {
    final s = _session;
    if (s == null) return [];
    if (kind == MediaKind.audiobook) {
      final single = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items/$albumId',
        options: _authedOptions(),
      );
      final data = single.data;
      if (data != null && data['IsFolder'] != true) {
        return [_parseTrack(data, kind: MediaKind.audiobook)];
      }
    }
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'ParentId': albumId,
        'IncludeItemTypes': 'Audio,AudioBook',
        'Recursive': kind == MediaKind.audiobook,
        'SortBy': 'ParentIndexNumber,IndexNumber,SortName',
        'EnableTotalRecordCount': false,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items
        .map((e) => _parseTrack(e as Map<String, dynamic>, kind: kind))
        .toList();
  }

  Future<AudiobookDetails> getAudiobookDetails(AlbumItem book) async {
    final s = _session;
    if (s == null) {
      return AudiobookDetails(
        book: book,
        resumePosition: book.resumePosition,
        totalDuration: book.duration,
      );
    }
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items/${book.id}',
      options: _authedOptions(),
    );
    final item = res.data;
    if (item == null) {
      return AudiobookDetails(
        book: book,
        resumePosition: book.resumePosition,
        totalDuration: book.duration,
      );
    }

    List<AudioTrack> tracks;
    if (item['IsFolder'] != true) {
      tracks = [_parseTrack(item, kind: MediaKind.audiobook)];
    } else {
      final childRes = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items',
        queryParameters: {
          'ParentId': book.id,
          'IncludeItemTypes': 'Audio,AudioBook',
          'Recursive': true,
          'SortBy': 'ParentIndexNumber,IndexNumber,SortName',
          'EnableTotalRecordCount': false,
          'ImageTypeLimit': 1,
          'EnableImageTypes': 'Primary',
        },
        options: _authedOptions(),
      );
      final rawChildren = (childRes.data?['Items'] as List<dynamic>?) ?? [];
      tracks = rawChildren
          .map(
            (e) => _parseTrack(
              e as Map<String, dynamic>,
              kind: MediaKind.audiobook,
            ),
          )
          .toList();
    }

    return JellyfinClient.parseAudiobookDetails(
      book: book,
      item: item,
      tracks: tracks,
    );
  }

  Future<List<AudioTrack>> getPlaylistTracks(String playlistId) async {
    final entries = await getPlaylistEntries(playlistId);
    return entries.map((e) => e.track).toList();
  }

  Future<
    List<
      ({
        AudioTrack track,
        String entryId,
        DateTime? dateAdded,
        DateTime? releaseDate,
      })
    >
  >
  getPlaylistEntries(String playlistId) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Playlists/$playlistId/Items',
      queryParameters: {
        'UserId': s.userId,
        'Fields': 'PrimaryImageAspectRatio,UserData,DateCreated,PremiereDate,ProductionYear',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) {
      final map = e as Map<String, dynamic>;
      final entryId =
          (map['PlaylistItemId'] as String?) ?? (map['Id'] as String);
      final dateAdded = DateTime.tryParse(
        (map['DateCreated'] as String?) ?? '',
      );
      final premiere = DateTime.tryParse(
        (map['PremiereDate'] as String?) ?? '',
      );
      final prodYear = map['ProductionYear'];
      final releaseDate =
          premiere ??
          (prodYear is int && prodYear > 0 ? DateTime(prodYear) : null);
      return (
        track: _parseTrack(map),
        entryId: entryId,
        dateAdded: dateAdded,
        releaseDate: releaseDate,
      );
    }).toList();
  }

  Future<List<AlbumItem>> getArtistAlbums(String artistId) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'AlbumArtistIds': artistId,
        'IncludeItemTypes': 'MusicAlbum',
        'Recursive': true,
        'SortBy': 'ProductionYear,SortName',
        'SortOrder': 'Descending',
        'Fields': 'PrimaryImageAspectRatio,ChildCount',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) => _parseAlbum(e as Map<String, dynamic>)).toList();
  }

  Future<List<ArtistItem>> getSimilarArtists(String artistId) async {
    final s = _session;
    if (s == null) return [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Artists/$artistId/Similar',
        queryParameters: {
          'UserId': s.userId,
          'Limit': 12,
          'EnableTotalRecordCount': false,
          'ImageTypeLimit': 1,
          'EnableImageTypes': 'Primary',
        },
        options: _authedOptions(),
      );
      final items = (res.data?['Items'] as List<dynamic>?) ?? [];
      return items.map((raw) {
        final item = raw as Map<String, dynamic>;
        final id = item['Id'] as String;
        final imageTags = item['ImageTags'] as Map<String, dynamic>?;
        return ArtistItem(
          id: id,
          name: (item['Name'] as String?) ?? 'Artist',
          artworkUrl: artworkUrl(id, tag: imageTags?['Primary'] as String?),
        );
      }).toList();
    } catch (e) {
      AppLogger.instance.log('getSimilarArtists failed: $e', level: 'W');
      return [];
    }
  }

  Future<List<AudioTrack>> getArtistTopTracks(String artistId) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'ArtistIds': artistId,
        'IncludeItemTypes': 'Audio',
        'Recursive': true,
        'SortBy': 'PlayCount,SortName',
        'SortOrder': 'Descending',
        'Limit': 20,
        'Fields': 'PrimaryImageAspectRatio,UserData',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) => _parseTrack(e as Map<String, dynamic>)).toList();
  }

  Future<List<AudioTrack>> getInstantMix(
    String itemId, {
    int limit = 40,
  }) async {
    final s = _session;
    if (s == null) return const [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Items/$itemId/InstantMix',
      queryParameters: {
        'UserId': s.userId,
        'Limit': limit,
        'Fields': 'PrimaryImageAspectRatio,MediaSources',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) => _parseTrack(e as Map<String, dynamic>)).toList();
  }

  Future<SearchResults> search(String query) async {
    final s = _session;
    if (s == null || query.trim().isEmpty) return const SearchResults();
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Users/${s.userId}/Items',
      queryParameters: {
        'SearchTerm': query.trim(),
        'IncludeItemTypes': 'Audio,MusicAlbum,MusicArtist,AudioBook',
        'Recursive': true,
        'Limit': 30,
        'EnableTotalRecordCount': false,
        'ImageTypeLimit': 1,
        'EnableImageTypes': 'Primary',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    final songs = <AudioTrack>[];
    final albums = <AlbumItem>[];
    final artists = <ArtistItem>[];
    final audiobooks = <AlbumItem>[];

    for (final raw in items) {
      final item = raw as Map<String, dynamic>;
      switch (item['Type'] as String?) {
        case 'Audio':
          songs.add(_parseTrack(item));
        case 'MusicAlbum':
          albums.add(_parseAlbum(item));
        case 'AudioBook':
          audiobooks.add(_parseAlbum(item, kind: MediaKind.audiobook));
        case 'MusicArtist':
          final id = item['Id'] as String;
          final imageTags = item['ImageTags'] as Map<String, dynamic>?;
          artists.add(
            ArtistItem(
              id: id,
              name: (item['Name'] as String?) ?? 'Artist',
              artworkUrl: artworkUrl(id, tag: imageTags?['Primary'] as String?),
            ),
          );
      }
    }

    return SearchResults(
      songs: songs,
      albums: albums,
      artists: artists,
      audiobooks: audiobooks,
    );
  }

  Future<void> toggleFavorite(
    String itemId,
    bool makeFavorite, {
    bool recordOverride = true,
  }) async {
    final s = _session;
    if (s == null) return;
    final primaryUrl = '${s.serverUrl}/UserFavoriteItems/$itemId';
    final legacyUrl = '${s.serverUrl}/Users/${s.userId}/FavoriteItems/$itemId';
    try {
      final Response<dynamic> res = makeFavorite
          ? await _dio.post<dynamic>(
              primaryUrl,
              queryParameters: {'userId': s.userId},
              options: _authedOptions(),
            )
          : await _dio.delete<dynamic>(
              primaryUrl,
              queryParameters: {'userId': s.userId},
              options: _authedOptions(),
            );
      if (recordOverride) _sessionFavoriteOverrides[itemId] = makeFavorite;
      final isFavResp = res.data is Map ? res.data['IsFavorite'] : null;
      AppLogger.instance.log(
        'toggleFavorite($itemId, $makeFavorite) status=${res.statusCode} isFavorite=$isFavResp',
      );
    } on DioException catch (e) {
      if (e.response?.statusCode != 404) rethrow;
      final Response<dynamic> res = makeFavorite
          ? await _dio.post<dynamic>(legacyUrl, options: _authedOptions())
          : await _dio.delete<dynamic>(legacyUrl, options: _authedOptions());
      if (recordOverride) _sessionFavoriteOverrides[itemId] = makeFavorite;
      final isFavResp = res.data is Map ? res.data['IsFavorite'] : null;
      AppLogger.instance.log(
        'toggleFavorite($itemId, $makeFavorite) legacy status=${res.statusCode} isFavorite=$isFavResp',
      );
    }
  }

  Future<void> createPlaylist({
    required String name,
    required List<String> itemIds,
  }) async {
    final s = _session;
    if (s == null || itemIds.isEmpty) return;
    await _dio.post<void>(
      '${s.serverUrl}/Playlists',
      data: {
        'Name': name,
        'Ids': itemIds,
        'UserId': s.userId,
        'MediaType': 'Audio',
      },
      options: _authedOptions(),
    );
  }

  Future<void> addItemsToPlaylist(
    String playlistId,
    List<String> itemIds,
  ) async {
    final s = _session;
    if (s == null || itemIds.isEmpty) return;
    await _dio.post<void>(
      '${s.serverUrl}/Playlists/$playlistId/Items',
      queryParameters: {'ids': itemIds.join(','), 'userId': s.userId},
      options: _authedOptions(),
    );
  }

  Future<void> removeItemsFromPlaylist(
    String playlistId,
    List<String> entryIds,
  ) async {
    final s = _session;
    if (s == null || entryIds.isEmpty) return;
    await _dio.delete<void>(
      '${s.serverUrl}/Playlists/$playlistId/Items',
      queryParameters: {'EntryIds': entryIds.join(',')},
      options: _authedOptions(),
    );
  }

  Future<String?> getAuthorPhotoUrl(
    String authorName, {
    String? authorId,
  }) async {
    final s = _session;
    if (s == null) return null;
    try {
      if (authorId != null && authorId.isNotEmpty) {
        final res = await _dio.get<Map<String, dynamic>>(
          '${s.serverUrl}/Users/${s.userId}/Items/$authorId',
          options: _authedOptions(),
        );
        final tags = res.data?['ImageTags'] as Map<String, dynamic>?;
        final primary = tags?['Primary'] as String?;
        if (primary != null && primary.isNotEmpty) {
          return artworkUrl(authorId, tag: primary);
        }
      }
    } catch (e) {
      AppLogger.instance.log('getAuthorPhotoUrl by id failed: $e', level: 'D');
    }

    final trimmed = authorName.trim();
    if (trimmed.isEmpty) return null;

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Persons/${Uri.encodeComponent(trimmed)}',
        queryParameters: {'UserId': s.userId},
        options: _authedOptions(),
      );
      final id = res.data?['Id'] as String?;
      final tags = res.data?['ImageTags'] as Map<String, dynamic>?;
      final primary = tags?['Primary'] as String?;
      if (id != null &&
          id.isNotEmpty &&
          primary != null &&
          primary.isNotEmpty) {
        return artworkUrl(id, tag: primary);
      }
    } catch (e) {
      AppLogger.instance.log(
        'getAuthorPhotoUrl person lookup failed: $e',
        level: 'D',
      );
    }

    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items',
        queryParameters: {
          'SearchTerm': trimmed,
          'IncludeItemTypes': 'MusicArtist,Person,Folder',
          'Recursive': true,
          'Limit': 10,
          'Fields': 'PrimaryImageAspectRatio',
        },
        options: _authedOptions(),
      );
      final items = (res.data?['Items'] as List<dynamic>?) ?? const [];
      final lower = trimmed.toLowerCase();
      for (final raw in items.whereType<Map<String, dynamic>>()) {
        final name = ((raw['Name'] as String?) ?? '').trim().toLowerCase();
        if (name != lower) continue;
        final id = raw['Id'] as String?;
        final tags = raw['ImageTags'] as Map<String, dynamic>?;
        final primary = tags?['Primary'] as String?;
        if (id != null &&
            id.isNotEmpty &&
            primary != null &&
            primary.isNotEmpty) {
          return artworkUrl(id, tag: primary);
        }
      }
    } catch (e) {
      AppLogger.instance.log('getAuthorPhotoUrl search failed: $e', level: 'D');
    }
    return null;
  }

  Future<void> deleteItem(String itemId) async {
    final s = _session;
    if (s == null) return;
    await _dio.delete<void>(
      '${s.serverUrl}/Items/$itemId',
      options: _authedOptions(),
    );
  }
}
