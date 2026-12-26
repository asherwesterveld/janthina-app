import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'legacy_podcast_migration.dart';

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
  BoolColumn get autoAddToInbox =>
      boolean().withDefault(const Constant(true))();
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

@TableIndex(name: 'idx_resume_positions_updated', columns: {#updatedAt})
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

@TableIndex(name: 'idx_downloads_downloaded_at', columns: {#downloadedAt})
@TableIndex(name: 'idx_downloads_kind', columns: {#kind})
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

@TableIndex(name: 'idx_episode_states_inbox', columns: {#inboxState})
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

@TableIndex(name: 'idx_ad_segments_episode', columns: {#episodeId})
class PodcastAdSegments extends Table {
  TextColumn get id => text()();
  TextColumn get episodeId => text()();
  TextColumn get feedUrl => text()();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  TextColumn get source => text()();
  RealColumn get confidence => real().withDefault(const Constant(1.0))();
  TextColumn get status => text().withDefault(const Constant('active'))();
  TextColumn get snippet => text().withDefault(const Constant(''))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'idx_ad_examples_feed', columns: {#feedUrl})
class PodcastAdExamples extends Table {
  TextColumn get id => text()();
  TextColumn get feedUrl => text()();
  TextColumn get episodeId => text()();
  BoolColumn get isAd => boolean()();
  TextColumn get snippet => text()();
  IntColumn get startMs => integer()();
  IntColumn get endMs => integer()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class PodcastAdFingerprints extends Table {
  TextColumn get id => text()();
  TextColumn get feedUrl => text()();
  TextColumn get episodeId => text()();
  TextColumn get label => text()();
  IntColumn get durationMs => integer()();
  TextColumn get signatureJson => text()();
  IntColumn get hitCount => integer().withDefault(const Constant(1))();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

class PodcastShowPriors extends Table {
  TextColumn get feedUrl => text()();
  IntColumn get avgIntroMs => integer().withDefault(const Constant(0))();
  IntColumn get avgOutroMs => integer().withDefault(const Constant(0))();
  TextColumn get adZonesJson => text().withDefault(const Constant('[]'))();
  IntColumn get musicBoundaryCount =>
      integer().withDefault(const Constant(0))();
  IntColumn get silenceBoundaryCount =>
      integer().withDefault(const Constant(0))();
  IntColumn get sampleCount => integer().withDefault(const Constant(0))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {feedUrl};
}

class PodcastLocalTranscripts extends Table {
  TextColumn get episodeId => text()();
  TextColumn get source => text()();
  TextColumn get cuesJson => text()();
  TextColumn get offsetSummary => text().withDefault(const Constant(''))();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {episodeId};
}

class PendingMutations extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get type => text()();
  TextColumn get payloadJson => text()();
  IntColumn get createdAt => integer()();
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
    PodcastAdSegments,
    PodcastAdExamples,
    PodcastAdFingerprints,
    PodcastShowPriors,
    PodcastLocalTranscripts,
    PendingMutations,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'janthina_library'));

  AppDatabase.named(String name) : super(driftDatabase(name: name));

  @override
  int get schemaVersion => 9;

  Future<void> _ensureColumn(
    String table,
    String column,
    String definition,
  ) async {
    final cols = await customSelect('PRAGMA table_info($table)').get();
    final exists = cols.any((row) => row.read<String>('name') == column);
    if (!exists) {
      await customStatement(
        'ALTER TABLE $table ADD COLUMN $column $definition',
      );
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) => transaction(() async {
      if (from < 2) {
        await m.addColumn(podcasts, podcasts.etag);
        await m.addColumn(podcasts, podcasts.lastModified);
        await m.createTable(podcastEpisodes);
      }
      if (from < 3) {
        await m.addColumn(podcasts, podcasts.lastRefreshedAt);
        await migrateLegacyPodcastIds(this);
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
      if (from < 6) {
        await m.createTable(podcastAdSegments);
        await m.createTable(podcastAdExamples);
        await m.createTable(podcastAdFingerprints);
        await m.createTable(podcastShowPriors);
        await m.createIndex(idxAdSegmentsEpisode);
        await m.createIndex(idxAdExamplesFeed);
      }
      if (from < 7) {
        await m.createTable(podcastLocalTranscripts);
      }
      if (from < 8) {
        await m.createTable(pendingMutations);
      }
      if (from < 9) {
        await _ensureColumn(
          'downloads',
          'downloaded_at',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _ensureColumn(
          'episode_states',
          'inbox_state',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await _ensureColumn(
          'resume_positions',
          'updated_at',
          'INTEGER NOT NULL DEFAULT 0',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_downloads_downloaded_at ON downloads (downloaded_at)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_downloads_kind ON downloads (kind)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_episode_states_inbox ON episode_states (inbox_state)',
        );
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_resume_positions_updated ON resume_positions (updated_at)',
        );
      }
      // Commit the version alongside the data, even if the process exits
      // before Drift records the successful upgrade after this callback.
      await customStatement('PRAGMA user_version = $to');
    }),
  );
}
