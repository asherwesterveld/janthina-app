import 'dart:io';

import 'package:drift/drift.dart' show MigrationStrategy;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';

const _feed = 'https://show.example/rss';
const _audio = 'https://media.example/1.mp3';
// v2 (6a59bf9): FNV-1a of the enclosure URL when RSS supplied no GUID.
const _oldId = 'pod:aa62e812e40085fa';
final _newId = PodcastService.stableEpisodeId('$_feed|$_audio');

// Create a real pre-index database, close it, then let normal Drift opening
// drive the upgrade. The other tables had the same columns in v2 as in v5.
class _LegacyDatabase extends AppDatabase {
  _LegacyDatabase(File file, this.version) : super(NativeDatabase(file));

  final int version;

  @override
  int get schemaVersion => version;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createTable(albums);
      await m.createTable(artists);
      await m.createTable(playlists);
      await m.createTable(tracks);
      await m.createTable(resumePositions);
      await m.createTable(bookmarks);
      await m.createTable(downloads);
      await m.createTable(episodeStates);
      await customStatement('''
            CREATE TABLE podcasts (
              feed_url TEXT NOT NULL PRIMARY KEY, title TEXT NOT NULL,
              author TEXT NOT NULL, artwork_url TEXT, description TEXT,
              auto_download INTEGER NOT NULL DEFAULT 0,
              auto_add_to_inbox INTEGER NOT NULL DEFAULT 1,
              default_speed REAL NOT NULL DEFAULT 1.0,
              updated_at INTEGER NOT NULL DEFAULT 0
            )
          ''');
      if (version == 2) {
        await m.addColumn(podcasts, podcasts.etag);
        await m.addColumn(podcasts, podcasts.lastModified);
        await m.createTable(podcastEpisodes);
      }
    },
  );
}

Future<File> _fixture(
  Future<void> Function(AppDatabase) seed, {
  int version = 2,
}) async {
  final dir = await Directory.systemTemp.createTemp('janthina-legacy-');
  addTearDown(() => dir.delete(recursive: true));
  final file = File('${dir.path}/library.sqlite');
  final old = _LegacyDatabase(file, version);
  try {
    await old.customStatement('''
      INSERT INTO podcasts (feed_url, title, author, updated_at)
      VALUES ('$_feed', 'Show', 'Host', 15)
    ''');
    await seed(old);
  } finally {
    await old.close();
  }
  return file;
}

Future<void> _episode(AppDatabase db, String id) async {
  await db.customStatement(
    '''
    INSERT INTO podcast_episodes (id, feed_url, title, artist, external_url,
                                  description, published_at_ms, updated_at)
    VALUES (?, '$_feed', 'Episode', 'Show', '$_audio', 'notes', 12, 13)
  ''',
    [id],
  );
  await _references(db, id);
}

Future<void> _references(AppDatabase db, String id) async {
  await db.customStatement('INSERT INTO episode_states VALUES (?, 1, -1, 21)', [
    id,
  ]);
  await db.customStatement(
    '''
    INSERT INTO downloads (track_id, title, artist, relative_path, size_bytes,
                           kind, is_smart, downloaded_at, updated_at)
    VALUES (?, 'Episode', 'Show', 'downloads/original.mp3', 300, 'podcast', 1, 22, 23)
  ''',
    [id],
  );
  await db.customStatement(
    '''
    INSERT INTO resume_positions VALUES (?, 'device', 45000, 24)
  ''',
    [id],
  );
  await db.customStatement(
    '''
    INSERT INTO bookmarks VALUES ('mark', ?, 'device', 44000, 'note', 25)
  ''',
    [id],
  );
}

void main() {
  test(
    'v2 interruption rolls back schema and rows for a clean retry',
    () async {
      final file = await _fixture((db) async {
        await _episode(db, _oldId);
        await db.customStatement('''
        CREATE TRIGGER interrupt BEFORE UPDATE ON bookmarks BEGIN
          SELECT RAISE(ABORT, 'fixture interruption');
        END
      ''');
      });
      final failed = AppDatabase(NativeDatabase(file));
      try {
        await expectLater(
          failed.select(failed.podcastEpisodes).get(),
          throwsA(predicate((e) => '$e'.contains('fixture interruption'))),
        );
      } finally {
        await failed.close();
      }
      final old = _LegacyDatabase(file, 2);
      try {
        expect((await old.select(old.podcastEpisodes).getSingle()).id, _oldId);
        await old.customStatement('DROP TRIGGER interrupt');
      } finally {
        await old.close();
      }
      final retry = AppDatabase(NativeDatabase(file));
      addTearDown(retry.close);
      expect((await retry.select(retry.bookmarks).getSingle()).trackId, _newId);
    },
  );

  test('v2 invalidates HTTP validators for incomplete feed caches', () async {
    final file = await _fixture((db) async {
      await _episode(db, 'pod:8880d58138e879f8');
      await db.customStatement('''
        UPDATE podcasts SET etag = 'stale', last_modified = 'old'
      ''');
    });
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final show = await db.select(db.podcasts).getSingle();
    expect(show.etag, isNull);
    expect(show.lastModified, isNull);
    expect(show.updatedAt, 15);
  });

  test(
    'v2 refuses a destination occupied only by another resume row',
    () async {
      final file = await _fixture((db) async {
        await _episode(db, _oldId);
        await db.customStatement(
          '''
        INSERT INTO resume_positions VALUES (?, 'other', 7000, 99)
      ''',
          [_newId],
        );
      });
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      expect(await db.select(db.podcastEpisodes).get(), isEmpty);
      expect(await db.select(db.episodeStates).get(), isEmpty);
      expect(await db.select(db.resumePositions).get(), isEmpty);
      final saved = await db
          .customSelect('SELECT * FROM legacy_pre_v3_resume_positions')
          .get();
      expect(
        {for (final r in saved) r.data['track_id']: r.data['position_ms']},
        {_oldId: 45000, _newId: 7000},
      );
    },
  );

  test(
    'v2 refuses conflicting show evidence without blocking unrelated episodes',
    () async {
      const otherAudio = 'https://media.example/other.mp3';
      final file = await _fixture((db) async {
        await _episode(db, _oldId);
        // The v2 primary key allowed another feed to replace a cached episode
        // while its download still belonged to the first show.
        await db.customStatement(
          "UPDATE downloads SET artist = 'Different show'",
        );
        await db.customStatement(
          '''
        INSERT INTO podcast_episodes (id, feed_url, title, artist, external_url)
        VALUES (?, '$_feed', 'Second', 'Show', '$otherAudio')
      ''',
          [PodcastService.stableEpisodeId(otherAudio)],
        );
      });
      final db = AppDatabase(NativeDatabase(file));
      addTearDown(db.close);
      final live = await db.select(db.podcastEpisodes).getSingle();
      expect(live.id, PodcastService.stableEpisodeId('$_feed|$otherAudio'));
      expect(await db.select(db.episodeStates).get(), isEmpty);
      expect(await db.select(db.downloads).get(), isEmpty);
      final saved = await db
          .customSelect('SELECT * FROM legacy_pre_v3_downloads')
          .getSingle();
      expect(saved.data['artist'], 'Different show');
      expect(saved.data['track_id'], _oldId);
    },
  );

  for (final version in [1, 2]) {
    test(
      'v$version preserves unresolved records outside live tables',
      () async {
        const id = 'pod:8880d58138e879f8'; // Hash of an opaque, unsaved GUID.
        final file = await _fixture((db) async {
          if (version == 2) {
            await _episode(db, id);
          } else {
            await _references(db, id);
          }
          await db.customStatement('''
          INSERT INTO downloads (track_id, title, artist, relative_path, size_bytes,
                                 kind, downloaded_at, updated_at)
          VALUES ('book', 'Book', 'Reader', 'book.mp3', 400, 'audiobook', 30, 31)
        ''');
          await db.customStatement(
            "INSERT INTO resume_positions VALUES ('book', '', 10, 12)",
          );
          await db.customStatement(
            "INSERT INTO bookmarks VALUES ('b', 'book', '', 9, 'read', 11)",
          );
        }, version: version);
        final db = AppDatabase(NativeDatabase(file));
        addTearDown(db.close);
        expect(await db.select(db.episodeStates).get(), isEmpty);
        expect(await db.select(db.podcastEpisodes).get(), isEmpty);
        expect((await db.select(db.downloads).getSingle()).trackId, 'book');
        expect(
          (await db.select(db.resumePositions).getSingle()).trackId,
          'book',
        );
        expect((await db.select(db.bookmarks).getSingle()).trackId, 'book');
        expect((await db.select(db.podcasts).getSingle()).feedUrl, _feed);

        Future<Map<String, dynamic>> recovery(String table) async =>
            (await db
                    .customSelect('SELECT * FROM legacy_pre_v3_$table')
                    .getSingle())
                .data;
        if (version == 2) {
          final episode = await recovery('podcast_episodes');
          expect(episode['id'], id);
          expect(episode['feed_url'], _feed);
          expect(episode['external_url'], _audio);
          expect(episode['description'], 'notes');
        }
        expect(await recovery('episode_states'), {
          'episode_id': id,
          'played': 1,
          'inbox_state': -1,
          'updated_at': 21,
        });
        final download = await recovery('downloads');
        expect(download['track_id'], id);
        expect(download['relative_path'], 'downloads/original.mp3');
        expect(download['is_smart'], 1);
        expect(download['size_bytes'], 300);
        expect(await recovery('resume_positions'), {
          'track_id': id,
          'server_id': 'device',
          'position_ms': 45000,
          'updated_at': 24,
        });
        expect((await recovery('bookmarks'))['note'], 'note');
      },
    );
  }

  test(
    'v2 rekeys a verified enclosure and its references across reopen',
    () async {
      final file = await _fixture((db) => _episode(db, _oldId));
      for (var i = 0; i < 2; i++) {
        final db = AppDatabase(NativeDatabase(file));
        try {
          final ep = await db.select(db.podcastEpisodes).getSingle();
          expect(ep.id, _newId);
          expect(ep.externalUrl, _audio);
          expect(ep.description, 'notes');
          expect(ep.updatedAt, 13);
          final state = await db.select(db.episodeStates).getSingle();
          expect(state.episodeId, _newId);
          expect(state.played, isTrue);
          expect(state.inboxState, -1);
          expect(state.updatedAt, 21);
          final download = await db.select(db.downloads).getSingle();
          expect(download.trackId, _newId);
          expect(download.relativePath, 'downloads/original.mp3');
          expect(download.isSmart, isTrue);
          expect(download.updatedAt, 23);
          final position = await db.select(db.resumePositions).getSingle();
          expect(position.trackId, _newId);
          expect(position.positionMs, 45000);
          expect(position.updatedAt, 24);
          final mark = await db.select(db.bookmarks).getSingle();
          expect(mark.trackId, _newId);
          expect(mark.note, 'note');
          final show = await db.select(db.podcasts).getSingle();
          expect(show.updatedAt, 15);
          expect(show.lastRefreshedAt, 0);
        } finally {
          await db.close();
        }
      }
    },
  );
}
