import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../logging/app_logger.dart';
import '../lyrics/lyrics_service.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';
import '../storage/account_scope.dart';

part 'jellyfin_parsers.dart';
part 'jellyfin_catalog_api.dart';
part 'jellyfin_library_api.dart';
part 'jellyfin_playback_api.dart';

enum ApiErrorKind { unauthorized, offline, timeout, server, unknown }

class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.statusCode});
  final ApiErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($kind, status=$statusCode): $message';
}

abstract class _JellyfinClientCore {
  _JellyfinClientCore({
    Dio? dio,
    this.deviceName = 'Android',
    this.appVersion = '1.0.0',
    this.onUnauthorized,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (DioException err, ErrorInterceptorHandler handler) async {
          final s = _session;
          final path = err.requestOptions.uri.toString();
          final isCoreJellyfin =
              s != null &&
              path.startsWith(s.serverUrl) &&
              !path.contains('/Janthina/') &&
              !path.endsWith('/Users/Me');
          if (err.response?.statusCode == 401 &&
              isCoreJellyfin &&
              !_verifyingAuth) {
            _verifyingAuth = true;
            try {
              final meRes = await _dio.get<dynamic>(
                '${s.serverUrl}/Users/Me',
                options: _authedOptions().copyWith(
                  validateStatus: (code) => code != null && code < 500,
                ),
              );
              if (meRes.statusCode == 401) {
                onUnauthorized?.call();
              }
            } catch (e) {
              // Network/transient error: don't log the user out
              AppLogger.instance.log(
                'Jellyfin auth probe failed: $e',
                level: 'D',
              );
            } finally {
              _verifyingAuth = false;
            }
          }
          handler.next(err);
        },
      ),
    );
  }

  final Dio _dio;
  final String deviceName;
  final String appVersion;
  VoidCallback? onUnauthorized;
  JellyfinSession? _session;
  bool _verifyingAuth = false;
  StreamingQuality _streamingQuality = StreamingQuality.original;
  final Map<String, String> _playSessionIds = {};
  final Map<String, bool> _sessionFavoriteOverrides = {};

  String? _artScope;
  String? _musicLibraryId;
  String? _audiobookLibraryId;

  JellyfinSession? get session => _session;
  bool get isAuthenticated => _session != null;
  Dio get dio => _dio;
  String? get baseUrl => _session?.serverUrl;
  Options authedOptions() => _authedOptions();

  StreamingQuality get streamingQuality => _streamingQuality;

  void setStreamingQuality(StreamingQuality quality) {
    _streamingQuality = quality;
  }

  void Function(String? musicId, String? audiobookId)? onLibraryIdsResolved;

  void seedLibraryIds({String? musicId, String? audiobookId}) {
    if (musicId != null && musicId.isNotEmpty) _musicLibraryId = musicId;
    if (audiobookId != null && audiobookId.isNotEmpty) {
      _audiobookLibraryId = audiobookId;
    }
  }

  void detach() {
    onUnauthorized = null;
    onLibraryIdsResolved = null;
    setSession(null);
    _dio.close(force: true);
  }

  void setSession(JellyfinSession? session) {
    _artScope = AccountScope.of(session).id;
    _session = session;
    _musicLibraryId = null;
    _audiobookLibraryId = null;
  }

  String _cleanUrl(String raw) {
    var trimmed = raw.replaceAll(RegExp(r'\s+'), '');
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  String _authHeader({String? token, required String deviceId}) =>
      JellyfinClient.buildAuthHeader(
        token: token,
        deviceId: deviceId,
        deviceName: deviceName,
        appVersion: appVersion,
      );

  Options _authedOptions() {
    final s = _session;
    if (s == null) {
      throw StateError('Not authenticated with Jellyfin');
    }
    return Options(
      headers: {
        'Authorization': _authHeader(
          token: s.accessToken,
          deviceId: s.deviceId,
        ),
      },
    );
  }

  /// Resolves a user-entered server address without requiring http:// or https://.
  /// Tries HTTPS first, then falls back to HTTP.
  Future<({String serverUrl, String serverName})> resolveServer(
    String rawUrl,
  ) async {
    final cleaned = _cleanUrl(rawUrl);
    if (cleaned.isEmpty) {
      throw ArgumentError('Server URL cannot be empty');
    }

    final candidates =
        (cleaned.startsWith('http://') || cleaned.startsWith('https://'))
        ? [cleaned]
        : ['https://$cleaned', 'http://$cleaned'];

    Object? lastError;
    for (final candidate in candidates) {
      try {
        final res = await _dio.get<Map<String, dynamic>>(
          '$candidate/System/Info/Public',
          options: Options(
            sendTimeout: const Duration(seconds: 5),
            receiveTimeout: const Duration(seconds: 5),
          ),
        );
        final serverName = (res.data?['ServerName'] as String?) ?? 'Jellyfin';
        return (serverUrl: candidate, serverName: serverName);
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception('Could not reach Jellyfin server ($lastError)');
  }

  Future<List<PublicUser>> getPublicUsers(String serverUrl) async {
    try {
      final res = await _dio.get<List<dynamic>>('$serverUrl/Users/Public');
      final list = res.data ?? [];
      return list.map((raw) {
        final u = raw as Map<String, dynamic>;
        final id = u['Id'] as String;
        final tag = u['PrimaryImageTag'] as String?;
        return PublicUser(
          id: id,
          name: (u['Name'] as String?) ?? 'User',
          hasPassword: (u['HasPassword'] as bool?) ?? true,
          avatarUrl: tag != null
              ? '$serverUrl/Users/$id/Images/Primary?fillWidth=160&quality=90&tag=$tag'
              : null,
        );
      }).toList();
    } catch (e) {
      AppLogger.instance.log('getPublicUsers failed: $e', level: 'W');
      return [];
    }
  }

  Future<JellyfinSession> authenticate({
    required String serverUrl,
    required String username,
    required String password,
    required String deviceId,
    String? serverName,
  }) async {
    String resolvedUrl = serverUrl;
    String? resolvedName = serverName;
    if (!serverUrl.startsWith('http://') && !serverUrl.startsWith('https://')) {
      final info = await resolveServer(serverUrl);
      resolvedUrl = info.serverUrl;
      resolvedName = info.serverName;
    }

    final res = await _dio.post<Map<String, dynamic>>(
      '$resolvedUrl/Users/AuthenticateByName',
      data: {'Username': username, 'Pw': password},
      options: Options(
        headers: {
          'Authorization': _authHeader(deviceId: deviceId),
          'Content-Type': 'application/json',
        },
      ),
    );
    final data = res.data!;
    final accessToken = data['AccessToken'] as String;
    final user = data['User'] as Map<String, dynamic>;
    final userId = user['Id'] as String;
    final name = (user['Name'] as String?) ?? username;

    final session = JellyfinSession(
      serverUrl: resolvedUrl,
      accessToken: accessToken,
      userId: userId,
      username: name,
      deviceId: deviceId,
      serverName: resolvedName,
    );
    return session;
  }

  Future<void> _ensureLibraryIds({bool strict = false}) async {
    if (_session == null) return;
    if (!strict && (_musicLibraryId != null || _audiobookLibraryId != null)) {
      return;
    }
    try {
      final s = _session!;
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Views',
        options: _authedOptions(),
      );
      if (!identical(s, _session)) throw StateError('Session changed');
      final items = res.data!['Items'] as List<dynamic>;
      if (strict && res.data!['TotalRecordCount'] != items.length) {
        throw const FormatException('Incomplete library views');
      }
      String? musicId;
      String? bookId;
      for (final raw in items) {
        final item = raw as Map<String, dynamic>;
        final type = (item['CollectionType'] as String?)?.toLowerCase();
        final name = (item['Name'] as String?)?.toLowerCase() ?? '';
        final id = item['Id'] as String?;
        if (id == null || id.trim().isEmpty) {
          if (strict) throw const FormatException('Missing library ID');
          continue;
        }
        if (type == 'music' && musicId == null) {
          musicId = id;
        } else if ((type == 'books' ||
                type == 'audiobooks' ||
                name.contains('audiobook') ||
                name.contains('book')) &&
            bookId == null) {
          bookId = id;
        }
      }
      _musicLibraryId = musicId;
      _audiobookLibraryId = bookId;
      if (musicId != null || bookId != null) {
        onLibraryIdsResolved?.call(_musicLibraryId, _audiobookLibraryId);
      }
    } catch (e) {
      if (strict) rethrow;
      AppLogger.instance.log('Library views lookup failed: $e', level: 'D');
    }
  }

  String streamUrl(
    String itemId, {
    StreamingQuality? quality,
    bool includeApiKey = false,
  }) {
    final s = _session!;
    final q = quality ?? _streamingQuality;
    final isOriginal = q == StreamingQuality.original;
    final playSessionId =
        '${s.deviceId}_${DateTime.now().millisecondsSinceEpoch}';
    _playSessionIds[itemId] = playSessionId;
    AppLogger.instance.log(
      'Stream URL ($q): ${isOriginal ? 'universal' : 'stream.mp3@${q.maxBitrate}'} for $itemId',
      level: 'D',
    );
    if (!isOriginal) {
      return Uri.parse('${s.serverUrl}/Audio/$itemId/stream.mp3')
          .replace(
            queryParameters: {
              'static': 'false',
              'DeviceId': s.deviceId,
              'PlaySessionId': playSessionId,
              'audioCodec': 'mp3',
              'audioBitrate': '${q.maxBitrate}',
              'MaxStreamingBitrate': '${q.maxBitrate}',
              if (includeApiKey) 'api_key': s.accessToken,
            },
          )
          .toString();
    }
    return Uri.parse('${s.serverUrl}/Audio/$itemId/universal')
        .replace(
          queryParameters: {
            'UserId': s.userId,
            'DeviceId': s.deviceId,
            'PlaySessionId': playSessionId,
            'MaxStreamingBitrate': '${q.maxBitrate}',
            'Container':
                'opus,webm|opus,mp3,aac,m4a|aac,m4b|aac,flac,webma,webm|webma,wav,ogg',
            'TranscodingContainer': 'mp3',
            'TranscodingProtocol': 'http',
            'AudioCodec': 'mp3',
            if (includeApiKey) 'api_key': s.accessToken,
          },
        )
        .toString();
  }

  String directStreamUrl(String itemId, {bool includeApiKey = false}) {
    final s = _session!;
    return Uri.parse('${s.serverUrl}/Audio/$itemId/stream')
        .replace(
          queryParameters: {
            'static': 'true',
            if (includeApiKey) 'api_key': s.accessToken,
          },
        )
        .toString();
  }

  /// Transcodes large .m4b audiobooks to clean MP3 for Chromecast stability.
  String castAudiobookUrl(String itemId) {
    final s = _session!;
    return Uri.parse('${s.serverUrl}/Audio/$itemId/stream.mp3')
        .replace(
          queryParameters: {
            'api_key': s.accessToken,
            'audioCodec': 'mp3',
            'audioBitrate': '128000',
          },
        )
        .toString();
  }

  /// Transcodes music to clean 320 kbps MP3 for Chromecast compatibility,
  /// matching the audio/mpeg content type sent by CastBridge.
  String castMusicUrl(String itemId) {
    final s = _session!;
    return Uri.parse('${s.serverUrl}/Audio/$itemId/stream.mp3')
        .replace(
          queryParameters: {
            'api_key': s.accessToken,
            'audioCodec': 'mp3',
            'audioBitrate': '320000',
          },
        )
        .toString();
  }

  Map<String, String> get streamHeaders {
    final s = _session;
    if (s == null) return const {};
    return {
      'Authorization': _authHeader(token: s.accessToken, deviceId: s.deviceId),
    };
  }

  String? artworkUrl(String? itemId, {String? tag, int maxWidth = 360}) {
    final s = _session;
    if (s == null || itemId == null || itemId.isEmpty) return null;
    final tagPart = tag != null ? '&tag=$tag' : '';
    return '${s.serverUrl}/Items/$itemId/Images/Primary?fillWidth=$maxWidth&quality=85$tagPart&profile=$_artScope';
  }

  String? userAvatarUrl(String userId) {
    final s = _session;
    if (s == null || s.serverUrl.isEmpty || userId.isEmpty) return null;
    return '${s.serverUrl}/Users/$userId/Images/Primary?quality=90&maxWidth=160';
  }
}

class JellyfinClient extends _JellyfinClientCore
    with
        _JellyfinParsersMixin,
        _JellyfinCatalogMixin,
        _JellyfinLibraryMixin,
        _JellyfinPlaybackMixin {
  JellyfinClient({
    super.dio,
    super.deviceName,
    super.appVersion,
    super.onUnauthorized,
  });

  static String _sanitizeHeaderValue(String value) => value
      .replaceAll('"', '')
      .replaceAll('\r', '')
      .replaceAll('\n', '')
      .trim();

  static String buildAuthHeader({
    String? token,
    required String deviceId,
    String deviceName = 'Android',
    String appVersion = '1.0.0',
  }) {
    final safeDevice = _sanitizeHeaderValue(deviceName).isEmpty
        ? 'Janthina'
        : _sanitizeHeaderValue(deviceName);
    final safeVersion = _sanitizeHeaderValue(appVersion).isEmpty
        ? '1.0.0'
        : _sanitizeHeaderValue(appVersion);
    final safeDeviceId = _sanitizeHeaderValue(deviceId);
    final base =
        'MediaBrowser Client="Janthina", Device="$safeDevice", DeviceId="$safeDeviceId", Version="$safeVersion"';
    if (token != null && token.isNotEmpty) {
      return '$base, Token="$token"';
    }
    return base;
  }

  /// Rewrites a cached Jellyfin `/Items/` image URL to [currentServerUrl] when
  /// the server origin changes, leaving external (Deezer/iTunes/RSS) URLs untouched.
  static String? rewriteServerOrigin(String? url, String? currentServerUrl) {
    if (url == null || url.isEmpty) return url;
    if (currentServerUrl == null || currentServerUrl.isEmpty) return url;
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        !uri.path.contains('/Items/')) {
      return url;
    }
    final cleanOrigin = currentServerUrl.replaceAll(RegExp(r'/+$'), '');
    final targetBase = Uri.tryParse(cleanOrigin);
    if (targetBase == null || !targetBase.hasScheme) return url;
    final pathAndQuery = uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path;
    return '$cleanOrigin$pathAndQuery';
  }

  static List<AlbumItem> resolveAudiobooksFromItems({
    required List<Map<String, dynamic>> audioBooks,
    required List<Map<String, dynamic>> folders,
    required String? libraryId,
    required String? Function(String id, {String? tag}) artworkUrlBuilder,
  }) => _resolveAudiobooksFromItemsImpl(
    audioBooks: audioBooks,
    folders: folders,
    libraryId: libraryId,
    artworkUrlBuilder: artworkUrlBuilder,
  );

  static AudiobookDetails parseAudiobookDetails({
    required AlbumItem book,
    required Map<String, dynamic> item,
    required List<AudioTrack> tracks,
  }) => _parseAudiobookDetailsImpl(book: book, item: item, tracks: tracks);
}
