import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../lyrics/lyrics_service.dart';
import '../storage/account_scope.dart';
import '../models/app_settings.dart';
import '../models/media_models.dart';

enum ApiErrorKind { unauthorized, offline, timeout, server, unknown }

class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.statusCode});
  final ApiErrorKind kind;
  final String message;
  final int? statusCode;

  @override
  String toString() => 'ApiException($kind, status=$statusCode): $message';
}

class JellyfinClient {
  JellyfinClient({
    Dio? dio,
    this.deviceName = 'Android',
    this.appVersion = '1.0.0',
    this.onUnauthorized,
  }) : _dio = dio ??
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
          final isCoreJellyfin = s != null &&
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
            } catch (_) {
              // Network/transient error: don't log the user out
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

  String? _artScope;
  String? _musicLibraryId;
  String? _audiobookLibraryId;

  JellyfinSession? get session => _session;
  bool get isAuthenticated => _session != null;
  Dio get dio => _dio;
  String? get baseUrl => _session?.serverUrl;
  Options authedOptions() => _authedOptions();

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

  static String _sanitizeHeaderValue(String value) =>
      value.replaceAll('"', '').replaceAll('\r', '').replaceAll('\n', '').trim();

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

  String _authHeader({String? token, required String deviceId}) =>
      buildAuthHeader(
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
        'Authorization': _authHeader(token: s.accessToken, deviceId: s.deviceId),
      },
    );
  }

  /// Resolves a user-entered server address without requiring http:// or https://.
  /// Tries HTTPS first, then falls back to HTTP.
  Future<({String serverUrl, String serverName})> resolveServer(String rawUrl) async {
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
    } catch (_) {
      return [];
    }
  }

  Future<bool> isQuickConnectEnabled(String serverUrl) async {
    try {
      final res = await _dio.get<dynamic>('$serverUrl/QuickConnect/Enabled');
      return res.data == true || res.data?.toString().toLowerCase() == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<QuickConnectSession> initiateQuickConnect({
    required String serverUrl,
    required String deviceId,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '$serverUrl/QuickConnect/Initiate',
      options: Options(
        headers: {'Authorization': _authHeader(deviceId: deviceId)},
      ),
    );
    final data = res.data!;
    return QuickConnectSession(
      code: data['Code'].toString(),
      secret: data['Secret'] as String,
    );
  }

  Future<bool> checkQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
  }) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '$serverUrl/QuickConnect/Connect',
      queryParameters: {'secret': secret},
      options: Options(
        headers: {'Authorization': _authHeader(deviceId: deviceId)},
      ),
    );
    return (res.data?['Authenticated'] as bool?) ?? false;
  }

  Future<JellyfinSession> authenticateWithQuickConnect({
    required String serverUrl,
    required String secret,
    required String deviceId,
    String? serverName,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      '$serverUrl/Users/AuthenticateWithQuickConnect',
      data: {'Secret': secret},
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
    final session = JellyfinSession(
      serverUrl: serverUrl,
      accessToken: accessToken,
      userId: user['Id'] as String,
      username: (user['Name'] as String?) ?? 'User',
      deviceId: deviceId,
      serverName: serverName,
    );
    return session;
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
    } catch (_) {
      if (strict) rethrow;
      // Fall back to unfiltered queries if views call fails
    }
  }

  String streamUrl(
    String itemId, {
    StreamingQuality? quality,
    bool includeApiKey = false,
  }) {
    final s = _session!;
    final q = quality ?? _streamingQuality;
    return Uri.parse('${s.serverUrl}/Audio/$itemId/universal')
        .replace(
          queryParameters: {
            'UserId': s.userId,
            'DeviceId': s.deviceId,
            'MaxStreamingBitrate': '${q.maxBitrate}',
            'Container': 'opus,webm|opus,mp3,aac,m4a|aac,m4b|aac,flac,webma,webm|webma,wav,ogg',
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

  static Duration _ticksToDuration(dynamic ticks) {
    if (ticks is int) {
      return Duration(microseconds: ticks ~/ 10);
    }
    return Duration.zero;
  }

  static String _extractAuthorName(
    Map<String, dynamic> item, {
    String? fallback,
    String defaultLabel = 'Unknown Artist',
  }) {
    final albumArtist = (item['AlbumArtist'] as String?)?.trim();
    if (albumArtist != null && albumArtist.isNotEmpty) return albumArtist;

    final albumArtists = item['AlbumArtists'] as List<dynamic>?;
    if (albumArtists != null && albumArtists.isNotEmpty) {
      final first = albumArtists.first;
      if (first is Map<String, dynamic>) {
        final name = (first['Name'] as String?)?.trim();
        if (name != null && name.isNotEmpty) return name;
      }
    }

    final artistItems = item['ArtistItems'] as List<dynamic>?;
    if (artistItems != null && artistItems.isNotEmpty) {
      final first = artistItems.first;
      if (first is Map<String, dynamic>) {
        final name = (first['Name'] as String?)?.trim();
        if (name != null && name.isNotEmpty) return name;
      }
    }

    final artists = item['Artists'] as List<dynamic>?;
    if (artists != null) {
      for (final a in artists) {
        final name = a.toString().trim();
        if (name.isNotEmpty) return name;
      }
    }

    final people = item['People'] as List<dynamic>?;
    if (people != null) {
      for (final raw in people) {
        if (raw is! Map<String, dynamic>) continue;
        final type = (raw['Type'] as String?)?.toLowerCase() ?? '';
        final role = (raw['Role'] as String?)?.toLowerCase() ?? '';
        if (type == 'author' || role == 'author') {
          final name = (raw['Name'] as String?)?.trim();
          if (name != null && name.isNotEmpty) return name;
        }
      }
    }

    final fb = fallback?.trim();
    if (fb != null && fb.isNotEmpty) return fb;

    return defaultLabel;
  }

  AudioTrack _parseTrack(
    Map<String, dynamic> item, {
    MediaKind kind = MediaKind.music,
  }) {
    final id = item['Id'] as String;
    final albumId = item['AlbumId'] as String?;
    final imageTags = item['ImageTags'] as Map<String, dynamic>?;
    final primaryTag = imageTags?['Primary'] as String?;
    final albumPrimaryTag = item['AlbumPrimaryImageTag'] as String?;

    final artId = primaryTag != null ? id : (albumId ?? id);
    final artTag = primaryTag ?? albumPrimaryTag;

    final artists = (item['Artists'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList() ??
        [];
    final artistItems = item['ArtistItems'] as List<dynamic>?;
    final firstArtistId = artistItems != null && artistItems.isNotEmpty
        ? (artistItems.first as Map<String, dynamic>)['Id'] as String?
        : null;

    final userData = item['UserData'] as Map<String, dynamic>?;
    final resumeTicks = userData?['PlaybackPositionTicks'];
    final isFav = (userData?['IsFavorite'] as bool?) ?? false;

    final itemType = (item['Type'] as String?)?.toLowerCase();
    final resolvedKind =
        itemType == 'audiobook' ? MediaKind.audiobook : kind;

    return AudioTrack(
      id: id,
      title: (item['Name'] as String?) ?? 'Unknown Title',
      artist: artists.isNotEmpty
          ? artists.join(', ')
          : _extractAuthorName(
              item,
              defaultLabel: resolvedKind == MediaKind.audiobook
                  ? 'Unknown Author'
                  : 'Unknown Artist',
            ),
      album: item['Album'] as String?,
      albumId: albumId,
      artistId: firstArtistId,
      artworkUrl: artworkUrl(artId, tag: artTag),
      duration: _ticksToDuration(item['RunTimeTicks']),
      resumePosition: _ticksToDuration(resumeTicks),
      kind: resolvedKind,
      isFavorite: isFav,
      trackNumber: item['IndexNumber'] as int?,
      normalizationGain: (item['NormalizationGain'] as num?)?.toDouble(),
    );
  }

  AlbumItem _parseAlbum(
    Map<String, dynamic> item, {
    MediaKind kind = MediaKind.music,
    String? fallbackArtist,
  }) {
    final id = item['Id'] as String;
    final imageTags = item['ImageTags'] as Map<String, dynamic>?;
    final primaryTag = imageTags?['Primary'] as String?;
    final artists = (item['AlbumArtists'] as List<dynamic>?);
    final firstArtist = artists != null && artists.isNotEmpty
        ? artists.first as Map<String, dynamic>
        : null;
    final artistItems = (item['ArtistItems'] as List<dynamic>?);
    final firstArtistItem = artistItems != null && artistItems.isNotEmpty
        ? artistItems.first as Map<String, dynamic>
        : null;
    final userData = item['UserData'] as Map<String, dynamic>?;

    return AlbumItem(
      id: id,
      title: (item['Name'] as String?) ?? 'Unknown Album',
      artist: _extractAuthorName(
        item,
        fallback: fallbackArtist,
        defaultLabel:
            kind == MediaKind.audiobook ? 'Unknown Author' : 'Unknown Artist',
      ),
      artistId:
          (firstArtist?['Id'] as String?) ?? (firstArtistItem?['Id'] as String?),
      artworkUrl: artworkUrl(id, tag: primaryTag),
      year: item['ProductionYear'] as int?,
      kind: kind,
      trackCount: item['ChildCount'] as int?,
      duration: _ticksToDuration(item['RunTimeTicks']),
      resumePosition: _ticksToDuration(userData?['PlaybackPositionTicks']),
    );
  }

  static List<AlbumItem> resolveAudiobooksFromItems({
    required List<Map<String, dynamic>> audioBooks,
    required List<Map<String, dynamic>> folders,
    required String? libraryId,
    required String? Function(String id, {String? tag}) artworkUrlBuilder,
  }) {
    final folderById = <String, Map<String, dynamic>>{
      for (final f in folders)
        if (f['Id'] is String) f['Id'] as String: f,
    };

    String? topLevelFolderName(String? parentId) {
      var cur = parentId;
      String? lastKnownName;
      final visited = <String>{};
      while (cur != null && cur != libraryId && !visited.contains(cur)) {
        visited.add(cur);
        final folder = folderById[cur];
        if (folder == null) break;
        lastKnownName = (folder['Name'] as String?)?.trim();
        cur = folder['ParentId'] as String?;
      }
      return (lastKnownName != null && lastKnownName.isNotEmpty)
          ? lastKnownName
          : null;
    }

    AlbumItem buildSingleBook(
      Map<String, dynamic> item, {
      String? fallbackArtist,
    }) {
      final id = item['Id'] as String;
      final imageTags = item['ImageTags'] as Map<String, dynamic>?;
      final primaryTag = imageTags?['Primary'] as String?;
      final albumArtists = item['AlbumArtists'] as List<dynamic>?;
      final firstAlbumArtist = albumArtists != null && albumArtists.isNotEmpty
          ? albumArtists.first as Map<String, dynamic>
          : null;
      final artistItems = item['ArtistItems'] as List<dynamic>?;
      final firstArtistItem = artistItems != null && artistItems.isNotEmpty
          ? artistItems.first as Map<String, dynamic>
          : null;
      final userData = item['UserData'] as Map<String, dynamic>?;

      return AlbumItem(
        id: id,
        title: (item['Name'] as String?) ?? 'Unknown Book',
        artist: _extractAuthorName(
          item,
          fallback: fallbackArtist,
          defaultLabel: 'Unknown Author',
        ),
        artistId: (firstAlbumArtist?['Id'] as String?) ??
            (firstArtistItem?['Id'] as String?),
        artworkUrl: artworkUrlBuilder(id, tag: primaryTag),
        year: item['ProductionYear'] as int?,
        kind: MediaKind.audiobook,
        trackCount: item['ChildCount'] as int? ?? 1,
        duration: _ticksToDuration(item['RunTimeTicks']),
        resumePosition: _ticksToDuration(userData?['PlaybackPositionTicks']),
      );
    }

    final grouped = <String?, List<Map<String, dynamic>>>{};
    for (final item in audioBooks) {
      final parentId = item['ParentId'] as String?;
      grouped.putIfAbsent(parentId, () => []).add(item);
    }

    final books = <AlbumItem>[];
    for (final entry in grouped.entries) {
      final parentId = entry.key;
      final items = entry.value;
      final folder = parentId != null ? folderById[parentId] : null;
      final folderParentId = folder?['ParentId'] as String?;
      final isSubfolderOfAuthor = folder != null &&
          folderParentId != libraryId &&
          folderById.containsKey(folderParentId);

      final allM4b = items.every(
        (e) => ((e['Path'] as String?) ?? '').toLowerCase().endsWith('.m4b'),
      );
      final distinctAlbums = items
          .map((e) => ((e['Album'] as String?) ?? '').trim())
          .where((a) => a.isNotEmpty)
          .toSet();

      if (folder != null &&
          items.length > 1 &&
          !allM4b &&
          (isSubfolderOfAuthor || distinctAlbums.length == 1)) {
        final folderId = folder['Id'] as String;
        final folderTags = folder['ImageTags'] as Map<String, dynamic>?;
        final folderPrimary = folderTags?['Primary'] as String?;
        final firstItem = items.first;
        final firstTags = firstItem['ImageTags'] as Map<String, dynamic>?;
        final firstPrimary = firstTags?['Primary'] as String?;
        final authorFallback = topLevelFolderName(parentId);
        final author = _extractAuthorName(
          firstItem,
          fallback: authorFallback,
          defaultLabel: 'Unknown Author',
        );
        final totalDuration = items.fold<Duration>(
          Duration.zero,
          (sum, e) => sum + _ticksToDuration(e['RunTimeTicks']),
        );

        books.add(
          AlbumItem(
            id: folderId,
            title: (folder['Name'] as String?) ?? 'Unknown Book',
            artist: author,
            artworkUrl: folderPrimary != null
                ? artworkUrlBuilder(folderId, tag: folderPrimary)
                : artworkUrlBuilder(
                    firstItem['Id'] as String,
                    tag: firstPrimary,
                  ),
            year: firstItem['ProductionYear'] as int?,
            kind: MediaKind.audiobook,
            trackCount: items.length,
            duration: totalDuration,
          ),
        );
      } else {
        final authorFallback = topLevelFolderName(parentId);
        for (final item in items) {
          books.add(buildSingleBook(item, fallbackArtist: authorFallback));
        }
      }
    }

    books.sort(
      (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    );
    return books;
  }

  Future<HomeFeedData> getHomeData() async {
    final s = _session;
    if (s == null) return HomeFeedData.empty;
    await _ensureLibraryIds();

    final results = await Future.wait([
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
    ]);

    return HomeFeedData(
      quickPicks: results[0] as List<AudioTrack>,
      latestAlbums: results[1] as List<AlbumItem>,
      continueListening: results[2] as List<AudioTrack>,
      audiobooks: results[3] as List<AlbumItem>,
      favorites: results[4] as List<AudioTrack>,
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
      return items
          .map((e) => _parseTrack(
                e as Map<String, dynamic>,
                kind: (e['Type'] == 'AudioBook')
                    ? MediaKind.audiobook
                    : MediaKind.music,
              ))
          .toList();
    } catch (_) {
      return [];
    }
  }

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
    return items
        .map((e) => _parseTrack(e as Map<String, dynamic>))
        .toList();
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

  ArtistItem _parseArtist(Map<String, dynamic> item) {
    final id = item['Id'] as String;
    final imageTags = item['ImageTags'] as Map<String, dynamic>?;
    return ArtistItem(
      id: id,
      name: (item['Name'] as String?) ?? 'Unknown Artist',
      artworkUrl: artworkUrl(id, tag: imageTags?['Primary'] as String?),
      albumCount: item['AlbumCount'] as int?,
    );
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

  PlaylistItem _parsePlaylist(Map<String, dynamic> item) {
    final id = item['Id'] as String;
    final imageTags = item['ImageTags'] as Map<String, dynamic>?;
    return PlaylistItem(
      id: id,
      name: (item['Name'] as String?) ?? 'Playlist',
      artworkUrl: artworkUrl(id, tag: imageTags?['Primary'] as String?),
      trackCount: item['ChildCount'] as int?,
      duration: _ticksToDuration(item['RunTimeTicks']),
    );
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
      final rows = (data['Items'] as List<dynamic>).cast<Map<String, dynamic>>();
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

  Stream<List<ArtistItem>> catalogArtists() =>
      _catalogPages('AlbumArtist', parentId: _musicLibraryId)
          .map((page) => page.map(_parseArtist).toList());

  Stream<List<PlaylistItem>> catalogPlaylists() => _catalogPages(
    'Playlist',
    fields: 'PrimaryImageAspectRatio,ChildCount',
  ).map((page) => page.map(_parsePlaylist).toList());

  Stream<List<AudioTrack>> catalogSongs() =>
      _catalogPages('Audio', parentId: _musicLibraryId)
          .map((page) => page.map(_parseTrack).toList());

  Stream<List<AlbumItem>> catalogAudiobooks() async* {
    final library = _audiobookLibraryId;
    final albumIds = <String>{};
    const fields = 'PrimaryImageAspectRatio,ChildCount,UserData,People';
    await for (final page in _catalogPages(
      library == null ? 'AudioBook' : 'MusicAlbum',
      parentId: library,
      fields: fields,
    )) {
      if (page.isEmpty) continue;
      final albums = page.map((e) => _parseAlbum(e, kind: MediaKind.audiobook)).toList();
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
    yield resolveAudiobooksFromItems(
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
              .map((e) => _parseAlbum(
                    e as Map<String, dynamic>,
                    kind: MediaKind.audiobook,
                  ))
              .toList();
        }

        final results = await Future.wait([
          _dio.get<Map<String, dynamic>>(
            '${s.serverUrl}/Users/${s.userId}/Items',
            queryParameters: {
              'IncludeItemTypes': 'AudioBook',
              'Recursive': true,
              'SortBy': 'SortName',
              'Limit': 500,
              'Fields':
                  'PrimaryImageAspectRatio,ChildCount,UserData,People,ParentId,Path',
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
        ]);

        final rawBooks = ((results[0].data?['Items'] as List<dynamic>?) ?? [])
            .cast<Map<String, dynamic>>();
        final rawFolders = ((results[1].data?['Items'] as List<dynamic>?) ?? [])
            .cast<Map<String, dynamic>>();

        return resolveAudiobooksFromItems(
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
          .map((e) => _parseAlbum(
                e as Map<String, dynamic>,
                kind: MediaKind.audiobook,
              ))
          .toList();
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

  static AudiobookDetails parseAudiobookDetails({
    required AlbumItem book,
    required Map<String, dynamic> item,
    required List<AudioTrack> tracks,
  }) {
    final rawOverview = (item['Overview'] as String?) ?? '';
    final overview = rawOverview
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final narrators = <String>[];
    final people = item['People'] as List<dynamic>?;
    if (people != null) {
      for (final raw in people) {
        if (raw is! Map<String, dynamic>) continue;
        final type = (raw['Type'] as String?)?.toLowerCase() ?? '';
        final role = (raw['Role'] as String?)?.toLowerCase() ?? '';
        if (type == 'narrator' ||
            type == 'actor' ||
            type == 'voice' ||
            role.contains('narrator') ||
            role.contains('reader')) {
          final name = (raw['Name'] as String?)?.trim();
          if (name != null && name.isNotEmpty && !narrators.contains(name)) {
            narrators.add(name);
          }
        }
      }
    }

    final studios = (item['Studios'] as List<dynamic>?)
            ?.whereType<Map<String, dynamic>>()
            .map((e) => (e['Name'] as String?)?.trim() ?? '')
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];
    final publisher = studios.isNotEmpty ? studios.join(', ') : null;

    final genres = (item['Genres'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];
    final tags = (item['Tags'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];

    String? language;
    var sizeBytes = 0;
    final mediaSources = item['MediaSources'] as List<dynamic>?;
    if (mediaSources != null && mediaSources.isNotEmpty) {
      final firstSource = mediaSources.first;
      if (firstSource is Map<String, dynamic>) {
        sizeBytes = (firstSource['Size'] as num?)?.toInt() ?? 0;
        final streams = firstSource['MediaStreams'] as List<dynamic>?;
        if (streams != null) {
          for (final rawStream in streams) {
            if (rawStream is! Map<String, dynamic>) continue;
            if ((rawStream['Type'] as String?)?.toLowerCase() == 'audio') {
              final lang = (rawStream['DisplayLanguage'] as String?)?.trim() ??
                  (rawStream['Language'] as String?)?.trim();
              if (lang != null && lang.isNotEmpty) {
                language = lang;
                break;
              }
            }
          }
        }
      }
    }

    final itemDuration = _ticksToDuration(item['RunTimeTicks']);
    final tracksDuration = tracks.fold<Duration>(
      Duration.zero,
      (sum, t) => sum + t.duration,
    );
    final totalDuration = itemDuration > Duration.zero
        ? itemDuration
        : (tracksDuration > Duration.zero ? tracksDuration : book.duration);

    final userData = item['UserData'] as Map<String, dynamic>?;
    final itemResume = _ticksToDuration(userData?['PlaybackPositionTicks']);
    final resumePosition =
        itemResume > Duration.zero ? itemResume : book.resumePosition;

    final chapters = <AudiobookChapter>[];
    final rawChapters = item['Chapters'] as List<dynamic>?;
    if (rawChapters != null && rawChapters.isNotEmpty) {
      final parsed = <({String title, Duration start})>[];
      for (var i = 0; i < rawChapters.length; i++) {
        final raw = rawChapters[i];
        if (raw is! Map<String, dynamic>) continue;
        final title = ((raw['Name'] as String?)?.trim().isNotEmpty ?? false)
            ? (raw['Name'] as String).trim()
            : 'Chapter ${i + 1}';
        final start = _ticksToDuration(raw['StartPositionTicks']);
        parsed.add((title: title, start: start));
      }
      for (var i = 0; i < parsed.length; i++) {
        final cur = parsed[i];
        final nextStart =
            (i + 1 < parsed.length) ? parsed[i + 1].start : totalDuration;
        final dur = nextStart > cur.start ? nextStart - cur.start : null;
        chapters.add(
          AudiobookChapter(
            title: cur.title,
            start: cur.start,
            duration: dur,
          ),
        );
      }
    } else if (tracks.length > 1) {
      for (var i = 0; i < tracks.length; i++) {
        final t = tracks[i];
        chapters.add(
          AudiobookChapter(
            title: t.title,
            start: Duration.zero,
            duration: t.duration > Duration.zero ? t.duration : null,
            trackIndex: i,
          ),
        );
      }
    }

    final resolvedBook = AlbumItem(
      id: book.id,
      title: (item['Name'] as String?)?.trim().isNotEmpty == true
          ? (item['Name'] as String).trim()
          : book.title,
      artist: _extractAuthorName(
        item,
        fallback: book.artist,
        defaultLabel: 'Unknown Author',
      ),
      artistId: book.artistId,
      artworkUrl: book.artworkUrl,
      year: (item['ProductionYear'] as int?) ?? book.year,
      kind: MediaKind.audiobook,
      trackCount: tracks.isNotEmpty ? tracks.length : book.trackCount,
      duration: totalDuration,
      resumePosition: resumePosition,
    );

    return AudiobookDetails(
      book: resolvedBook,
      tracks: tracks,
      overview: overview.isNotEmpty ? overview : null,
      narrators: narrators,
      publisher: publisher,
      genres: genres,
      tags: tags,
      language: language,
      sizeBytes: sizeBytes,
      chapters: chapters,
      resumePosition: resumePosition,
      totalDuration: totalDuration,
    );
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
          .map((e) => _parseTrack(
                e as Map<String, dynamic>,
                kind: MediaKind.audiobook,
              ))
          .toList();
    }

    return parseAudiobookDetails(book: book, item: item, tracks: tracks);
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
          })>> getPlaylistEntries(
    String playlistId,
  ) async {
    final s = _session;
    if (s == null) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      '${s.serverUrl}/Playlists/$playlistId/Items',
      queryParameters: {
        'UserId': s.userId,
        'Fields':
            'PrimaryImageAspectRatio,UserData,DateCreated,PremiereDate,ProductionYear',
      },
      options: _authedOptions(),
    );
    final items = (res.data?['Items'] as List<dynamic>?) ?? [];
    return items.map((e) {
      final map = e as Map<String, dynamic>;
      final entryId =
          (map['PlaylistItemId'] as String?) ?? (map['Id'] as String);
      final dateAdded = DateTime.tryParse((map['DateCreated'] as String?) ?? '');
      final premiere =
          DateTime.tryParse((map['PremiereDate'] as String?) ?? '');
      final prodYear = map['ProductionYear'];
      final releaseDate = premiere ??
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
    } catch (_) {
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

  Future<void> toggleFavorite(String itemId, bool makeFavorite) async {
    final s = _session;
    if (s == null) return;
    final url = '${s.serverUrl}/Users/${s.userId}/FavoriteItems/$itemId';
    if (makeFavorite) {
      await _dio.post<void>(url, options: _authedOptions());
    } else {
      await _dio.delete<void>(url, options: _authedOptions());
    }
  }

  Future<LyricsResult?> getLyrics(String itemId) async {
    final s = _session;
    if (s == null) return null;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Audio/$itemId/Lyrics',
        options: _authedOptions(),
      );
      final rawLines = (res.data?['Lyrics'] as List<dynamic>?) ?? [];
      if (rawLines.isEmpty) return null;
      var hasTimestamps = false;
      final lines = <LyricLine>[];
      for (final raw in rawLines) {
        final m = raw as Map<String, dynamic>;
        final text = (m['Text'] as String?)?.trim() ?? '';
        if (text.isEmpty) continue;
        final startTicks = m['Start'] as int?;
        if (startTicks != null) hasTimestamps = true;
        lines.add(
          LyricLine(
            text: text,
            start: startTicks != null
                ? Duration(microseconds: startTicks ~/ 10)
                : null,
          ),
        );
      }
      if (lines.isEmpty) return null;
      return LyricsResult(
        lines: lines,
        isSynced: hasTimestamps,
        source: 'Jellyfin',
      );
    } catch (_) {
      return null;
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
      queryParameters: {
        'ids': itemIds.join(','),
        'userId': s.userId,
      },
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
      queryParameters: {
        'EntryIds': entryIds.join(','),
      },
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
    } catch (_) {}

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
      if (id != null && id.isNotEmpty && primary != null && primary.isNotEmpty) {
        return artworkUrl(id, tag: primary);
      }
    } catch (_) {}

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
    } catch (_) {}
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

  Future<List<AudioTrack>> getTracksByIds(List<String> ids) async {
    final s = _session;
    if (s == null || ids.isEmpty) return const [];
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items',
        queryParameters: {
          'Ids': ids.join(','),
          'Fields': 'PrimaryImageAspectRatio,UserData',
        },
        options: _authedOptions(),
      );
      final items = (res.data?['Items'] as List<dynamic>?) ?? const [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(_parseTrack)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<TrackFileDetails?> getTrackFileDetails(String itemId) async {
    final s = _session;
    if (s == null || itemId.isEmpty) return null;
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '${s.serverUrl}/Users/${s.userId}/Items/$itemId',
        options: _authedOptions(),
      );
      final data = res.data;
      if (data == null) return null;
      final sources = (data['MediaSources'] as List<dynamic>?) ?? const [];
      final firstSource =
          sources.whereType<Map<String, dynamic>>().firstOrNull;
      final streams =
          (firstSource?['MediaStreams'] as List<dynamic>?) ?? const [];
      final audioStream = streams
          .whereType<Map<String, dynamic>>()
          .firstWhere(
            (st) => st['Type'] == 'Audio',
            orElse: () => const <String, dynamic>{},
          );
      final userData = data['UserData'] as Map<String, dynamic>?;
      final genres = (data['Genres'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          const [];
      final rawBitrate =
          (audioStream['BitRate'] ?? firstSource?['Bitrate']) as num?;
      return TrackFileDetails(
        container: firstSource?['Container'] as String?,
        codec: audioStream['Codec'] as String?,
        bitrateKbps: rawBitrate != null ? (rawBitrate / 1000).round() : null,
        sampleRateHz: (audioStream['SampleRate'] as num?)?.toInt(),
        bitDepth: (audioStream['BitDepth'] as num?)?.toInt(),
        channels: (audioStream['Channels'] as num?)?.toInt(),
        fileSizeBytes: (firstSource?['Size'] as num?)?.toInt(),
        filePath: (firstSource?['Path'] ?? data['Path']) as String?,
        year: (data['ProductionYear'] as num?)?.toInt(),
        genres: genres,
        trackNumber: (data['IndexNumber'] as num?)?.toInt(),
        discNumber: (data['ParentIndexNumber'] as num?)?.toInt(),
        playCount: (userData?['PlayCount'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> reportPlaybackStart({
    required String itemId,
    required Duration position,
  }) async {
    final s = _session;
    if (s == null) return;
    try {
      await _dio.post<void>(
        '${s.serverUrl}/Sessions/Playing',
        data: {
          'ItemId': itemId,
          'PositionTicks': position.inMicroseconds * 10,
          'IsPaused': false,
          'PlayMethod': 'DirectStream',
        },
        options: _authedOptions(),
      );
    } catch (_) {
      // Non-fatal
    }
  }

  Future<void> reportPlaybackStopped({
    required String itemId,
    required Duration position,
  }) async {
    final s = _session;
    if (s == null) return;
    try {
      await _dio.post<void>(
        '${s.serverUrl}/Sessions/Playing/Stopped',
        data: {
          'ItemId': itemId,
          'PositionTicks': position.inMicroseconds * 10,
          'PlayMethod': 'DirectStream',
        },
        options: _authedOptions(),
      );
    } catch (_) {
      // Non-fatal
    }
  }

  Future<void> reportProgress({
    required String itemId,
    required Duration position,
    required bool isPaused,
  }) async {
    final s = _session;
    if (s == null) return;
    try {
      await _dio.post<void>(
        '${s.serverUrl}/Sessions/Playing/Progress',
        data: {
          'ItemId': itemId,
          'PositionTicks': position.inMicroseconds * 10,
          'IsPaused': isPaused,
          'PlayMethod': 'DirectStream',
        },
        options: _authedOptions(),
      );
    } catch (_) {
      // Non-fatal
    }
  }
}
