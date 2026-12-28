import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/ui/screens/details/mixes_hub_screen.dart';
import 'package:janthina/ui/screens/details/smart_mix_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _session = JellyfinSession(
  serverUrl: 'https://jf.example.test',
  userId: 'user',
  username: 'test',
  accessToken: 'token',
  deviceId: 'test',
);

const _mixIds = [
  'energize',
  'chill',
  'focus',
  'workout',
  'sad',
  'late-night',
  'supermix',
  'discover',
  'forgotten-favorites',
  'recently-added',
  'deep-cuts',
  'on-repeat',
  'kids-favorites',
  'kids-dance',
  'kids-bedtime',
  'christmas',
  'kids-christmas',
];

class _Auth extends AuthNotifier {
  @override
  JellyfinSession? build() => _session;
}

class _Disliked extends DislikedTracksNotifier {
  @override
  Set<String> build() => {};
}

class _Playback extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _Audio extends Fake implements AppAudioHandler {
  List<String>? played;
  bool? suppressedPrefetch;

  @override
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
    String? queueId,
  }) async {
    played = tracks.map((t) => t.id).toList();
    suppressedPrefetch = suppressAutoplayPrefetch;
  }
}

void main() {
  late JanthinaPluginClient client;
  late AppStorage storage;
  late List<Uri> requests;
  late bool differentDebugSelection;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    // Routing includes seasonal IDs regardless of the test runner's date.
    await storage.saveSettings(
      storage.loadSettings().copyWith(
        christmasStartMonth: 1,
        christmasStartDay: 1,
        christmasEndDay: 31,
      ),
    );
    final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    requests = [];
    differentDebugSelection = false;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final uri = options.uri;
          requests.add(uri);
          final id = uri.pathSegments.last;
          final isEngine = uri.pathSegments.contains('Recommendations');
          final refresh = uri.queryParameters['refresh'] == 'true';
          final debug = uri.queryParameters['debug'] == 'true';
          final trackId = (refresh || (debug && differentDebugSelection))
              ? '$id-fresh'
              : '$id-first';
          final payload = <String, dynamic>{
            if (isEngine) 'MixId': id else 'MixType': id,
            'GeneratedAtMs': refresh ? 2 : 1,
            if (refresh) 'Subtitle': 'Featuring a new artist',
            'Items': [
              {'Id': trackId, 'Title': 'Track $trackId'},
            ],
            if (debug)
              'Debug': {
                'Recipe': id,
                'IncludedTracks': [
                  {'ItemId': trackId},
                ],
              },
          };
          handler.resolve(Response(requestOptions: options, data: payload));
        },
      ),
    );
    client = JanthinaPluginClient(
      jellyfin: JellyfinClient(dio: dio)..setSession(_session),
      db: db,
      storage: storage,
    );
  });

  test('Speed Dial, Hub and Mix send the device UTC offset', () async {
    const window = '1125-0106';
    await client.getSpeedDial(christmasWindow: window);
    await client.getMixHub(christmasWindow: window);
    await client.getRecommendationMix('chill');
    expect(requests, hasLength(3));
    for (final request in requests) {
      expect(
        request.queryParameters['utcOffsetMinutes'],
        DateTime.now().timeZoneOffset.inMinutes.toString(),
        reason: request.path,
      );
    }
  });

  test('every advertised recommendation ID loads from the engine', () async {
    for (final id in _mixIds) {
      final mix = await client.getRecommendationMix(id);
      expect(requests.last.path, '/Janthina/Recommendations/Mix/$id');
      expect(mix!.mixType, id);
      expect(mix.tracks.single.id, '$id-first');
    }
    final legacy = await client.getSmartMix('artist?artistId=123');
    expect(legacy!.mixType, 'artist');
    expect(requests.last.path, '/Janthina/mixes/artist');
    expect(requests.last.queryParameters, {'artistId': '123', 'limit': '50'});
  });

  test('a recommendation endpoint is not accepted in place of an ID', () async {
    await expectLater(
      client.getRecommendationMix('Recommendations/Mix/chill'),
      throwsArgumentError,
    );
    expect(requests, isEmpty);
  });

  test(
    'inspector declines a debug response for a different selection',
    () async {
      final mix = (await client.getRecommendationMix('chill'))!;
      expect(
        await client.getMixDebugReport('chill', selection: mix),
        isNotNull,
      );
      differentDebugSelection = true;
      expect(await client.getMixDebugReport('chill', selection: mix), isNull);
      expect(requests.last.queryParameters, {
        'debug': 'true',
        'christmasWindow': storage.loadSettings().christmasWindowParam,
        'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes.toString(),
      });
    },
  );

  for (final id in _mixIds) {
    testWidgets('Hub card $id plays engine tracks and can refresh them', (
      tester,
    ) async {
      final audio = _Audio();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_Auth.new),
            appStorageProvider.overrideWithValue(storage),
            janthinaPluginClientProvider.overrideWithValue(client),
            dislikedTracksProvider.overrideWith(_Disliked.new),
            playbackProvider.overrideWith(_Playback.new),
            audioHandlerProvider.overrideWithValue(audio),
            mixHubProvider.overrideWith(
              (_) async => MixHubResponse(
                sections: [
                  MixHubSection(
                    id: 'library',
                    title: 'Library',
                    mixes: [
                      MixCardItem(
                        id: id,
                        endpoint: 'mixes/wrong',
                        title: 'Card',
                        subtitle: 'Test mix',
                        category: 'library',
                        accentHex: '',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          child: const MaterialApp(home: MixesHubScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Card'));
      await tester.pumpAndSettle();
      expect(requests.last.path, '/Janthina/Recommendations/Mix/$id');
      expect(find.text('Track $id-first'), findsOneWidget);
      await tester.tap(find.text('Play'));
      expect(audio.played, ['$id-first']);
      await tester.tap(find.byTooltip('Refresh mix'));
      await tester.pumpAndSettle();
      expect(requests.last.path, '/Janthina/Recommendations/Mix/$id');
      expect(find.text('a new artist'), findsOneWidget);
      expect(requests.last.queryParameters, {
        'refresh': 'true',
        'christmasWindow': storage.loadSettings().christmasWindowParam,
        'utcOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes.toString(),
      });
      expect(find.text('Track $id-fresh'), findsOneWidget);
      await tester.tap(find.text('Play'));
      expect(audio.played, ['$id-fresh']);
    });
  }

  testWidgets('offline mix plays provided downloads without an API request', (
    tester,
  ) async {
    final audio = _Audio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dislikedTracksProvider.overrideWith(_Disliked.new),
          audioHandlerProvider.overrideWithValue(audio),
        ],
        child: const MaterialApp(
          home: SmartMixScreen(
            mixType: 'kids-dance',
            title: 'Offline mix',
            subtitle: 'Downloads',
            accentColor: Colors.blue,
            recommendation: true,
            offlineTracks: [
              AudioTrack(
                id: 'download',
                title: 'Downloaded song',
                artist: 'Artist',
                kind: MediaKind.music,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Refresh mix'), findsNothing);
    await tester.tap(find.text('Play'));
    expect(audio.played, ['download']);
    expect(audio.suppressedPrefetch, isTrue);
    expect(requests, isEmpty);
  });
}
