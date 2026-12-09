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

  Future<List<DiscoveryTrack>> searchTracks(String query) async {
    if (query.trim().isEmpty) return [];
    try {
      final res = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': query.trim(),
          'media': 'music',
          'entity': 'song',
          'limit': 15,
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
            ?.replaceAll('100x100', '400x400');
        out.add(
          DiscoveryTrack(
            id: '${m['trackId'] ?? preview.hashCode}',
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
      final res = await _dio.get<String>(
        'https://itunes.apple.com/search',
        queryParameters: {
          'term': artistName.trim(),
          'media': 'music',
          'entity': 'album',
          'attribute': 'artistTerm',
          'limit': 15,
        },
        options: Options(responseType: ResponseType.plain),
      );
      final raw = res.data;
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = (decoded['results'] as List<dynamic>?) ?? [];
      final out = <AlbumItem>[];
      for (final item in list) {
        final m = item as Map<String, dynamic>;
        final name = m['collectionName'] as String?;
        final artist = m['artistName'] as String?;
        if (name == null || artist == null) continue;
        final art = (m['artworkUrl100'] as String?)
            ?.replaceAll('100x100', '400x400');
        final releaseStr = m['releaseDate'] as String?;
        final year = releaseStr != null && releaseStr.length >= 4
            ? int.tryParse(releaseStr.substring(0, 4))
            : null;
        out.add(
          AlbumItem(
            id: 'unowned_album:${m['collectionId'] ?? name.hashCode}',
            title: name,
            artist: artist,
            artworkUrl: art,
            year: year,
          ),
        );
      }
      return out;
    } catch (_) {
      return [];
    }
  }
}
