import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/storage/account_scope.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Player extends Fake implements AudioPlayer {
  List<UriAudioSource> _sequence = [];
  List<Uri> get sources => _sequence.map((s) => s.uri).toList();
  @override
  SequenceState get sequenceState => SequenceState(
    sequence: _sequence,
    currentIndex: currentIndex,
    shuffleIndices: List.generate(_sequence.length, (i) => i),
    shuffleModeEnabled: false,
    loopMode: LoopMode.off,
  );
  int plays = 0;
  Duration? loadedAt;
  @override
  int? currentIndex;
  @override
  bool get hasNext =>
      currentIndex != null && currentIndex! + 1 < sources.length;
  @override
  Future<void> seekToNext() async {
    if (hasNext) currentIndex = currentIndex! + 1;
  }

  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<int?> get currentIndexStream => const Stream.empty();
  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration get position => Duration.zero;
  @override
  bool playing = false;
  @override
  Future<void> stop() async {
    playing = false;
    processingState = ProcessingState.idle;
  }

  @override
  Future<void> clearAudioSources() async {
    currentIndex = null;
    _sequence = [];
  }

  @override
  Future<void> dispose() async {}
  @override
  Future<void> play() async {
    plays++;
    playing = true;
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    await onShuffle?.call();
  }

  Future<void> Function()? onShuffle;
  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    _sequence = audioSources.cast<UriAudioSource>().toList();
    loadedAt = initialPosition;
    currentIndex = sources.isEmpty ? null : initialIndex ?? 0;
    processingState = ProcessingState.ready;
    return null;
  }
}

AudioTrack track(String id, {MediaKind kind = MediaKind.music}) => AudioTrack(
  id: id,
  title: id,
  artist: 'Artist',
  kind: kind,
  source: MediaSource.podcast,
  externalUrl: 'https://example.invalid/$id',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DownloadManager downloads;
  late AppStorage storage;
  late _Player player;
  AppAudioHandler handler() {
    final client = JellyfinClient();
    final handler = AppAudioHandler(
      storage: storage,
      jellyfin: client,
      downloads: downloads,
      streamResolver: StreamResolver(
        jellyfin: client,
        downloads: downloads,
        qualityProvider: () => StreamingQuality.medium192,
      ),
      testPlayer: player,
    );
    addTearDown(handler.disposeHandler);
    return handler;
  }

  late Directory root;
  File file(String id) =>
      File('${root.path}/${AccountScope.device.directory}/$id.mp3');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    await storage.saveSettings(const AppSettings(offlineMode: true));
    player = _Player();
    final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    root = await Directory.systemTemp.createTemp('janthina-offline-');
    addTearDown(() => root.delete(recursive: true));
    for (final id in ['a', 'b', 'c']) {
      await file(id).create(recursive: true);
      await file(id).writeAsBytes([1]);
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: id,
          title: id,
          artist: 'Artist',
          relativePath: '${AccountScope.device.directory}/$id.mp3',
          sizeBytes: 1,
          kind: 'music',
          downloadedAt: 1,
          updatedAt: 1,
        ),
      );
    }
    downloads = DownloadManager.forTesting(db, root.path);
    addTearDown(downloads.detach);
    await downloads.loadForTesting();
  });

  test('deleted files stop resolving before background verification', () async {
    expect(downloads.getLocalPath('a'), file('a').path);
    await file('a').delete();
    expect(downloads.getLocalPath('a'), isNull);
  });

  test('offline episode selection loads only the second download', () async {
    final audio = handler();
    await audio.playQueue(
      [
        track('a', kind: MediaKind.podcast),
        track('b', kind: MediaKind.podcast),
      ],
      initialIndex: 1,
      startPosition: const Duration(seconds: 35),
    );
    expect(audio.snapshot.currentTrack?.id, 'b');
    expect(player.loadedAt, const Duration(seconds: 35));
    expect(player.sources, [file('b').uri]);
  });

  test(
    'a substitute download does not inherit missing song progress',
    () async {
      final audio = handler();
      await audio.playQueue([
        track('remote'),
        track('a'),
      ], startPosition: const Duration(seconds: 35));
      expect(player.sources, [file('a').uri]);
      expect(player.loadedAt, Duration.zero);
    },
  );

  test(
    'restored Play refuses a missing episode without network fallback',
    () async {
      await storage.saveLastPlaybackState(
        queue: [track('b', kind: MediaKind.podcast)],
        currentIndex: 0,
        positionMs: 45000,
      );
      final audio = handler();
      await file('b').delete();
      await audio.play();
      expect(player.sources, isEmpty);
      expect(player.plays, 0);
      expect(audio.snapshot.lastError, contains('Offline'));
    },
  );

  test(
    'offline skip rebuilds a mixed online sequence, including auto-advance',
    () async {
      await storage.saveSettings(const AppSettings());
      final audio = handler();
      await audio.playQueue([
        track('a'),
        track('remote'),
        track('b'),
        track('c'),
      ]);
      expect(player.sources[1].scheme, 'https');
      await storage.saveSettings(const AppSettings(offlineMode: true));
      await audio.skipToNext();
      expect(audio.snapshot.currentTrack?.id, 'b');
      expect(player.sources, [file('a').uri, file('b').uri, file('c').uri]);
      await file('b').delete();
      await audio.skipToPrevious();
      expect(audio.snapshot.currentTrack?.id, 'a');
      expect(player.sources, [file('a').uri, file('c').uri]);
    },
  );

  test(
    'offline enqueue cannot add remote sources to automatic playback',
    () async {
      final audio = handler();
      await audio.playSingle(track('a'));
      await audio.enqueueLast(track('remote'));
      await audio.enqueueNext(track('remote'));
      await audio.enqueueAllLast([track('remote')]);
      expect(audio.snapshot.queue.map((t) => t.id), ['a']);
    },
  );

  test(
    'switching offline during load discards an online source before install',
    () async {
      await storage.saveSettings(const AppSettings());
      final audio = handler();
      player.onShuffle = () =>
          storage.saveSettings(const AppSettings(offlineMode: true));
      await audio.playSingle(track('remote'));
      expect(player.sources, isEmpty);
      expect(player.plays, 0);
    },
  );

  test(
    'Play after switching offline replaces even a ready network playlist',
    () async {
      await storage.saveSettings(const AppSettings());
      final audio = handler();
      await audio.playQueue([track('a'), track('remote'), track('c')]);
      await storage.saveSettings(const AppSettings(offlineMode: true));
      await audio.play();
      expect(player.sources, [file('a').uri, file('c').uri]);
      expect(audio.snapshot.queue.map((t) => t.id), ['a', 'c']);
    },
  );

  test('going offline unloads the current network source', () async {
    await storage.saveSettings(const AppSettings());
    final audio = handler();
    await audio.playSingle(track('remote'));
    expect(player.sources.single.scheme, 'https');
    await storage.saveSettings(const AppSettings(offlineMode: true));
    await audio.refreshOfflineMode();
    expect(player.playing, isFalse);
    expect(player.sources, isEmpty);
    expect(audio.snapshot.lastError, contains('Offline'));
  });

  test(
    'settings transition alone rebinds native auto-advance to downloads',
    () async {
      await storage.saveSettings(const AppSettings());
      final audio = handler();
      await audio.playQueue([track('a'), track('remote'), track('c')]);
      await storage.saveSettings(const AppSettings(offlineMode: true));
      await audio.refreshOfflineMode();
      expect(player.sources, [file('a').uri, file('c').uri]);
      expect(player.playing, isTrue);
    },
  );
}
