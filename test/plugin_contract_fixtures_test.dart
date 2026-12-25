import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _RouteHandler = dynamic Function(
  RequestOptions options,
  dynamic decodedBody,
);

class _ContractAdapter implements HttpClientAdapter {
  _ContractAdapter(this.routes);

  final Map<String, _RouteHandler> routes;
  final List<({String method, String path, dynamic body})> recorded = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    dynamic body;
    if (options.data != null) {
      if (options.data is String) {
        body = jsonDecode(options.data as String);
      } else {
        body = options.data;
      }
    } else if (requestStream != null) {
      final bytes = await requestStream.expand((chunk) => chunk).toList();
      if (bytes.isNotEmpty) {
        body = jsonDecode(utf8.decode(bytes));
      }
    }
    recorded.add((method: options.method, path: options.uri.path, body: body));
    final key = '${options.method} ${options.uri.path}';
    final handler = routes[key];
    if (handler == null) {
      return ResponseBody.fromString(
        '{"error":"unmocked route $key"}',
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    final payload = handler(options, body);
    if (payload == null) {
      return ResponseBody.fromString('', 204);
    }
    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

dynamic _loadFixture(String name) {
  final file = File('test/fixtures/contracts/$name');
  expect(file.existsSync(), isTrue, reason: 'Missing fixture $name');
  return jsonDecode(file.readAsStringSync());
}

void main() {
  const fixtureNames = [
    'capabilities.json',
    'podcast_sync_v2_request.json',
    'podcast_sync_v2_response.json',
    'user_preferences.json',
    'media_requests.json',
    'followed_artists.json',
    'dislikes.json',
    'mix_catalog.json',
    'smart_mix_response.json',
    'speed_dial_response.json',
    'mix_hub_response.json',
    'recommendation_mix_and_radio.json',
    'exclusions.json',
    'telemetry_batch.json',
    'admin_config.json',
  ];

  late LibraryDb db;
  late AppStorage storage;
  late Map<String, _RouteHandler> routes;
  late _ContractAdapter adapter;
  late JellyfinClient jellyfin;
  late JanthinaPluginClient plugin;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);

    routes = {};
    adapter = _ContractAdapter(routes);
    final dio = Dio()..httpClientAdapter = adapter;
    addTearDown(() => dio.close(force: true));

    jellyfin = JellyfinClient(dio: dio)
      ..setSession(
        const JellyfinSession(
          serverUrl: 'https://jellyfin.example.test',
          userId: 'user-1',
          username: 'alice',
          accessToken: 'token-123',
          deviceId: 'device-1',
        ),
      );
    plugin = JanthinaPluginClient(jellyfin: jellyfin, db: db, storage: storage);
  });

  test('all 15 contract fixture files exist and are valid JSON', () {
    for (final name in fixtureNames) {
      final decoded = _loadFixture(name);
      expect(decoded, isNotNull, reason: '$name must decode to non-null JSON');
    }
  });

  test('capabilities.json deserializes via detectCapabilities()', () async {
    final json = _loadFixture('capabilities.json') as Map<String, dynamic>;
    routes['GET /Janthina/capabilities'] = (_, _) => json;

    final caps = await plugin.detectCapabilities();
    expect(caps, isNotNull);
    expect(caps!.version, '0.1.8');
    expect(caps.apiVersion, 1);
    expect(caps.serverTimeMs, 1735084800000);
    expect(caps.features.podcastSync, isTrue);
    expect(caps.features.smartMixes, isTrue);
    expect(caps.features.preferencesSync, isTrue);
    expect(caps.features.mediaRequests, isTrue);
    expect(caps.features.audioMuse, isTrue);
    expect(caps.features.activeLabels, [
      'Podcasts',
      'Settings',
      'Requests',
      'Smart Mixes',
      'AudioMuse-AI',
    ]);
  });

  test('podcast_sync_v2_request.json & podcast_sync_v2_response.json round-trip via syncPodcasts()', () async {
    final reqFixture =
        _loadFixture('podcast_sync_v2_request.json') as Map<String, dynamic>;
    final resFixture =
        _loadFixture('podcast_sync_v2_response.json') as Map<String, dynamic>;

    await db.podcastSyncCursor(2, 0);
    await db.checkpointPodcastSync(2, 42);
    await storage.setLastPodcastSyncMs(42);
    await db.upsertPodcastFromSync(
      show: const PodcastShow(
        feedUrl: 'https://feeds.example.com/tech-talk.xml',
        title: 'Tech Talk Weekly',
        author: 'Jane Host',
        artworkUrl: 'https://cdn.example.com/tech-talk.jpg',
        description: 'Weekly deep dives into systems and audio.',
      ),
      autoDownload: true,
      autoAddToInbox: false,
      defaultSpeed: 1.25,
      updatedAt: 1735084700000,
    );
    await storage.recordDeletedPodcast(
      'https://feeds.example.com/retired-show.xml',
      1735084750000,
    );
    await db.upsertEpisodeStateFromSync(
      episodeId: 'pod:https://feeds.example.com/tech-talk.xml:ep-42',
      played: true,
      playedUpdatedAt: 1735084710000,
      inboxState: -1,
      inboxUpdatedAt: 1735084720000,
      updatedAt: 1735084720000,
    );
    await db.saveResumePositionIfNewer(
      'pod:https://feeds.example.com/tech-talk.xml:ep-42',
      Duration.zero,
      1735084710000,
    );

    routes['POST /Janthina/podcasts/sync/v2'] = (_, body) {
      final reqMap = body as Map<String, dynamic>;
      expect(reqMap.keys.toSet(), reqFixture.keys.toSet());
      expect(reqMap['cursorVersion'], reqFixture['cursorVersion']);
      expect(reqMap['sinceMs'], reqFixture['sinceMs']);
      final subs = (reqMap['subscriptions'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(subs, hasLength(2));
      expect(
        subs.firstWhere((s) => s['isDeleted'] == false)['defaultSpeed'],
        1.25,
      );
      expect(
        subs.firstWhere((s) => s['isDeleted'] == true)['feedUrl'],
        'https://feeds.example.com/retired-show.xml',
      );
      final states = (reqMap['episodeStates'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(states.single.keys.toSet(), {
        'episodeId',
        'played',
        'playedUpdatedAt',
        'inboxState',
        'inboxUpdatedAt',
        'positionMs',
        'positionUpdatedAt',
        'updatedAt',
      });
      return resFixture;
    };

    expect(await plugin.syncPodcasts(), isTrue);
    expect(storage.getLastPodcastSyncMs(), 108);
    expect(
      await db.hasPodcast('https://feeds.example.com/tech-talk.xml'),
      isTrue,
    );
    expect(
      await db.hasPodcast('https://feeds.example.com/retired-show.xml'),
      isFalse,
    );
    final epStates = await db.getEpisodeStates();
    final ep43 = epStates['pod:https://feeds.example.com/tech-talk.xml:ep-43'];
    expect(ep43, isNotNull);
    expect(ep43!.played, isFalse);
    expect(ep43.inboxState, 1);
    final resume43 = await db.findResumePosition(
      'pod:https://feeds.example.com/tech-talk.xml:ep-43',
    );
    expect(resume43, const Duration(milliseconds: 185000));
  });

  test('user_preferences.json merges via syncPreferences() and excludes device-local keys', () async {
    final prefsFixture =
        _loadFixture('user_preferences.json') as Map<String, dynamic>;
    final innerJson =
        jsonDecode(prefsFixture['json'] as String) as Map<String, dynamic>;

    const deviceLocalKeys = [
      'themeMode',
      'useMaterialYou',
      'liquidGlassUi',
      'offlineMode',
    ];
    for (final key in deviceLocalKeys) {
      expect(innerJson.containsKey(key), isFalse);
    }

    const local = AppSettings(
      themeMode: AppThemeMode.dark,
      useMaterialYou: true,
      liquidGlassUi: true,
      offlineMode: true,
    );
    for (final key in deviceLocalKeys) {
      expect(local.toSyncedJson().containsKey(key), isFalse);
    }

    routes['GET /Janthina/preferences'] = (_, _) => prefsFixture;
    final merged = await plugin.syncPreferences(local);
    expect(merged, isNotNull);
    expect(merged!.autoRewindSeconds, 10);
    expect(merged.autoDeletePlayedPodcasts, isFalse);
    expect(merged.kidsSpeedDialQuota, 3);
    expect(merged.christmasStartMonth, 11);
    expect(merged.christmasStartDay, 20);
    expect(merged.christmasEndMonth, 1);
    expect(merged.christmasEndDay, 6);
    expect(merged.showMusic, isTrue);
    expect(merged.showAudiobooks, isFalse);
    expect(merged.showPodcasts, isTrue);
    expect(merged.enableExternalLyrics, isFalse);
    expect(merged.enableExternalDiscovery, isTrue);
    // Device-local keys preserved.
    expect(merged.themeMode, AppThemeMode.dark);
    expect(merged.useMaterialYou, isTrue);
    expect(merged.liquidGlassUi, isTrue);
    expect(merged.offlineMode, isTrue);

    // When local timestamp is newer, PUT /Janthina/preferences emits synced keys only.
    await storage.saveSettings(merged, updatedAtMs: 1735084900000);
    Map<String, dynamic>? pushedPayload;
    routes['PUT /Janthina/preferences'] = (_, body) {
      pushedPayload = body as Map<String, dynamic>;
      return prefsFixture;
    };
    expect(await plugin.syncPreferences(merged), isNull);
    expect(pushedPayload, isNotNull);
    final pushedInner =
        jsonDecode(pushedPayload!['json'] as String) as Map<String, dynamic>;
    for (final key in deviceLocalKeys) {
      expect(pushedInner.containsKey(key), isFalse);
    }
    expect(pushedInner.keys.toSet(), innerJson.keys.toSet());
  });

  test(
    'media_requests.json works across submit, update, and getMediaRequests()',
    () async {
      final fixture =
          _loadFixture('media_requests.json') as Map<String, dynamic>;
      final create = fixture['create'] as Map<String, dynamic>;
      final update = fixture['update'] as Map<String, dynamic>;
      final items = fixture['items'] as List<dynamic>;

      routes['GET /Janthina/requests'] = (_, _) => items;
      routes['POST /Janthina/requests'] = (_, body) {
        final req = body as Map<String, dynamic>;
        expect(req['title'], create['title']);
        expect(req['artist'], create['artist']);
        expect(req['kind'], create['kind']);
        return items.first;
      };
      routes['PUT /Janthina/requests/req001a2b3c4d5e6f708192a3b4c5d6e7f8'] =
          (_, body) {
            final req = body as Map<String, dynamic>;
            expect(req['title'], update['title']);
            return {
              ...(items.first as Map<String, dynamic>),
              'title': update['title'],
              'notes': update['notes'],
              'status': update['status'],
            };
          };

      final list = await plugin.getMediaRequests();
      expect(list, hasLength(2));
      expect(list[0].isFulfilled, isFalse);
      expect(list[0].username, 'alice');
      expect(list[1].isFulfilled, isTrue);
      expect(list[1].kind, 'audiobook');

      final created = await plugin.submitMediaRequest(
        title: create['title'] as String,
        artist: create['artist'] as String,
        album: create['album'] as String?,
        kind: create['kind'] as String,
        externalId: create['externalId'] as String?,
        sourceUrl: create['sourceUrl'] as String?,
        notes: create['notes'] as String?,
      );
      expect(created?.id, 'req001a2b3c4d5e6f708192a3b4c5d6e7f8');

      final updated = await plugin.updateMediaRequest(
        'req001a2b3c4d5e6f708192a3b4c5d6e7f8',
        title: update['title'] as String?,
        notes: update['notes'] as String?,
      );
      expect(updated?.title, update['title']);
      expect(updated?.isFulfilled, isTrue);
    },
  );

  test('followed_artists.json round-trips via syncFollowedArtists()', () async {
    final fixture =
        _loadFixture('followed_artists.json') as Map<String, dynamic>;
    routes['GET /Janthina/artists/followed'] = (_, _) => fixture;

    final pulled = await plugin.syncFollowedArtists(const ['Local Artist']);
    expect(pulled, ['Daft Punk', 'Boards of Canada', 'Tycho']);
    expect(storage.getFollowedArtistsUpdatedAt(), 1735084800000);
    expect(storage.loadFollowedArtists(), [
      'Daft Punk',
      'Boards of Canada',
      'Tycho',
    ]);
  });

  test('dislikes.json deserializes via getDislikedTrackIds()', () async {
    final fixture = _loadFixture('dislikes.json') as Map<String, dynamic>;
    routes['GET /Janthina/dislikes'] = (_, _) => fixture;

    final ids = await plugin.getDislikedTrackIds();
    expect(ids, {
      '11111111222233334444555566667777',
      '888888889999aaaabbbbccccddddeeee',
    });
  });

  test('mix_catalog.json resolves artwork IDs into Jellyfin URLs via getMixCatalog()', () async {
    final fixture = _loadFixture('mix_catalog.json') as List<dynamic>;
    routes['GET /Janthina/mixes/catalog'] = (_, _) => fixture;

    final catalog = await plugin.getMixCatalog();
    expect(catalog, hasLength(2));
    expect(catalog[0].id, 'supermix');
    expect(catalog[0].artworkUrl, isNull);
    expect(catalog[0].previewArtworkUrls, hasLength(4));
    expect(
      catalog[0].previewArtworkUrls.first,
      jellyfin.artworkUrl('11111111-1111-1111-1111-111111111111'),
    );
    expect(
      catalog[1].artworkUrl,
      jellyfin.artworkUrl('aaaaaaaa-0000-0000-0000-000000000001'),
    );
    expect(catalog[1].previewArtworkUrls, [
      jellyfin.artworkUrl('55555555-5555-5555-5555-555555555555'),
    ]);
    // Round-trip MixCardItem.toJson / fromJson
    final roundTrip = MixCardItem.fromJson(catalog[1].toJson());
    expect(roundTrip.id, catalog[1].id);
    expect(roundTrip.artworkUrl, catalog[1].artworkUrl);
    expect(roundTrip.previewArtworkUrls, catalog[1].previewArtworkUrls);
  });

  test('smart_mix_response.json deserializes via getSmartMix()', () async {
    final fixture =
        _loadFixture('smart_mix_response.json') as Map<String, dynamic>;
    routes['GET /Janthina/mixes/supermix'] = (_, _) => fixture;

    final mix = await plugin.getSmartMix('supermix');
    expect(mix, isNotNull);
    expect(mix!.name, 'My Mix');
    expect(mix.mixType, 'supermix');
    expect(mix.source, 'hybrid');
    expect(mix.generatedAtMs, 1735084800000);
    expect(mix.tracks, hasLength(2));
    expect(mix.tracks[0].id, '11111111222233334444555555555555');
    expect(mix.tracks[0].title, 'Veridis Quo');
    expect(mix.tracks[0].duration, const Duration(seconds: 345));
    expect(mix.tracks[1].artistId, isNull);
  });

  test('speed_dial_response.json deserializes tiles & debug report via getSpeedDial()', () async {
    final fixture =
        _loadFixture('speed_dial_response.json') as Map<String, dynamic>;
    routes['GET /Janthina/Recommendations/SpeedDial'] = (_, _) => fixture;

    final res = await plugin.getSpeedDial(mood: 'chill', debug: true);
    expect(res, isNotNull);
    expect(res!.activeMood, 'chill');
    expect(res.christmasActive, isTrue);
    expect(res.kidsQuota, 3);
    expect(res.fromCache, isTrue);
    expect(res.tiles, hasLength(2));
    expect(res.tiles[0].isMix, isTrue);
    expect(res.tiles[0].mixId, 'chill');
    expect(res.tiles[1].isMix, isFalse);
    expect(res.tiles[1].lane, 'kids');
    expect(res.debug, isNotNull);
    expect(res.debug!.recipe, 'Chill');
    expect(res.debug!.includedTracks, hasLength(1));
    expect(res.debug!.droppedCandidates, hasLength(1));
  });

  test('mix_hub_response.json resolves artwork via getMixHub()', () async {
    final fixture =
        _loadFixture('mix_hub_response.json') as Map<String, dynamic>;
    routes['GET /Janthina/Recommendations/Hub'] = (_, _) => fixture;

    final hub = await plugin.getMixHub();
    expect(hub, isNotNull);
    expect(hub!.christmasActive, isTrue);
    expect(hub.sections, hasLength(2));
    expect(hub.sections[0].mixes.single.previewArtworkUrls, hasLength(2));
    expect(
      hub.sections[1].mixes.single.artworkUrl,
      jellyfin.artworkUrl('cccccccc-1111-2222-3333-444444444444'),
    );
  });

  test('recommendation_mix_and_radio.json works with getRecommendationMix(), getMixDebugReport(), and getRecommendationRadio()', () async {
    final fixture = _loadFixture(
      'recommendation_mix_and_radio.json',
    ) as Map<String, dynamic>;
    final radioReq = fixture['radioRequest'] as Map<String, dynamic>;
    final recMix = fixture['recommendationMix'] as Map<String, dynamic>;

    routes['GET /Janthina/Recommendations/Mix/chill'] = (_, _) => recMix;
    routes['POST /Janthina/Recommendations/Radio'] = (_, body) {
      final payload = body as Map<String, dynamic>;
      expect(payload['seedItemId'], radioReq['seedItemId']);
      expect(payload['recentCompletedIds'], radioReq['recentCompletedIds']);
      expect(payload['limit'], radioReq['limit']);
      return recMix;
    };

    final mix = await plugin.getRecommendationMix('chill');
    expect(mix, isNotNull);
    expect(mix!.mixType, 'chill');
    expect(mix.tracks.single.id, '11111111222233334444555555555555');

    final debug = await plugin.getMixDebugReport('chill', selection: mix);
    expect(debug, isNotNull);
    expect(debug!.includedTracks.single.itemId, mix.tracks.single.id);

    final radio = await plugin.getRecommendationRadio(
      radioReq['seedItemId'] as String,
      limit: radioReq['limit'] as int,
      recentCompletedIds: (radioReq['recentCompletedIds'] as List<dynamic>)
          .cast<String>(),
    );
    expect(radio, isNotNull);
    expect(radio!.tracks, hasLength(1));
  });

  test(
    'exclusions.json round-trips via getExclusions() and setExcluded()',
    () async {
      final fixture = _loadFixture('exclusions.json') as Map<String, dynamic>;
      final addReq = fixture['addRequest'] as Map<String, dynamic>;
      final addRes = fixture['addResponse'] as Map<String, dynamic>;
      final response = fixture['response'] as Map<String, dynamic>;

      routes['GET /Janthina/Exclusions'] = (_, _) => response;
      routes['POST /Janthina/Exclusions/aaaaaaaa111122223333444444444444'] =
          (_, body) {
            expect(body, addReq);
            return addRes;
          };

      final entries = await plugin.getExclusions();
      expect(entries, {
        (kind: 'artist', id: 'bbbbbbbb111122223333444444444444'),
        (kind: 'album', id: 'aaaaaaaa111122223333444444444444'),
      });
      final ok = await plugin.setExcluded(
        'aaaaaaaa111122223333444444444444',
        true,
        itemKind: 'album',
      );
      expect(ok, isTrue);
    },
  );

  test(
    'telemetry_batch.json posts exact shape via postTelemetryEvents()',
    () async {
      final fixture =
          _loadFixture('telemetry_batch.json') as Map<String, dynamic>;
      final events = (fixture['events'] as List<dynamic>)
          .cast<Map<String, dynamic>>();

      Map<String, dynamic>? captured;
      routes['POST /Janthina/Telemetry/Events'] = (_, body) {
        captured = body as Map<String, dynamic>;
        return null;
      };

      expect(await plugin.postTelemetryEvents(events), isTrue);
      expect(captured, fixture);
    },
  );

  test('admin_config.json deserializes via getAdminConfig()', () async {
    final fixture = _loadFixture('admin_config.json') as Map<String, dynamic>;
    routes['GET /Janthina/admin/config'] = (_, _) => fixture;

    final config = await plugin.getAdminConfig();
    expect(config, isNotNull);
    expect(config!.keys.toSet(), {
      'enablePodcastSync',
      'enableSmartMixes',
      'enablePreferencesSync',
      'enableMediaRequests',
      'audioMuseBaseUrl',
      'hasAudioMuseToken',
      'tombstoneRetentionDays',
      'kidsGenres',
      'christmasGenres',
      'halloweenGenres',
      'soundtrackGenres',
      'kidsLibraryIds',
      'holidayLibraryIds',
      'defaultKidsSpeedDialQuota',
      'defaultChristmasStartMonth',
      'defaultChristmasStartDay',
      'defaultChristmasEndMonth',
      'defaultChristmasEndDay',
    });
    expect(config['enablePreferencesSync'], isFalse);
    expect(config['tombstoneRetentionDays'], 60);
    expect(config['defaultKidsSpeedDialQuota'], 3);
  });
}
