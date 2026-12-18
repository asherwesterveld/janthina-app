import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@TableIndex(name: 'idx_albums_kind_title', columns: {#kind, #title})
class Albums extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  IntColumn get year => integer().nullable()();
  TextColumn get kind => text()();
  TextColumn get source => text().withDefault(const Constant('jellyfin'))();
  IntColumn get trackCount => integer().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get resumeMs => integer().withDefault(const Constant(0))();
  IntColumn get syncGeneration => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Artists extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  TextColumn get name => text()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('jellyfin'))();
  IntColumn get albumCount => integer().nullable()();
  IntColumn get syncGeneration => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Playlists extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  TextColumn get name => text()();
  TextColumn get artworkUrl => text().nullable()();
  IntColumn get trackCount => integer().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get syncGeneration => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_tracks_album', columns: {#albumId})
@TableIndex(name: 'idx_tracks_kind_title', columns: {#kind, #title})
class Tracks extends Table {
  TextColumn get id => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get artistId => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('jellyfin'))();
  TextColumn get externalUrl => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  IntColumn get resumeMs => integer().withDefault(const Constant(0))();
  TextColumn get kind => text()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get trackNumber => integer().nullable()();
  RealColumn get normalizationGain => real().nullable()();
  IntColumn get syncGeneration => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Podcasts extends Table {
  TextColumn get feedUrl => text()();
  TextColumn get title => text()();
  TextColumn get author => text()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get description => text().nullable()();
  BoolColumn get autoDownload => boolean().withDefault(const Constant(false))();
  BoolColumn get autoAddToInbox => boolean().withDefault(const Constant(true))();
  RealColumn get defaultSpeed => real().withDefault(const Constant(1.0))();
  TextColumn get etag => text().nullable()();
  TextColumn get lastModified => text().nullable()();
  IntColumn get lastRefreshedAt => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {feedUrl};
}

@TableIndex(name: 'idx_pod_ep_feed_pub', columns: {#feedUrl, #publishedAtMs})
class PodcastEpisodes extends Table {
  TextColumn get id => text()();
  TextColumn get feedUrl => text()();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get externalUrl => text().nullable()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  TextColumn get description => text().nullable()();
  IntColumn get publishedAtMs => integer().nullable()();
  IntColumn get updatedAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class ResumePositions extends Table {
  TextColumn get trackId => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  IntColumn get positionMs => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}

@TableIndex(name: 'idx_bookmarks_track', columns: {#trackId})
class Bookmarks extends Table {
  TextColumn get id => text()();
  TextColumn get trackId => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  IntColumn get positionMs => integer()();
  TextColumn get note => text()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class Downloads extends Table {
  TextColumn get trackId => text()();
  TextColumn get serverId => text().withDefault(const Constant(''))();
  TextColumn get title => text()();
  TextColumn get artist => text()();
  TextColumn get album => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get artistId => text().nullable()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get relativePath => text()();
  IntColumn get sizeBytes => integer()();
  TextColumn get kind => text()();
  IntColumn get durationMs => integer().withDefault(const Constant(0))();
  BoolColumn get isSmart => boolean().withDefault(const Constant(false))();
  IntColumn get downloadedAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}

class EpisodeStates extends Table {
  TextColumn get episodeId => text()();
  BoolColumn get played => boolean().withDefault(const Constant(false))();
  IntColumn get inboxState => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {episodeId};
}

class DislikedTracks extends Table {
  TextColumn get trackId => text()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {trackId};
}

class FollowedArtists extends Table {
  TextColumn get artistKey => text()();
  TextColumn get artistName => text()();
  TextColumn get artistId => text().nullable()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {artistKey};
}

class PinnedItemsTable extends Table {
  TextColumn get key => text()();
  TextColumn get itemId => text()();
  TextColumn get kind => text()();
  TextColumn get title => text()();
  TextColumn get subtitle => text()();
  TextColumn get artworkUrl => text().nullable()();
  TextColumn get artistId => text().nullable()();
  TextColumn get albumId => text().nullable()();
  TextColumn get feedUrl => text().nullable()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Albums,
    Artists,
    Playlists,
    Tracks,
    Podcasts,
    PodcastEpisodes,
    ResumePositions,
    Bookmarks,
    Downloads,
    EpisodeStates,
    DislikedTracks,
    FollowedArtists,
    PinnedItemsTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'janthina_library'));

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.addColumn(podcasts, podcasts.etag);
            await m.addColumn(podcasts, podcasts.lastModified);
            await m.createTable(podcastEpisodes);
          }
          if (from < 3) {
            await m.addColumn(podcasts, podcasts.lastRefreshedAt);
            // Reset legacy guid-only podcast episode caches/states for feedUrl|guid IDs
            await delete(podcastEpisodes).go();
            await delete(episodeStates).go();
            await (delete(downloads)..where((t) => t.kind.equals('podcast')))
                .go();
            await (delete(resumePositions)
                  ..where((t) => t.trackId.like('pod:%')))
                .go();
          }
          if (from < 4) {
            await m.createIndex(idxAlbumsKindTitle);
            await m.createIndex(idxTracksAlbum);
            await m.createIndex(idxTracksKindTitle);
            await m.createIndex(idxPodEpFeedPub);
            await m.createIndex(idxBookmarksTrack);
          }
          if (from < 5) {
            await m.createTable(dislikedTracks);
            await m.createTable(followedArtists);
            await m.createTable(pinnedItemsTable);
          }
        },
      );
}
