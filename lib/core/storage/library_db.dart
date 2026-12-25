import 'dart:convert';
import 'package:drift/drift.dart';
import '../models/media_models.dart';
import '../podcasts/podcast_service.dart' show TranscriptCue;
import 'app_database.dart';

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
  const PodcastHttpCache({
    this.etag,
    this.lastModified,
  });

  final String? etag;
  final String? lastModified;
}

class ResumePositionRecord {
  const ResumePositionRecord({
    required this.position,
    required this.updatedAt,
  });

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

class LibraryDb {
  LibraryDb._(this._db);

  final AppDatabase _db;

  static Future<LibraryDb> open({String? databaseName}) async {
    return LibraryDb._(databaseName == null
        ? AppDatabase()
        : AppDatabase.named(databaseName));
  }

  factory LibraryDb.forTesting(AppDatabase db) => LibraryDb._(db);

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

  // --- Podcasts ---

  Future<void> upsertPodcast(PodcastShow show) async {
    final now = _nowMs();
    await _db.into(_db.podcasts).insert(
          PodcastsCompanion.insert(
            feedUrl: show.feedUrl,
            title: show.title,
            author: show.author,
            artworkUrl: Value(show.artworkUrl),
            description: Value(show.description),
            updatedAt: Value(now),
          ),
          onConflict: DoUpdate(
            (old) => PodcastsCompanion(
              title: Value(show.title),
              author: Value(show.author),
              artworkUrl: Value(show.artworkUrl),
              description: Value(show.description),
              updatedAt: Value(now),
            ),
          ),
        );
  }

  /// Updates show metadata during background feed refresh without bumping [updatedAt].
  Future<void> updatePodcastMetadataFromFeed(PodcastShow show) async {
    final now = _nowMs();
    await (_db.update(_db.podcasts)
          ..where((t) => t.feedUrl.equals(show.feedUrl)))
        .write(
      PodcastsCompanion(
        title: Value(show.title),
        author: Value(show.author),
        artworkUrl: Value(show.artworkUrl),
        description: Value(show.description),
        lastRefreshedAt: Value(now),
      ),
    );
  }

  Future<bool> hasPodcast(String feedUrl) async {
    final row = await (_db.select(_db.podcasts)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  Future<void> deletePodcast(String feedUrl) async {
    await _db.transaction(() async {
      await (_db.delete(_db.podcasts)
            ..where((t) => t.feedUrl.equals(feedUrl)))
          .go();
      await (_db.delete(_db.podcastEpisodes)
            ..where((t) => t.feedUrl.equals(feedUrl)))
          .go();
    });
  }

  Future<bool> deletePodcastFromSync(String feedUrl, int updatedAt) =>
      _db.transaction(() async {
        final row = await (_db.select(_db.podcasts)
              ..where((t) => t.feedUrl.equals(feedUrl)))
            .getSingleOrNull();
        if (row != null && row.updatedAt > updatedAt) return false;
        await deletePodcast(feedUrl);
        return true;
      });

  Future<List<PodcastShow>> getPodcasts() async {
    final rows = await (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows.map(_podcastFromRow).toList();
  }

  // Bind the preference to the actual account DB and protocol. A restored
  // preference, legacy timestamp or interrupted checkpoint forces a full pull.
  Future<int> podcastSyncCursor(int version, int saved) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS podcast_sync_cursor (
        version INTEGER PRIMARY KEY, seq INTEGER NOT NULL
      )
    ''');
    final row = await _db.customSelect(
      'SELECT seq FROM podcast_sync_cursor WHERE version = ?',
      variables: [Variable.withInt(version)],
    ).getSingleOrNull();
    return row?.read<int>('seq') == saved ? saved : 0;
  }

  Future<void> checkpointPodcastSync(int version, int seq) =>
      _db.customStatement(
        'INSERT OR REPLACE INTO podcast_sync_cursor(version, seq) VALUES (?, ?)',
        [version, seq],
      );

  Future<List<Podcast>> getPodcastRows() async {
    return (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
  }

  Future<void> upsertPodcastFromSync({
    required PodcastShow show,
    required bool autoDownload,
    required bool autoAddToInbox,
    required double defaultSpeed,
    required int updatedAt,
  }) async {
    final existing = await (_db.select(_db.podcasts)
          ..where((t) => t.feedUrl.equals(show.feedUrl))
          ..limit(1))
        .getSingleOrNull();
    if (existing != null && existing.updatedAt > updatedAt) return;
    await _db.into(_db.podcasts).insertOnConflictUpdate(
          PodcastsCompanion.insert(
            feedUrl: show.feedUrl,
            title: show.title,
            author: show.author,
            artworkUrl: Value(show.artworkUrl),
            description: Value(show.description),
            autoDownload: Value(autoDownload),
            autoAddToInbox: Value(autoAddToInbox),
            defaultSpeed: Value(defaultSpeed),
            etag: Value(existing?.etag),
            lastModified: Value(existing?.lastModified),
            updatedAt: Value(updatedAt),
          ),
        );
  }

  // Keep independent clocks alongside the existing Drift UI projection.
  // Before the first field-level edit, legacy rows share their old revision.
  Future<void> _ensureEpisodeClocks() => _db.customStatement('''
    CREATE TABLE IF NOT EXISTS podcast_episode_clocks (
      episode_id TEXT PRIMARY KEY, played_at INTEGER NOT NULL,
      inbox_at INTEGER NOT NULL
    )
  ''');

  Future<(
    Map<String, EpisodeStateRecord>,
    Map<String, ({int played, int inbox})>,
  )> getEpisodeSyncSnapshot() => _db.transaction(() async {
        return (await getEpisodeStates(), await _getEpisodeClocks());
      });

  Future<Map<String, ({int played, int inbox})>> _getEpisodeClocks() async {
    await _ensureEpisodeClocks();
    final rows = await _db.customSelect('SELECT * FROM podcast_episode_clocks').get();
    return {
      for (final row in rows)
        row.read<String>('episode_id'): (
          played: row.read<int>('played_at'),
          inbox: row.read<int>('inbox_at'),
        ),
    };
  }

  Future<void> upsertEpisodeStateFromSync({
    required String episodeId,
    bool? played,
    int? inboxState,
    int? playedUpdatedAt,
    int? inboxUpdatedAt,
    required int updatedAt,
    bool localEdit = false,
  }) async {
    if (played == null && inboxState == null) return;
    await _ensureEpisodeClocks();
    await _db.transaction(() async {
      final existing = await (_db.select(_db.episodeStates)
            ..where((t) => t.episodeId.equals(episodeId)))
          .getSingleOrNull();
      final clock = await _db.customSelect(
        'SELECT * FROM podcast_episode_clocks WHERE episode_id = ?',
        variables: [Variable.withString(episodeId)],
      ).getSingleOrNull();
      final legacy = existing?.updatedAt ?? 0;
      final oldPlayed = clock?.read<int>('played_at') ?? legacy;
      final oldInbox = clock?.read<int>('inbox_at') ?? legacy;
      int revision(int previous, int? remote) => localEdit && updatedAt <= previous
          ? previous + 1
          : remote ?? updatedAt;
      final p = revision(oldPlayed, playedUpdatedAt);
      final i = revision(oldInbox, inboxUpdatedAt);
      final setPlayed = played != null && p > oldPlayed;
      final setInbox = inboxState != null && i > oldInbox;
      if (!setPlayed && !setInbox) return;
      final playedAt = setPlayed ? p : oldPlayed;
      final inboxAt = setInbox ? i : oldInbox;
      await _db.into(_db.episodeStates).insertOnConflictUpdate(
            EpisodeStatesCompanion.insert(
              episodeId: episodeId,
              played: Value(setPlayed ? played : existing?.played ?? false),
              inboxState: Value(setInbox ? inboxState : existing?.inboxState ?? 0),
              updatedAt: playedAt > inboxAt ? playedAt : inboxAt,
            ),
          );
      if (localEdit && setPlayed && played) {
        await saveResumePositionIfNewer(episodeId, Duration.zero, playedAt);
      }
      await _db.customStatement(
        'INSERT OR REPLACE INTO podcast_episode_clocks '
        '(episode_id, played_at, inbox_at) VALUES (?, ?, ?)',
        [episodeId, playedAt, inboxAt],
      );
    });
  }

  Future<Map<String, ({Duration position, int updatedAt})>>
      getPodcastResumePositionsWithTimestamps() async {
    final rows = await (_db.select(_db.resumePositions)
          ..where((t) => t.trackId.like('pod:%')))
        .get();
    return {
      for (final r in rows)
        r.trackId: (
          position: Duration(milliseconds: r.positionMs),
          updatedAt: r.updatedAt,
        ),
    };
  }

  Future<void> saveResumePositionIfNewer(
    String trackId,
    Duration position,
    int updatedAt,
  ) async {
    await _db.transaction(() async {
      final existing = await (_db.select(_db.resumePositions)
            ..where((t) => t.trackId.equals(trackId)))
          .getSingleOrNull();
      if (existing != null &&
          (existing.updatedAt > updatedAt ||
              (existing.updatedAt == updatedAt &&
                  (existing.positionMs == 0 || position != Duration.zero)))) {
        return;
      }
      await _db.into(_db.resumePositions).insertOnConflictUpdate(
            ResumePositionsCompanion.insert(
              trackId: trackId,
              positionMs: position.inMilliseconds,
              updatedAt: updatedAt,
            ),
          );
    });
  }

  Stream<List<PodcastShow>> watchPodcasts() {
    return (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch()
        .map((rows) => rows.map(_podcastFromRow).toList());
  }

  Future<PodcastShowSettings> getShowSettings(String feedUrl) async {
    final row = await (_db.select(_db.podcasts)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return const PodcastShowSettings();
    return PodcastShowSettings(
      autoDownload: row.autoDownload,
      autoAddToInbox: row.autoAddToInbox,
      defaultSpeed: row.defaultSpeed,
    );
  }

  Future<Map<String, PodcastShowSettings>> getAllShowSettings() async {
    final rows = await _db.select(_db.podcasts).get();
    return {
      for (final r in rows)
        r.feedUrl: PodcastShowSettings(
          autoDownload: r.autoDownload,
          autoAddToInbox: r.autoAddToInbox,
          defaultSpeed: r.defaultSpeed,
        ),
    };
  }

  Future<void> saveShowSettings(
    String feedUrl, {
    bool? autoDownload,
    bool? autoAddToInbox,
    double? defaultSpeed,
  }) async {
    await (_db.update(_db.podcasts)..where((t) => t.feedUrl.equals(feedUrl)))
        .write(
      PodcastsCompanion(
        autoDownload:
            autoDownload != null ? Value(autoDownload) : const Value.absent(),
        autoAddToInbox: autoAddToInbox != null
            ? Value(autoAddToInbox)
            : const Value.absent(),
        defaultSpeed:
            defaultSpeed != null ? Value(defaultSpeed) : const Value.absent(),
        updatedAt: Value(_nowMs()),
      ),
    );
  }

  Future<PodcastHttpCache> getPodcastHttpCache(String feedUrl) async {
    final row = await (_db.select(_db.podcasts)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return const PodcastHttpCache();
    return PodcastHttpCache(
      etag: row.etag,
      lastModified: row.lastModified,
    );
  }

  Future<void> updatePodcastHttpCache(
    String feedUrl, {
    String? etag,
    String? lastModified,
  }) async {
    await (_db.update(_db.podcasts)..where((t) => t.feedUrl.equals(feedUrl)))
        .write(
      PodcastsCompanion(
        etag: etag != null ? Value(etag) : const Value.absent(),
        lastModified:
            lastModified != null ? Value(lastModified) : const Value.absent(),
      ),
    );
  }

  // --- Podcast Episodes Cache ---

  Future<void> replacePodcastEpisodes(
    String feedUrl,
    List<AudioTrack> episodes, {
    int maxEpisodes = 200,
  }) async {
    final now = _nowMs();
    final sorted = List<AudioTrack>.from(episodes)
      ..sort(
        (a, b) => (b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    final trimmed =
        sorted.length > maxEpisodes ? sorted.sublist(0, maxEpisodes) : sorted;
    await _db.transaction(() async {
      await (_db.delete(_db.podcastEpisodes)
            ..where((t) => t.feedUrl.equals(feedUrl)))
          .go();
      if (trimmed.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          _db.podcastEpisodes,
          [
            for (final ep in trimmed)
              PodcastEpisodesCompanion.insert(
                id: ep.id,
                feedUrl: feedUrl,
                title: ep.title,
                artist: ep.artist,
                album: Value(ep.album),
                artworkUrl: Value(ep.artworkUrl),
                externalUrl: Value(ep.externalUrl),
                durationMs: Value(ep.duration.inMilliseconds),
                description: Value(ep.description),
                publishedAtMs: Value(ep.publishedAt?.toUtc().millisecondsSinceEpoch),
                updatedAt: Value(now),
              ),
          ],
        );
      });
    });
  }

  Future<List<AudioTrack>> getCachedEpisodes(
    String feedUrl, {
    int limit = 200,
  }) async {
    final rows = await (_db.select(_db.podcastEpisodes)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)])
          ..limit(limit))
        .get();
    return rows.map(_episodeFromRow).toList();
  }

  Future<List<AudioTrack>> getAllCachedPodcastEpisodes() async {
    final rows = await (_db.select(_db.podcastEpisodes)
          ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
        .get();
    return rows.map(_episodeFromRow).toList();
  }

  /// Looks up the owning podcast show's configured default playback speed for
  /// [episodeId] (clamped to `[0.5, 3.0]`), or `null` if no setting exists.
  Future<double?> getEpisodeShowDefaultSpeed(
    String episodeId, {
    String? feedUrl,
    String? showTitle,
  }) async {
    var resolvedFeedUrl = feedUrl;
    if (resolvedFeedUrl == null || resolvedFeedUrl.isEmpty) {
      final epRow = await (_db.select(_db.podcastEpisodes)
            ..where((t) => t.id.equals(episodeId)))
          .getSingleOrNull();
      resolvedFeedUrl = epRow?.feedUrl;
    }
    if ((resolvedFeedUrl == null || resolvedFeedUrl.isEmpty) &&
        showTitle != null &&
        showTitle.trim().isNotEmpty) {
      final shows = await _db.select(_db.podcasts).get();
      final lower = showTitle.trim().toLowerCase();
      for (final s in shows) {
        if (s.title.trim().toLowerCase() == lower) {
          resolvedFeedUrl = s.feedUrl;
          break;
        }
      }
    }
    if (resolvedFeedUrl == null || resolvedFeedUrl.isEmpty) return null;
    final row = await (_db.select(_db.podcasts)
          ..where((t) => t.feedUrl.equals(resolvedFeedUrl!))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    return row.defaultSpeed.clamp(0.5, 3.0);
  }

  Stream<List<AudioTrack>> watchCachedInboxEpisodes(
    List<String> feedUrls, {
    int perShowLimit = 3,
    Map<String, EpisodeStateRecord>? episodeStates,
  }) {
    if (feedUrls.isEmpty) return Stream.value(const []);
    return (_db.select(_db.podcastEpisodes)
          ..where((t) => t.feedUrl.isIn(feedUrls))
          ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
        .watch()
        .map((rows) {
      final counts = <String, int>{};
      final result = <AudioTrack>[];
      for (final r in rows) {
        final st = episodeStates?[r.id];
        final isPinned = st?.inboxState == 1;
        if (!isPinned) {
          final seen = counts[r.feedUrl] ?? 0;
          if (seen >= perShowLimit) continue;
          counts[r.feedUrl] = seen + 1;
        }
        if (st?.inboxState == -1) continue;
        result.add(_episodeFromRow(r));
      }
      result.sort((a, b) {
        final ta = a.publishedAt;
        final tb = b.publishedAt;
        if (ta != null && tb != null) {
          final cmp = ta.compareTo(tb);
          if (cmp != 0) return cmp;
        } else if (ta != null) {
          return -1;
        } else if (tb != null) {
          return 1;
        }
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
      return result;
    });
  }

  // --- Episode States ---

  EpisodeStateRecord _episodeStateFromRow(EpisodeState r) => EpisodeStateRecord(
        episodeId: r.episodeId,
        played: r.played,
        inboxState: r.inboxState,
        updatedAt: r.updatedAt,
      );

  Future<Map<String, EpisodeStateRecord>> getEpisodeStates() async {
    final rows = await _db.select(_db.episodeStates).get();
    return {
      for (final r in rows) r.episodeId: _episodeStateFromRow(r),
    };
  }

  Stream<Map<String, EpisodeStateRecord>> watchEpisodeStates() {
    return _db.select(_db.episodeStates).watch().map(
          (rows) => {
            for (final r in rows) r.episodeId: _episodeStateFromRow(r),
          },
        );
  }

  Future<void> setEpisodePlayed(String episodeId, bool played) =>
      upsertEpisodeStateFromSync(
        episodeId: episodeId,
        played: played,
        updatedAt: _nowMs(),
        localEdit: true,
      );

  Future<void> setEpisodeInInbox(String episodeId, bool inInbox) =>
      upsertEpisodeStateFromSync(
        episodeId: episodeId,
        inboxState: inInbox ? 1 : -1,
        updatedAt: _nowMs(),
        localEdit: true,
      );

  Future<void> clearShowInbox(String feedUrl, {int keepLatest = 0}) async {
    final rows = await (_db.select(_db.podcastEpisodes)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
        .get();
    if (rows.isEmpty) return;
    final now = _nowMs();
    await _db.transaction(() async {
      for (var i = 0; i < rows.length; i++) {
        await upsertEpisodeStateFromSync(
          episodeId: rows[i].id,
          inboxState: i < keepLatest ? 0 : -1,
          updatedAt: now,
          localEdit: true,
        );
      }
    });
  }

  /// Marks episodes beyond the newest [keepLatest] as dismissed (`-1`) so
  /// subscribing to a show only puts its latest [keepLatest] episodes in the
  /// inbox. Existing explicit pins (`1`) and played states are preserved.
  Future<void> seedInitialShowInbox(
    String feedUrl, {
    int keepLatest = 3,
  }) async {
    final rows = await (_db.select(_db.podcastEpisodes)
          ..where((t) => t.feedUrl.equals(feedUrl))
          ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
        .get();
    if (rows.length <= keepLatest) return;
    final existing = await getEpisodeStates();
    final now = _nowMs();
    await _db.transaction(() async {
      for (var i = keepLatest; i < rows.length; i++) {
        final st = existing[rows[i].id];
        if (st != null && st.inboxState != 0) continue;
        await upsertEpisodeStateFromSync(
          episodeId: rows[i].id,
          inboxState: -1,
          updatedAt: now,
          localEdit: true,
        );
      }
    });
  }

  // --- Resume positions & Bookmarks ---

  Future<void> saveResumePosition(
    String trackId,
    Duration position, {
    String serverId = '',
  }) async {
    await _db.into(_db.resumePositions).insertOnConflictUpdate(
          ResumePositionsCompanion.insert(
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            updatedAt: _nowMs(),
          ),
        );
  }

  Future<Duration> getResumePosition(String trackId) async =>
      await findResumePosition(trackId) ?? Duration.zero;

  // A synchronized reset (zero) must not fall back to an older snapshot.
  Future<Duration?> findResumePosition(String trackId) async {
    final row = await (_db.select(_db.resumePositions)
          ..where((t) => t.trackId.equals(trackId))
          ..limit(1))
        .getSingleOrNull();
    if (row == null) return null;
    return Duration(milliseconds: row.positionMs);
  }

  Future<Map<String, Duration>> getAllResumePositions() async {
    final rows = await _db.select(_db.resumePositions).get();
    return {
      for (final r in rows) r.trackId: Duration(milliseconds: r.positionMs),
    };
  }

  Stream<Map<String, Duration>> watchAllResumePositions() {
    return _db.select(_db.resumePositions).watch().map(
          (rows) => {
            for (final r in rows) r.trackId: Duration(milliseconds: r.positionMs),
          },
        );
  }

  Stream<Map<String, ResumePositionRecord>> watchAllResumePositionRecords() {
    return _db.select(_db.resumePositions).watch().map(
          (rows) => {
            for (final r in rows)
              r.trackId: ResumePositionRecord(
                position: Duration(milliseconds: r.positionMs),
                updatedAt: r.updatedAt,
              ),
          },
        );
  }

  Future<List<({String trackId, Duration position, int updatedAt})>>
      getResumeHistoryEntries() async {
    final rows = await (_db.select(_db.resumePositions)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows
        .map(
          (r) => (
            trackId: r.trackId,
            position: Duration(milliseconds: r.positionMs),
            updatedAt: r.updatedAt,
          ),
        )
        .toList();
  }

  Future<void> saveBookmark({
    required String id,
    required String trackId,
    required Duration position,
    required String note,
    String serverId = '',
  }) async {
    await _db.into(_db.bookmarks).insertOnConflictUpdate(
          BookmarksCompanion.insert(
            id: id,
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: position.inMilliseconds,
            note: note,
            createdAt: _nowMs(),
          ),
        );
  }

  /// Sentinel `positionMs == -1` represents a whole-item bookmark (saved for later).
  static const int wholeItemPositionMs = -1;

  Future<List<Bookmark>> getAllBookmarks() async {
    return (_db.select(_db.bookmarks)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
  }

  Future<bool> hasWholeItemBookmark(String trackId) async {
    final row = await (_db.select(_db.bookmarks)
          ..where(
            (t) =>
                t.trackId.equals(trackId) &
                t.positionMs.equals(wholeItemPositionMs),
          )
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  Future<bool> toggleWholeItemBookmark(
    String trackId, {
    String serverId = '',
  }) async {
    final existing = await (_db.select(_db.bookmarks)
          ..where(
            (t) =>
                t.trackId.equals(trackId) &
                t.positionMs.equals(wholeItemPositionMs),
          )
          ..limit(1))
        .getSingleOrNull();
    if (existing != null) {
      await (_db.delete(_db.bookmarks)..where((t) => t.id.equals(existing.id)))
          .go();
      return false;
    }
    await _db.into(_db.bookmarks).insertOnConflictUpdate(
          BookmarksCompanion.insert(
            id: 'whole_$trackId',
            trackId: trackId,
            serverId: Value(serverId),
            positionMs: wholeItemPositionMs,
            note: '',
            createdAt: _nowMs(),
          ),
        );
    return true;
  }

  Future<List<Map<String, dynamic>>> getBookmarks(String trackId) async {
    final rows = await (_db.select(_db.bookmarks)
          ..where((t) => t.trackId.equals(trackId))
          ..orderBy([(t) => OrderingTerm.asc(t.positionMs)]))
        .get();
    return rows
        .map(
          (r) => {
            'id': r.id,
            'positionMs': r.positionMs,
            'note': r.note,
          },
        )
        .toList();
  }

  Future<void> deleteBookmark(String id) async {
    await (_db.delete(_db.bookmarks)..where((t) => t.id.equals(id))).go();
  }

  // --- Downloads ---

  Future<List<Download>> getDownloads() async {
    return (_db.select(_db.downloads)
          ..orderBy([(t) => OrderingTerm.desc(t.downloadedAt)]))
        .get();
  }

  Future<void> upsertDownload(DownloadsCompanion entry) async {
    await _db.into(_db.downloads).insertOnConflictUpdate(entry);
  }

  Future<void> deleteDownloadRecord(String trackId) async {
    await (_db.delete(_db.downloads)..where((t) => t.trackId.equals(trackId)))
        .go();
  }

  Future<void> deleteDownloadRecords(List<String> trackIds) async {
    if (trackIds.isEmpty) return;
    await (_db.delete(_db.downloads)..where((t) => t.trackId.isIn(trackIds)))
        .go();
  }

  Future<void> clearDownloadRecords() async {
    await _db.delete(_db.downloads).go();
  }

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
      await (_db.delete(_db.resumePositions)
            ..where((t) => t.trackId.like('pod:%').not()))
          .go();
      await (_db.delete(_db.bookmarks)
            ..where((t) => t.trackId.like('pod:%').not()))
          .go();
    });
  }

  // --- Albums & Audiobooks ---

  // Screen writes must not reset an in-flight sweep's mark on conflict.
  Value<int> _sweepMark(int generation) =>
      generation == 0 ? const Value.absent() : Value(generation);

  Future<void> upsertAlbums(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.albums,
        [
          for (final a in items)
            AlbumsCompanion.insert(
              id: a.id,
              serverId: Value(serverId),
              title: a.title,
              artist: a.artist,
              artistId: Value(a.artistId),
              artworkUrl: Value(a.artworkUrl),
              year: Value(a.year),
              kind: a.kind.name,
              source: Value(a.source.name),
              trackCount: Value(a.trackCount),
              durationMs: Value(a.duration.inMilliseconds),
              resumeMs: Value(a.resumePosition.inMilliseconds),
              syncGeneration: _sweepMark(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<void> replaceAudiobooks(
    List<AlbumItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    await _db.transaction(() async {
      await (_db.delete(_db.albums)
            ..where((t) => t.kind.equals(MediaKind.audiobook.name)))
          .go();
      if (items.isEmpty) return;
      final now = _nowMs();
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          _db.albums,
          [
            for (final a in items)
              AlbumsCompanion.insert(
                id: a.id,
                serverId: Value(serverId),
                title: a.title,
                artist: a.artist,
                artistId: Value(a.artistId),
                artworkUrl: Value(a.artworkUrl),
                year: Value(a.year),
                kind: a.kind.name,
                source: Value(a.source.name),
                trackCount: Value(a.trackCount),
                durationMs: Value(a.duration.inMilliseconds),
                resumeMs: Value(a.resumePosition.inMilliseconds),
                syncGeneration: Value(syncGeneration),
                updatedAt: Value(now),
              ),
          ],
        );
      });
    });
  }

  Future<int> pruneStaleAlbums(
    int syncGeneration, {
    required MediaKind kind,
  }) {
    return (_db.delete(_db.albums)
          ..where((t) =>
              t.kind.equals(kind.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<AlbumItem>> getAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows = await (_db.select(_db.albums)
          ..where((t) => t.kind.equals(kind.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit, offset: offset))
        .get();
    return rows.map(_albumFromRow).toList();
  }

  Stream<List<AlbumItem>> watchAlbums({
    MediaKind kind = MediaKind.music,
    int limit = 5000,
  }) {
    return (_db.select(_db.albums)
          ..where((t) => t.kind.equals(kind.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_albumFromRow).toList());
  }

  // --- Artists ---

  Future<void> upsertArtists(
    List<ArtistItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.artists,
        [
          for (final a in items)
            ArtistsCompanion.insert(
              id: a.id,
              serverId: Value(serverId),
              name: a.name,
              artworkUrl: Value(a.artworkUrl),
              source: Value(a.source.name),
              albumCount: Value(a.albumCount),
              syncGeneration: _sweepMark(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStaleArtists(int syncGeneration) {
    return (_db.delete(_db.artists)
          ..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<ArtistItem>> getArtists({
    int limit = 5000,
    int offset = 0,
  }) async {
    final rows = await (_db.select(_db.artists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))])
          ..limit(limit, offset: offset))
        .get();
    return rows.map(_artistFromRow).toList();
  }

  Stream<List<ArtistItem>> watchArtists({int limit = 5000}) {
    return (_db.select(_db.artists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_artistFromRow).toList());
  }

  // --- Playlists ---

  Future<void> upsertPlaylists(
    List<PlaylistItem> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.playlists,
        [
          for (final p in items)
            PlaylistsCompanion.insert(
              id: p.id,
              serverId: Value(serverId),
              name: p.name,
              artworkUrl: Value(p.artworkUrl),
              trackCount: Value(p.trackCount),
              durationMs: Value(p.duration.inMilliseconds),
              syncGeneration: _sweepMark(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStalePlaylists(int syncGeneration) {
    return (_db.delete(_db.playlists)
          ..where((t) => t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<PlaylistItem>> getPlaylists() async {
    final rows = await (_db.select(_db.playlists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
        .get();
    return rows.map(_playlistFromRow).toList();
  }

  Stream<List<PlaylistItem>> watchPlaylists() {
    return (_db.select(_db.playlists)
          ..orderBy([(t) => OrderingTerm.asc(t.name.collate(Collate.noCase))]))
        .watch()
        .map((rows) => rows.map(_playlistFromRow).toList());
  }

  // --- Tracks ---

  Future<void> upsertTracks(
    List<AudioTrack> items, {
    int syncGeneration = 0,
    String serverId = '',
  }) async {
    if (items.isEmpty) return;
    final now = _nowMs();
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(
        _db.tracks,
        [
          for (final t in items)
            TracksCompanion.insert(
              id: t.id,
              serverId: Value(serverId),
              title: t.title,
              artist: t.artist,
              album: Value(t.album),
              albumId: Value(t.albumId),
              artistId: Value(t.artistId),
              source: Value(t.source.name),
              externalUrl: Value(t.externalUrl),
              artworkUrl: Value(t.artworkUrl),
              durationMs: Value(t.duration.inMilliseconds),
              resumeMs: Value(t.resumePosition.inMilliseconds),
              kind: t.kind.name,
              isFavorite: Value(t.isFavorite),
              trackNumber: Value(t.trackNumber),
              normalizationGain: Value(t.normalizationGain),
              syncGeneration: _sweepMark(syncGeneration),
              updatedAt: Value(now),
            ),
        ],
      );
    });
  }

  Future<int> pruneStaleTracks(int syncGeneration) {
    return (_db.delete(_db.tracks)
          ..where((t) =>
              t.kind.equals(MediaKind.music.name) &
              t.syncGeneration.isSmallerThanValue(syncGeneration)))
        .go();
  }

  Future<List<AudioTrack>> getTracks({
    int limit = 100,
    int offset = 0,
    Map<String, String> headers = const {},
  }) async {
    final rows = await (_db.select(_db.tracks)
          ..where((t) => t.kind.equals(MediaKind.music.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit, offset: offset))
        .get();
    return rows.map(_trackFromRow).toList();
  }

  Stream<List<AudioTrack>> watchTracks({int limit = 5000}) {
    return (_db.select(_db.tracks)
          ..where((t) => t.kind.equals(MediaKind.music.name))
          ..orderBy([(t) => OrderingTerm.asc(t.title.collate(Collate.noCase))])
          ..limit(limit))
        .watch()
        .map((rows) => rows.map(_trackFromRow).toList());
  }

  Future<List<AudioTrack>> getAlbumTracks(
    String albumId, {
    Map<String, String> headers = const {},
  }) async {
    final rows = await (_db.select(_db.tracks)
          ..where((t) => t.albumId.equals(albumId))
          ..orderBy([
            (t) => OrderingTerm.asc(t.trackNumber),
            (t) => OrderingTerm.asc(t.title.collate(Collate.noCase)),
          ]))
        .get();
    return rows.map(_trackFromRow).toList();
  }

  // --- Search ---

  Future<SearchResults> searchLocal(
    String query, {
    Map<String, String> headers = const {},
  }) async {
    final q = query.trim();
    if (q.isEmpty) return const SearchResults();
    final pattern = '%$q%';

    final songRows = await (_db.select(_db.tracks)
          ..where((t) =>
              t.title.like(pattern) |
              t.artist.like(pattern) |
              t.album.like(pattern))
          ..limit(25))
        .get();

    final albumRows = await (_db.select(_db.albums)
          ..where((t) =>
              (t.title.like(pattern) | t.artist.like(pattern)) &
              t.kind.equals(MediaKind.music.name))
          ..limit(20))
        .get();

    final bookRows = await (_db.select(_db.albums)
          ..where((t) =>
              (t.title.like(pattern) | t.artist.like(pattern)) &
              t.kind.equals(MediaKind.audiobook.name))
          ..limit(20))
        .get();

    final artistRows = await (_db.select(_db.artists)
          ..where((t) => t.name.like(pattern))
          ..limit(20))
        .get();

    return SearchResults(
      songs: songRows.map(_trackFromRow).toList(),
      albums: albumRows.map(_albumFromRow).toList(),
      artists: artistRows.map(_artistFromRow).toList(),
      audiobooks: bookRows.map(_albumFromRow).toList(),
    );
  }

  // --- Disliked Tracks (Drift v5) ---

  Future<Set<String>> getDislikedTrackIds({bool includeDeleted = false}) async {
    final q = _db.select(_db.dislikedTracks);
    if (!includeDeleted) {
      q.where((t) => t.deleted.equals(false));
    }
    final rows = await q.get();
    return rows.map((r) => r.trackId).toSet();
  }

  Future<void> setTrackDisliked(String trackId, bool disliked) async {
    await _db.into(_db.dislikedTracks).insertOnConflictUpdate(
          DislikedTracksCompanion(
            trackId: Value(trackId),
            deleted: Value(!disliked),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  Future<void> upsertDislikedTrackIds(Iterable<String> ids) async {
    final now = _nowMs();
    await _db.batch((b) {
      for (final id in ids) {
        if (id.isEmpty) continue;
        b.insert(
          _db.dislikedTracks,
          DislikedTracksCompanion(
            trackId: Value(id),
            deleted: const Value(false),
            updatedAt: Value(now),
          ),
          mode: InsertMode.insertOrReplace,
        );
      }
    });
  }

  // --- Followed Artists (Drift v5) ---

  Future<List<String>> getFollowedArtists({bool includeDeleted = false}) async {
    final q = _db.select(_db.followedArtists)
      ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]);
    if (!includeDeleted) {
      q.where((t) => t.deleted.equals(false));
    }
    final rows = await q.get();
    return rows.map((r) => r.artistName).toList();
  }

  Future<void> setArtistFollowed(
    String artistName,
    bool followed, {
    String? artistId,
  }) async {
    final trimmed = artistName.trim();
    if (trimmed.isEmpty) return;
    final key = trimmed.toLowerCase();
    await _db.into(_db.followedArtists).insertOnConflictUpdate(
          FollowedArtistsCompanion(
            artistKey: Value(key),
            artistName: Value(trimmed),
            artistId: Value(artistId),
            deleted: Value(!followed),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  Future<void> replaceFollowedArtists(Iterable<String> names) async {
    final now = _nowMs();
    await _db.transaction(() async {
      await _db.delete(_db.followedArtists).go();
      await _db.batch((b) {
        for (final raw in names) {
          final trimmed = raw.trim();
          if (trimmed.isEmpty) continue;
          b.insert(
            _db.followedArtists,
            FollowedArtistsCompanion(
              artistKey: Value(trimmed.toLowerCase()),
              artistName: Value(trimmed),
              deleted: const Value(false),
              updatedAt: Value(now),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  // --- Pinned Items (Drift v5) ---

  Future<List<PinnedItem>> getPinnedItems() async {
    final rows = await (_db.select(_db.pinnedItemsTable)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();
    return rows.map((r) {
      final kind = PinnedItemKind.values.firstWhere(
        (k) => k.name == r.kind,
        orElse: () => PinnedItemKind.song,
      );
      return PinnedItem(
        id: r.itemId,
        kind: kind,
        title: r.title,
        subtitle: r.subtitle,
        artworkUrl: r.artworkUrl,
        artistId: r.artistId,
        albumId: r.albumId,
        feedUrl: r.feedUrl,
      );
    }).toList();
  }

  Future<void> setPinnedItem(PinnedItem item, bool pinned) async {
    final key = '${item.kind.name}:${item.id}';
    if (!pinned) {
      await (_db.delete(_db.pinnedItemsTable)
            ..where((t) => t.key.equals(key)))
          .go();
      return;
    }
    await _db.into(_db.pinnedItemsTable).insertOnConflictUpdate(
          PinnedItemsTableCompanion(
            key: Value(key),
            itemId: Value(item.id),
            kind: Value(item.kind.name),
            title: Value(item.title),
            subtitle: Value(item.subtitle),
            artworkUrl: Value(item.artworkUrl),
            artistId: Value(item.artistId),
            albumId: Value(item.albumId),
            feedUrl: Value(item.feedUrl),
            updatedAt: Value(_nowMs()),
          ),
        );
  }

  // ---- Smart Podcast Ad Skipping (Drift v6) ----

  Future<List<PodcastAdSegment>> getAdSegments(String episodeId) {
    return (_db.select(_db.podcastAdSegments)
          ..where((t) => t.episodeId.equals(episodeId))
          ..orderBy([(t) => OrderingTerm.asc(t.startMs)]))
        .get();
  }

  Stream<List<PodcastAdSegment>> watchAdSegments(String episodeId) {
    return (_db.select(_db.podcastAdSegments)
          ..where((t) => t.episodeId.equals(episodeId))
          ..orderBy([(t) => OrderingTerm.asc(t.startMs)]))
        .watch();
  }

  Future<void> upsertAdSegments(List<PodcastAdSegmentsCompanion> entries) async {
    if (entries.isEmpty) return;
    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.podcastAdSegments, entries);
    });
  }

  Future<void> setAdSegmentStatus(String id, String status) async {
    await (_db.update(_db.podcastAdSegments)..where((t) => t.id.equals(id)))
        .write(PodcastAdSegmentsCompanion(status: Value(status)));
  }

  Future<void> clearAutoAdSegments(String episodeId) async {
    await (_db.delete(_db.podcastAdSegments)
          ..where(
            (t) =>
                t.episodeId.equals(episodeId) &
                t.status.equals('active') &
                t.source.isNotValue('user_mark'),
          ))
        .go();
  }

  Future<void> addAdExample({
    required String id,
    required String feedUrl,
    required String episodeId,
    required bool isAd,
    required String snippet,
    required int startMs,
    required int endMs,
  }) async {
    await _db.into(_db.podcastAdExamples).insertOnConflictUpdate(
          PodcastAdExamplesCompanion.insert(
            id: id,
            feedUrl: feedUrl,
            episodeId: episodeId,
            isAd: isAd,
            snippet: snippet,
            startMs: startMs,
            endMs: endMs,
            createdAt: _nowMs(),
          ),
        );
  }

  Future<({List<PodcastAdExample> confirmed, List<PodcastAdExample> falsePositives})>
      getShowAdExamples(
    String feedUrl, {
    int confirmedLimit = 3,
    int falsePositiveLimit = 2,
  }) async {
    final confirmed = await (_db.select(_db.podcastAdExamples)
          ..where((t) => t.feedUrl.equals(feedUrl) & t.isAd.equals(true))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(confirmedLimit))
        .get();
    final falsePositives = await (_db.select(_db.podcastAdExamples)
          ..where((t) => t.feedUrl.equals(feedUrl) & t.isAd.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(falsePositiveLimit))
        .get();
    return (confirmed: confirmed, falsePositives: falsePositives);
  }

  Future<List<PodcastAdFingerprint>> getAllAdFingerprints() {
    return (_db.select(_db.podcastAdFingerprints)
          ..orderBy([(t) => OrderingTerm.desc(t.hitCount)]))
        .get();
  }

  Future<void> upsertAdFingerprint({
    required String id,
    required String feedUrl,
    required String episodeId,
    required String label,
    required int durationMs,
    required String signatureJson,
  }) async {
    await _db.into(_db.podcastAdFingerprints).insertOnConflictUpdate(
          PodcastAdFingerprintsCompanion.insert(
            id: id,
            feedUrl: feedUrl,
            episodeId: episodeId,
            label: label,
            durationMs: durationMs,
            signatureJson: signatureJson,
            createdAt: _nowMs(),
          ),
        );
  }

  Future<void> incrementFingerprintHit(String id) async {
    final existing = await (_db.select(_db.podcastAdFingerprints)
          ..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    if (existing == null) return;
    await (_db.update(_db.podcastAdFingerprints)..where((t) => t.id.equals(id)))
        .write(PodcastAdFingerprintsCompanion(hitCount: Value(existing.hitCount + 1)));
  }

  Future<PodcastShowPrior?> getShowPrior(String feedUrl) {
    return (_db.select(_db.podcastShowPriors)
          ..where((t) => t.feedUrl.equals(feedUrl)))
        .getSingleOrNull();
  }

  Future<void> upsertShowPrior(PodcastShowPriorsCompanion entry) async {
    await _db.into(_db.podcastShowPriors).insertOnConflictUpdate(entry);
  }

  Future<PodcastLocalTranscript?> getLocalTranscript(String episodeId) {
    return (_db.select(_db.podcastLocalTranscripts)
          ..where((t) => t.episodeId.equals(episodeId)))
        .getSingleOrNull();
  }

  Stream<PodcastLocalTranscript?> watchLocalTranscript(String episodeId) {
    return (_db.select(_db.podcastLocalTranscripts)
          ..where((t) => t.episodeId.equals(episodeId)))
        .watchSingleOrNull();
  }

  /// Reactive map of analyzed podcast episode IDs to active ad count.
  /// Any episode present in `podcastLocalTranscripts` or `podcastAdSegments`
  /// is included (with count `0` if checked and clean).
  Stream<Map<String, int>> watchAdAnalyzedEpisodeCounts() {
    return _db.customSelect(
      '''
      SELECT episode_id, 0 AS ad_count FROM podcast_local_transcripts
      UNION ALL
      SELECT episode_id, SUM(CASE WHEN status = 'active' THEN 1 ELSE 0 END) AS ad_count
      FROM podcast_ad_segments
      GROUP BY episode_id
      ''',
      readsFrom: {_db.podcastLocalTranscripts, _db.podcastAdSegments},
    ).watch().map((rows) {
      final out = <String, int>{};
      for (final row in rows) {
        final id = row.read<String>('episode_id');
        final count = row.read<int>('ad_count');
        out[id] = (out[id] ?? 0) + count;
      }
      return out;
    });
  }

  Future<Set<String>> getAdAnalyzedEpisodeIds() async {
    final rows = await _db.customSelect(
      '''
      SELECT episode_id FROM podcast_local_transcripts
      UNION
      SELECT DISTINCT episode_id FROM podcast_ad_segments
      ''',
    ).get();
    return rows.map((r) => r.read<String>('episode_id')).toSet();
  }

  Future<void> upsertLocalTranscript({
    required String episodeId,
    required String source,
    required List<TranscriptCue> cues,
    String offsetSummary = '',
  }) async {
    final payload = jsonEncode([
      for (final c in cues)
        {
          's': c.startTime.inMilliseconds,
          't': c.text,
          if (c.speaker != null && c.speaker!.isNotEmpty) 'sp': c.speaker,
        },
    ]);
    await _db.into(_db.podcastLocalTranscripts).insertOnConflictUpdate(
          PodcastLocalTranscriptsCompanion.insert(
            episodeId: episodeId,
            source: source,
            cuesJson: payload,
            offsetSummary: Value(offsetSummary),
            updatedAt: _nowMs(),
          ),
        );
  }

  static List<TranscriptCue> decodeTranscriptCues(String cuesJson) {
    try {
      final decoded = jsonDecode(cuesJson);
      if (decoded is! List) return const [];
      final out = <TranscriptCue>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final s = (item['s'] as num?)?.toInt() ?? 0;
        final t = (item['t'] as String?) ?? '';
        if (t.trim().isEmpty) continue;
        final sp = item['sp'] as String?;
        out.add(
          TranscriptCue(
            startTime: Duration(milliseconds: s < 0 ? 0 : s),
            text: t,
            speaker: sp,
          ),
        );
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<void> clearAllAdSkipData() async {
    await _db.transaction(() async {
      await _db.delete(_db.podcastAdSegments).go();
      await _db.delete(_db.podcastAdExamples).go();
      await _db.delete(_db.podcastAdFingerprints).go();
      await _db.delete(_db.podcastShowPriors).go();
      await _db.delete(_db.podcastLocalTranscripts).go();
    });
  }

  // --- Track favorite local update & offline-first mutations ---

  Future<void> setTrackFavorite(String trackId, bool isFavorite) async {
    await (_db.update(_db.tracks)..where((t) => t.id.equals(trackId)))
        .write(TracksCompanion(isFavorite: Value(isFavorite)));
  }

  Future<int> enqueuePendingMutation(
    String type,
    Map<String, dynamic> payload,
  ) async {
    if (type == 'toggle_favorite') {
      final itemId = payload['itemId'] as String?;
      if (itemId != null && itemId.isNotEmpty) {
        final existing = await (_db.select(_db.pendingMutations)
              ..where((t) => t.type.equals('toggle_favorite')))
            .get();
        for (final row in existing) {
          try {
            final decoded = jsonDecode(row.payloadJson);
            if (decoded is Map && decoded['itemId'] == itemId) {
              await (_db.delete(_db.pendingMutations)
                    ..where((t) => t.id.equals(row.id)))
                  .go();
            }
          } catch (_) {}
        }
      }
    }
    return _db.into(_db.pendingMutations).insert(
          PendingMutationsCompanion.insert(
            type: type,
            payloadJson: jsonEncode(payload),
            createdAt: _nowMs(),
          ),
        );
  }

  Future<List<PendingMutation>> getPendingMutations() {
    return (_db.select(_db.pendingMutations)
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();
  }

  Future<void> deletePendingMutation(int id) async {
    await (_db.delete(_db.pendingMutations)..where((t) => t.id.equals(id)))
        .go();
  }

  Stream<int> watchPendingMutationCount() {
    final countExp = _db.pendingMutations.id.count();
    final query = _db.selectOnly(_db.pendingMutations)..addColumns([countExp]);
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  Future<int> getPendingMutationCount() async {
    final countExp = _db.pendingMutations.id.count();
    final query = _db.selectOnly(_db.pendingMutations)..addColumns([countExp]);
    final row = await query.getSingle();
    return row.read(countExp) ?? 0;
  }
}
