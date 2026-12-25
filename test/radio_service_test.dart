import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/radio_service.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seed = AudioTrack(
  id: '00112233445566778899aabbccddeeff',
  title: 'Seed',
  artist: '',
  album: '',
  kind: MediaKind.music,
);

class _RadioAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  int status = 200;
  List<Map<String, Object>> items = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({
        'Name': 'Seed Radio',
        'Source': 'audiomuse+jellyfin',
        'Items': items,
      }),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppStorage storage;
  late LibraryDb db;
  late _RadioAdapter adapter;
  late RadioService service;
  late Set<String> downloaded;

  setUp(() async {
    const session = JellyfinSession(
      serverUrl: 'https://fixture.invalid',
      userId: 'fixture-user',
      username: 'fixture',
      accessToken: 'fixture-token',
      deviceId: 'fixture-device',
    );
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(
      await SharedPreferences.getInstance(),
      session: session,
    );
    db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    adapter = _RadioAdapter();
    final dio = Dio()..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));
    final jellyfin = JellyfinClient(dio: dio)..setSession(session);
    final plugin = JanthinaPluginClient(
      jellyfin: jellyfin,
      db: db,
      storage: storage,
    );
    downloaded = {};
    service = RadioService(
      jellyfin: jellyfin,
      pluginClient: plugin,
      libraryDb: db,
      storage: storage,
      isDownloaded: downloaded.contains,
    );
  });

  test(
    'only the last three distinct completed songs inform radio, not the seed',
    () async {
      final ids = List.generate(4, (i) => i.toString().padLeft(32, 'a'));
      for (final id in [...ids, ids.last, _seed.id]) {
        service.recordCompletion(
          AudioTrack(id: id, title: '', artist: '', kind: MediaKind.music),
        );
      }
      service.recordCompletion(
        AudioTrack(
          id: ids.first,
          title: '',
          artist: '',
          kind: MediaKind.podcast,
        ),
      );
      await service.fetchAutoplayTracks(_seed);
      expect(
        adapter.requests.single.data['recentCompletedIds'],
        ids.skip(1).toList(),
      );
    },
  );

  test(
    'radio posts its seed and uses parsed, deduplicated engine tracks',
    () async {
      await db.setTrackDisliked('hidden', true);
      adapter.items = [
        {'Id': '00112233-4455-6677-8899-AABBCCDDEEFF'},
        {'Id': 'hidden'},
        {'Id': 'one', 'Title': 'One', 'RunTimeTicks': 10000000},
        {'Id': 'one'},
        {'Id': 'two'},
      ];

      final result = await service.fetchRadio(_seed);
      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.uri.path, '/Janthina/Recommendations/Radio');
      expect(request.data, {'seedItemId': _seed.id, 'limit': 25});
      expect(result?.source, 'audiomuse+jellyfin');
      expect(result?.tracks.map((t) => t.id), ['one', 'two']);
      expect(result?.tracks.first.duration, const Duration(seconds: 1));
    },
  );

  test('empty engine selection ends autoplay without Instant Mix', () async {
    expect(await service.fetchAutoplayTracks(_seed), isEmpty);
    expect(adapter.requests.single.uri.path, '/Janthina/Recommendations/Radio');
  });

  for (final status in [404, 500]) {
    test('HTTP $status never triggers unfiltered radio', () async {
      adapter.status = status;
      expect(await service.fetchAutoplayTracks(_seed), isEmpty);
      expect(
        adapter.requests.single.uri.path,
        '/Janthina/Recommendations/Radio',
      );
    });
  }

  test('manual radio and autoplay share an in-flight selection', () async {
    adapter.items = [
      {'Id': 'selected'},
    ];
    final manual = service.fetchRadio(_seed);
    final autoplay = service.fetchAutoplayTracks(_seed);
    expect((await manual)?.tracks.single.id, 'selected');
    expect((await autoplay).single.id, 'selected');
    expect(adapter.requests, hasLength(1));
  });

  test(
    'offline uses only cached downloaded tracks from the same seed',
    () async {
      adapter.items = [
        {'Id': 'downloaded'},
        {'Id': 'not-downloaded'},
        {'Id': 'newly-disliked'},
        {'Id': 'aaaabbbbccccddddeeeeffff00001111'},
      ];
      downloaded.addAll([
        'downloaded',
        'newly-disliked',
        'aaaabbbbccccddddeeeeffff00001111',
      ]);
      expect((await service.fetchAutoplayTracks(_seed)).length, 4);
      await db.setTrackDisliked('newly-disliked', true);
      await storage.saveRecommendationExclusions({
        (kind: 'song', id: 'aaaabbbbccccddddeeeeffff00001111'),
      });
      await storage.saveSettings(
        storage.loadSettings().copyWith(offlineMode: true),
      );

      expect((await service.fetchAutoplayTracks(_seed)).map((t) => t.id), [
        'downloaded',
      ]);
      const otherSeed = AudioTrack(
        id: 'other-seed',
        title: 'Other seed',
        artist: '',
        kind: MediaKind.music,
      );
      expect(await service.fetchAutoplayTracks(otherSeed), isEmpty);
      downloaded.clear();
      expect(await service.fetchAutoplayTracks(_seed), isEmpty);
      expect(adapter.requests, hasLength(1));
    },
  );

  test(
    'radio resolves dashed plugin GUIDs against Jellyfin download IDs',
    () async {
      const localId = 'aaaabbbbccccddddeeeeffff00001111';
      adapter.items = [
        {'Id': 'aaaabbbb-cccc-dddd-eeee-ffff00001111'},
      ];
      downloaded.add(localId);
      expect(await service.fetchAutoplayTracks(_seed), hasLength(1));
      await storage.saveSettings(
        storage.loadSettings().copyWith(offlineMode: true),
      );
      expect((await service.fetchAutoplayTracks(_seed)).single.id, localId);
    },
  );

  test('a new artist exclusion invalidates cached guest appearances', () async {
    adapter.items = [
      {'Id': 'duet'},
    ];
    downloaded.add('duet');
    expect(await service.fetchAutoplayTracks(_seed), hasLength(1));
    await storage.saveCachedSpeedDial(null, 'options', {'tiles': []});
    await storage.saveRecommendationExclusions({
      (kind: 'artist', id: _seed.id),
    });
    await storage.saveSettings(
      storage.loadSettings().copyWith(offlineMode: true),
    );
    expect(await service.fetchAutoplayTracks(_seed), isEmpty);
    expect(storage.loadCachedSpeedDial(null, 'options'), isNull);
  });

  test('excluding a seed also stops its cached offline radio', () async {
    adapter.items = [
      {'Id': 'downloaded'},
    ];
    downloaded.add('downloaded');
    expect(await service.fetchAutoplayTracks(_seed), hasLength(1));
    await storage.saveRecommendationExclusions({(kind: 'song', id: _seed.id)});
    await storage.saveSettings(
      storage.loadSettings().copyWith(offlineMode: true),
    );
    expect(await service.fetchAutoplayTracks(_seed), isEmpty);
    expect(adapter.requests, hasLength(1));
  });

  test(
    'empty online refresh clears the offline selection for that seed',
    () async {
      adapter.items = [
        {'Id': 'old'},
      ];
      downloaded.add('old');
      expect(await service.fetchAutoplayTracks(_seed), hasLength(1));
      adapter.items = [];
      expect(await service.fetchAutoplayTracks(_seed), isEmpty);
      await storage.saveSettings(
        storage.loadSettings().copyWith(offlineMode: true),
      );
      expect(await service.fetchAutoplayTracks(_seed), isEmpty);
      expect(adapter.requests, hasLength(2));
    },
  );

  test(
    'a changed Christmas window retires cached radio and autoplay',
    () async {
      adapter.items = [
        {'Id': 'selected'},
      ];
      downloaded.add('selected');
      expect(await service.fetchAutoplayTracks(_seed), hasLength(1));
      await storage.saveSettings(
        storage.loadSettings().copyWith(
          offlineMode: true,
          christmasEndMonth: 1,
          christmasEndDay: 6,
        ),
      );
      expect(await service.fetchRadio(_seed), isNull);
      expect(await service.fetchAutoplayTracks(_seed), isEmpty);
      expect(adapter.requests, hasLength(1));
    },
  );
}
