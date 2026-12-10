import 'dart:convert';
import 'package:dio/dio.dart';
import '../models/media_models.dart';

class DiscoveryTrack {
  const DiscoveryTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.previewUrl,
    this.artworkUrl,
    this.duration = const Duration(seconds: 30),
  });

  final String id;
  final String title;
  final String artist;
  final String album;
  final String previewUrl;
  final String? artworkUrl;
  final Duration duration;

  AudioTrack toPreviewAudioTrack() => AudioTrack(
        id: 'preview:$id',
        title: '$title (Preview)',
        artist: artist,
        album: album,
        streamUrl: previewUrl,
        artworkUrl: artworkUrl,
        duration: duration,
        kind: MediaKind.music,
      );
}

class DiscoveryService {
  DiscoveryService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
              ),
            );

  final Dio _dio;

  /// Searches Deezer's global public catalog first (massive coverage + 30s MP3 previews),
  /// falling back to iTunes Search API if needed.
  Future<List<DiscoveryTrack>> searchTracks(String query) async {
    if (query.trim().isEmpty) return [];
    final deezer = await _searchDeezerTracks(query.trim());
    if (deezer.isNotEmpty) return deezer;
    return _searchItunesTracks(query.trim());
  }

  Future<List<DiscoveryTrack>> _searchDeezerTracks(String query) async {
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
        out.add(
          DiscoveryTrack(
            id: 'dz_${m['id']}',
            title: (m['title'] as String?) ?? 'Track',
            artist: (artistMap?['name'] as String?) ?? 'Artist',
            album: (albumMap?['title'] as String?) ?? '',
            previewUrl: preview,
            artworkUrl: (albumMap?['cover_xl'] as String?) ??
                (albumMap?['cover_big'] as String?) ??
                (albumMap?['cover_medium'] as String?),
          ),
        );
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<List<DiscoveryTrack>> _searchItunesTracks(String query) async {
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
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? [];
      final out = <DiscoveryTrack>[];
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final preview = m['previewUrl'] as String?;
        if (preview == null || preview.isEmpty) continue;
        final art = (m['artworkUrl100'] as String?)
            ?.replaceAll('100x100', '600x600');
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
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<List<AlbumItem>> searchAlbumsForArtist(String artistName) async {
    if (artistName.trim().isEmpty) return [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.deezer.com/search/album',
        queryParameters: {'q': 'artist:"${artistName.trim()}"', 'limit': 18},
      );
      final list = (res.data?['data'] as List<dynamic>?) ?? [];
      final out = <AlbumItem>[];
      for (final raw in list) {
        final m = raw as Map<String, dynamic>;
        final name = m['title'] as String?;
        final artistMap = m['artist'] as Map<String, dynamic>?;
        final artist = (artistMap?['name'] as String?) ?? artistName;
        if (name == null) continue;
        out.add(
          AlbumItem(
            id: 'unowned_album:${m['id'] ?? name.hashCode}',
            title: name,
            artist: artist,
            artworkUrl: (m['cover_xl'] as String?) ??
                (m['cover_big'] as String?) ??
                (m['cover_medium'] as String?),
          ),
        );
      }
      return out;
    } catch (_) {
      return [];
    }
  }
}
