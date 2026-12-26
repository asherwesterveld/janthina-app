import 'dart:convert';

import 'package:dio/dio.dart';

import '../logging/app_logger.dart';
import '../models/media_models.dart';

class ConcertEvent {
  const ConcertEvent({
    required this.id,
    required this.title,
    required this.date,
    this.venue,
    this.city,
    this.url,
  });

  final String id;
  final String title;
  final DateTime date;
  final String? venue;
  final String? city;
  final String? url;
}

class DiscoveryTrack {
  const DiscoveryTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.previewUrl,
    this.albumId,
    this.artistId,
    this.artworkUrl,
    this.duration = const Duration(seconds: 30),
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String? albumId;
  final String? artistId;
  final String previewUrl;
  final String? artworkUrl;
  final Duration duration;

  AudioTrack toPreviewAudioTrack() => AudioTrack(
    id: 'preview:$id',
    title: title,
    artist: artist,
    album: album,
    albumId: albumId,
    artistId: artistId,
    source: MediaSource.discovery,
    externalUrl: previewUrl,
    artworkUrl: artworkUrl,
    duration: duration,
    kind: MediaKind.music,
  );
}

class DiscoveryBundle {
  const DiscoveryBundle({
    this.tracks = const [],
    this.albums = const [],
    this.artists = const [],
    this.audiobooks = const [],
  });

  final List<DiscoveryTrack> tracks;
  final List<AlbumItem> albums;
  final List<ArtistItem> artists;
  final List<AlbumItem> audiobooks;
}

class NewReleaseItem {
  const NewReleaseItem({
    required this.album,
    required this.releaseDate,
    this.isRelatedArtist = false,
    this.relatedToArtist,
    this.recordType,
  });

  final AlbumItem album;
  final String releaseDate;
  final bool isRelatedArtist;
  final String? relatedToArtist;
  final String? recordType;

  String? get releaseTypeLabel => switch (recordType) {
    'single' => 'Single',
    'ep' => 'EP',
    'album' => 'Album',
    _ => null,
  };

  Map<String, dynamic> toJson() => {
    'album': album.toJson(),
    'releaseDate': releaseDate,
    'isRelatedArtist': isRelatedArtist,
    if (relatedToArtist != null) 'relatedToArtist': relatedToArtist,
    if (recordType != null) 'recordType': recordType,
  };

  factory NewReleaseItem.fromJson(Map<String, dynamic> json) => NewReleaseItem(
    album: AlbumItem.fromJson(
      Map<String, dynamic>.from(json['album'] as Map<dynamic, dynamic>),
    ),
    releaseDate: (json['releaseDate'] as String?) ?? '',
    isRelatedArtist: (json['isRelatedArtist'] as bool?) ?? false,
    relatedToArtist: json['relatedToArtist'] as String?,
    recordType: json['recordType'] as String?,
  );
}

class _TtlCacheEntry<V> {
  const _TtlCacheEntry(this.value, this.storedAt);

  final V value;
  final DateTime storedAt;
}

class _TtlCache<V> {
  _TtlCache({required this.ttl, required this.maxEntries, required this.now});

  final Duration ttl;
  final int maxEntries;
  final DateTime Function() now;
  final Map<String, _TtlCacheEntry<V>> _entries = {};

  V? get(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (now().difference(entry.storedAt) >= ttl) {
      _entries.remove(key);
      return null;
    }
    // Refresh insertion order for LRU eviction.
    _entries.remove(key);
    _entries[key] = entry;
    return entry.value;
  }

  void set(String key, V value) {
    if (maxEntries <= 0) return;
    _entries.remove(key);
    final current = now();
    _entries.removeWhere((_, e) => current.difference(e.storedAt) >= ttl);
    while (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[key] = _TtlCacheEntry<V>(value, current);
  }

  void clear() => _entries.clear();
}

class DiscoveryService {
  DiscoveryService({
    Dio? dio,
    bool Function()? isEnabled,
    Duration cacheTtl = const Duration(minutes: 10),
    int maxCacheEntries = 64,
    DateTime Function()? now,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 6),
               receiveTimeout: const Duration(seconds: 8),
             ),
           ),
       _isEnabled = isEnabled ?? _alwaysEnabled {
    final clock = now ?? DateTime.now;
    _searchCache = _TtlCache<Object>(
      ttl: cacheTtl,
      maxEntries: maxCacheEntries,
      now: clock,
    );
    _artistAlbumsCache = _TtlCache<List<AlbumItem>>(
      ttl: cacheTtl,
      maxEntries: maxCacheEntries,
      now: clock,
    );
    _audiobooksCache = _TtlCache<List<AlbumItem>>(
      ttl: cacheTtl,
      maxEntries: maxCacheEntries,
      now: clock,
    );
    _concertsCache = _TtlCache<List<ConcertEvent>>(
      ttl: cacheTtl,
      maxEntries: maxCacheEntries,
      now: clock,
    );
  }

  static bool _alwaysEnabled() => true;

  final Dio _dio;
  final bool Function() _isEnabled;
  late final _TtlCache<Object> _searchCache;
  late final _TtlCache<List<AlbumItem>> _artistAlbumsCache;
  late final _TtlCache<List<AlbumItem>> _audiobooksCache;
  late final _TtlCache<List<ConcertEvent>> _concertsCache;

  void clearCache() {
    _searchCache.clear();
    _artistAlbumsCache.clear();
    _audiobooksCache.clear();
    _concertsCache.clear();
  }

  bool _ensureEnabled() {
    if (_isEnabled()) return true;
    clearCache();
    return false;
  }

  Future<DiscoveryBundle> searchAll(String query) async {
    if (!_ensureEnabled()) return const DiscoveryBundle();
    final q = query.trim();
    if (q.isEmpty) return const DiscoveryBundle();
    final (tracks, albums, artists, audiobooks) = await (
      searchTracks(q),
      searchAlbums(q),
      searchArtists(q),
      searchAudiobooks(q),
    ).wait;
    return DiscoveryBundle(
      tracks: tracks,
      albums: albums,
      artists: artists,
      audiobooks: audiobooks,
    );
  }

  Future<List<DiscoveryTrack>> searchTracks(String query) async {
    if (!_ensureEnabled()) return [];
    final q = query.trim();
    if (q.isEmpty) return [];
    final cacheKey = 'tracks:${q.toLowerCase()}';
    final cached = _searchCache.get(cacheKey);
    if (cached is List<DiscoveryTrack>) return cached;
    final deezer = await _searchDeezerTracks(q);
    if (deezer.$1) {
      if (deezer.$2.isNotEmpty) {
        _searchCache.set(cacheKey, deezer.$2);
        return deezer.$2;
      }
      final itunes = await _searchItunesTracks(q);
      if (itunes.$1) {
        _searchCache.set(cacheKey, itunes.$2);
      }
      return itunes.$2;
    }
    final itunes = await _searchItunesTracks(q);
    if (itunes.$1) {
      _searchCache.set(cacheKey, itunes.$2);
    }
    return itunes.$2;
  }

  Future<(bool, List<DiscoveryTrack>)> _searchDeezerTracks(String query) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/search',
        queryParameters: {'q': query, 'limit': 20},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = <DiscoveryTrack>[];
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        final preview = m['preview'] as String?;
        if (preview == null || preview.isEmpty) continue;
        final artistMap = m['artist'] as Map<String, dynamic>?;
        final albumMap = m['album'] as Map<String, dynamic>?;
        final dzAlbumId = albumMap?['id'];
        final dzArtistId = artistMap?['id'];
        out.add(
          DiscoveryTrack(
            id: 'dz_${m['id']}',
            title: (m['title'] as String?) ?? 'Track',
            artist: (artistMap?['name'] as String?) ?? 'Artist',
            album: (albumMap?['title'] as String?) ?? '',
            albumId: dzAlbumId != null ? 'unowned_album:$dzAlbumId' : null,
            artistId: dzArtistId != null ? 'unowned_artist:$dzArtistId' : null,
            previewUrl: preview,
            artworkUrl:
                (albumMap?['cover_xl'] as String?) ??
                (albumMap?['cover_big'] as String?) ??
                (albumMap?['cover_medium'] as String?),
          ),
        );
      }
      return (true, out);
    } catch (e) {
      AppLogger.instance.log(
        'Discovery Deezer track search failed: $e',
        level: 'D',
      );
      return (false, const <DiscoveryTrack>[]);
    }
  }

  Future<(bool, List<DiscoveryTrack>)> _searchItunesTracks(String query) async {
    try {
      final res = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': query,
          'media': 'music',
          'entity': 'song',
          'limit': 20,
        },
        options: Options(responseType: ResponseType.plain),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return (true, const <DiscoveryTrack>[]);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? [];
      final out = <DiscoveryTrack>[];
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final preview = m['previewUrl'] as String?;
        if (preview == null || preview.isEmpty) continue;
        final art = (m['artworkUrl100'] as String?)?.replaceAll(
          '100x100',
          '600x600',
        );
        out.add(
          DiscoveryTrack(
            id: 'it_${m['trackId'] ?? preview.hashCode}',
            title: (m['trackName'] as String?) ?? 'Track',
            artist: (m['artistName'] as String?) ?? 'Artist',
            album: (m['collectionName'] as String?) ?? '',
            previewUrl: preview,
            artworkUrl: art,
          ),
        );
      }
      return (true, out);
    } catch (e) {
      AppLogger.instance.log(
        'Discovery iTunes track search failed: $e',
        level: 'D',
      );
      return (false, const <DiscoveryTrack>[]);
    }
  }

  Future<List<AlbumItem>> searchAlbums(String query) async {
    if (!_ensureEnabled()) return [];
    final q = query.trim();
    if (q.isEmpty) return [];
    final cacheKey = 'albums:${q.toLowerCase()}';
    final cached = _searchCache.get(cacheKey);
    if (cached is List<AlbumItem>) return cached;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/search/album',
        queryParameters: {'q': q, 'limit': 15},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = list.map((raw) {
        final m = raw as Map<String, dynamic>;
        final artistMap = m['artist'] as Map<String, dynamic>?;
        final dzArtistId = artistMap?['id'];
        return AlbumItem(
          id: 'unowned_album:${m['id']}',
          title: (m['title'] as String?) ?? 'Album',
          artist: (artistMap?['name'] as String?) ?? 'Artist',
          source: MediaSource.discovery,
          artistId: dzArtistId != null ? 'unowned_artist:$dzArtistId' : null,
          artworkUrl:
              (m['cover_xl'] as String?) ??
              (m['cover_big'] as String?) ??
              (m['cover_medium'] as String?),
        );
      }).toList();
      _searchCache.set(cacheKey, out);
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery Deezer album search failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  Future<List<ArtistItem>> searchArtists(String query) async {
    if (!_ensureEnabled()) return [];
    final q = query.trim();
    if (q.isEmpty) return [];
    final cacheKey = 'artists:${q.toLowerCase()}';
    final cached = _searchCache.get(cacheKey);
    if (cached is List<ArtistItem>) return cached;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/search/artist',
        queryParameters: {'q': q, 'limit': 12},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = list.map((raw) {
        final m = raw as Map<String, dynamic>;
        return ArtistItem(
          id: 'unowned_artist:${m['id']}',
          name: (m['name'] as String?) ?? 'Artist',
          source: MediaSource.discovery,
          artworkUrl:
              (m['picture_xl'] as String?) ??
              (m['picture_big'] as String?) ??
              (m['picture_medium'] as String?),
        );
      }).toList();
      _searchCache.set(cacheKey, out);
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery Deezer artist search failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  static String _stripHtml(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  Future<List<AlbumItem>> searchAudiobooks(String query) async {
    if (!_ensureEnabled()) return [];
    final q = query.trim();
    if (q.isEmpty) return [];
    final cacheKey = 'audiobooks:${q.toLowerCase()}';
    final cached = _searchCache.get(cacheKey);
    if (cached is List<AlbumItem>) return cached;
    try {
      final res = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': q,
          'media': 'audiobook',
          'entity': 'audiobook',
          'limit': 12,
        },
        options: Options(responseType: ResponseType.plain),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? [];
      final out = list.map((e) {
        final m = e as Map<String, dynamic>;
        final art = (m['artworkUrl100'] as String?)?.replaceAll(
          '100x100',
          '600x600',
        );
        final desc = _stripHtml(m['description'] as String?);
        return AlbumItem(
          id: 'unowned_book:${m['collectionId'] ?? m['collectionName'].hashCode}',
          title: (m['collectionName'] as String?) ?? 'Audiobook',
          artist: (m['artistName'] as String?) ?? 'Author',
          source: MediaSource.discovery,
          artworkUrl: art,
          kind: MediaKind.audiobook,
          overview: desc.isEmpty ? null : desc,
        );
      }).toList();
      _searchCache.set(cacheKey, out);
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery iTunes audiobook search failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  Future<String?> _resolveDeezerArtistId(
    String artistName, {
    String? unownedArtistId,
  }) async {
    if (unownedArtistId != null &&
        unownedArtistId.startsWith('unowned_artist:')) {
      return unownedArtistId.replaceFirst('unowned_artist:', '');
    }
    if (artistName.trim().isEmpty) return null;
    final results = await searchArtists(artistName.trim());
    if (results.isEmpty) return null;
    final lower = artistName.trim().toLowerCase();
    final exact = results.cast<ArtistItem?>().firstWhere(
      (a) => a!.name.toLowerCase() == lower,
      orElse: () => null,
    );
    final chosen = exact ?? results.first;
    return chosen.id.replaceFirst('unowned_artist:', '');
  }

  Future<List<AlbumItem>> searchAlbumsForArtist(
    String artistName, {
    String? unownedArtistId,
  }) async {
    if (!_ensureEnabled()) return [];
    final cacheKey =
        '${artistName.trim().toLowerCase()}|${unownedArtistId ?? ''}';
    final cached = _artistAlbumsCache.get(cacheKey);
    if (cached != null) return cached;
    final dzId = await _resolveDeezerArtistId(
      artistName,
      unownedArtistId: unownedArtistId,
    );
    if (dzId == null || dzId.isEmpty) return [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/artist/$dzId/albums',
        queryParameters: {'limit': 50},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final seen = <String>{};
      final out = <AlbumItem>[];
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        final recordType = (m['record_type'] as String?)?.toLowerCase();
        if (recordType == 'compile') continue;
        final title = (m['title'] as String?) ?? 'Album';
        if (!seen.add(title.toLowerCase())) continue;
        final releaseDate = m['release_date'] as String?;
        final year = releaseDate != null && releaseDate.length >= 4
            ? int.tryParse(releaseDate.substring(0, 4))
            : null;
        out.add(
          AlbumItem(
            id: 'unowned_album:${m['id']}',
            title: title,
            artist: artistName,
            source: MediaSource.discovery,
            artistId: 'unowned_artist:$dzId',
            year: year,
            recordType: recordType,
            artworkUrl:
                (m['cover_xl'] as String?) ??
                (m['cover_big'] as String?) ??
                (m['cover_medium'] as String?),
          ),
        );
      }
      out.sort((a, b) => (b.year ?? 0).compareTo(a.year ?? 0));
      _artistAlbumsCache.set(cacheKey, out);
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery searchAlbumsForArtist failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  Future<List<ArtistItem>> getRelatedArtistsForName(
    String artistName, {
    String? unownedArtistId,
  }) async {
    final dzId = await _resolveDeezerArtistId(
      artistName,
      unownedArtistId: unownedArtistId,
    );
    if (dzId == null || dzId.isEmpty) return [];
    return getUnownedRelatedArtists(
      ArtistItem(
        id: 'unowned_artist:$dzId',
        name: artistName,
        source: MediaSource.discovery,
      ),
    );
  }

  Future<List<AudioTrack>> getUnownedAlbumTracks(AlbumItem album) async {
    if (!_isEnabled()) return [];
    if (!album.isUnownedAlbum) return [];
    final dzId = album.id.replaceFirst('unowned_album:', '');
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/album/$dzId/tracks',
        queryParameters: {'limit': 50},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = <AudioTrack>[];
      for (var i = 0; i < list.length; i++) {
        final m = list[i] as Map<String, dynamic>;
        final preview = m['preview'] as String?;
        if (preview == null || preview.isEmpty) continue;
        final artistMap = m['artist'] as Map<String, dynamic>?;
        out.add(
          AudioTrack(
            id: 'preview:dz_${m['id']}',
            title: (m['title'] as String?) ?? 'Track',
            artist: (artistMap?['name'] as String?) ?? album.artist,
            album: album.title,
            albumId: album.id,
            artistId: album.artistId,
            source: MediaSource.discovery,
            externalUrl: preview,
            artworkUrl: album.artworkUrl,
            duration: const Duration(seconds: 30),
            kind: MediaKind.music,
            trackNumber: (m['track_position'] as int?) ?? (i + 1),
          ),
        );
      }
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery getUnownedAlbumTracks failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  Future<List<AudioTrack>> getUnownedArtistTopTracks(ArtistItem artist) async {
    if (!_isEnabled()) return [];
    if (!artist.isUnowned) return [];
    final dzId = artist.id.replaceFirst('unowned_artist:', '');
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/artist/$dzId/top',
        queryParameters: {'limit': 15},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = <AudioTrack>[];
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        final preview = m['preview'] as String?;
        if (preview == null || preview.isEmpty) continue;
        final albumMap = m['album'] as Map<String, dynamic>?;
        final dzAlbumId = albumMap?['id'];
        out.add(
          AudioTrack(
            id: 'preview:dz_${m['id']}',
            title: (m['title'] as String?) ?? 'Track',
            artist: artist.name,
            album: albumMap?['title'] as String?,
            albumId: dzAlbumId != null ? 'unowned_album:$dzAlbumId' : null,
            artistId: artist.id,
            source: MediaSource.discovery,
            externalUrl: preview,
            artworkUrl:
                (albumMap?['cover_xl'] as String?) ??
                (albumMap?['cover_big'] as String?) ??
                artist.artworkUrl,
            duration: const Duration(seconds: 30),
            kind: MediaKind.music,
          ),
        );
      }
      return out;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery getUnownedArtistTopTracks failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  Future<List<ArtistItem>> getUnownedRelatedArtists(ArtistItem artist) async {
    if (!_isEnabled()) return [];
    if (!artist.isUnowned) return [];
    final dzId = artist.id.replaceFirst('unowned_artist:', '');
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/artist/$dzId/related',
        queryParameters: {'limit': 12},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      return list.map((raw) {
        final m = raw as Map<String, dynamic>;
        return ArtistItem(
          id: 'unowned_artist:${m['id']}',
          name: (m['name'] as String?) ?? 'Artist',
          source: MediaSource.discovery,
          artworkUrl:
              (m['picture_xl'] as String?) ??
              (m['picture_big'] as String?) ??
              (m['picture_medium'] as String?),
        );
      }).toList();
    } catch (e) {
      AppLogger.instance.log(
        'Discovery getUnownedRelatedArtists failed: $e',
        level: 'D',
      );
      return [];
    }
  }

  /// Fetches recent releases (within 180 days) for [artistNames] and their
  /// related artists on Deezer, cross-referencing [ownedAlbums].
  Future<List<NewReleaseItem>> fetchNewReleases({
    required List<String> artistNames,
    required List<AlbumItem> ownedAlbums,
    int maxArtists = 6,
  }) async {
    if (!_isEnabled() || artistNames.isEmpty) return const [];
    final cutoff = DateTime.now().subtract(const Duration(days: 180));

    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

    final ownedByKey = <String, AlbumItem>{
      for (final a in ownedAlbums) '${norm(a.artist)}|${norm(a.title)}': a,
    };

    final seenKeys = <String>{};
    final out = <NewReleaseItem>[];

    Future<void> collectArtistAlbums(
      int dzArtistId,
      String artistName, {
      required bool isRelated,
      String? relatedTo,
      int limit = 25,
    }) async {
      try {
        final res = await _dio.get<Map<String, dynamic>>(
          'https://api.deezer.com/artist/$dzArtistId/albums',
          queryParameters: {'limit': limit},
        );
        final list = (res.data?['data'] as List<dynamic>?) ?? const [];
        for (final raw in list.whereType<Map<String, dynamic>>()) {
          final recordType = (raw['record_type'] as String?)?.toLowerCase();
          if (recordType == 'compile') continue;
          final title = (raw['title'] as String?) ?? '';
          final dateStr = (raw['release_date'] as String?) ?? '';
          if (title.isEmpty || dateStr.isEmpty) continue;
          final parsed = DateTime.tryParse(dateStr);
          if (parsed == null || parsed.isBefore(cutoff)) continue;

          final key = '${norm(artistName)}|${norm(title)}';
          if (!seenKeys.add(key)) continue;

          final owned = ownedByKey[key]?.copyWith(recordType: recordType);
          final album =
              owned ??
              AlbumItem(
                id: 'unowned_album:${raw['id']}',
                title: title,
                artist: artistName,
                artistId: 'unowned_artist:$dzArtistId',
                source: MediaSource.discovery,
                artworkUrl:
                    (raw['cover_xl'] as String?) ??
                    (raw['cover_big'] as String?) ??
                    (raw['cover_medium'] as String?),
                year: parsed.year,
                recordType: recordType,
              );
          out.add(
            NewReleaseItem(
              album: album,
              releaseDate: dateStr,
              isRelatedArtist: isRelated,
              relatedToArtist: relatedTo,
              recordType: recordType,
            ),
          );
        }
      } catch (e) {
        AppLogger.instance.log(
          'Discovery collectArtistAlbums failed ($artistName): $e',
          level: 'D',
        );
      }
    }

    final seeds = artistNames.take(maxArtists).toList();
    await Future.wait(
      seeds.map((name) async {
        try {
          final searchRes = await _dio.get<Map<String, dynamic>>(
            'https://api.deezer.com/search/artist',
            queryParameters: {'q': name, 'limit': 1},
          );
          final first =
              (searchRes.data?['data'] as List<dynamic>?)?.firstOrNull
                  as Map<String, dynamic>?;
          final dzId = (first?['id'] as num?)?.toInt();
          if (dzId == null) return;
          final resolvedName = (first?['name'] as String?) ?? name;

          await collectArtistAlbums(dzId, resolvedName, isRelated: false);

          final relRes = await _dio.get<Map<String, dynamic>>(
            'https://api.deezer.com/artist/$dzId/related',
            queryParameters: {'limit': 2},
          );
          final related = (relRes.data?['data'] as List<dynamic>?) ?? const [];
          for (final r in related.whereType<Map<String, dynamic>>().take(2)) {
            final relId = (r['id'] as num?)?.toInt();
            final relName = (r['name'] as String?) ?? '';
            if (relId == null || relName.isEmpty) continue;
            await collectArtistAlbums(
              relId,
              relName,
              isRelated: true,
              relatedTo: resolvedName,
              limit: 12,
            );
          }
        } catch (e) {
          AppLogger.instance.log(
            'Discovery fetchNewReleases seed failed ($name): $e',
            level: 'D',
          );
        }
      }),
    );

    out.sort((a, b) => b.releaseDate.compareTo(a.releaseDate));
    return out.take(20).toList();
  }

  Future<List<AlbumItem>> searchAudiobooksForAuthor(String authorName) async {
    if (!_ensureEnabled()) return [];
    final cacheKey = authorName.trim().toLowerCase();
    if (cacheKey.isEmpty) return const [];
    final cached = _audiobooksCache.get(cacheKey);
    if (cached != null) return cached;
    String norm(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final targetNorm = norm(authorName);
    if (targetNorm.isEmpty) return const [];
    final tokens = authorName
        .trim()
        .toLowerCase()
        .split(RegExp(r'[\s.]+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final lastToken = tokens.isNotEmpty ? tokens.last : '';
    final firstInitial = tokens.isNotEmpty ? tokens.first[0] : '';

    bool matchesAuthor(String artist) {
      final artistNorm = norm(artist);
      if (artistNorm.isEmpty) return false;
      if (artistNorm.contains(targetNorm) || targetNorm.contains(artistNorm)) {
        return true;
      }
      if (lastToken.length >= 3) {
        final artistTokens = artist
            .trim()
            .toLowerCase()
            .split(RegExp(r'[\s.]+'))
            .where((t) => t.isNotEmpty)
            .toList();
        if (artistTokens.isNotEmpty &&
            artistTokens.last == lastToken &&
            artistTokens.first.startsWith(firstInitial)) {
          return true;
        }
      }
      return false;
    }

    Future<List<AlbumItem>> query({String? attribute}) async {
      final res = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': authorName,
          'media': 'audiobook',
          'entity': 'audiobook',
          'limit': 50,
          'attribute': ?attribute,
        },
        options: Options(responseType: ResponseType.plain),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? const [];
      final seenTitles = <String>{};
      final out = <AlbumItem>[];
      for (final item in list.whereType<Map<String, dynamic>>()) {
        final artist = (item['artistName'] as String?) ?? '';
        if (!matchesAuthor(artist)) continue;
        final title = ((item['collectionName'] as String?) ?? '').trim();
        if (title.isEmpty || !seenTitles.add(title.toLowerCase())) continue;
        final art = (item['artworkUrl100'] as String?)?.replaceAll(
          '100x100',
          '600x600',
        );
        final releaseStr = item['releaseDate'] as String?;
        final year = releaseStr != null
            ? DateTime.tryParse(releaseStr)?.year
            : null;
        final desc = _stripHtml(item['description'] as String?);
        out.add(
          AlbumItem(
            id: 'unowned_book:${item['collectionId'] ?? title.hashCode}',
            title: title,
            artist: artist.isNotEmpty ? artist : authorName,
            source: MediaSource.discovery,
            artworkUrl: art,
            year: year,
            kind: MediaKind.audiobook,
            overview: desc.isEmpty ? null : desc,
          ),
        );
      }
      return out;
    }

    try {
      final firstPass = await query(attribute: 'authorTerm');
      final result = firstPass.isNotEmpty ? firstPass : await query();
      _audiobooksCache.set(cacheKey, result);
      return result;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery searchAudiobooksForAuthor failed ($authorName): $e',
        level: 'D',
      );
      return const [];
    }
  }

  Future<List<ConcertEvent>> fetchUpcomingConcerts(String artistName) async {
    if (!_ensureEnabled()) return [];
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return const [];
    final cacheKey = trimmed.toLowerCase();
    final cached = _concertsCache.get(cacheKey);
    if (cached != null) return cached;
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final todayIso =
          '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      final res = await _dio.get<Map<String, dynamic>>(
        'https://musicbrainz.org/ws/2/event',
        queryParameters: {
          'query': 'artist:"$trimmed" AND begin:[$todayIso TO *]',
          'fmt': 'json',
          'limit': 25,
        },
        options: Options(
          headers: const {'User-Agent': 'Janthina/1.0 (https://janthina.app)'},
        ),
      );
      final events = (res.data?['events'] as List<dynamic>?) ?? const [];
      final out = <ConcertEvent>[];

      for (final raw in events.whereType<Map<String, dynamic>>()) {
        final lifeSpan = raw['life-span'] as Map<String, dynamic>?;
        final beginStr = lifeSpan?['begin'] as String?;
        if (beginStr == null || beginStr.length < 10) continue;
        final date = DateTime.tryParse(beginStr);
        if (date == null || date.isBefore(today)) continue;

        final id = (raw['id'] as String?) ?? '';
        final title = (raw['name'] as String?)?.trim() ?? trimmed;
        String? venue;
        String? city;
        final relations = (raw['relations'] as List<dynamic>?) ?? const [];
        for (final r in relations.whereType<Map<String, dynamic>>()) {
          final place = r['place'] as Map<String, dynamic>?;
          if (place != null) {
            venue ??= place['name'] as String?;
            final area = place['area'] as Map<String, dynamic>?;
            city ??= area?['name'] as String?;
          }
          final area = r['area'] as Map<String, dynamic>?;
          if (area != null) {
            city ??= area['name'] as String?;
          }
        }
        out.add(
          ConcertEvent(
            id: id,
            title: title,
            date: date,
            venue: venue,
            city: city,
            url: id.isNotEmpty ? 'https://musicbrainz.org/event/$id' : null,
          ),
        );
      }

      out.sort((a, b) => a.date.compareTo(b.date));
      final result = out.take(10).toList();
      _concertsCache.set(cacheKey, result);
      return result;
    } catch (e) {
      AppLogger.instance.log(
        'Discovery fetchUpcomingConcerts failed ($artistName): $e',
        level: 'D',
      );
      return const [];
    }
  }
}
