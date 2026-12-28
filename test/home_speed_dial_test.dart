import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/downloads/smart_download_service.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/ui/screens/details/mixes_hub_screen.dart';
import 'package:janthina/ui/screens/details/smart_mix_screen.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:janthina/ui/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Plugin implements JanthinaPluginClient {
  final moods = <String?>[];
  final requests = <String>[];

  @override
  Future<MixHubResponse?> getMixHub({String? christmasWindow}) async =>
      MixHubResponse.fromJson({
        'christmasActive': true,
        'sections': [
          {
            'id': 'library',
            'title': 'Library',
            'mixes': [
              {'id': 'discover', 'title': 'Adult mix'},
            ],
          },
          {
            'id': 'kids',
            'title': 'Kids',
            'mixes': [
              {'id': 'kids-christmas', 'title': 'Kids holiday'},
              {'id': 'supermix', 'title': 'Wrong lane'},
              {'id': 'kids-dance', 'title': 'Dance'},
            ],
          },
        ],
      });

  @override
  Future<SmartMixResult?> getRecommendationMix(
    String mixId, {
    bool refresh = false,
    String? bias,
    List<String>? skipIds,
    List<String>? saveIds,
  }) async {
    requests.add(mixId);
    return SmartMixResult(
      name: mixId,
      mixType: mixId,
      source: 'jellyfin',
      tracks: const [
        AudioTrack(
          id: 'one',
          title: 'Selected song',
          artist: 'Artist',
          kind: MediaKind.music,
        ),
      ],
    );
  }

  bool unavailable = false;
  bool holiday = false;
  static const trackIds = ['one', 'two', 'three', 'four', 'five', 'six'];

  @override
  Future<SpeedDialResponse?> getSpeedDial({
    String? mood,
    int? kidsQuota,
    String? christmasWindow,
    bool debug = false,
    bool refresh = false,
  }) async {
    moods.add(mood);
    if (unavailable) return null;
    final label = mood ?? 'default';
    return SpeedDialResponse(
      activeMood: mood,
      christmasActive: holiday,
      tiles: [
        if (holiday && mood == 'christmas')
          const SpeedDialTile(
            id: 'holiday',
            mixId: 'christmas',
            tileType: 'mix',
            title: 'Holiday tile',
            subtitle: '',
            trackIds: trackIds,
          ),
        if (holiday && mood == 'kids')
          const SpeedDialTile(
            id: 'holiday',
            mixId: 'kids-christmas',
            tileType: 'mix',
            title: 'Holiday tile',
            subtitle: '',
            lane: 'kids',
            trackIds: trackIds,
          ),
        if (mood != null)
          SpeedDialTile(
            id: 'conflict',
            mixId: mood == 'kids' ? 'supermix' : 'kids-dance',
            tileType: 'mix',
            title: 'Wrong recipe',
            subtitle: '',
            lane: mood == 'kids' ? 'kids' : 'adult',
            trackIds: trackIds,
          ),
        SpeedDialTile(
          id: '$label-id',
          mixId: '$label-mix',
          tileType: 'mix',
          title: '$label tile',
          subtitle: 'Featuring North and South',
          badge: 'MOOD',
          lane: mood == 'kids' ? 'kids' : 'adult',
          trackIds: trackIds,
        ),
        SpeedDialTile(
          id: '$label-short',
          mixId: '$label-short',
          tileType: 'mix',
          title: '$label short tile',
          subtitle: '',
          lane: mood == 'kids' ? 'kids' : 'adult',
          trackIds: const ['one', 'one', 'two', 'three', 'four', 'six'],
        ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Audio implements AppAudioHandler {
  List<String>? played;

  @override
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    Duration? startPosition,
    bool suppressAutoplayPrefetch = false,
    String? queueId,
  }) async {
    played = tracks.map((t) => t.id).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Calendar extends AppSettings {
  _Calendar({bool offline = false})
    : super(
        offlineMode: offline,
        christmasStartMonth: 12,
        christmasEndMonth: 1,
        christmasEndDay: 6,
      );
  DateTime today = DateTime(2027, 1, 6);

  @override
  bool isChristmasWindowActive([DateTime? now]) =>
      super.isChristmasWindowActive(today);
}

class _Settings extends SettingsNotifier {
  _Settings(this.offline);
  final bool offline;
  @override
  AppSettings build() => AppSettings(offlineMode: offline);
}

class _Followed extends FollowedArtistsNotifier {
  @override
  List<String> build() => [];
}

class _Excluded extends ExcludedRecommendationsNotifier {
  @override
  Set<String> build() => {};
}

class _Dislikes extends DislikedTracksNotifier {
  @override
  Set<String> build() => {};
}

class _Playback extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _Podcasts extends PodcastsNotifier {
  @override
  List<PodcastShow> build() => [];
}

class _Pins extends PinnedItemsNotifier {
  @override
  List<PinnedItem> build() => const [
    PinnedItem(
      id: 'pin',
      kind: PinnedItemKind.song,
      title: 'A pin',
      subtitle: '',
    ),
  ];
}

class _SmartDownloads extends Fake implements SmartDownloadService {
  @override
  final runningNotifier = ValueNotifier(false);
}

class _Downloads extends DownloadsNotifier {
  _Downloads(this.downloads);
  final DownloadsState downloads;
  @override
  DownloadsState build() => downloads;
}

JellyfinSession _user(String id) => JellyfinSession(
  serverUrl: 'https://example.test',
  userId: id,
  username: id,
  accessToken: 'fixture',
  deviceId: 'fixture',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late _Plugin plugin;
  late _Audio audio;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    plugin = _Plugin();
    audio = _Audio();
  });

  ProviderContainer container(
    String id, {
    List<AlbumItem> books = const [],
    bool offline = false,
    DownloadsState downloads = const DownloadsState(),
  }) {
    final result = ProviderContainer(
      overrides: [
        appStorageProvider.overrideWithValue(
          AppStorage(prefs, session: _user(id)),
        ),
        jellyfinClientProvider.overrideWithValue(JellyfinClient()),
        janthinaPluginClientProvider.overrideWithValue(plugin),
        audioHandlerProvider.overrideWithValue(audio),
        playbackProvider.overrideWith(_Playback.new),
        dislikedTracksProvider.overrideWith(_Dislikes.new),
        followedArtistsProvider.overrideWith(_Followed.new),
        excludedRecommendationsProvider.overrideWith(_Excluded.new),
        episodeStatesProvider.overrideWith((_) => Stream.value({})),
        pluginCapabilitiesProvider.overrideWith((_) async => null),
        settingsProvider.overrideWith(() => _Settings(offline)),
        downloadsProvider.overrideWith(() => _Downloads(downloads)),
        smartDownloadServiceProvider.overrideWithValue(_SmartDownloads()),
        podcastsProvider.overrideWith(_Podcasts.new),
        pinnedItemsProvider.overrideWith(_Pins.new),
        audiobooksProvider.overrideWith((_) => Stream.value(books)),
        podcastInboxProvider.overrideWith((_) => Stream.value([])),
        newReleasesProvider.overrideWith((_) => Stream.value([])),
        homeFeedProvider.overrideWith(
          (_) => Stream.value(
            const HomeFeedData(
              quickPicks: [
                AudioTrack(
                  id: 'legacy',
                  title: 'Legacy pick',
                  artist: '',
                  kind: MediaKind.music,
                ),
              ],
              latestAlbums: [],
              continueListening: [],
              audiobooks: [],
              favorites: [],
            ),
          ),
        ),
      ],
    );
    addTearDown(result.dispose);
    return result;
  }

  Future<void> openMusic(WidgetTester tester, ProviderContainer scope) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          home: Scaffold(body: HomeScreen(onOpenLogin: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Speed Dial mix identifies its artists and opens the recipe menu',
    (tester) async {
      await openMusic(tester, container('A'));
      final mix = find.byKey(const ValueKey('speed-dial-default-id'));
      expect(
        find.descendant(of: mix, matching: find.text('MOOD')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: mix, matching: find.text('North and South')),
        findsOneWidget,
      );
      await tester.ensureVisible(mix);
      await tester.longPress(mix);
      await tester.pumpAndSettle();
      expect(find.text('Refresh mix'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'title-sorted books are not advertised as recent or personalized',
    (tester) async {
      await openMusic(
        tester,
        container(
          'A',
          books: const [
            AlbumItem(
              id: 'b',
              title: 'North',
              artist: 'Author',
              kind: MediaKind.audiobook,
            ),
          ],
        ),
      );
      await tester.tap(find.text('Books'));
      await tester.pumpAndSettle();
      expect(find.text('Recent book additions'), findsNothing);
      expect(find.text('Book suggestions'), findsNothing);
      expect(find.text('Browse audiobooks'), findsOneWidget);
      expect(find.text('North'), findsOneWidget);
    },
  );

  testWidgets('All uses the same default engine selection as Music', (
    tester,
  ) async {
    await openMusic(tester, container('A'));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
  });

  testWidgets('Home replaces Speed Dial IDs for Kids, Chill and clear', (
    tester,
  ) async {
    await openMusic(tester, container('A'));
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
    expect(find.text('Legacy pick'), findsNothing);
    expect(find.text('A pin'), findsOneWidget);

    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-kids-id')), findsOneWidget);
    expect(find.text('A pin'), findsNothing);
    expect(find.text('Shuffle All'), findsOneWidget);

    await tester.tap(find.text('Chill'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-chill-id')), findsOneWidget);
    expect(
      tester.getCenter(find.byTooltip('Clear mood')).dx,
      greaterThan(tester.getCenter(find.text('Chill')).dx),
    );
    expect(find.byKey(const ValueKey('speed-dial-kids-id')), findsNothing);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
    expect(plugin.moods, containsAllInOrder([null, 'kids', 'chill']));
  });

  testWidgets('unavailable Kids never falls back to unscoped picks', (
    tester,
  ) async {
    await openMusic(tester, container('A'));
    plugin.unavailable = true;
    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(find.text('Recommendations unavailable for Kids.'), findsOneWidget);
    expect(find.text('Legacy pick'), findsNothing);
    expect(find.text('A pin'), findsNothing);
  });

  test('offline cache is scoped to the account and exact mood', () async {
    final online = container('A');
    await online.read(speedDialProvider('kids').future);
    await online.read(speedDialProvider('chill').future);
    plugin.moods.clear();

    final a = container('A', offline: true);
    final b = container('B', offline: true);
    expect(
      (await a.read(speedDialProvider('kids').future))!.tiles.first.id,
      'kids-id',
    );
    expect(
      (await a.read(speedDialProvider('chill').future))!.tiles.first.id,
      'chill-id',
    );
    expect(await a.read(speedDialProvider(null).future), isNull);
    expect(await b.read(speedDialProvider('kids').future), isNull);
    expect(plugin.moods, isEmpty);
  });

  testWidgets(
    'offline Home shows and plays only usable downloads from that mood',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('home-speed-dial-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final items = <String, DownloadedItem>{};
      for (final id in _Plugin.trackIds) {
        final file = File('${dir.path}/$id');
        if (id != 'six') file.writeAsStringSync('fixture');
        items[id] = DownloadedItem(
          trackId: id,
          title: id,
          artist: '',
          localPath: file.path,
          relativePath: id,
          sizeBytes: 7,
          kind: MediaKind.music,
          downloadedAt: DateTime(2026),
        );
      }
      final online = container('A');
      await online.read(speedDialProvider('kids').future);
      plugin.moods.clear();
      await openMusic(
        tester,
        container('A', offline: true, downloads: DownloadsState(items: items)),
      );
      expect(find.text('kids tile'), findsNothing);
      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      expect(find.text('kids tile'), findsOneWidget);
      expect(find.text('5 downloaded'), findsOneWidget);
      expect(find.text('Featuring North and South'), findsNothing);
      expect(find.text('kids short tile'), findsNothing);
      expect(find.text('Wrong recipe'), findsNothing);
      expect(find.text('Downloaded music'), findsNothing);
      await tester.tap(find.text('kids tile'));
      await tester.pumpAndSettle();
      expect(audio.played, ['one', 'two', 'three', 'four', 'five']);
      expect(plugin.moods, isEmpty);
    },
  );

  testWidgets('mood filters reject recipes contradicting their lane online', (
    tester,
  ) async {
    await openMusic(tester, container('A'));
    for (final label in ['Kids', 'Chill']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Wrong recipe'), findsNothing);
      expect(find.text('${label.toLowerCase()} tile'), findsOneWidget);
    }
  });

  testWidgets(
    'closing the window retires an open Kids mix and stale Hub cards',
    (tester) async {
      final scope = container('A');
      final settings = scope.read(settingsProvider.notifier);
      settings.applySynced(
        const AppSettings(
          christmasStartMonth: 1,
          christmasStartDay: 1,
          christmasEndDay: 31,
        ),
      );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: const MaterialApp(home: MixesHubScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kids holiday'));
      await tester.pumpAndSettle();
      expect(find.text('Selected song'), findsOneWidget);
      final tomorrow = DateTime.now().add(const Duration(hours: 24));
      settings.applySynced(
        AppSettings(
          christmasStartMonth: tomorrow.month,
          christmasStartDay: tomorrow.day,
          christmasEndMonth: tomorrow.month,
          christmasEndDay: tomorrow.day,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Selected song'), findsNothing);
      expect(find.text('Play'), findsNothing);
      expect(plugin.requests, ['kids-christmas']);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Kids holiday'), findsNothing);
      expect(find.text('Wrong lane'), findsNothing);
      expect(find.text('Dance'), findsOneWidget);
    },
  );

  testWidgets(
    'midnight ends the holiday without leaving Music Kids or accepting stale tiles',
    (tester) async {
      final scope = container('A');
      final calendar = _Calendar();
      scope.read(settingsProvider.notifier).applySynced(calendar);
      plugin.holiday = true;
      await openMusic(tester, scope);
      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      expect(find.text('Holiday tile'), findsOneWidget);
      calendar.today = DateTime(2027, 1, 7);
      await tester.pump(const Duration(hours: 25));
      await tester.pumpAndSettle();
      expect(find.text('Christmas'), findsNothing);
      expect(find.text('Holiday tile'), findsNothing);
      expect(find.text('A pin'), findsNothing);
      expect(find.text('Shuffle All'), findsOneWidget);
      expect(plugin.moods.last, 'kids');
      expect(await scope.read(speedDialProvider('christmas').future), isNull);
    },
  );

  testWidgets('an open offline holiday selection expires with its window', (
    tester,
  ) async {
    final scope = container('A', offline: true);
    final calendar = _Calendar(offline: true);
    scope.read(settingsProvider.notifier).applySynced(calendar);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: const MaterialApp(
          home: SmartMixScreen(
            mixType: 'kids-christmas',
            title: 'Holiday',
            subtitle: '',
            recommendation: true,
            accentColor: Colors.green,
            offlineTracks: [
              AudioTrack(
                id: 'one',
                title: 'Downloaded',
                artist: '',
                kind: MediaKind.music,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsOneWidget);
    calendar.today = DateTime(2027, 1, 7);
    await tester.pump(const Duration(hours: 25));
    await tester.pumpAndSettle();
    expect(find.text('Play'), findsNothing);
    expect(plugin.requests, isEmpty);
  });

  testWidgets(
    'Kids opens a Kids-only Hub and clearing returns to general browsing',
    (tester) async {
      await openMusic(tester, container('A'));
      await tester.tap(find.text('Kids'));
      await tester.pumpAndSettle();
      expect(find.text('Why these?'), findsOneWidget);
      expect(find.text('Mixes'), findsNothing);
      expect(find.text('A pin'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Why these?'), findsOneWidget);
    },
  );

  test('invalid synced calendar dates cannot expand the seasonal window', () {
    final invalid = AppSettings.fromJson({
      'christmasStartMonth': 11,
      'christmasStartDay': 31,
      'christmasEndMonth': 13,
      'christmasEndDay': 1,
    });
    expect(invalid.christmasWindowParam, '1125-1226');
    expect(invalid.isChristmasWindowActive(DateTime(2026, 12, 31)), isFalse);
    final leap = invalid.copyWith(
      christmasStartMonth: 2,
      christmasStartDay: 29,
      christmasEndMonth: 2,
      christmasEndDay: 29,
    );
    expect(leap.isChristmasWindowActive(DateTime(2028, 2, 29)), isTrue);
    expect(leap.isChristmasWindowActive(DateTime(2027, 3)), isFalse);
  });

  testWidgets(
    'Settings saves a wrapping month/day window and rejects invalid dates',
    (tester) async {
      final scope = container('A');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.tap(find.text('Companion Plugin & Recommendations'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Christmas Mix Window'), 300);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Christmas Mix Window'));
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNWidgets(2));
      await tester.enterText(find.byType(TextFormField).first, '11/31');
      await tester.enterText(find.byType(TextFormField).last, '01/06');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(scope.read(settingsProvider).christmasWindowParam, '1125-1226');
      await tester.enterText(find.byType(TextFormField).first, '12/01');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        scope.read(appStorageProvider).loadSettings().christmasWindowParam,
        '1201-0106',
      );
    },
  );

  test(
    'Christmas filter rejects ordinary mixes and stale inactive responses',
    () async {
      final scope = container('A');
      scope.read(settingsProvider.notifier).applySynced(_Calendar());
      final dial = speedDialProvider('christmas');
      expect(await scope.read(dial.future), isNull);
      plugin.holiday = true;
      final result = await scope.refresh(dial.future);
      expect(result!.tiles.map((tile) => tile.mixId), ['christmas']);
    },
  );
}
