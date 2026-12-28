part of 'jellyfin_client.dart';

mixin _JellyfinPlaybackMixin on _JellyfinClientCore, _JellyfinParsersMixin {
  Future<bool> isQuickConnectEnabled(String serverUrl) async {
    try {
      final res = await _dio.get<dynamic>('$serverUrl/QuickConnect/Enabled');
      return res.data == true || res.data?.toString().toLowerCase() == 'true';
    } catch (e) {
      AppLogger.instance.log(
        'isQuickConnectEnabled probe failed: $e',
        level: 'D',
      );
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
    } catch (e) {
      AppLogger.instance.log('Jellyfin getLyrics failed: $e', level: 'D');
      return null;
    }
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
      return items.whereType<Map<String, dynamic>>().map(_parseTrack).toList();
    } catch (e) {
      AppLogger.instance.log('getTracksByIds failed: $e', level: 'W');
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
      final firstSource = sources.whereType<Map<String, dynamic>>().firstOrNull;
      final streams =
          (firstSource?['MediaStreams'] as List<dynamic>?) ?? const [];
      final audioStream = streams.whereType<Map<String, dynamic>>().firstWhere(
        (st) => st['Type'] == 'Audio',
        orElse: () => const <String, dynamic>{},
      );
      final userData = data['UserData'] as Map<String, dynamic>?;
      final genres =
          (data['Genres'] as List<dynamic>?)?.whereType<String>().toList() ??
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
    } catch (e) {
      AppLogger.instance.log('getTrackFileDetails failed: $e', level: 'W');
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
          'PlayMethod': _streamingQuality == StreamingQuality.original
              ? 'DirectPlay'
              : 'Transcode',
          'PlaySessionId': ?_playSessionIds[itemId],
        },
        options: _authedOptions(),
      );
    } catch (e) {
      AppLogger.instance.log('reportPlaybackStart failed: $e', level: 'D');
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
          'PlayMethod': _streamingQuality == StreamingQuality.original
              ? 'DirectPlay'
              : 'Transcode',
          'PlaySessionId': ?_playSessionIds[itemId],
        },
        options: _authedOptions(),
      );
      final override = _sessionFavoriteOverrides.remove(itemId);
      if (override != null) {
        final primaryUrl = '${s.serverUrl}/UserFavoriteItems/$itemId';
        if (override) {
          await _dio.post<dynamic>(
            primaryUrl,
            queryParameters: {'userId': s.userId},
            options: _authedOptions(),
          );
        } else {
          await _dio.delete<dynamic>(
            primaryUrl,
            queryParameters: {'userId': s.userId},
            options: _authedOptions(),
          );
        }
      }
    } catch (e) {
      AppLogger.instance.log('reportPlaybackStopped failed: $e', level: 'D');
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
          'PlayMethod': _streamingQuality == StreamingQuality.original
              ? 'DirectPlay'
              : 'Transcode',
          'PlaySessionId': ?_playSessionIds[itemId],
        },
        options: _authedOptions(),
      );
      final override = _sessionFavoriteOverrides[itemId];
      if (override != null) {
        final primaryUrl = '${s.serverUrl}/UserFavoriteItems/$itemId';
        if (override) {
          await _dio.post<dynamic>(
            primaryUrl,
            queryParameters: {'userId': s.userId},
            options: _authedOptions(),
          );
        } else {
          await _dio.delete<dynamic>(
            primaryUrl,
            queryParameters: {'userId': s.userId},
            options: _authedOptions(),
          );
        }
      }
    } catch (e) {
      AppLogger.instance.log('reportProgress failed: $e', level: 'D');
    }
  }
}
