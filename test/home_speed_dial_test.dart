import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Plugin implements JanthinaPluginClient {
  final moods = <String?>[];
  bool unavailable = false;
  static const trackIds = ['one', 'two', 'three', 'four', 'five', 'six'];

  @override
  Future<SpeedDialResponse?> getSpeedDial({
    String? mood,
    int? kidsQuota,
    String? christmasWindow,
    bool debug = false,
  }) async {
    moods.add(mood);
    if (unavailable) return null;
    final label = mood ?? 'default';
    return SpeedDialResponse(activeMood: mood, tiles: [
      SpeedDialTile(
        id: '$label-id',
        mixId: '$label-mix',
        tileType: 'mix',
        title: '$label tile',
        subtitle: '',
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
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Audio implements AppAudioHandler {
  List<String>? played;

  @override
  Future<void> playQueue(List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool suppressAutoplayPrefetch = false,
  }) async {
    played = tracks.map((t) => t.id).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Settings extends SettingsNotifier {
  _Settings(this.offline);
  final bool offline;
  @override
  AppSettings build() => AppSettings(offlineMode: offline);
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
    PinnedItem(id: 'pin', kind: PinnedItemKind.song, title: 'A pin', subtitle: ''),
  ];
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

  ProviderContainer container(String id, {
    bool offline = false,
    DownloadsState downloads = const DownloadsState(),
  }) {
    final result = ProviderContainer(overrides: [
      appStorageProvider.overrideWithValue(AppStorage(prefs, session: _user(id))),
      jellyfinClientProvider.overrideWithValue(JellyfinClient()),
      janthinaPluginClientProvider.overrideWithValue(plugin),
      audioHandlerProvider.overrideWithValue(audio),
      playbackProvider.overrideWith(_Playback.new),
      pluginCapabilitiesProvider.overrideWith((_) async => null),
      settingsProvider.overrideWith(() => _Settings(offline)),
      downloadsProvider.overrideWith(() => _Downloads(downloads)),
      podcastsProvider.overrideWith(_Podcasts.new),
      pinnedItemsProvider.overrideWith(_Pins.new),
      audiobooksProvider.overrideWith((_) => Stream.value([])),
      podcastInboxProvider.overrideWith((_) => Stream.value([])),
      newReleasesProvider.overrideWith((_) async => []),
      homeFeedProvider.overrideWith((_) => Stream.value(const HomeFeedData(
        quickPicks: [AudioTrack(id: 'legacy', title: 'Legacy pick', artist: '', kind: MediaKind.music)],
        latestAlbums: [], continueListening: [], audiobooks: [], favorites: [],
      ))),
    ]);
    addTearDown(result.dispose);
    return result;
  }

  Future<void> openMusic(WidgetTester tester, ProviderContainer scope) async {
    await tester.binding.setSurfaceSize(const Size(1000, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: scope,
      child: MaterialApp(home: Scaffold(body: HomeScreen(onOpenLogin: () {}))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Music'));
    await tester.pumpAndSettle();
  }

  testWidgets('All uses the same default engine selection as Music', (tester) async {
    await openMusic(tester, container('A'));
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
  });

  testWidgets('Home replaces Speed Dial IDs for Kids, Chill and clear', (tester) async {
    await openMusic(tester, container('A'));
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
    expect(find.text('Legacy pick'), findsNothing);
    expect(find.text('A pin'), findsOneWidget);

    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-kids-id')), findsOneWidget);
    expect(find.text('A pin'), findsNothing);
    expect(find.text('Shuffle All'), findsNothing);

    await tester.tap(find.text('Chill'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-chill-id')), findsOneWidget);
    expect(find.byKey(const ValueKey('speed-dial-kids-id')), findsNothing);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('speed-dial-default-id')), findsOneWidget);
    expect(plugin.moods, containsAllInOrder([null, 'kids', 'chill']));
  });

  testWidgets('unavailable Kids never falls back to unscoped picks', (tester) async {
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
    expect((await a.read(speedDialProvider('kids').future))!.tiles.first.id, 'kids-id');
    expect((await a.read(speedDialProvider('chill').future))!.tiles.first.id, 'chill-id');
    expect(await a.read(speedDialProvider(null).future), isNull);
    expect(await b.read(speedDialProvider('kids').future), isNull);
    expect(plugin.moods, isEmpty);
  });

  testWidgets('offline Home shows and plays only usable downloads from that mood', (tester) async {
    final dir = Directory.systemTemp.createTempSync('home-speed-dial-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final items = <String, DownloadedItem>{};
    for (final id in _Plugin.trackIds) {
      final file = File('${dir.path}/$id');
      if (id != 'six') file.writeAsStringSync('fixture');
      items[id] = DownloadedItem(
        trackId: id, title: id, artist: '', localPath: file.path,
        relativePath: id, sizeBytes: 7, kind: MediaKind.music,
        downloadedAt: DateTime(2026),
      );
    }
    final online = container('A');
    await online.read(speedDialProvider('kids').future);
    plugin.moods.clear();
    await openMusic(tester, container('A', offline: true, downloads: DownloadsState(items: items)));
    expect(find.text('kids tile'), findsNothing);
    await tester.tap(find.text('Kids'));
    await tester.pumpAndSettle();
    expect(find.text('kids tile'), findsOneWidget);
    expect(find.text('kids short tile'), findsNothing);
    expect(find.text('Downloaded music'), findsNothing);
    await tester.tap(find.text('kids tile'));
    await tester.pumpAndSettle();
    expect(audio.played, ['one', 'two', 'three', 'four', 'five']);
    expect(plugin.moods, isEmpty);
  });
}
