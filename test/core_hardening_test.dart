import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart' show MediaItem;
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/local_audio_engine.dart';
import 'package:janthina/core/audio/playback_engine.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/discovery/discovery_service.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/account_scope.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FailingQueueEngine implements LocalAudioEngine {
  _FailingQueueEngine({
    required this.streamResolver,
    required this.mediaItemMapper,
  });

  @override
  final StreamResolver streamResolver;

  @override
  bool Function()? get offlineMode => null;

  @override
  final MediaItem Function(AudioTrack) mediaItemMapper;

  final _stateCtrl = StreamController<EngineState>.broadcast();
  final _playerStateCtrl = StreamController<PlayerState>.broadcast();
  final _positionCtrl = StreamController<Duration>.broadcast();
  final _durationCtrl = StreamController<Duration?>.broadcast();
  final _currentIndexCtrl = StreamController<int?>.broadcast();
  final _sequenceStateCtrl = StreamController<SequenceState?>.broadcast();
  final _playbackEventCtrl = StreamController<PlaybackEvent>.broadcast();

  bool throwOnInsert = false;
  bool throwOnAppend = false;
  List<AudioTrack> _tracks = const [];
  int? _currentIndex;
  ProcessingState _processingState = ProcessingState.idle;
  bool _playing = false;

  @override
  Stream<EngineState> get stateStream => _stateCtrl.stream;
  @override
  Stream<PlayerState> get playerStateStream => _playerStateCtrl.stream;
  @override
  Stream<Duration> get positionStream => _positionCtrl.stream;
  @override
  Stream<Duration?> get durationStream => _durationCtrl.stream;
  @override
  Stream<int?> get currentIndexStream => _currentIndexCtrl.stream;
  @override
  Stream<SequenceState?> get sequenceStateStream => _sequenceStateCtrl.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream => _playbackEventCtrl.stream;

  @override
  bool get isActive => true;
  @override
  Duration get position => Duration.zero;
  @override
  Duration? get duration => Duration.zero;
  @override
  bool get isPlaying => _playing;
  @override
  double get speed => 1.0;
  @override
  bool get isLoadingSource => false;
  @override
  bool get loadedOffline => false;
  @override
  int? get currentIndex => _currentIndex;
  @override
  ProcessingState get processingState => _processingState;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  bool get hasNext =>
      _currentIndex != null && _currentIndex! + 1 < _tracks.length;
  @override
  bool get hasPrevious => _currentIndex != null && _currentIndex! > 0;
  @override
  String? get currentSourceTagId =>
      (_currentIndex != null &&
          _currentIndex! >= 0 &&
          _currentIndex! < _tracks.length)
      ? _tracks[_currentIndex!].id
      : null;

  @override
  PlaybackEvent get playbackEvent => PlaybackEvent(
    processingState: _processingState,
    currentIndex: _currentIndex,
  );

  @override
  void detach() {}
  @override
  Future<void> play() async {
    _playing = true;
  }

  @override
  Future<void> pause() async {
    _playing = false;
  }

  @override
  Future<void> stop() async {
    _playing = false;
    _processingState = ProcessingState.idle;
  }

  @override
  Future<void> unload() async {
    await stop();
    _tracks = const [];
    _currentIndex = null;
  }

  @override
  Future<void> seek(Duration position) async {}
  @override
  Future<void> setSpeed(double speed) async {}
  @override
  Future<void> setLoopMode(LoopMode mode) async {}
  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> seekToNext() async {}
  @override
  Future<void> seekToPrevious() async {}

  @override
  Future<void> loadQueue(
    List<AudioTrack> tracks, {
    required int initialIndex,
    required Duration initialPosition,
    double speed = 1.0,
    LoopMode loopMode = LoopMode.off,
    bool autoPlay = true,
  }) async {
    _tracks = List<AudioTrack>.from(tracks);
    _currentIndex = initialIndex.clamp(0, tracks.length - 1);
    _processingState = ProcessingState.ready;
    _playing = autoPlay;
  }

  @override
  Future<void> jumpToIndex(
    int index, {
    Duration position = Duration.zero,
    AudioTrack? track,
    List<AudioTrack>? fullQueue,
    bool forceReload = false,
    double? speed,
    LoopMode? loopMode,
  }) async {}

  @override
  Future<void> insertTrack(int index, AudioTrack track) async {
    if (throwOnInsert) {
      throw StateError('insert failed');
    }
    _tracks = List<AudioTrack>.from(_tracks)..insert(index, track);
  }

  @override
  Future<void> appendTrack(AudioTrack track) async {
    if (throwOnAppend) {
      throw StateError('append failed');
    }
    _tracks = [..._tracks, track];
  }

  @override
  Future<void> moveTrack(int oldIndex, int newIndex) async {}
  @override
  Future<void> removeTrackAt(int index) async {}
  @override
  Future<void> syncQueueOrder(
    List<AudioTrack> tracks, {
    required int oldCurrentIndex,
    required int newCurrentIndex,
  }) async {}

  @override
  Future<void> dispose() async {
    await _stateCtrl.close();
    await _playerStateCtrl.close();
    await _positionCtrl.close();
    await _durationCtrl.close();
    await _currentIndexCtrl.close();
    await _sequenceStateCtrl.close();
    await _playbackEventCtrl.close();
  }
}

class _FakeRealPlayer extends Fake implements AudioPlayer {
  final List<AudioSource> _sources = [];
  bool throwOnInsertSource = false;
  bool throwOnAddSource = false;
  int? failAddOnCall;
  int addCalls = 0;

  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();
  @override
  Stream<Duration> get positionStream => const Stream.empty();
  @override
  Stream<Duration?> get durationStream => const Stream.empty();
  @override
  Stream<int?> get currentIndexStream => const Stream.empty();
  @override
  Stream<SequenceState> get sequenceStateStream => const Stream.empty();
  @override
  Stream<PlaybackEvent> get playbackEventStream => const Stream.empty();
  @override
  PlaybackEvent get playbackEvent => PlaybackEvent(
    processingState: processingState,
    currentIndex: currentIndex,
  );
  @override
  SequenceState get sequenceState => SequenceState(
    sequence: const [],
    currentIndex: currentIndex,
    shuffleIndices: const [],
    shuffleModeEnabled: false,
    loopMode: loopMode,
  );

  @override
  ProcessingState processingState = ProcessingState.idle;
  @override
  Duration position = Duration.zero;
  @override
  Duration? duration = Duration.zero;
  @override
  Duration bufferedPosition = Duration.zero;
  @override
  bool playing = false;
  @override
  double speed = 1.0;
  @override
  LoopMode loopMode = LoopMode.off;
  @override
  int? currentIndex;
  @override
  bool get hasNext =>
      currentIndex != null && currentIndex! + 1 < _sources.length;
  @override
  bool get hasPrevious => currentIndex != null && currentIndex! > 0;

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {}
  @override
  Future<void> setLoopMode(LoopMode mode) async {
    loopMode = mode;
  }

  @override
  Future<void> setSpeed(double speed) async {
    this.speed = speed;
  }

  @override
  Future<void> setVolume(double volume) async {}
  @override
  Future<void> play() async {
    playing = true;
  }

  @override
  Future<void> pause() async {
    playing = false;
  }

  @override
  Future<void> stop() async {
    playing = false;
    processingState = ProcessingState.idle;
  }

  @override
  Future<void> clearAudioSources() async {
    _sources.clear();
    currentIndex = null;
  }

  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> audioSources, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    _sources
      ..clear()
      ..addAll(audioSources);
    currentIndex = _sources.isEmpty ? null : initialIndex ?? 0;
    processingState = ProcessingState.ready;
    return null;
  }

  @override
  Future<void> insertAudioSource(int index, AudioSource audioSource) async {
    if (throwOnInsertSource) {
      throw StateError('player insert failed');
    }
    _sources.insert(index, audioSource);
  }

  @override
  Future<void> addAudioSource(AudioSource audioSource) async {
    addCalls++;
    if (throwOnAddSource ||
        (failAddOnCall != null && addCalls == failAddOnCall)) {
      throw StateError('player add failed');
    }
    _sources.add(audioSource);
  }

  @override
  Future<void> dispose() async {}
}

class _StreamingAdapter implements HttpClientAdapter {
  _StreamingAdapter({
    required this.onChunkSent,
    required this.releaseBody,
    required this.onCancelled,
  });

  final Completer<void> onChunkSent;
  final Completer<void> releaseBody;
  final Completer<void> onCancelled;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final controller = StreamController<Uint8List>();
    unawaited(
      cancelFuture?.then((_) {
        if (!onCancelled.isCompleted) onCancelled.complete();
        if (!controller.isClosed) {
          unawaited(controller.close());
        }
      }),
    );
    controller.add(Uint8List.fromList(List<int>.filled(64, 65)));
    if (!onChunkSent.isCompleted) onChunkSent.complete();
    unawaited(
      releaseBody.future.then((_) {
        if (!controller.isClosed) {
          controller.add(Uint8List.fromList(List<int>.filled(960, 66)));
          unawaited(controller.close());
        }
      }),
    );
    return ResponseBody(
      controller.stream,
      200,
      headers: {
        Headers.contentLengthHeader: ['1024'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DownloadManager cancel-on-clear hardening', () {
    test('clearAll and deleteDownload cancel active transfers before deleting state', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('janthina-dl-race-');
      addTearDown(() => root.delete(recursive: true));

      var chunkStarted = Completer<void>();
      var releaseBody = Completer<void>();
      var cancelled = Completer<void>();
      final dio = Dio()
        ..httpClientAdapter = _StreamingAdapter(
          onChunkSent: chunkStarted,
          releaseBody: releaseBody,
          onCancelled: cancelled,
        );
      addTearDown(() => dio.close(force: true));

      final manager = DownloadManager.forTesting(db, root.path, dio: dio);
      addTearDown(manager.detach);

      const track = AudioTrack(
        id: 'track-race-1',
        title: 'Race Track',
        artist: 'Artist',
        kind: MediaKind.music,
        externalUrl: 'https://example.invalid/audio.mp3',
      );

      final downloadFuture = manager.downloadTrack(track);
      await chunkStarted.future;
      expect(manager.progress.containsKey(track.id), isTrue);

      await manager.clearAll();
      await cancelled.future;
      releaseBody.complete();
      await downloadFuture;

      expect(manager.progress, isEmpty);
      expect(manager.state.items, isEmpty);
      expect(await db.getDownloads(), isEmpty);
      expect(manager.getLocalPath(track.id), isNull);

      // Verify deleteDownload also cancels an active transfer before completion.
      chunkStarted = Completer<void>();
      releaseBody = Completer<void>();
      cancelled = Completer<void>();
      dio.httpClientAdapter = _StreamingAdapter(
        onChunkSent: chunkStarted,
        releaseBody: releaseBody,
        onCancelled: cancelled,
      );

      final secondFuture = manager.downloadTrack(track);
      await chunkStarted.future;
      await manager.deleteDownload(track.id);
      await cancelled.future;
      releaseBody.complete();
      await secondFuture;

      expect(manager.progress, isEmpty);
      expect(manager.state.items, isEmpty);
      expect(await db.getDownloads(), isEmpty);
    });

    test('clearJellyfinDownloads cancels in-flight music while keeping downloaded podcast', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('janthina-dl-jf-');
      addTearDown(() => root.delete(recursive: true));

      final relPath = '${AccountScope.device.directory}/pod_1.mp3';
      final podFile = File('${root.path}/$relPath');
      await podFile.create(recursive: true);
      await podFile.writeAsBytes([1, 2, 3]);
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'pod:ep1',
          title: 'Pod Ep',
          artist: 'Host',
          relativePath: relPath,
          sizeBytes: 3,
          kind: MediaKind.podcast.name,
          downloadedAt: 1,
          updatedAt: 1,
        ),
      );

      final chunkStarted = Completer<void>();
      final releaseBody = Completer<void>();
      final cancelled = Completer<void>();
      final dio = Dio()
        ..httpClientAdapter = _StreamingAdapter(
          onChunkSent: chunkStarted,
          releaseBody: releaseBody,
          onCancelled: cancelled,
        );
      addTearDown(() => dio.close(force: true));

      final manager = DownloadManager.forTesting(db, root.path, dio: dio);
      addTearDown(manager.detach);
      await manager.loadForTesting();

      const musicTrack = AudioTrack(
        id: 'song-race-2',
        title: 'Music Track',
        artist: 'Artist',
        kind: MediaKind.music,
        externalUrl: 'https://example.invalid/song.mp3',
      );

      final downloadFuture = manager.downloadTrack(musicTrack);
      await chunkStarted.future;

      await manager.clearJellyfinDownloads();
      await cancelled.future;
      releaseBody.complete();
      await downloadFuture;

      expect(manager.state.items.containsKey('song-race-2'), isFalse);
      expect(manager.state.items.containsKey('pod:ep1'), isTrue);
      expect(manager.getLocalPath('pod:ep1'), podFile.path);
    });
  });

  group('PodcastService parsing & JSON hardening', () {
    test('fetchFeed parses Atom <feed> and sets albumId to feedUrl', () async {
      const feedUrl = 'https://example.invalid/atom.xml';
      const atomXml = '''
<?xml version="1.0" encoding="utf-8"?>
<feed xmlns="http://www.w3.org/2005/Atom">
  <title>Atom Show</title>
  <subtitle>Weekly science</subtitle>
  <author><name>Dr. Atom</name></author>
  <entry>
    <id>ep-atom-1</id>
    <title>Episode One</title>
    <published>2026-01-15T10:30:00Z</published>
    <summary>First episode notes</summary>
    <link rel="enclosure" type="audio/mpeg" href="https://cdn.example.invalid/ep1.mp3"/>
  </entry>
</feed>
''';
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (req, handler) {
            handler.resolve(
              Response<String>(
                requestOptions: req,
                statusCode: 200,
                data: atomXml,
              ),
            );
          },
        ),
      );
      final service = PodcastService(dio: dio);
      final result = await service.fetchFeed(feedUrl);

      expect(result.show?.title, 'Atom Show');
      expect(result.show?.author, 'Dr. Atom');
      expect(result.episodes, hasLength(1));
      expect(result.episodes.single.albumId, feedUrl);
      expect(
        result.episodes.single.externalUrl,
        'https://cdn.example.invalid/ep1.mp3',
      );
    });

    test(
      'fetchFeed throws FormatException when <channel> and <feed> are missing',
      () async {
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (req, handler) {
              handler.resolve(
                Response<String>(
                  requestOptions: req,
                  statusCode: 200,
                  data: '<html><body><h1>502 Bad Gateway</h1></body></html>',
                ),
              );
            },
          ),
        );
        final service = PodcastService(dio: dio);
        await expectLater(
          service.fetchFeed('https://example.invalid/broken.xml'),
          throwsFormatException,
        );
      },
    );

    test(
      'searchPodcasts returns empty list on malformed JSON payloads',
      () async {
        var payload = 'not-json';
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (req, handler) {
              handler.resolve(
                Response<String>(
                  requestOptions: req,
                  statusCode: 200,
                  data: payload,
                ),
              );
            },
          ),
        );
        final service = PodcastService(dio: dio);

        expect(await service.searchPodcasts('test'), isEmpty);

        payload = '["unexpected-array"]';
        expect(await service.searchPodcasts('test'), isEmpty);

        payload = '{"results": "not-a-list"}';
        expect(await service.searchPodcasts('test'), isEmpty);

        payload = '{"results": [123, {"collectionName": "No Feed"}, {"feedUrl": "https://a.invalid/rss", "collectionName": "Valid"}]}';
        final shows = await service.searchPodcasts('test');
        expect(shows, hasLength(1));
        expect(shows.single.title, 'Valid');
      },
    );
  });

  group('LibraryDb episode albumId preservation', () {
    test(
      '_episodeFromRow sets albumId to feedUrl for show speed lookup',
      () async {
        const feedUrl = 'https://example.invalid/pod.xml';
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        await db.upsertPodcast(
          const PodcastShow(
            feedUrl: feedUrl,
            title: 'Show Title',
            author: 'Host',
          ),
        );
        await db.saveShowSettings(feedUrl, defaultSpeed: 1.75);
        await db.replacePodcastEpisodes(feedUrl, [
          AudioTrack(
            id: 'pod:ep1',
            title: 'Ep 1',
            artist: 'Show Title',
            album: 'Show Title',
            kind: MediaKind.podcast,
            source: MediaSource.podcast,
            publishedAt: DateTime.utc(2026, 2, 2),
          ),
        ]);

        final cached = await db.getCachedEpisodes(feedUrl);
        expect(cached, hasLength(1));
        expect(cached.single.albumId, feedUrl);

        final allCached = await db.getAllCachedPodcastEpisodes();
        expect(allCached.single.albumId, feedUrl);

        final speed = await db.getEpisodeShowDefaultSpeed(
          cached.single.id,
          feedUrl: cached.single.albumId,
        );
        expect(speed, 1.75);
      },
    );
  });

  group('DiscoveryService bounded TTL cache', () {
    test('caches queries, expires by TTL, and clears on disable', () async {
      var now = DateTime.utc(2026, 1, 1, 12);
      var enabled = true;
      var networkCalls = 0;

      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (req, handler) {
            networkCalls++;
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: req,
                statusCode: 200,
                data: {
                  'data': [
                    {
                      'id': 1,
                      'title': 'Song ${req.queryParameters['q']}',
                      'preview': 'https://cdn.example.invalid/p.mp3',
                      'artist': {'id': 2, 'name': 'Artist'},
                      'album': {'id': 3, 'title': 'Album'},
                    },
                  ],
                },
              ),
            );
          },
        ),
      );

      final discovery = DiscoveryService(
        dio: dio,
        isEnabled: () => enabled,
        cacheTtl: const Duration(minutes: 5),
        maxCacheEntries: 2,
        now: () => now,
      );

      final first = await discovery.searchTracks('Miles');
      final second = await discovery.searchTracks('miles');
      expect(first, hasLength(1));
      expect(second, hasLength(1));
      expect(networkCalls, 1);

      // Advance past TTL -> refreshes from network.
      now = now.add(const Duration(minutes: 6));
      await discovery.searchTracks('Miles');
      expect(networkCalls, 2);

      // Fill cache past maxCacheEntries (2) to verify eviction of oldest key.
      await discovery.searchTracks('Coltrane');
      await discovery.searchTracks('Evans');
      expect(networkCalls, 4);
      await discovery.searchTracks('Miles');
      expect(networkCalls, 5);

      // Disabling clears cache cleanly.
      enabled = false;
      expect(await discovery.searchTracks('Evans'), isEmpty);
      enabled = true;
      await discovery.searchTracks('Evans');
      expect(networkCalls, 6);
    });
  });

  group('AudioHandler queue & offline skip hardening', () {
    test('empty queue skip in offline mode is a no-op and engine insert/append failures roll back queue state', () async {
      const castChannel = MethodChannel('app.janthina.player/cast');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(castChannel, (call) async {
            if (call.method == 'getState') {
              return <String, dynamic>{'supported': true, 'connected': false};
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(castChannel, null);
      });

      SharedPreferences.setMockInitialValues({});
      final storage = AppStorage(await SharedPreferences.getInstance());
      await storage.saveSettings(const AppSettings(offlineMode: true));

      final dio = Dio()..httpClientAdapter = _NoopAdapter();
      addTearDown(() => dio.close(force: true));
      final jellyfin = JellyfinClient(dio: dio)
        ..setSession(
          const JellyfinSession(
            serverUrl: 'https://jellyfin.example.test',
            userId: 'u1',
            username: 'alice',
            accessToken: 'tok-1',
            deviceId: 'dev-1',
          ),
        );
      final resolver = StreamResolver(
        jellyfin: jellyfin,
        qualityProvider: () => StreamingQuality.original,
      );
      final cast = CastManager(streamResolver: resolver);
      final engine = _FailingQueueEngine(
        streamResolver: resolver,
        mediaItemMapper: (t) => MediaItem(id: t.id, title: t.title),
      );
      final handler = AppAudioHandler(
        storage: storage,
        jellyfin: jellyfin,
        streamResolver: resolver,
        cast: cast,
        localEngine: engine,
      );
      addTearDown(handler.disposeHandler);
      await Future<void>.delayed(Duration.zero);

      // Empty queue offline skip must not throw.
      await handler.skipToNext();
      await handler.skipToPrevious();
      expect(handler.snapshot.queue, isEmpty);

      // Switch online for playQueue + enqueue rollback checks.
      await storage.saveSettings(const AppSettings());
      const t1 = AudioTrack(
        id: 't1',
        title: 'Track 1',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t2 = AudioTrack(
        id: 't2',
        title: 'Track 2',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const tFail = AudioTrack(
        id: 'tFail',
        title: 'Fail Track',
        artist: 'Artist',
        kind: MediaKind.music,
      );

      await handler.playQueue([t1, t2]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);

      engine.throwOnInsert = true;
      await handler.enqueueNext(tFail);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);
      expect(handler.queue.value.map((m) => m.id), ['t1', 't2']);
      expect(handler.snapshot.lastError, contains('Queue update failed'));

      engine.throwOnAppend = true;
      await handler.enqueueLast(tFail);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);
      expect(handler.queue.value.map((m) => m.id), ['t1', 't2']);

      // enqueueAllLast rolls back un-appended suffix on partial failure and
      // full list when first append throws.
      const t3 = AudioTrack(
        id: 't3',
        title: 'Track 3',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t4 = AudioTrack(
        id: 't4',
        title: 'Track 4',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t5 = AudioTrack(
        id: 't5',
        title: 'Track 5',
        artist: 'Artist',
        kind: MediaKind.music,
      );

      engine.throwOnAppend = false;
      await handler.enqueueAllLast([t3]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 't3']);

      engine.throwOnAppend = true;
      await handler.enqueueAllLast([t4, t5]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 't3']);
      expect(handler.queue.value.map((m) => m.id), ['t1', 't2', 't3']);
      expect(storage.loadLastPlaybackState()?.queue.map((t) => t.id), [
        't1',
        't2',
        't3',
      ]);
    });

    test('real LocalAudioEngine rethrows insert/append errors so AppAudioHandler rolls back', () async {
      const castChannel = MethodChannel('app.janthina.player/cast');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(castChannel, (call) async {
            if (call.method == 'getState') {
              return <String, dynamic>{'supported': true, 'connected': false};
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(castChannel, null);
      });

      SharedPreferences.setMockInitialValues({});
      final storage = AppStorage(await SharedPreferences.getInstance());
      final dio = Dio()..httpClientAdapter = _NoopAdapter();
      addTearDown(() => dio.close(force: true));
      final jellyfin = JellyfinClient(dio: dio)
        ..setSession(
          const JellyfinSession(
            serverUrl: 'https://jellyfin.example.test',
            userId: 'u1',
            username: 'alice',
            accessToken: 'tok-1',
            deviceId: 'dev-1',
          ),
        );
      final resolver = StreamResolver(
        jellyfin: jellyfin,
        qualityProvider: () => StreamingQuality.original,
      );
      final cast = CastManager(streamResolver: resolver);
      final player = _FakeRealPlayer();
      var engineOffline = false;
      final realEngine = LocalAudioEngine(
        streamResolver: resolver,
        mediaItemMapper: (t) => MediaItem(id: t.id, title: t.title),
        player: player,
        offlineMode: () => engineOffline,
      );
      final handler = AppAudioHandler(
        storage: storage,
        jellyfin: jellyfin,
        streamResolver: resolver,
        cast: cast,
        localEngine: realEngine,
      );
      addTearDown(handler.disposeHandler);
      await Future<void>.delayed(Duration.zero);

      const t1 = AudioTrack(
        id: 't1',
        title: 'Track 1',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t2 = AudioTrack(
        id: 't2',
        title: 'Track 2',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t3 = AudioTrack(
        id: 't3',
        title: 'Track 3',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t4 = AudioTrack(
        id: 't4',
        title: 'Track 4',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t5 = AudioTrack(
        id: 't5',
        title: 'Track 5',
        artist: 'Artist',
        kind: MediaKind.music,
      );

      await handler.playQueue([t1, t2]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);

      // 1) LocalAudioEngine._buildAudioSource throws in offline mode.
      engineOffline = true;
      await handler.enqueueNext(t3);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);
      expect(handler.snapshot.lastError, contains('Queue update failed'));

      await handler.enqueueLast(t3);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);

      // 2) AudioPlayer.insertAudioSource / addAudioSource throws.
      engineOffline = false;
      player.throwOnInsertSource = true;
      await handler.enqueueNext(t3);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2']);

      // 3) enqueueAllLast partial failure mid-batch: t3 appends, t4 fails -> t3 kept, t4 & t5 rolled back.
      player.throwOnInsertSource = false;
      player.failAddOnCall = 2;
      await handler.enqueueAllLast([t3, t4, t5]);
      expect(handler.snapshot.queue.map((t) => t.id), ['t1', 't2', 't3']);
      expect(handler.queue.value.map((m) => m.id), ['t1', 't2', 't3']);
      expect(handler.snapshot.lastError, contains('Queue update failed'));
    });

    test('CastManager insertTrack and appendTrack restore active queue and rethrow on failure', () async {
      const castChannel = MethodChannel('app.janthina.player/cast');
      var failInsert = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(castChannel, (call) async {
            if (call.method == 'getState') {
              return <String, dynamic>{
                'supported': true,
                'connected': true,
                'deviceId': 'spk-1',
                'deviceName': 'Speaker',
                'currentTrackId': 'c1',
              };
            }
            if (call.method == 'insertTrack' && failInsert) {
              throw PlatformException(code: 'CAST_ERR', message: 'failed');
            }
            if (call.method == 'loadQueue' ||
                call.method == 'insertTrack' ||
                call.method == 'replaceUpcoming') {
              return true;
            }
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(castChannel, null);
      });

      final cast = CastManager();
      addTearDown(cast.detach);
      await Future<void>.delayed(Duration.zero);

      const c1 = AudioTrack(
        id: 'c1',
        title: 'Cast 1',
        artist: 'Artist',
        kind: MediaKind.music,
        externalUrl: 'https://example.invalid/1.mp3',
      );
      const c2 = AudioTrack(
        id: 'c2',
        title: 'Cast 2',
        artist: 'Artist',
        kind: MediaKind.music,
        externalUrl: 'https://example.invalid/2.mp3',
      );
      const cBad = AudioTrack(
        id: 'cBad',
        title: 'Bad',
        artist: 'Artist',
        kind: MediaKind.music,
        externalUrl: 'https://example.invalid/bad.mp3',
      );

      await cast.loadQueue([c1, c2]);
      failInsert = true;

      await expectLater(
        cast.insertTrack(1, cBad),
        throwsA(isA<PlatformException>()),
      );
      await expectLater(
        cast.appendTrack(cBad),
        throwsA(isA<PlatformException>()),
      );

      // Verify _activeQueue was restored by moving c2 before c1 (fails if cBad remained).
      expect(await cast.moveTrack(1, 0, fullQueue: [c1, c2]), isTrue);
    });
  });
}
