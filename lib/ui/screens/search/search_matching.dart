part of '../search_screen.dart';

double scoreSearchCandidate(String query, SearchMatchCandidate c) {
  final q = query.trim().toLowerCase();
  final p = c.primary.trim().toLowerCase();
  final s = c.secondary.trim().toLowerCase();
  if (q.isEmpty) return c.owned ? 30.0 : 0.0;

  double matchScore = 0.0;
  if (p == q) {
    matchScore = 100.0;
  } else if (p.startsWith(q)) {
    matchScore = 75.0;
  } else if (p.contains(' $q')) {
    matchScore = 55.0;
  } else {
    final substringScore = p.contains(q) ? 35.0 : 0.0;
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (tokens.length > 1) {
      final combined = '$p $s';
      final matched = tokens.where(combined.contains).length;
      final ratio = matched / tokens.length;
      final tokenScore = 50.0 * ratio + (matched == tokens.length ? 15.0 : 0.0);
      matchScore = math.max(substringScore, tokenScore);
    } else {
      matchScore = substringScore;
    }
  }

  if (matchScore == 0.0) {
    matchScore = s.contains(q) ? 20.0 : 5.0;
  }
  return matchScore + (c.owned ? 30.0 : 0.0);
}

List<SearchCategory> rankSearchCategories(
  String query,
  Map<SearchCategory, List<SearchMatchCandidate>> byCategory,
) {
  final scored = <(SearchCategory, double)>[];
  for (final cat in SearchCategory.values) {
    final list = byCategory[cat];
    if (list == null || list.isEmpty) continue;
    final scores = list.map((c) => scoreSearchCandidate(query, c)).toList()
      ..sort((a, b) => b.compareTo(a));
    final top = scores[0];
    final second = scores.length > 1 ? scores[1] : 0.0;
    final third = scores.length > 2 ? scores[2] : 0.0;
    scored.add((cat, top + 0.12 * second + 0.06 * third));
  }
  scored.sort((a, b) {
    final cmp = b.$2.compareTo(a.$2);
    if (cmp != 0) return cmp;
    return a.$1.index.compareTo(b.$1.index);
  });
  return [for (final entry in scored) entry.$1];
}

SearchResults _buildOfflineSearchResults(
  String query,
  SearchResults local,
  Iterable<DownloadedItem> downloadedItems,
  List<PodcastShow> subs,
) {
  final q = query.toLowerCase();
  final dlList = downloadedItems.toList();
  final dlIds = <String>{for (final d in dlList) d.trackId};

  bool matchesText(String? a, String? b, [String? c]) =>
      (a != null && a.toLowerCase().contains(q)) ||
      (b != null && b.toLowerCase().contains(q)) ||
      (c != null && c.toLowerCase().contains(q));

  final songs = <AudioTrack>[...local.songs.where((s) => dlIds.contains(s.id))];
  final seenSongIds = songs.map((s) => s.id).toSet();
  for (final d in dlList) {
    if (d.kind == MediaKind.music &&
        !seenSongIds.contains(d.trackId) &&
        matchesText(d.title, d.artist, d.album)) {
      seenSongIds.add(d.trackId);
      songs.add(d.toAudioTrack());
    }
  }

  final albums = <AlbumItem>[
    ...local.albums.where((a) => dlList.any((d) => d.albumId == a.id)),
  ];
  final seenAlbumKeys = albums.map((a) => a.id).toSet();
  for (final d in dlList) {
    if (d.kind != MediaKind.music) continue;
    final albumTitle = d.album ?? '';
    if (albumTitle.isEmpty) continue;
    final key = d.albumId ?? 'dl_album:$albumTitle:${d.artist}';
    if (!seenAlbumKeys.contains(key) && matchesText(albumTitle, d.artist)) {
      seenAlbumKeys.add(key);
      albums.add(
        AlbumItem(
          id: key,
          title: albumTitle,
          artist: d.artist,
          artistId: d.artistId,
          artworkUrl: d.artworkUrl,
        ),
      );
    }
  }

  final artists = <ArtistItem>[
    ...local.artists.where((a) => dlList.any((d) => d.artistId == a.id)),
  ];
  final seenArtistKeys = artists.map((a) => a.name.toLowerCase()).toSet();
  for (final d in dlList) {
    if (d.kind != MediaKind.music) continue;
    final artistName = d.artist;
    if (artistName.isEmpty) continue;
    if (!seenArtistKeys.contains(artistName.toLowerCase()) &&
        artistName.toLowerCase().contains(q)) {
      seenArtistKeys.add(artistName.toLowerCase());
      artists.add(
        ArtistItem(
          id: d.artistId ?? 'dl_artist:$artistName',
          name: artistName,
          artworkUrl: d.artworkUrl,
        ),
      );
    }
  }

  final audiobooks = <AlbumItem>[
    ...local.audiobooks.where((b) => dlList.any((d) => d.albumId == b.id)),
  ];
  final seenBookKeys = audiobooks.map((b) => b.id).toSet();
  for (final d in dlList) {
    if (d.kind != MediaKind.audiobook) continue;
    final bookTitle = d.album ?? d.title;
    final key = d.albumId ?? d.trackId;
    if (!seenBookKeys.contains(key) &&
        matchesText(d.title, d.artist, d.album)) {
      seenBookKeys.add(key);
      audiobooks.add(
        AlbumItem(
          id: key,
          title: bookTitle,
          artist: d.artist,
          artistId: d.artistId,
          artworkUrl: d.artworkUrl,
          kind: MediaKind.audiobook,
        ),
      );
    }
  }

  final podcasts = subs.where((s) {
    final hasDl = dlList.any(
      (d) =>
          d.kind == MediaKind.podcast &&
          (d.artist.toLowerCase() == s.title.toLowerCase() ||
              (d.album?.toLowerCase() == s.title.toLowerCase())),
    );
    if (!hasDl) return false;
    if (matchesText(s.title, s.author)) return true;
    return dlList.any(
      (d) =>
          d.kind == MediaKind.podcast &&
          (d.artist.toLowerCase() == s.title.toLowerCase() ||
              (d.album?.toLowerCase() == s.title.toLowerCase())) &&
          d.title.toLowerCase().contains(q),
    );
  }).toList();

  return SearchResults(
    songs: songs,
    albums: albums,
    artists: artists,
    audiobooks: audiobooks,
    podcasts: podcasts,
  );
}

Map<String, dynamic> _trackToPayload(AudioTrack t) => {
  'id': t.id,
  'title': t.title,
  'artist': t.artist,
  'album': t.album,
  'albumId': t.albumId,
  'artistId': t.artistId,
  'source': t.source.name,
  'externalUrl': t.externalUrl,
  'artworkUrl': t.artworkUrl,
  'durationMs': t.duration.inMilliseconds,
  'kind': t.kind.name,
};

AudioTrack _trackFromPayload(Map<String, dynamic> p) {
  final srcName = (p['source'] as String?) ?? 'jellyfin';
  final kindName = (p['kind'] as String?) ?? 'music';
  return AudioTrack(
    id: (p['id'] as String?) ?? '',
    title: (p['title'] as String?) ?? '',
    artist: (p['artist'] as String?) ?? '',
    album: p['album'] as String?,
    albumId: p['albumId'] as String?,
    artistId: p['artistId'] as String?,
    source: MediaSource.values.firstWhere(
      (e) => e.name == srcName,
      orElse: () => MediaSource.jellyfin,
    ),
    externalUrl: p['externalUrl'] as String?,
    artworkUrl: p['artworkUrl'] as String?,
    duration: Duration(milliseconds: (p['durationMs'] as int?) ?? 0),
    kind: MediaKind.values.firstWhere(
      (e) => e.name == kindName,
      orElse: () => MediaKind.music,
    ),
  );
}

Map<String, dynamic> _albumToPayload(AlbumItem a) => {
  'id': a.id,
  'title': a.title,
  'artist': a.artist,
  'artistId': a.artistId,
  'artworkUrl': a.artworkUrl,
  'source': a.source.name,
  'year': a.year,
  'kind': a.kind.name,
  'recordType': a.recordType,
};

AlbumItem _albumFromPayload(Map<String, dynamic> p) {
  final srcName = (p['source'] as String?) ?? 'jellyfin';
  final kindName = (p['kind'] as String?) ?? 'music';
  return AlbumItem(
    id: (p['id'] as String?) ?? '',
    title: (p['title'] as String?) ?? '',
    artist: (p['artist'] as String?) ?? '',
    artistId: p['artistId'] as String?,
    artworkUrl: p['artworkUrl'] as String?,
    source: MediaSource.values.firstWhere(
      (e) => e.name == srcName,
      orElse: () => MediaSource.jellyfin,
    ),
    year: p['year'] as int?,
    kind: MediaKind.values.firstWhere(
      (e) => e.name == kindName,
      orElse: () => MediaKind.music,
    ),
    recordType: p['recordType'] as String?,
  );
}

Map<String, dynamic> _artistToPayload(ArtistItem a) => {
  'id': a.id,
  'name': a.name,
  'source': a.source.name,
  'artworkUrl': a.artworkUrl,
  'albumCount': a.albumCount,
};

ArtistItem _artistFromPayload(Map<String, dynamic> p) {
  final srcName = (p['source'] as String?) ?? 'jellyfin';
  return ArtistItem(
    id: (p['id'] as String?) ?? '',
    name: (p['name'] as String?) ?? '',
    source: MediaSource.values.firstWhere(
      (e) => e.name == srcName,
      orElse: () => MediaSource.jellyfin,
    ),
    artworkUrl: p['artworkUrl'] as String?,
    albumCount: p['albumCount'] as int?,
  );
}
