part of 'library_db.dart';

mixin _LibraryDbPodcastsMixin on _LibraryDbCore, _LibraryDbPlaybackMixin {
  Future<void> upsertPodcast(PodcastShow show) async {
    final now = _LibraryDbCore._nowMs();
    await _db
        .into(_db.podcasts)
        .insert(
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
    final now = _LibraryDbCore._nowMs();
    await (_db.update(
      _db.podcasts,
    )..where((t) => t.feedUrl.equals(show.feedUrl))).write(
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
    final row =
        await (_db.select(_db.podcasts)
              ..where((t) => t.feedUrl.equals(feedUrl))
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  Future<void> deletePodcast(String feedUrl) async {
    await _db.transaction(() async {
      await (_db.delete(
        _db.podcasts,
      )..where((t) => t.feedUrl.equals(feedUrl))).go();
      await (_db.delete(
        _db.podcastEpisodes,
      )..where((t) => t.feedUrl.equals(feedUrl))).go();
    });
  }

  Future<bool> deletePodcastFromSync(String feedUrl, int updatedAt) =>
      _db.transaction(() async {
        final row = await (_db.select(
          _db.podcasts,
        )..where((t) => t.feedUrl.equals(feedUrl))).getSingleOrNull();
        if (row != null && row.updatedAt > updatedAt) return false;
        await deletePodcast(feedUrl);
        return true;
      });

  Future<List<PodcastShow>> getPodcasts() async {
    final rows = await (_db.select(
      _db.podcasts,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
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
    final row = await _db
        .customSelect(
          'SELECT seq FROM podcast_sync_cursor WHERE version = ?',
          variables: [Variable.withInt(version)],
        )
        .getSingleOrNull();
    return row?.read<int>('seq') == saved ? saved : 0;
  }

  Future<void> checkpointPodcastSync(
    int version,
    int seq,
  ) => _db.customStatement(
    'INSERT OR REPLACE INTO podcast_sync_cursor(version, seq) VALUES (?, ?)',
    [version, seq],
  );

  Future<List<Podcast>> getPodcastRows() async {
    return (_db.select(
      _db.podcasts,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
  }

  Future<void> upsertPodcastFromSync({
    required PodcastShow show,
    required bool autoDownload,
    required bool autoAddToInbox,
    required double defaultSpeed,
    required int updatedAt,
  }) async {
    final existing =
        await (_db.select(_db.podcasts)
              ..where((t) => t.feedUrl.equals(show.feedUrl))
              ..limit(1))
            .getSingleOrNull();
    if (existing != null && existing.updatedAt > updatedAt) return;
    await _db
        .into(_db.podcasts)
        .insertOnConflictUpdate(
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

  Future<
    (Map<String, EpisodeStateRecord>, Map<String, ({int played, int inbox})>)
  >
  getEpisodeSyncSnapshot() => _db.transaction(() async {
    return (await getEpisodeStates(), await _getEpisodeClocks());
  });

  Future<Map<String, ({int played, int inbox})>> _getEpisodeClocks() async {
    await _ensureEpisodeClocks();
    final rows = await _db
        .customSelect('SELECT * FROM podcast_episode_clocks')
        .get();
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
      final existing = await (_db.select(
        _db.episodeStates,
      )..where((t) => t.episodeId.equals(episodeId))).getSingleOrNull();
      final clock = await _db
          .customSelect(
            'SELECT * FROM podcast_episode_clocks WHERE episode_id = ?',
            variables: [Variable.withString(episodeId)],
          )
          .getSingleOrNull();
      final legacy = existing?.updatedAt ?? 0;
      final oldPlayed = clock?.read<int>('played_at') ?? legacy;
      final oldInbox = clock?.read<int>('inbox_at') ?? legacy;
      int revision(int previous, int? remote) =>
          localEdit && updatedAt <= previous
          ? previous + 1
          : remote ?? updatedAt;
      final p = revision(oldPlayed, playedUpdatedAt);
      final i = revision(oldInbox, inboxUpdatedAt);
      final setPlayed = played != null && p > oldPlayed;
      final setInbox = inboxState != null && i > oldInbox;
      if (!setPlayed && !setInbox) return;
      final playedAt = setPlayed ? p : oldPlayed;
      final inboxAt = setInbox ? i : oldInbox;
      await _db
          .into(_db.episodeStates)
          .insertOnConflictUpdate(
            EpisodeStatesCompanion.insert(
              episodeId: episodeId,
              played: Value(setPlayed ? played : existing?.played ?? false),
              inboxState: Value(
                setInbox ? inboxState : existing?.inboxState ?? 0,
              ),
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
    final rows = await (_db.select(
      _db.resumePositions,
    )..where((t) => t.trackId.like('pod:%'))).get();
    return {
      for (final r in rows)
        r.trackId: (
          position: Duration(milliseconds: r.positionMs),
          updatedAt: r.updatedAt,
        ),
    };
  }

  Stream<List<PodcastShow>> watchPodcasts() {
    return (_db.select(_db.podcasts)
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch()
        .map((rows) => rows.map(_podcastFromRow).toList());
  }

  Future<PodcastShowSettings> getShowSettings(String feedUrl) async {
    final row =
        await (_db.select(_db.podcasts)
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
    await (_db.update(
      _db.podcasts,
    )..where((t) => t.feedUrl.equals(feedUrl))).write(
      PodcastsCompanion(
        autoDownload: autoDownload != null
            ? Value(autoDownload)
            : const Value.absent(),
        autoAddToInbox: autoAddToInbox != null
            ? Value(autoAddToInbox)
            : const Value.absent(),
        defaultSpeed: defaultSpeed != null
            ? Value(defaultSpeed)
            : const Value.absent(),
        updatedAt: Value(_LibraryDbCore._nowMs()),
      ),
    );
  }

  Future<PodcastHttpCache> getPodcastHttpCache(String feedUrl) async {
    final row =
        await (_db.select(_db.podcasts)
              ..where((t) => t.feedUrl.equals(feedUrl))
              ..limit(1))
            .getSingleOrNull();
    if (row == null) return const PodcastHttpCache();
    return PodcastHttpCache(etag: row.etag, lastModified: row.lastModified);
  }

  Future<void> updatePodcastHttpCache(
    String feedUrl, {
    String? etag,
    String? lastModified,
  }) async {
    await (_db.update(
      _db.podcasts,
    )..where((t) => t.feedUrl.equals(feedUrl))).write(
      PodcastsCompanion(
        etag: etag != null ? Value(etag) : const Value.absent(),
        lastModified: lastModified != null
            ? Value(lastModified)
            : const Value.absent(),
      ),
    );
  }

  // --- Podcast Episodes Cache ---

  Future<void> replacePodcastEpisodes(
    String feedUrl,
    List<AudioTrack> episodes, {
    int maxEpisodes = 200,
  }) async {
    final now = _LibraryDbCore._nowMs();
    final sorted = List<AudioTrack>.from(episodes)
      ..sort(
        (a, b) => (b.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.publishedAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    final trimmed = sorted.length > maxEpisodes
        ? sorted.sublist(0, maxEpisodes)
        : sorted;
    await _db.transaction(() async {
      await (_db.delete(
        _db.podcastEpisodes,
      )..where((t) => t.feedUrl.equals(feedUrl))).go();
      if (trimmed.isEmpty) return;
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(_db.podcastEpisodes, [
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
              publishedAtMs: Value(
                ep.publishedAt?.toUtc().millisecondsSinceEpoch,
              ),
              updatedAt: Value(now),
            ),
        ]);
      });
    });
  }

  Future<List<AudioTrack>> getCachedEpisodes(
    String feedUrl, {
    int limit = 200,
  }) async {
    final rows =
        await (_db.select(_db.podcastEpisodes)
              ..where((t) => t.feedUrl.equals(feedUrl))
              ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)])
              ..limit(limit))
            .get();
    return rows.map(_episodeFromRow).toList();
  }

  Future<List<AudioTrack>> getAllCachedPodcastEpisodes() async {
    final rows = await (_db.select(
      _db.podcastEpisodes,
    )..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)])).get();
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
      final epRow = await (_db.select(
        _db.podcastEpisodes,
      )..where((t) => t.id.equals(episodeId))).getSingleOrNull();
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
    final row =
        await (_db.select(_db.podcasts)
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
    return {for (final r in rows) r.episodeId: _episodeStateFromRow(r)};
  }

  Stream<Map<String, EpisodeStateRecord>> watchEpisodeStates() {
    return _db
        .select(_db.episodeStates)
        .watch()
        .map(
          (rows) => {
            for (final r in rows) r.episodeId: _episodeStateFromRow(r),
          },
        );
  }

  Future<void> setEpisodePlayed(String episodeId, bool played) =>
      upsertEpisodeStateFromSync(
        episodeId: episodeId,
        played: played,
        updatedAt: _LibraryDbCore._nowMs(),
        localEdit: true,
      );

  Future<void> setEpisodeInInbox(String episodeId, bool inInbox) =>
      upsertEpisodeStateFromSync(
        episodeId: episodeId,
        inboxState: inInbox ? 1 : -1,
        updatedAt: _LibraryDbCore._nowMs(),
        localEdit: true,
      );

  Future<void> clearShowInbox(String feedUrl, {int keepLatest = 0}) async {
    final rows =
        await (_db.select(_db.podcastEpisodes)
              ..where((t) => t.feedUrl.equals(feedUrl))
              ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
            .get();
    if (rows.isEmpty) return;
    final now = _LibraryDbCore._nowMs();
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
    final rows =
        await (_db.select(_db.podcastEpisodes)
              ..where((t) => t.feedUrl.equals(feedUrl))
              ..orderBy([(t) => OrderingTerm.desc(t.publishedAtMs)]))
            .get();
    if (rows.length <= keepLatest) return;
    final existing = await getEpisodeStates();
    final now = _LibraryDbCore._nowMs();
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
}
