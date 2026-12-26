import 'dart:convert';

import 'package:drift/drift.dart';

import '../logging/app_logger.dart';
import '../models/media_models.dart';
import '../podcasts/podcast_service.dart' show TranscriptCue;
import 'app_database.dart';

part 'library_db_playback.dart';
part 'library_db_catalog.dart';
part 'library_db_podcasts.dart';
part 'library_db_ad_skip.dart';

class PodcastShowSettings {
  const PodcastShowSettings({
    this.autoDownload = false,
    this.autoAddToInbox = true,
    this.defaultSpeed = 1.0,
  });

  final bool autoDownload;
  final bool autoAddToInbox;
  final double defaultSpeed;
}

class PodcastHttpCache {
  const PodcastHttpCache({this.etag, this.lastModified});

  final String? etag;
  final String? lastModified;
}

class ResumePositionRecord {
  const ResumePositionRecord({required this.position, required this.updatedAt});

  final Duration position;
  final int updatedAt;
}

class EpisodeStateRecord {
  const EpisodeStateRecord({
    required this.episodeId,
    required this.played,
    required this.inboxState,
    required this.updatedAt,
  });

  final String episodeId;
  final bool played;

  /// `0` = default, `1` = pinned to inbox, `-1` = hidden from inbox.
  final int inboxState;
  final int updatedAt;
}

abstract class _LibraryDbCore {
  _LibraryDbCore(this._db);

  final AppDatabase _db;

  Future<void> close() => _db.close();

  static int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  static MediaKind _parseKind(String raw) => MediaKind.values.firstWhere(
    (k) => k.name == raw,
    orElse: () => MediaKind.music,
  );

  static MediaSource _parseSource(String raw) => MediaSource.values.firstWhere(
    (s) => s.name == raw,
    orElse: () => MediaSource.jellyfin,
  );

  AlbumItem _albumFromRow(Album r) => AlbumItem(
    id: r.id,
    title: r.title,
    artist: r.artist,
    source: _parseSource(r.source),
    artistId: r.artistId,
    artworkUrl: r.artworkUrl,
    year: r.year,
    kind: _parseKind(r.kind),
    trackCount: r.trackCount,
    duration: Duration(milliseconds: r.durationMs),
    resumePosition: Duration(milliseconds: r.resumeMs),
  );

  ArtistItem _artistFromRow(Artist r) => ArtistItem(
    id: r.id,
    name: r.name,
    source: _parseSource(r.source),
    artworkUrl: r.artworkUrl,
    albumCount: r.albumCount,
  );

  PlaylistItem _playlistFromRow(Playlist r) => PlaylistItem(
    id: r.id,
    name: r.name,
    artworkUrl: r.artworkUrl,
    trackCount: r.trackCount,
    duration: Duration(milliseconds: r.durationMs),
  );

  AudioTrack _trackFromRow(Track r) => AudioTrack(
    id: r.id,
    title: r.title,
    artist: r.artist,
    album: r.album,
    albumId: r.albumId,
    artistId: r.artistId,
    source: _parseSource(r.source),
    externalUrl: r.externalUrl,
    artworkUrl: r.artworkUrl,
    duration: Duration(milliseconds: r.durationMs),
    resumePosition: Duration(milliseconds: r.resumeMs),
    kind: _parseKind(r.kind),
    isFavorite: r.isFavorite,
    trackNumber: r.trackNumber,
    normalizationGain: r.normalizationGain,
  );

  PodcastShow _podcastFromRow(Podcast r) => PodcastShow(
    feedUrl: r.feedUrl,
    title: r.title,
    author: r.author,
    artworkUrl: r.artworkUrl,
    description: r.description,
  );

  AudioTrack _episodeFromRow(PodcastEpisode r) => AudioTrack(
    id: r.id,
    title: r.title,
    artist: r.artist,
    album: r.album,
    albumId: r.feedUrl,
    source: MediaSource.podcast,
    externalUrl: r.externalUrl,
    artworkUrl: r.artworkUrl,
    duration: Duration(milliseconds: r.durationMs),
    kind: MediaKind.podcast,
    description: r.description,
    publishedAt: r.publishedAtMs != null
        ? DateTime.fromMillisecondsSinceEpoch(r.publishedAtMs!, isUtc: true)
        : null,
  );

  // --- Library Clear ---

  Future<void> clearAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.albums).go();
      await _db.delete(_db.artists).go();
      await _db.delete(_db.playlists).go();
      await _db.delete(_db.tracks).go();
    });
  }

  /// Clears Jellyfin resume positions and bookmarks while preserving podcast
  /// state (prefixed with `pod:`).
  Future<void> clearJellyfinUserState() async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.resumePositions,
      )..where((t) => t.trackId.like('pod:%').not())).go();
      await (_db.delete(
        _db.bookmarks,
      )..where((t) => t.trackId.like('pod:%').not())).go();
    });
  }
}

class LibraryDb extends _LibraryDbCore
    with
        _LibraryDbPlaybackMixin,
        _LibraryDbCatalogMixin,
        _LibraryDbPodcastsMixin,
        _LibraryDbAdSkipMixin {
  LibraryDb._(super.db);

  static Future<LibraryDb> open({String? databaseName}) async {
    return LibraryDb._(
      databaseName == null ? AppDatabase() : AppDatabase.named(databaseName),
    );
  }

  factory LibraryDb.forTesting(AppDatabase db) => LibraryDb._(db);

  /// Sentinel `positionMs == -1` represents a whole-item bookmark (saved for later).
  static const int wholeItemPositionMs = -1;

  static List<TranscriptCue> decodeTranscriptCues(String cuesJson) =>
      _decodeTranscriptCuesImpl(cuesJson);
}
