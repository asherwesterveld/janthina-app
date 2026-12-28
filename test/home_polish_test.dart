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
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/ui/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Audio extends Fake implements AppAudioHandler {
  List<String>? played;
  int? index;
  Duration? start;

  @override
  Future<void> playQueue(
    List<AudioTrack> tracks, {
    int initialIndex = 0,
    bool suppressAutoplayPrefetch = false,
    Duration? startPosition,
    String? queueId,
  }) async {
    played = tracks.map((t) => t.id).toList();
    index = initialIndex;
    start = startPosition;
  }
}

class _Smart extends Fake implements SmartDownloadService {
  @override
  final runningNotifier = ValueNotifier(false);
}

class _Playback extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _Downloads extends DownloadsNotifier {
  _Downloads(this.items);
  final Map<String, DownloadedItem> items;
  @override
  DownloadsState build() => DownloadsState(items: items);
}

class _Pins extends PinnedItemsNotifier {
  @override
  List<PinnedItem> build() => [];
}

class _Podcasts extends PodcastsNotifier {
  @override
  List<PodcastShow> build() => [];
}

const song = AudioTrack(
  id: 's',
  title: 'Saved song',
  artist: 'A',
  kind: MediaKind.music,
  duration: Duration(seconds: 100),
);
const other = AudioTrack(
  id: 'o',
  title: 'Other',
  artist: 'B',
  kind: MediaKind.music,
);
const book = AudioTrack(
  id: 'b',
  title: 'Saved book',
  artist: 'C',
  kind: MediaKind.audiobook,
);
const episode = AudioTrack(
  id: 'e',
  title: 'Saved episode',
  artist: 'D',
  kind: MediaKind.podcast,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late AppStorage storage;
  late _Audio audio;
  AppStorage profile(String user) => AppStorage(
    prefs,
    session: JellyfinSession(
      serverUrl: 'https://example.test',
      userId: user,
      username: user,
      accessToken: 'fixture-secret',
      deviceId: 'fixture',
    ),
  );
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = profile('a');
    audio = _Audio();
  });

  Future<void> open(
    WidgetTester tester, {
    Map<String, DownloadedItem>? files,
  }) async {
    if (files != null) {
      await storage.saveSettings(const AppSettings(offlineMode: true));
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pinnedItemsProvider.overrideWith(_Pins.new),
          appStorageProvider.overrideWithValue(storage),
          jellyfinClientProvider.overrideWithValue(JellyfinClient()),
          audioHandlerProvider.overrideWithValue(audio),
          playbackProvider.overrideWith(_Playback.new),
          pluginCapabilitiesProvider.overrideWith((_) async => null),
          speedDialProvider.overrideWith((_, mood) async => null),
          downloadsProvider.overrideWith(() => _Downloads(files ?? {})),
          smartDownloadServiceProvider.overrideWithValue(_Smart()),
          podcastsProvider.overrideWith(_Podcasts.new),
          audiobooksProvider.overrideWith((_) => Stream.value([])),
          podcastInboxProvider.overrideWith((_) => Stream.value([])),
          newReleasesProvider.overrideWith((_) => Stream.value([])),
          homeFeedProvider.overrideWith(
            (_) => Stream.value(
              const HomeFeedData(
                quickPicks: [other],
                latestAlbums: [],
                continueListening: [],
                audiobooks: [],
                favorites: [],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: HomeScreen(onOpenLogin: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('All restores only this account’s last selection per kind', (
    tester,
  ) async {
    await storage.saveLastPlaybackState(
      queue: [other, song],
      currentIndex: 1,
      positionMs: 45000,
    );
    await storage.saveLastPlaybackState(
      queue: [book],
      currentIndex: 0,
      positionMs: 1234,
    );
    await storage.saveLastPlaybackState(
      queue: [episode],
      currentIndex: 0,
      positionMs: 5678,
    );
    await profile('b')
        .saveLastPlaybackState(queue: [other], currentIndex: 0, positionMs: 1);
    storage = profile('a');
    await open(tester);
    for (final t in [song, book, episode]) {
      expect(find.text(t.title), findsOneWidget);
    }
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .45,
    );
    await tester.tap(find.text(song.title));
    expect(audio.played, ['o', 's']);
    expect(audio.index, 1);
    expect(audio.start, const Duration(seconds: 45));
  });

  test('playback snapshots do not persist credential-bearing URLs', () async {
    const private = AudioTrack(
      id: 'p',
      title: 'Private',
      artist: '',
      kind: MediaKind.podcast,
      externalUrl: 'https://fixture:fixture-secret@example.test/stream',
      artworkUrl: 'https://example.test/img?api_key=fixture-secret',
    );
    await storage.saveLastPlaybackState(
      queue: [private],
      currentIndex: 0,
      positionMs: 500,
    );
    expect(
      prefs.getKeys().map(prefs.get).join(),
      isNot(contains('fixture-secret')),
    );
  });

  testWidgets('offline verifies downloaded file asynchronously on tap', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('home-continue-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/s')..writeAsStringSync('fixture');
    await storage.saveLastPlaybackState(
      queue: [other, song],
      currentIndex: 1,
      positionMs: 45000,
    );
    await storage.saveLastPlaybackState(
      queue: [book],
      currentIndex: 0,
      positionMs: 1234,
    );
    await open(
      tester,
      files: {
        song.id: DownloadedItem(
          trackId: song.id,
          title: 'Download ${song.id}',
          artist: '',
          localPath: '${dir.path}/${song.id}',
          relativePath: song.id,
          sizeBytes: 7,
          kind: song.kind,
          downloadedAt: DateTime(2026),
        ),
      },
    );
    expect(find.text(song.title), findsOneWidget);
    expect(find.text(book.title), findsNothing);
    file.deleteSync();
    await tester.tap(find.text(song.title));
    await tester.pump();
    expect(audio.played, isNull);
  });

  testWidgets('completion clears only matching sessions and refreshes Home', (
    tester,
  ) async {
    await storage.saveLastPlaybackState(
      queue: [other, song],
      currentIndex: 1,
      positionMs: 45000,
    );
    await storage.saveLastPlaybackState(
      queue: [book],
      currentIndex: 0,
      positionMs: 1234,
    );
    await open(tester);
    await storage.clearContinueListening(MediaKind.music, other.id);
    expect(storage.loadContinueListening(MediaKind.music)?.currentIndex, 1);
    await storage.clearContinueListening(MediaKind.music, song.id);
    await tester.pumpAndSettle();
    expect(find.text(song.title), findsNothing);
    expect(storage.loadLastPlaybackState()?.queue.single.id, book.id);
    await storage.clearContinueListening(MediaKind.audiobook, book.id);
    await tester.pumpAndSettle();
    expect(find.text('Continue listening'), findsNothing);
    expect(storage.loadLastPlaybackState(), isNull);
  });

  testWidgets('All updates from empty without inventing playback or progress', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Continue listening'), findsNothing);
    await storage.saveLastPlaybackState(
      queue: [song],
      currentIndex: 0,
      positionMs: 0,
    );
    await tester.pumpAndSettle();
    expect(find.text(song.title), findsOneWidget);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      0,
    );
    await storage.saveLastPlaybackState(
      queue: [song],
      currentIndex: 0,
      positionMs: 100000,
    );
    await tester.pumpAndSettle();
    expect(find.text('Continue listening'), findsNothing);
  });
}
