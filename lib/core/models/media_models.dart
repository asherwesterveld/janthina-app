enum MediaSource {
  jellyfin,
  podcast,
  discovery,
}

enum MediaKind {
  music,
  audiobook,
  podcast;

  bool get isLongForm => this == audiobook || this == podcast;

  String get label => switch (this) {
        MediaKind.music => 'Music',
        MediaKind.audiobook => 'Audiobook',
        MediaKind.podcast => 'Podcast',
      };
}

class JellyfinSession {
  const JellyfinSession({
    required this.serverUrl,
    required this.accessToken,
    required this.userId,
    required this.username,
    required this.deviceId,
    this.serverName,
  });

  final String serverUrl;
  final String accessToken;
  final String userId;
  final String username;
  final String deviceId;
  final String? serverName;

  Map<String, dynamic> toJson() => {
        'serverUrl': serverUrl,
        'accessToken': accessToken,
        'userId': userId,
        'username': username,
        'deviceId': deviceId,
        'serverName': serverName,
      };

  factory JellyfinSession.fromJson(Map<String, dynamic> json) {
    return JellyfinSession(
      serverUrl: json['serverUrl'] as String,
      accessToken: json['accessToken'] as String,
      userId: json['userId'] as String,
      username: json['username'] as String,
      deviceId: json['deviceId'] as String,
      serverName: json['serverName'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is JellyfinSession &&
          serverUrl == other.serverUrl &&
          accessToken == other.accessToken &&
          userId == other.userId &&
          username == other.username &&
          deviceId == other.deviceId &&
          serverName == other.serverName;

  @override
  int get hashCode => Object.hash(
        serverUrl,
        accessToken,
        userId,
        username,
        deviceId,
        serverName,
      );
}

class PublicUser {
  const PublicUser({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.hasPassword = true,
  });

  final String id;
  final String name;
  final String? avatarUrl;
  final bool hasPassword;
}

class QuickConnectSession {
  const QuickConnectSession({
    required this.code,
    required this.secret,
  });

  final String code;
  final String secret;
}

class AudioTrack {
  const AudioTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.kind,
    this.source = MediaSource.jellyfin,
    this.externalUrl,
    this.album,
    this.albumId,
    this.artistId,
    this.artworkUrl,
    this.duration = Duration.zero,
    this.resumePosition = Duration.zero,
    this.isFavorite = false,
    this.description,
    this.publishedAt,
    this.trackNumber,
    this.normalizationGain,
  });

  final String id;
  final String title;
  final String artist;
  final String? album;
  final String? albumId;
  final String? artistId;
  final MediaSource source;
  final String? externalUrl;
  final String? artworkUrl;
  final Duration duration;
  final Duration resumePosition;
  final MediaKind kind;
  final bool isFavorite;
  final String? description;
  final DateTime? publishedAt;
  final int? trackNumber;
  final double? normalizationGain;

  bool get isUnowned => source == MediaSource.discovery;
  bool get isOwned => !isUnowned;

  AudioTrack copyWith({
    Duration? resumePosition,
    bool? isFavorite,
    Duration? duration,
  }) {
    return AudioTrack(
      id: id,
      title: title,
      artist: artist,
      album: album,
      albumId: albumId,
      artistId: artistId,
      source: source,
      externalUrl: externalUrl,
      artworkUrl: artworkUrl,
      duration: duration ?? this.duration,
      resumePosition: resumePosition ?? this.resumePosition,
      kind: kind,
      isFavorite: isFavorite ?? this.isFavorite,
      description: description,
      publishedAt: publishedAt,
      trackNumber: trackNumber,
      normalizationGain: normalizationGain,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'albumId': albumId,
        'artistId': artistId,
        'source': source.name,
        'externalUrl': externalUrl,
        'artworkUrl': artworkUrl,
        'durationMs': duration.inMilliseconds,
        'resumeMs': resumePosition.inMilliseconds,
        'kind': kind.name,
        'isFavorite': isFavorite,
        'description': description,
        'publishedAt': publishedAt?.toIso8601String(),
        'trackNumber': trackNumber,
        'normalizationGain': normalizationGain,
      };

  factory AudioTrack.fromJson(Map<String, dynamic> json) {
    return AudioTrack(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      album: json['album'] as String?,
      albumId: json['albumId'] as String?,
      artistId: json['artistId'] as String?,
      source: MediaSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => MediaSource.jellyfin,
      ),
      externalUrl: json['externalUrl'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
      duration: Duration(milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0),
      resumePosition:
          Duration(milliseconds: (json['resumeMs'] as num?)?.toInt() ?? 0),
      kind: MediaKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaKind.music,
      ),
      isFavorite: (json['isFavorite'] as bool?) ?? false,
      description: json['description'] as String?,
      publishedAt: json['publishedAt'] != null
          ? DateTime.tryParse(json['publishedAt'] as String)
          : null,
      trackNumber: (json['trackNumber'] as num?)?.toInt(),
      normalizationGain: (json['normalizationGain'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AudioTrack &&
          id == other.id &&
          source == other.source &&
          title == other.title &&
          artist == other.artist &&
          albumId == other.albumId &&
          duration == other.duration &&
          isFavorite == other.isFavorite &&
          kind == other.kind;

  @override
  int get hashCode => Object.hash(
        id,
        source,
        title,
        artist,
        albumId,
        duration,
        isFavorite,
        kind,
      );
}

class AlbumItem {
  const AlbumItem({
    required this.id,
    required this.title,
    required this.artist,
    this.source = MediaSource.jellyfin,
    this.artistId,
    this.artworkUrl,
    this.year,
    this.kind = MediaKind.music,
    this.trackCount,
    this.duration = Duration.zero,
    this.resumePosition = Duration.zero,
    this.recordType,
    this.overview,
  });

  final String id;
  final String title;
  final String artist;
  final MediaSource source;
  final String? artistId;
  final String? artworkUrl;
  final int? year;
  final MediaKind kind;
  final int? trackCount;
  final Duration duration;
  final Duration resumePosition;
  final String? recordType;
  final String? overview;

  bool get isUnowned => source == MediaSource.discovery;
  bool get isUnownedAlbum => isUnowned && kind == MediaKind.music;
  bool get isUnownedBook => isUnowned && kind == MediaKind.audiobook;
  bool get isOwned => !isUnowned;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'source': source.name,
        'artistId': artistId,
        'artworkUrl': artworkUrl,
        'year': year,
        'kind': kind.name,
        'trackCount': trackCount,
        'durationMs': duration.inMilliseconds,
        'resumeMs': resumePosition.inMilliseconds,
        'recordType': recordType,
        'overview': overview,
      };

  factory AlbumItem.fromJson(Map<String, dynamic> json) {
    return AlbumItem(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      artist: (json['artist'] as String?) ?? '',
      source: MediaSource.values.firstWhere(
        (s) => s.name == json['source'],
        orElse: () => MediaSource.jellyfin,
      ),
      artistId: json['artistId'] as String?,
      artworkUrl: json['artworkUrl'] as String?,
      year: (json['year'] as num?)?.toInt(),
      kind: MediaKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => MediaKind.music,
      ),
      trackCount: (json['trackCount'] as num?)?.toInt(),
      duration: Duration(milliseconds: (json['durationMs'] as num?)?.toInt() ?? 0),
      resumePosition:
          Duration(milliseconds: (json['resumeMs'] as num?)?.toInt() ?? 0),
      recordType: json['recordType'] as String?,
      overview: json['overview'] as String?,
    );
  }
  bool get isSingleOrEp => recordType == 'single' || recordType == 'ep';
  String? get releaseTypeLabel => switch (recordType) {
        'single' => 'Single',
        'ep' => 'EP',
        'album' => 'Album',
        _ => null,
      };

  AlbumItem copyWith({
    String? recordType,
    String? overview,
  }) {
    return AlbumItem(
      id: id,
      title: title,
      artist: artist,
      source: source,
      artistId: artistId,
      artworkUrl: artworkUrl,
      year: year,
      kind: kind,
      trackCount: trackCount,
      duration: duration,
      resumePosition: resumePosition,
      recordType: recordType ?? this.recordType,
      overview: overview ?? this.overview,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlbumItem &&
          id == other.id &&
          source == other.source &&
          title == other.title &&
          artist == other.artist &&
          kind == other.kind &&
          trackCount == other.trackCount &&
          resumePosition == other.resumePosition;

  @override
  int get hashCode =>
      Object.hash(id, source, title, artist, kind, trackCount, resumePosition);
}

class ArtistItem {
  const ArtistItem({
    required this.id,
    required this.name,
    this.source = MediaSource.jellyfin,
    this.artworkUrl,
    this.albumCount,
  });

  final String id;
  final String name;
  final MediaSource source;
  final String? artworkUrl;
  final int? albumCount;

  bool get isUnowned => source == MediaSource.discovery;
  bool get isOwned => !isUnowned;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArtistItem &&
          id == other.id &&
          source == other.source &&
          name == other.name &&
          albumCount == other.albumCount;

  @override
  int get hashCode => Object.hash(id, source, name, albumCount);
}

class PlaylistItem {
  const PlaylistItem({
    required this.id,
    required this.name,
    this.artworkUrl,
    this.trackCount,
    this.duration = Duration.zero,
  });

  final String id;
  final String name;
  final String? artworkUrl;
  final int? trackCount;
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PlaylistItem &&
          id == other.id &&
          name == other.name &&
          trackCount == other.trackCount &&
          duration == other.duration;

  @override
  int get hashCode => Object.hash(id, name, trackCount, duration);
}

class PodcastShow {
  const PodcastShow({
    required this.feedUrl,
    required this.title,
    required this.author,
    this.artworkUrl,
    this.description,
  });

  final String feedUrl;
  final String title;
  final String author;
  final String? artworkUrl;
  final String? description;

  Map<String, dynamic> toJson() => {
        'feedUrl': feedUrl,
        'title': title,
        'author': author,
        'artworkUrl': artworkUrl,
        'description': description,
      };

  factory PodcastShow.fromJson(Map<String, dynamic> json) {
    return PodcastShow(
      feedUrl: json['feedUrl'] as String,
      title: json['title'] as String,
      author: json['author'] as String? ?? '',
      artworkUrl: json['artworkUrl'] as String?,
      description: json['description'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PodcastShow &&
          feedUrl == other.feedUrl &&
          title == other.title &&
          author == other.author;

  @override
  int get hashCode => Object.hash(feedUrl, title, author);
}

class HomeFeedData {
  const HomeFeedData({
    required this.quickPicks,
    required this.latestAlbums,
    required this.continueListening,
    required this.audiobooks,
    required this.favorites,
  });

  final List<AudioTrack> quickPicks;
  final List<AlbumItem> latestAlbums;
  final List<AudioTrack> continueListening;
  final List<AlbumItem> audiobooks;
  final List<AudioTrack> favorites;

  static const empty = HomeFeedData(
    quickPicks: [],
    latestAlbums: [],
    continueListening: [],
    audiobooks: [],
    favorites: [],
  );

  bool get isEmpty =>
      quickPicks.isEmpty &&
      latestAlbums.isEmpty &&
      continueListening.isEmpty &&
      audiobooks.isEmpty &&
      favorites.isEmpty;

  Map<String, dynamic> toJson() => {
        'quickPicks': quickPicks.map((t) => t.toJson()).toList(),
        'latestAlbums': latestAlbums.map((a) => a.toJson()).toList(),
        'continueListening': continueListening.map((t) => t.toJson()).toList(),
        'audiobooks': audiobooks.map((a) => a.toJson()).toList(),
        'favorites': favorites.map((t) => t.toJson()).toList(),
      };

  factory HomeFeedData.fromJson(Map<String, dynamic> json) {
    List<AudioTrack> parseTracks(String key) =>
        ((json[key] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AudioTrack.fromJson)
            .toList();
    List<AlbumItem> parseAlbums(String key) =>
        ((json[key] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AlbumItem.fromJson)
            .toList();
    return HomeFeedData(
      quickPicks: parseTracks('quickPicks'),
      latestAlbums: parseAlbums('latestAlbums'),
      continueListening: parseTracks('continueListening'),
      audiobooks: parseAlbums('audiobooks'),
      favorites: parseTracks('favorites'),
    );
  }
}

class SearchResults {
  const SearchResults({
    this.songs = const [],
    this.albums = const [],
    this.artists = const [],
    this.audiobooks = const [],
    this.podcasts = const [],
  });

  final List<AudioTrack> songs;
  final List<AlbumItem> albums;
  final List<ArtistItem> artists;
  final List<AlbumItem> audiobooks;
  final List<PodcastShow> podcasts;

  bool get isEmpty =>
      songs.isEmpty &&
      albums.isEmpty &&
      artists.isEmpty &&
      audiobooks.isEmpty &&
      podcasts.isEmpty;
}

class TrackFileDetails {
  const TrackFileDetails({
    this.container,
    this.codec,
    this.bitrateKbps,
    this.sampleRateHz,
    this.bitDepth,
    this.channels,
    this.fileSizeBytes,
    this.filePath,
    this.year,
    this.genres = const [],
    this.trackNumber,
    this.discNumber,
    this.playCount = 0,
  });

  final String? container;
  final String? codec;
  final int? bitrateKbps;
  final int? sampleRateHz;
  final int? bitDepth;
  final int? channels;
  final int? fileSizeBytes;
  final String? filePath;
  final int? year;
  final List<String> genres;
  final int? trackNumber;
  final int? discNumber;
  final int playCount;
}

class AudiobookChapter {
  const AudiobookChapter({
    required this.title,
    required this.start,
    this.duration,
    this.trackIndex,
  });

  final String title;
  final Duration start;
  final Duration? duration;
  final int? trackIndex;
}

class AudiobookDetails {
  const AudiobookDetails({
    required this.book,
    this.tracks = const [],
    this.overview,
    this.narrators = const [],
    this.publisher,
    this.genres = const [],
    this.tags = const [],
    this.language,
    this.sizeBytes = 0,
    this.chapters = const [],
    this.resumePosition = Duration.zero,
    this.totalDuration = Duration.zero,
  });

  final AlbumItem book;
  final List<AudioTrack> tracks;
  final String? overview;
  final List<String> narrators;
  final String? publisher;
  final List<String> genres;
  final List<String> tags;
  final String? language;
  final int sizeBytes;
  final List<AudiobookChapter> chapters;
  final Duration resumePosition;
  final Duration totalDuration;
}

enum RecentSelectionKind { song, album, artist, book, podcast }

class RecentSearchSelection {
  const RecentSearchSelection({
    required this.id,
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.artworkUrl,
    this.isUnowned = false,
    this.payload = const {},
  });

  final String id;
  final RecentSelectionKind kind;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final bool isUnowned;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'artworkUrl': artworkUrl,
        'isUnowned': isUnowned,
        'payload': payload,
      };

  factory RecentSearchSelection.fromJson(Map<String, dynamic> json) {
    final kindStr = (json['kind'] as String?) ?? 'song';
    final kind = RecentSelectionKind.values.firstWhere(
      (e) => e.name == kindStr,
      orElse: () => RecentSelectionKind.song,
    );
    final rawPayload = json['payload'];
    return RecentSearchSelection(
      id: (json['id'] as String?) ?? '',
      kind: kind,
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      artworkUrl: json['artworkUrl'] as String?,
      isUnowned: json['isUnowned'] == true,
      payload: rawPayload is Map
          ? Map<String, dynamic>.from(rawPayload)
          : const {},
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RecentSearchSelection && kind == other.kind && id == other.id;

  @override
  int get hashCode => Object.hash(kind, id);
}

enum PinnedItemKind { song, album, artist, playlist, podcast }

class PinnedItem {
  const PinnedItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.subtitle,
    this.artworkUrl,
    this.artistId,
    this.albumId,
    this.feedUrl,
  });

  final String id;
  final PinnedItemKind kind;
  final String title;
  final String subtitle;
  final String? artworkUrl;
  final String? artistId;
  final String? albumId;
  final String? feedUrl;

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'subtitle': subtitle,
        'artworkUrl': artworkUrl,
        'artistId': artistId,
        'albumId': albumId,
        'feedUrl': feedUrl,
      };

  factory PinnedItem.fromJson(Map<String, dynamic> json) {
    final kindStr = (json['kind'] as String?) ?? 'song';
    final kind = PinnedItemKind.values.firstWhere(
      (e) => e.name == kindStr,
      orElse: () => PinnedItemKind.song,
    );
    return PinnedItem(
      id: (json['id'] as String?) ?? '',
      kind: kind,
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      artworkUrl: json['artworkUrl'] as String?,
      artistId: json['artistId'] as String?,
      albumId: json['albumId'] as String?,
      feedUrl: json['feedUrl'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PinnedItem && kind == other.kind && id == other.id;

  @override
  int get hashCode => Object.hash(kind, id);
}
