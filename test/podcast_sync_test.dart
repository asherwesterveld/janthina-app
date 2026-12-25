import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const feed = 'https://fixture.invalid/feed';
  late LibraryDb db;
  late AppStorage storage;
  late JanthinaPluginClient plugin;
  late List<Map<String, dynamic>> requests;
  late Map<String, dynamic> reply;
  late String path;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    requests = [];
    reply = {'serverTimeMs': 7, 'subscriptions': [], 'episodeStates': []};
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (req, handler) {
          requests.add(req.data as Map<String, dynamic>);
          path = req.uri.path;
          handler.resolve(
            Response(requestOptions: req, data: reply, statusCode: 200),
          );
        },
      ),
    );
    final client = JellyfinClient(dio: dio)
      ..setSession(
        const JellyfinSession(
          serverUrl: 'https://fixture.invalid',
          userId: 'u1',
          username: 'user',
          accessToken: 'fixture',
          deviceId: 'dev1',
        ),
      );
    plugin = JanthinaPluginClient(jellyfin: client, db: db, storage: storage);
  });

  test('never send sparse fields to the legacy whole-row endpoint', () async {
    await db.setEpisodeInInbox('pod:episode', true);
    await plugin.syncPodcasts();
    expect(path, '/Janthina/podcasts/sync/v2');
  });

  test(
    'HTTP 200 refresh cannot outrank another device’s unsubscribe',
    () async {
      await db.upsertPodcastFromSync(
        show: const PodcastShow(feedUrl: feed, title: 'Old', author: ''),
        autoDownload: false,
        autoAddToInbox: true,
        defaultSpeed: 1,
        updatedAt: 1000,
      );
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (req, handler) {
            handler.resolve(
              Response<String>(
                requestOptions: req,
                statusCode: 200,
                headers: Headers.fromMap({
                  'etag': ['v2'],
                  'last-modified': ['Wed, 21 Oct 2015 07:28:00 GMT'],
                }),
                data: '<rss><channel><title>New</title></channel></rss>',
              ),
            );
          },
        ),
      );
      await PodcastService(dio: dio).refreshFeedIntoDb(feed, db);
      expect((await db.getPodcastHttpCache(feed)).etag, 'v2');
      expect((await db.getPodcastRows()).single.title, 'New');
      reply['subscriptions'] = [
        {'feedUrl': feed, 'isDeleted': true, 'updatedAt': 2000},
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.single['subscriptions'].single['updatedAt'], 1000);
      expect(await db.hasPodcast(feed), isFalse);
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.last['subscriptions'].single['isDeleted'], isTrue);
      expect(requests.last['subscriptions'].single['updatedAt'], 2000);
    },
  );

  test('stale delete replay cannot weaken a newer local tombstone', () async {
    await storage.recordDeletedPodcast(feed, 300);
    reply['subscriptions'] = [
      {'feedUrl': feed, 'isDeleted': true, 'updatedAt': 100},
    ];
    expect(await plugin.syncPodcasts(), isTrue);
    expect(storage.getDeletedPodcastTombstones()[feed], 300);
    reply['subscriptions'] = [
      {'feedUrl': feed, 'isDeleted': false, 'updatedAt': 300},
    ];
    expect(await plugin.syncPodcasts(), isTrue);
    expect(await db.hasPodcast(feed), isFalse);
    expect(storage.getDeletedPodcastTombstones()[feed], 300);
  });

  test(
    'only a successful v2 reconciliation can seed a sequence cursor',
    () async {
      await storage.setLastPodcastSyncMs(1700000000000);
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.single['sinceMs'], 0);
      expect(requests.single['cursorVersion'], 2);
      // An old server can still return timestamps. Do not certify those as seq.
      reply['CursorVersion'] = 2;
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.last['sinceMs'], 0);
      reply['serverTimeMs'] = 0;
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.last['sinceMs'], 7);
      expect(storage.getLastPodcastSyncMs(), 0);
      expect(await plugin.syncPodcasts(), isTrue);
      expect(requests.last['sinceMs'], 0);
    },
  );

  test(
    'remote completion beats stale progress without borrowing inbox time',
    () async {
      const id = 'pod:ep';
      await db.saveResumePositionIfNewer(id, const Duration(seconds: 45), 100);
      await db.setEpisodeInInbox(id, true);
      reply['cursorVersion'] = 2;
      reply['episodeStates'] = [
        {
          'episodeId': id,
          'played': true,
          'playedUpdatedAt': 200,
          'positionMs': 0,
          'positionUpdatedAt': 200,
          'updatedAt': 200,
        },
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(await db.getResumePosition(id), Duration.zero);
      final state = (await db.getEpisodeStates())[id]!;
      expect(state.played, isTrue);
      expect(state.inboxState, 1);
      final first = requests.first['episodeStates'].single;
      expect(first['positionUpdatedAt'], 100);
      expect(first.containsKey('played'), isFalse);
      await db.setEpisodeInInbox(id, false);
      expect(await plugin.syncPodcasts(), isTrue);
      final second = requests.last['episodeStates'].single;
      expect(second['positionMs'], 0);
      expect(second['positionUpdatedAt'], 200);
      expect(second['playedUpdatedAt'], 200);
      expect(second['inboxUpdatedAt'], greaterThan(200));
      expect(second['inboxState'], -1);
      expect(await db.getResumePosition(id), Duration.zero);
    },
  );

  test(
    'local completion emits a durable zero, never revived by equal replay',
    () async {
      const id = 'pod:local';
      await db.saveResumePositionIfNewer(id, const Duration(seconds: 45), 100);
      await db.setEpisodePlayed(id, true);
      expect(await db.getResumePosition(id), Duration.zero);
      expect(await plugin.syncPodcasts(), isTrue);
      final state = requests.single['episodeStates'].single;
      expect(state['positionMs'], 0);
      expect(state['positionUpdatedAt'], state['playedUpdatedAt']);
      expect(state.containsKey('inboxState'), isFalse);
      reply['episodeStates'] = [
        {
          'episodeId': id,
          'positionMs': 45000,
          'updatedAt': state['playedUpdatedAt'],
        },
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(await db.getResumePosition(id), Duration.zero);
    },
  );

  test('malformed delta cannot certify a skipped cursor', () async {
    reply['cursorVersion'] = 2;
    reply['episodeStates'] = [null];
    expect(await plugin.syncPodcasts(), isFalse);
    reply['episodeStates'] = [];
    expect(await plugin.syncPodcasts(), isTrue);
    expect(requests.last['sinceMs'], 0);
  });

  test(
    'inbox-only patch preserves progress; newer explicit reset is durable',
    () async {
      const id = 'pod:ep';
      await db.saveResumePositionIfNewer(id, const Duration(seconds: 45), 100);
      reply['episodeStates'] = [
        {
          'EpisodeId': id,
          'InboxState': -1,
          'InboxUpdatedAt': 500,
          'UpdatedAt': 500,
        },
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(await db.getResumePosition(id), const Duration(seconds: 45));
      reply['episodeStates'] = [
        {'episodeId': id, 'positionMs': 0, 'updatedAt': 200},
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(await db.getResumePosition(id), Duration.zero);
      reply['episodeStates'] = [
        {
          'episodeId': id,
          'positionMs': 123,
          'positionUpdatedAt': 100,
          'updatedAt': 999,
        },
      ];
      expect(await plugin.syncPodcasts(), isTrue);
      expect(await db.getResumePosition(id), Duration.zero);
      expect((await db.getEpisodeStates())[id]!.inboxState, -1);
      expect(requests.last['episodeStates'].single['positionUpdatedAt'], 200);
    },
  );
}
