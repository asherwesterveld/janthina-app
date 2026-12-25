part of 'jellyfin_client.dart';

Duration _ticksToDuration(dynamic ticks) {
  if (ticks is int) {
    return Duration(microseconds: ticks ~/ 10);
  }
  return Duration.zero;
}

String _extractAuthorName(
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

List<AlbumItem> _resolveAudiobooksFromItemsImpl({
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
      artistId:
          (firstAlbumArtist?['Id'] as String?) ??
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
    final isSubfolderOfAuthor =
        folder != null &&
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
              : artworkUrlBuilder(firstItem['Id'] as String, tag: firstPrimary),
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

  books.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return books;
}

AudiobookDetails _parseAudiobookDetailsImpl({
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

  final studios =
      (item['Studios'] as List<dynamic>?)
          ?.whereType<Map<String, dynamic>>()
          .map((e) => (e['Name'] as String?)?.trim() ?? '')
          .where((s) => s.isNotEmpty)
          .toList() ??
      [];
  final publisher = studios.isNotEmpty ? studios.join(', ') : null;

  final genres =
      (item['Genres'] as List<dynamic>?)
          ?.map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList() ??
      [];
  final tags =
      (item['Tags'] as List<dynamic>?)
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
            final lang =
                (rawStream['DisplayLanguage'] as String?)?.trim() ??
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
  final resumePosition = itemResume > Duration.zero
      ? itemResume
      : book.resumePosition;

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
      final nextStart = (i + 1 < parsed.length)
          ? parsed[i + 1].start
          : totalDuration;
      final dur = nextStart > cur.start ? nextStart - cur.start : null;
      chapters.add(
        AudiobookChapter(title: cur.title, start: cur.start, duration: dur),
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

mixin _JellyfinParsersMixin on _JellyfinClientCore {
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

    final artists =
        (item['Artists'] as List<dynamic>?)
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
    final resolvedKind = itemType == 'audiobook' ? MediaKind.audiobook : kind;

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
    final artists = item['AlbumArtists'] as List<dynamic>?;
    final firstArtist = artists != null && artists.isNotEmpty
        ? artists.first as Map<String, dynamic>
        : null;
    final artistItems = item['ArtistItems'] as List<dynamic>?;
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
        defaultLabel: kind == MediaKind.audiobook
            ? 'Unknown Author'
            : 'Unknown Artist',
      ),
      artistId:
          (firstArtist?['Id'] as String?) ??
          (firstArtistItem?['Id'] as String?),
      artworkUrl: artworkUrl(id, tag: primaryTag),
      year: item['ProductionYear'] as int?,
      kind: kind,
      trackCount: item['ChildCount'] as int?,
      duration: _ticksToDuration(item['RunTimeTicks']),
      resumePosition: _ticksToDuration(userData?['PlaybackPositionTicks']),
    );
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
}
