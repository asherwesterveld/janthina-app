import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/core/storage/library_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _item(String id, {String? name}) => {
  'Id': id,
  'Name': name ?? id,
};

List<Map<String, dynamic>> _items(String prefix, int count) => [
  for (var i = 0; i < count; i++) _item('$prefix-$i'),
];

class _CatalogAdapter implements HttpClientAdapter {
  _CatalogAdapter(this.catalog);

  final Map<String, List<Map<String, dynamic>>> catalog;
  FutureOr<void> Function(String, int, Map<String, dynamic>)? intercept;
  final offsets = <String, List<int>>{};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final query = options.queryParameters;
    final String key;
    if (options.path.endsWith('/Views')) {
      key = 'Views';
    } else if (options.path.endsWith('/AlbumArtists')) {
      key = 'Artists';
    } else if (options.path.endsWith('/Items')) {
      key =
          query['ParentId'] == 'books' &&
              query['IncludeItemTypes'] == 'MusicAlbum'
          ? 'BookAlbums'
          : query['IncludeItemTypes'] as String;
    } else {
      throw StateError('Unexpected fixture request: ${options.uri}');
    }
    final start = query['StartIndex'] as int? ?? 0;
    final requested = query['Limit'] as int? ?? 500;
    final limit = requested.clamp(1, 200);
    (offsets[key] ??= []).add(start);
    final rows = catalog[key] ?? [];
    final data = <String, dynamic>{
      'Items': rows.skip(start).take(limit).toList(),
      'StartIndex': start,
      if (query['EnableTotalRecordCount'] != false)
        'TotalRecordCount': rows.length,
    };
    await intercept?.call(key, start, data);
    return ResponseBody.fromString(
      jsonEncode(data),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<
  ({
    LibraryRepository repository,
    LibraryDb db,
    AppDatabase appDb,
    AppStorage storage,
  })
>
_incrementalFixture(_CatalogAdapter adapter) async {
  SharedPreferences.setMockInitialValues({});
  final storage = AppStorage(await SharedPreferences.getInstance());
  final dio = Dio()..httpClientAdapter = adapter;
  final client = JellyfinClient(dio: dio)
    ..setSession(
      const JellyfinSession(
        serverUrl: 'https://fixture.invalid',
        userId: 'fixture-user',
        username: 'fixture',
        accessToken: 'fixture-token',
        deviceId: 'fixture-device',
      ),
    );
  final appDb = AppDatabase(NativeDatabase.memory());
  final db = LibraryDb.forTesting(appDb);
  addTearDown(() => dio.close(force: true));
  addTearDown(db.close);
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  await storage.setLastFullWarmSyncMs(
    nowMs - const Duration(hours: 3).inMilliseconds,
  );
  await storage.setLastWarmSyncMs(
    nowMs - const Duration(hours: 3).inMilliseconds,
  );
  return (
    repository: LibraryRepository(jellyfin: client, db: db, storage: storage),
    db: db,
    appDb: appDb,
    storage: storage,
  );
}

({LibraryRepository repository, LibraryDb db}) _fixture(
  _CatalogAdapter adapter,
) {
  final dio = Dio()..httpClientAdapter = adapter;
  final client = JellyfinClient(dio: dio)
    ..setSession(
      const JellyfinSession(
        serverUrl: 'https://fixture.invalid',
        userId: 'fixture-user',
        username: 'fixture',
        accessToken: 'fixture-token',
        deviceId: 'fixture-device',
      ),
    );
  final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
  addTearDown(() => dio.close(force: true));
  addTearDown(db.close);
  return (repository: LibraryRepository(jellyfin: client, db: db), db: db);
}

AlbumItem _book(String id, {String title = 'Cached book'}) => AlbumItem(
  id: id,
  title: title,
  artist: 'Author',
  kind: MediaKind.audiobook,
);

void main() {
  test(
    'a capped audiobook screen refresh keeps the rest of the cache',
    () async {
      final rows = _items('book', 201);
      final adapter = _CatalogAdapter({'AudioBook': rows});
      final (:repository, :db) = _fixture(adapter);
      await db.upsertAlbums([
        for (final row in rows) _book(row['Id'] as String),
      ], syncGeneration: 1);

      final updated = db
          .watchAlbums(kind: MediaKind.audiobook)
          .firstWhere((books) => books.any((book) => book.title == 'book-0'));
      expect((await repository.getAudiobooks()).length, 201);
      await updated;
      final cached = await db.getAlbums(kind: MediaKind.audiobook);
      expect(cached.map((book) => book.id), contains('book-200'));
      expect(cached, hasLength(201));
    },
  );

  test(
    'full sweep follows server caps through exact boundaries and empty',
    () async {
      final adapter = _CatalogAdapter({
        'MusicAlbum': _items('album', 201),
        'Artists': _items('artist', 201),
        'Playlist': _items('list', 400),
        'AudioBook': _items('book', 501),
        'Audio': _items('song', 201),
      });
      final (:repository, :db) = _fixture(adapter);
      await db.upsertAlbums([_book('obsolete')]);
      await repository.warmSync(force: true);
      expect(await db.getAlbums(), hasLength(201));
      expect(await db.getArtists(), hasLength(201));
      expect(await db.getPlaylists(), hasLength(400));
      expect(await db.getTracks(limit: 500), hasLength(201));
      expect(adapter.offsets['AudioBook'], [0, 200, 400]);
      final books = await db.getAlbums(kind: MediaKind.audiobook);
      expect(books, hasLength(501));
      expect(books.map((b) => b.id), contains('book-500'));

      adapter.catalog.clear();
      await repository.warmSync(force: true);
      expect(await db.getAlbums(), isEmpty);
      expect(await db.getArtists(), isEmpty);
      expect(await db.getPlaylists(), isEmpty);
      expect(await db.getAlbums(kind: MediaKind.audiobook), isEmpty);
      expect(await db.getTracks(), isEmpty);
    },
  );

  test(
    'grouping waits for all chapters and folders, not a screen slice',
    () async {
      final adapter = _CatalogAdapter({
        'Views': [_item('books')],
        'AudioBook': [
          {..._item('chapter1'), 'ParentId': 'volume'},
          ..._items('single', 501),
          {..._item('chapter2'), 'ParentId': 'volume'},
        ],
        'Folder': [
          ..._items('other', 500),
          {..._item('author'), 'ParentId': 'books'},
          {..._item('volume'), 'ParentId': 'author'},
        ],
      });
      final (:repository, :db) = _fixture(adapter);
      await repository.warmSync(force: true);
      final books = await db.getAlbums(kind: MediaKind.audiobook);
      expect(books, hasLength(502));
      expect(books.singleWhere((b) => b.id == 'volume').trackCount, 2);
      expect(adapter.offsets['Folder'], [0, 200, 400]);

      adapter.catalog['BookAlbums'] = _items('album-book', 501);
      await repository.warmSync(force: true);
      final albums = await db.getAlbums(kind: MediaKind.audiobook);
      expect(albums, hasLength(1003));
      expect(albums.singleWhere((b) => b.id == 'volume').trackCount, 2);
      expect(albums.map((a) => a.id), contains('album-book-500'));
      expect(adapter.offsets['AudioBook'], [0, 200, 400, 0, 200, 400]);
    },
  );

  final faults = <String, void Function(Map<String, dynamic>)>{
    'transport failure': (_) => throw StateError('fixture failure'),
    'missing items': (data) => data.remove('Items'),
    'missing count': (data) => data.remove('TotalRecordCount'),
    'changed count': (data) => data['TotalRecordCount'] = 500,
    'wrong offset': (data) => data['StartIndex'] = 0,
    'premature empty': (data) => data['Items'] = [],
    'repeated page': (data) => data['Items'] = _items('folder', 200),
    'blank id': (data) => data['Items'] = [_item(' ')],
    'oversized page': (data) => data['Items'] = _items('extra', 302),
  };
  for (final fault in faults.entries) {
    test('no pruning on middle folder page: ${fault.key}', () async {
      final adapter =
          _CatalogAdapter({
              'Views': [_item('books')],
              'Folder': _items('folder', 501),
              'AudioBook': [_item('new')],
            })
            ..intercept = (key, start, data) {
              if (key == 'Folder' && start == 200) fault.value(data);
            };
      final (:repository, :db) = _fixture(adapter);
      await db.upsertAlbums([_book('saved')]);
      await repository.warmSync(force: true);
      expect(adapter.offsets['Folder'], [0, 200]);
      final cached = await db.getAlbums(kind: MediaKind.audiobook);
      expect(cached.map((a) => a.id), ['saved']);
    });
  }

  test('failed library discovery cannot authorize an empty sweep', () async {
    final adapter = _CatalogAdapter({})
      ..intercept = (key, start, data) {
        if (key == 'Views') throw StateError('offline');
      };
    final (:repository, :db) = _fixture(adapter);
    await db.upsertAlbums([_book('saved')]);
    await repository.warmSync(force: true);
    expect(await db.getAlbums(kind: MediaKind.audiobook), isNotEmpty);
  });

  test('detaching on the final response cancels pruning', () async {
    final adapter = _CatalogAdapter({});
    final (:repository, :db) = _fixture(adapter);
    adapter.intercept = (key, start, data) {
      if (key == 'Audio') repository.jellyfin.setSession(null);
    };
    await db.upsertAlbums([_book('saved')]);
    await repository.warmSync(force: true);
    expect(await db.getAlbums(kind: MediaKind.audiobook), isNotEmpty);
  });

  test('screen upsert does not erase a full sweep mark before prune', () async {
    final adapter = _CatalogAdapter({
      'AudioBook': [_item('book')],
    });
    final (:repository, :db) = _fixture(adapter);
    await db.upsertAlbums([_book('obsolete')]);
    adapter.intercept = (key, start, data) async {
      if (key != 'Audio') return;
      await db.upsertAlbums([_book('book', title: 'Refreshed')]);
    };
    await repository.warmSync(force: true);
    final cached = await db.getAlbums(kind: MediaKind.audiobook);
    expect(cached.map((a) => a.title), ['Refreshed']);
  });

  group('incremental warmSync (needsFullSweep == false)', () {
    test('paginates >200 playlists and >200 audiobooks, passes serverId, and prunes stale rows', () async {
      final adapter = _CatalogAdapter({
        'MusicAlbum': [_item('recent-album')],
        'Audio': [_item('recent-song')],
        'Playlist': _items('list', 405),
        'AudioBook': _items('book', 450),
      });
      final (:repository, :db, :appDb, :storage) = await _incrementalFixture(
        adapter,
      );

      // Seed cached music album (to satisfy hasCachedAlbums -> needsFullSweep == false)
      // plus stale playlist and stale audiobook that should be pruned after full pagination.
      await db.upsertAlbums([
        const AlbumItem(
          id: 'cached-music-album',
          title: 'Cached Music Album',
          artist: 'Artist',
        ),
        _book('stale-book'),
      ], serverId: 'https://fixture.invalid');
      await db.upsertPlaylists([
        const PlaylistItem(id: 'stale-list', name: 'Stale Playlist'),
      ], serverId: 'https://fixture.invalid');

      await repository.warmSync();

      expect(adapter.offsets['Playlist'], [0, 200, 400]);
      expect(adapter.offsets['AudioBook'], [0, 200, 400]);

      final playlists = await db.getPlaylists();
      expect(playlists, hasLength(405));
      expect(playlists.map((p) => p.id), contains('list-404'));
      expect(playlists.map((p) => p.id), isNot(contains('stale-list')));

      final books = await db.getAlbums(kind: MediaKind.audiobook);
      expect(books, hasLength(450));
      expect(books.map((b) => b.id), contains('book-449'));
      expect(books.map((b) => b.id), isNot(contains('stale-book')));

      // Cached music album is NOT pruned during incremental sync.
      final musicAlbums = await db.getAlbums();
      expect(musicAlbums.map((a) => a.id), contains('cached-music-album'));

      // Verify serverId was persisted on playlists, audiobooks, albums, and tracks.
      final plRows = await appDb.select(appDb.playlists).get();
      expect(
        plRows.every((r) => r.serverId == 'https://fixture.invalid'),
        isTrue,
      );
      final bookRows = await (appDb.select(
        appDb.albums,
      )..where((t) => t.kind.equals(MediaKind.audiobook.name))).get();
      expect(
        bookRows.every((r) => r.serverId == 'https://fixture.invalid'),
        isTrue,
      );
    });

    test('does not prune stale playlists or audiobooks when pagination fails mid-way', () async {
      final adapter =
          _CatalogAdapter({
              'MusicAlbum': [_item('recent-album')],
              'Audio': [_item('recent-song')],
              'Playlist': _items('list', 405),
              'AudioBook': _items('book', 450),
            })
            ..intercept = (key, start, data) {
              if (key == 'AudioBook' && start == 200) {
                throw StateError('network drop mid-pagination');
              }
            };
      final (:repository, :db, :appDb, :storage) = await _incrementalFixture(
        adapter,
      );

      await db.upsertAlbums([
        const AlbumItem(
          id: 'cached-music-album',
          title: 'Cached Music Album',
          artist: 'Artist',
        ),
        _book('stale-book'),
      ], serverId: 'https://fixture.invalid');
      await db.upsertPlaylists([
        const PlaylistItem(id: 'stale-list', name: 'Stale Playlist'),
      ], serverId: 'https://fixture.invalid');

      await repository.warmSync();

      expect(adapter.offsets['AudioBook'], [0, 200]);
      expect(
        (await db.getPlaylists()).map((p) => p.id),
        contains('stale-list'),
      );
      expect(
        (await db.getAlbums(kind: MediaKind.audiobook)).map((b) => b.id),
        contains('stale-book'),
      );
    });

    test('does not prune stale playlists or audiobooks if session changes before prune', () async {
      final adapter = _CatalogAdapter({
        'MusicAlbum': [_item('recent-album')],
        'Audio': [_item('recent-song')],
        'Playlist': _items('list', 250),
        'AudioBook': _items('book', 250),
      });
      final (:repository, :db, :appDb, :storage) = await _incrementalFixture(
        adapter,
      );

      adapter.intercept = (key, start, data) {
        if (key == 'AudioBook' && start == 200) {
          repository.jellyfin.setSession(null);
        }
      };

      await db.upsertAlbums([
        const AlbumItem(
          id: 'cached-music-album',
          title: 'Cached Music Album',
          artist: 'Artist',
        ),
        _book('stale-book'),
      ], serverId: 'https://fixture.invalid');
      await db.upsertPlaylists([
        const PlaylistItem(id: 'stale-list', name: 'Stale Playlist'),
      ], serverId: 'https://fixture.invalid');

      await repository.warmSync();

      expect(
        (await db.getPlaylists()).map((p) => p.id),
        contains('stale-list'),
      );
      expect(
        (await db.getAlbums(kind: MediaKind.audiobook)).map((b) => b.id),
        contains('stale-book'),
      );
    });
  });
}
