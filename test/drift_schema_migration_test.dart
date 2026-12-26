import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/storage/app_database.dart';

void main() {
  test('AppDatabase v9 creates all core tables and indexes cleanly', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final rows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
        .get();
    final tables = rows.map((r) => r.read<String>('name')).toSet();

    expect(
      tables,
      containsAll([
        'albums',
        'tracks',
        'playlists',
        'podcasts',
        'podcast_episodes',
        'downloads',
        'podcast_ad_segments',
        'podcast_local_transcripts',
        'pending_mutations',
      ]),
    );
    final idxRows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final indexes = idxRows.map((r) => r.read<String>('name')).toSet();
    expect(
      indexes,
      containsAll([
        'idx_downloads_downloaded_at',
        'idx_downloads_kind',
        'idx_episode_states_inbox',
        'idx_resume_positions_updated',
      ]),
    );
    final ver = await db.customSelect('PRAGMA user_version').getSingle();
    expect(ver.read<int>('user_version'), 9);
  });

  test('AppDatabase migrates v1 podcasts schema to v9 preserving rows and creating indexes', () async {
    final executor = NativeDatabase.memory(
      setup: (rawDb) {
        rawDb.execute('''
          CREATE TABLE podcasts (
            feed_url TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            author TEXT NOT NULL,
            artwork_url TEXT,
            description TEXT,
            auto_download INTEGER NOT NULL DEFAULT 0,
            auto_add_to_inbox INTEGER NOT NULL DEFAULT 1,
            default_speed REAL NOT NULL DEFAULT 1.0,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL DEFAULT 0,
            server_id TEXT NOT NULL DEFAULT ''
          );
        ''');
        rawDb.execute('''
          CREATE TABLE episode_states (
            episode_id TEXT NOT NULL PRIMARY KEY,
            feed_url TEXT NOT NULL,
            played INTEGER NOT NULL DEFAULT 0,
            in_inbox INTEGER NOT NULL DEFAULT 1,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL DEFAULT 0
          );
        ''');
        rawDb.execute('''
          CREATE TABLE resume_positions (
            track_id TEXT NOT NULL PRIMARY KEY,
            position_ms INTEGER NOT NULL DEFAULT 0,
            updated_at INTEGER NOT NULL DEFAULT 0
          );
        ''');
        rawDb.execute('''
          CREATE TABLE albums (
            id TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'music',
            updated_at INTEGER NOT NULL DEFAULT 0
          );
        ''');
        rawDb.execute('''
          CREATE TABLE tracks (
            id TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            album_id TEXT,
            kind TEXT NOT NULL DEFAULT 'music',
            updated_at INTEGER NOT NULL DEFAULT 0
          );
        ''');
        rawDb.execute('''
          CREATE TABLE downloads (
            track_id TEXT NOT NULL PRIMARY KEY,
            title TEXT NOT NULL,
            artist TEXT NOT NULL,
            kind TEXT NOT NULL DEFAULT 'music'
          );
        ''');
        rawDb.execute('''
          CREATE TABLE bookmarks (
            id TEXT NOT NULL PRIMARY KEY,
            track_id TEXT NOT NULL,
            position_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            created_at INTEGER NOT NULL
          );
        ''');
        rawDb.execute('''
          INSERT INTO podcasts (feed_url, title, author)
          VALUES ('https://example.com/feed.xml', 'Test Show', 'Host');
        ''');
        rawDb.execute('PRAGMA user_version = 1;');
      },
    );

    final db = AppDatabase(executor);
    addTearDown(db.close);

    final ver = await db.customSelect('PRAGMA user_version').getSingle();
    expect(ver.read<int>('user_version'), 9);

    final idxRows = await db
        .customSelect("SELECT name FROM sqlite_master WHERE type = 'index'")
        .get();
    final indexes = idxRows.map((r) => r.read<String>('name')).toSet();
    expect(
      indexes,
      containsAll([
        'idx_downloads_downloaded_at',
        'idx_downloads_kind',
        'idx_episode_states_inbox',
        'idx_resume_positions_updated',
      ]),
    );

    final shows = await db.customSelect('SELECT * FROM podcasts').get();
    expect(shows, hasLength(1));
    expect(shows.first.read<String>('title'), 'Test Show');
    expect(shows.first.data.containsKey('etag'), isTrue);
    expect(shows.first.data.containsKey('last_modified'), isTrue);
    expect(shows.first.data.containsKey('last_refreshed_at'), isTrue);

    final tables =
        (await db
                .customSelect(
                  "SELECT name FROM sqlite_master WHERE type = 'table'",
                )
                .get())
            .map((r) => r.read<String>('name'))
            .toSet();
    expect(
      tables,
      containsAll([
        'podcast_episodes',
        'podcast_ad_segments',
        'podcast_local_transcripts',
        'pending_mutations',
      ]),
    );
  });
}
