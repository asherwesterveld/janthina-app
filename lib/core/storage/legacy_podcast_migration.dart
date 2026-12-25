import 'package:drift/drift.dart';

import '../podcasts/podcast_service.dart' show PodcastService;

// v2 persisted the hash of the GUID or, in its absence, the enclosure.
// The GUID itself was never stored. Only use the URL if the old hash proves
// that it really was the seed, not merely because the episode has a URL.
Future<void> migrateLegacyPodcastIds(GeneratedDatabase db) async {
  final episodes = await db.customSelect('''
    SELECT e.id, e.feed_url, e.external_url FROM podcast_episodes e
    LEFT JOIN downloads d ON d.track_id = e.id
    WHERE e.external_url IS NOT NULL
      AND (d.track_id IS NULL OR
           (d.kind = 'podcast' AND d.title = e.title AND d.artist = e.artist))
      AND e.id NOT IN (SELECT id FROM tracks)
      AND e.external_url NOT IN (
        SELECT external_url FROM podcast_episodes WHERE external_url IS NOT NULL
        GROUP BY external_url HAVING COUNT(*) > 1
      )
  ''').get();
  await db.customStatement('''
    CREATE TEMP TABLE podcast_id_map (old_id TEXT PRIMARY KEY, new_id TEXT NOT NULL)
  ''');
  await db.batch((batch) {
    for (final episode in episodes) {
      final id = episode.read<String>('id');
      final feed = episode.read<String>('feed_url').trim();
      final url = episode.read<String>('external_url');
      if (feed.isEmpty || url.trim().isEmpty) continue;
      if (PodcastService.stableEpisodeId(url) != id) continue;
      batch.customStatement('INSERT INTO podcast_id_map VALUES (?, ?)', [
        id,
        PodcastService.stableEpisodeId('$feed|$url'),
      ]);
    }
  });

  // Decide against the original database, not the order in which we rewrite
  // tables. An occupied target (even an orphan reference) is not a merge.
  await db.customStatement('''
    DELETE FROM podcast_id_map WHERE new_id IN (
      SELECT new_id FROM podcast_id_map GROUP BY new_id HAVING COUNT(*) > 1
      UNION ALL SELECT id FROM podcast_episodes
      UNION ALL SELECT episode_id FROM episode_states
      UNION ALL SELECT track_id FROM downloads
      UNION ALL SELECT track_id FROM resume_positions
      UNION ALL SELECT track_id FROM bookmarks
      UNION ALL SELECT id FROM tracks
    )
  ''');

  for (final (table, key, scope) in const [
    ('podcast_episodes', 'id', '1'),
    ('episode_states', 'episode_id', '1'),
    ('downloads', 'track_id', "kind = 'podcast'"),
    ('resume_positions', 'track_id', "track_id LIKE 'pod:%'"),
    ('bookmarks', 'track_id', "track_id LIKE 'pod:%'"),
  ]) {
    // Keep all columns (including paths and timestamps) for offline recovery,
    // but never expose unresolved IDs to normal reads or synchronization.
    final unresolved =
        '$scope AND $key NOT IN (SELECT old_id FROM podcast_id_map)';
    await db.customStatement('''
      CREATE TABLE legacy_pre_v3_$table AS SELECT * FROM $table WHERE $unresolved
    ''');
    await db.customStatement('DELETE FROM $table WHERE $unresolved');
    await db.customStatement('''
      UPDATE $table SET $key = (SELECT new_id FROM podcast_id_map WHERE old_id = $key)
      WHERE $scope AND $key IN (SELECT old_id FROM podcast_id_map)
    ''');
  }
  // A 304 would leave archived episodes missing from the live cache.
  // Invalidate only affected feeds, without recording a subscription edit.
  await db.customStatement('''
    UPDATE podcasts SET etag = NULL, last_modified = NULL
    WHERE feed_url IN (SELECT feed_url FROM legacy_pre_v3_podcast_episodes)
  ''');
  await db.customStatement('DROP TABLE podcast_id_map');
}
