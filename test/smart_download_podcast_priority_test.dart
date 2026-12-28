import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/downloads/smart_download_service.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/account_scope.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';

class _FakeJellyfin extends Fake implements JellyfinClient {
  @override
  bool get isAuthenticated => false;
}

class _FakePodcastService extends Fake implements PodcastService {
  int refreshCalls = 0;

  @override
  Future<PodcastFeedResult?> refreshFeedIntoDb(
    String feedUrl,
    LibraryDb db,
  ) async {
    refreshCalls++;
    return null;
  }
}

class _FakeAppStorage extends Fake implements AppStorage {}

void main() {
  test(
    'SmartDownloadService downloads podcast inbox episodes even when smart music fills the cap',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final epBytes = List<int>.filled(1024 * 64, 42); // 64 KB episode
      server.listen((req) async {
        req.response.statusCode = HttpStatus.ok;
        req.response.headers.contentType = ContentType('audio', 'mpeg');
        req.response.contentLength = epBytes.length;
        req.response.add(epBytes);
        await req.response.close();
      });

      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('janthina-smart-pod-');
      addTearDown(() => root.delete(recursive: true));

      final manager = DownloadManager.forTesting(db, root.path);
      const capMb = 1;
      const musicSizeBytes = 1024 * 1024; // 100% of 1 MB cap
      final musicRel = '${AccountScope.device.directory}/smart_music_1.mp3';
      final musicFile = await File('${root.path}/$musicRel')
          .create(recursive: true);
      await musicFile.writeAsBytes(List<int>.filled(16, 1));
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'music-1',
          title: 'Old Smart Song',
          artist: 'Artist',
          relativePath: musicRel,
          sizeBytes: musicSizeBytes,
          kind: MediaKind.music.name,
          isSmart: const Value(true),
          downloadedAt: 1000,
          updatedAt: 1000,
        ),
      );
      await manager.loadForTesting();
      expect(manager.state.isDownloaded('music-1'), isTrue);
      expect(manager.state.totalBytes, musicSizeBytes);

      const feedUrl = 'https://example.org/feed.xml';
      const show = PodcastShow(
        feedUrl: feedUrl,
        title: 'Test Show',
        author: 'Host',
      );
      final epUrl = 'http://${server.address.host}:${server.port}/ep1.mp3';
      await db.replacePodcastEpisodes(feedUrl, [
        AudioTrack(
          id: 'pod:ep-1',
          title: 'Fresh Episode',
          artist: 'Test Show',
          album: 'Test Show',
          albumId: feedUrl,
          source: MediaSource.podcast,
          externalUrl: epUrl,
          kind: MediaKind.podcast,
          duration: const Duration(minutes: 30),
          publishedAt: DateTime.utc(2026, 12, 28),
        ),
      ]);

      final podcastService = _FakePodcastService();
      final progressTitles = <String>[];
      var finishedCalls = 0;
      final smartService = SmartDownloadService(
        downloadManager: manager,
        jellyfin: _FakeJellyfin(),
        podcastService: podcastService,
        db: db,
        storage: _FakeAppStorage(),
        defaultOnProgress: ({
          required String title,
          required String body,
          int current = 0,
          int total = 0,
        }) async {
          progressTitles.add(title);
        },
        onFinished: () async {
          finishedCalls++;
        },
      );

      final added = await smartService.run(
        settings: const AppSettings(
          smartDownloadCapMb: capMb,
        ),
        podcasts: const [show],
      );

      expect(podcastService.refreshCalls, 1);
      expect(added, 1);
      expect(progressTitles, isNotEmpty);
      expect(
        progressTitles.any((t) => t.contains('Podcasts')),
        isTrue,
      );
      expect(finishedCalls, 1);
      expect(manager.state.isDownloaded('pod:ep-1'), isTrue);
      // Old smart music track should have been evicted to make room for the podcast.
      expect(manager.state.isDownloaded('music-1'), isFalse);
      expect(manager.state.totalBytes, lessThanOrEqualTo(capMb * 1024 * 1024));
    },
  );

  test(
    'SmartDownloadService sets lastRunHitCap when non-evictable downloads fill the cap',
    () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final root = await Directory.systemTemp.createTemp('janthina-smart-cap-');
      addTearDown(() => root.delete(recursive: true));

      final manager = DownloadManager.forTesting(db, root.path);
      const capMb = 1;
      final podRel = '${AccountScope.device.directory}/pod_big.mp3';
      final podFile = await File('${root.path}/$podRel')
          .create(recursive: true);
      await podFile.writeAsBytes(List<int>.filled(16, 1));
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'pod:big',
          title: 'Big Podcast Episode',
          artist: 'Test Show',
          relativePath: podRel,
          sizeBytes: 1024 * 1024, // 100% of 1 MB cap
          kind: MediaKind.podcast.name,
          isSmart: const Value(true),
          downloadedAt: 1000,
          updatedAt: 1000,
        ),
      );
      await manager.loadForTesting();

      final smartService = SmartDownloadService(
        downloadManager: manager,
        jellyfin: _FakeJellyfin(),
        podcastService: _FakePodcastService(),
        db: db,
        storage: _FakeAppStorage(),
      );

      final added = await smartService.run(
        settings: const AppSettings(smartDownloadCapMb: capMb),
        podcasts: const [
          PodcastShow(
            feedUrl: 'https://example.org/feed.xml',
            title: 'Test Show',
            author: 'Host',
          ),
        ],
      );

      expect(added, 0);
      expect(smartService.lastRunHitCap, isTrue);
    },
  );
}
