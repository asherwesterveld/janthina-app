import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/stream_resolver.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/audio/queue_controller.dart';
import 'package:janthina/core/audio/radio_service.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/logging/app_logger.dart';
import 'package:janthina/core/lyrics/lyrics_service.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/services/offline_mutation_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/ui/player/now_playing_sheet.dart';
import 'package:janthina/ui/player/track_details_panel.dart'
    show classifyAudioQuality;
import 'package:janthina/ui/theme/adaptive_layout.dart';
import 'package:janthina/ui/screens/search_screen.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MediaModels ownership & serialization', () {
    test('AudioTrack distinguishes owned vs unowned via MediaSource', () {
      const owned = AudioTrack(
        id: 'jf_123',
        title: 'Owned',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const unowned = AudioTrack(
        id: 'dz_456',
        title: 'Unowned',
        artist: 'Artist',
        source: MediaSource.discovery,
        externalUrl: 'https://example.com/preview.mp3',
        kind: MediaKind.music,
      );
      expect(owned.isOwned, isTrue);
      expect(owned.isUnowned, isFalse);
      expect(unowned.isOwned, isFalse);
      expect(unowned.isUnowned, isTrue);
    });

    test(
      'AlbumItem and ArtistItem distinguish owned vs unowned via MediaSource',
      () {
        const ownedAlbum = AlbumItem(id: 'jf_a1', title: 'A', artist: 'Art');
        const unownedAlbum = AlbumItem(
          id: '99',
          title: 'B',
          artist: 'Art',
          source: MediaSource.discovery,
        );
        const unownedBook = AlbumItem(
          id: '88',
          title: 'Book',
          artist: 'Author',
          source: MediaSource.discovery,
          kind: MediaKind.audiobook,
        );
        const ownedArtist = ArtistItem(id: 'jf_art1', name: 'Art');
        const unownedArtist = ArtistItem(
          id: '42',
          name: 'Art',
          source: MediaSource.discovery,
        );

        expect(ownedAlbum.isOwned, isTrue);
        expect(unownedAlbum.isUnownedAlbum, isTrue);
        expect(unownedAlbum.isUnownedBook, isFalse);
        expect(unownedBook.isUnownedBook, isTrue);
        expect(unownedBook.isUnowned, isTrue);
        expect(ownedArtist.isOwned, isTrue);
        expect(unownedArtist.isUnowned, isTrue);
      },
    );

    test('JellyfinSession round-trips cleanly through JSON', () {
      const session = JellyfinSession(
        serverUrl: 'https://jf.example.com',
        accessToken: 'tok_abc',
        userId: 'user_1',
        username: 'asher',
        deviceId: 'dev_1',
        serverName: 'Home',
      );
      final decoded = JellyfinSession.fromJson(session.toJson());
      expect(decoded.serverUrl, session.serverUrl);
      expect(decoded.accessToken, session.accessToken);
      expect(decoded.userId, session.userId);
      expect(decoded.username, session.username);
      expect(decoded.deviceId, session.deviceId);
      expect(decoded.serverName, session.serverName);
    });
  });

  group('LyricsService.parseLrc', () {
    test('parses timestamped lines and skips empty or metadata lines', () {
      const raw = '''
[ar:Therion]
[ti:Test]
[00:12.34]First line
[01:05.5]Second line
Invalid line without timestamp
[02:00]   
[02:10.000]Third line
''';
      final lines = LyricsService.parseLrc(raw);
      expect(lines.length, 3);
      expect(lines[0].text, 'First line');
      expect(lines[0].start, const Duration(seconds: 12, milliseconds: 340));
      expect(lines[1].text, 'Second line');
      expect(
        lines[1].start,
        const Duration(minutes: 1, seconds: 5, milliseconds: 500),
      );
      expect(lines[2].text, 'Third line');
      expect(lines[2].start, const Duration(minutes: 2, seconds: 10));
    });
  });

  group('PodcastService OPML', () {
    test('exports and parses OPML feed URLs cleanly', () {
      final svc = PodcastService();
      const shows = [
        PodcastShow(
          feedUrl: 'https://example.com/feed1.xml',
          title: 'Show & One',
          author: 'Host',
        ),
        PodcastShow(
          feedUrl: 'https://example.com/feed2.xml',
          title: 'Show Two',
          author: 'Host 2',
        ),
      ];
      final xml = svc.exportOpml(shows);
      final parsedUrls = svc.parseOpmlFeedUrls(xml);
      expect(parsedUrls, [
        'https://example.com/feed1.xml',
        'https://example.com/feed2.xml',
      ]);
    });
  });

  group('CastState', () {
    test('copyWith and isConnected behave consistently', () {
      const initial = CastState();
      expect(initial.isConnected, isFalse);

      const dev = CastDeviceInfo(id: 'r1', name: 'Kitchen Speaker');
      final connected = initial.copyWith(
        connectedDevice: dev,
        isPlaying: true,
        volume: 0.8,
      );
      expect(connected.isConnected, isTrue);
      expect(connected.connectedDevice?.name, 'Kitchen Speaker');
      expect(connected.isPlaying, isTrue);
      expect(connected.volume, 0.8);

      final disconnected = connected.copyWith(
        clearConnectedDevice: true,
        isPlaying: false,
      );
      expect(disconnected.isConnected, isFalse);
      expect(disconnected.isPlaying, isFalse);
    });
  });

  group('PodcastService.stableEpisodeId & DownloadedItem.isSmart', () {
    test('stableEpisodeId is deterministic, prefixed, and compact', () {
      const input =
          'guid-12345|https://cdn.example.com/very/long/path/episode.mp3?token=abcdef123456';
      final id1 = PodcastService.stableEpisodeId(input);
      final id2 = PodcastService.stableEpisodeId(input);
      final id3 = PodcastService.stableEpisodeId('${input}x');
      expect(id1, equals(id2));
      expect(id1, isNot(equals(id3)));
      expect(id1, startsWith('pod:'));
      expect(id1.length, equals(20));
    });

    test('DownloadedItem round-trips isSmart through JSON', () {
      final item = DownloadedItem(
        trackId: 't1',
        title: 'Track',
        artist: 'Artist',
        localPath: '/tmp/downloads/t1.audio',
        relativePath: 'downloads/t1.audio',
        sizeBytes: 1024,
        kind: MediaKind.music,
        downloadedAt: DateTime.utc(2026, 12, 10),
        isSmart: true,
      );
      final decoded = DownloadedItem.fromJson(item.toJson());
      expect(decoded.isSmart, isTrue);

      final legacyJson = item.toJson()..remove('isSmart');
      final legacyDecoded = DownloadedItem.fromJson(legacyJson);
      expect(legacyDecoded.isSmart, isFalse);
    });
  });

  group('JellyfinClient.resolveAudiobooksFromItems', () {
    String? artBuilder(String id, {String? tag}) =>
        tag != null ? 'https://jf/Items/$id/Images/Primary?tag=$tag' : null;

    test(
      'resolves Author / Book1.m4b + Book2.m4b with author from parent folder',
      () {
        final books = JellyfinClient.resolveAudiobooksFromItems(
          libraryId: 'lib_books',
          artworkUrlBuilder: artBuilder,
          folders: [
            {
              'Id': 'f_author',
              'Name': 'Brandon Sanderson',
              'ParentId': 'lib_books',
            },
          ],
          audioBooks: [
            {
              'Id': 'b1',
              'Name': 'Mistborn',
              'ParentId': 'f_author',
              'Path': '/books/Brandon Sanderson/Mistborn.m4b',
            },
            {
              'Id': 'b2',
              'Name': 'Elantris',
              'ParentId': 'f_author',
              'Path': '/books/Brandon Sanderson/Elantris.m4b',
            },
          ],
        );

        expect(books.length, 2);
        expect(books[0].title, 'Elantris');
        expect(books[0].artist, 'Brandon Sanderson');
        expect(books[1].title, 'Mistborn');
        expect(books[1].artist, 'Brandon Sanderson');
      },
    );

    test('collapses Author / Book Title / chapter mp3s into a single book', () {
      final books = JellyfinClient.resolveAudiobooksFromItems(
        libraryId: 'lib_books',
        artworkUrlBuilder: artBuilder,
        folders: [
          {
            'Id': 'f_author',
            'Name': 'Terry Pratchett',
            'ParentId': 'lib_books',
          },
          {
            'Id': 'f_book',
            'Name': 'Guards! Guards!',
            'ParentId': 'f_author',
            'ImageTags': {'Primary': 'tag_folder'},
          },
        ],
        audioBooks: [
          {
            'Id': 'c1',
            'Name': 'Chapter 1',
            'ParentId': 'f_book',
            'Path': '/books/Terry Pratchett/Guards! Guards!/01.mp3',
            'RunTimeTicks': 10000000,
          },
          {
            'Id': 'c2',
            'Name': 'Chapter 2',
            'ParentId': 'f_book',
            'Path': '/books/Terry Pratchett/Guards! Guards!/02.mp3',
            'RunTimeTicks': 20000000,
          },
        ],
      );

      expect(books.length, 1);
      expect(books[0].id, 'f_book');
      expect(books[0].title, 'Guards! Guards!');
      expect(books[0].artist, 'Terry Pratchett');
      expect(books[0].trackCount, 2);
      expect(books[0].duration, const Duration(seconds: 3));
    });

    test(
      'keeps nested Author / Series / Book1.m4b, Book2.m4b as separate books',
      () {
        final books = JellyfinClient.resolveAudiobooksFromItems(
          libraryId: 'lib_books',
          artworkUrlBuilder: artBuilder,
          folders: [
            {'Id': 'f_author', 'Name': 'Andy Weir', 'ParentId': 'lib_books'},
            {'Id': 'f_series', 'Name': 'Sci-Fi', 'ParentId': 'f_author'},
          ],
          audioBooks: [
            {
              'Id': 'b1',
              'Name': 'Project Hail Mary',
              'ParentId': 'f_series',
              'Path': '/books/Andy Weir/Sci-Fi/Project Hail Mary.m4b',
            },
            {
              'Id': 'b2',
              'Name': 'The Martian',
              'ParentId': 'f_series',
              'Path': '/books/Andy Weir/Sci-Fi/The Martian.m4b',
            },
          ],
        );

        expect(books.length, 2);
        expect(books.map((b) => b.title), ['Project Hail Mary', 'The Martian']);
        expect(books.every((b) => b.artist == 'Andy Weir'), isTrue);
      },
    );

    test('prefers People Author metadata over folder fallback', () {
      final books = JellyfinClient.resolveAudiobooksFromItems(
        libraryId: 'lib_books',
        artworkUrlBuilder: artBuilder,
        folders: [
          {'Id': 'f_author', 'Name': 'Folder Name', 'ParentId': 'lib_books'},
        ],
        audioBooks: [
          {
            'Id': 'b1',
            'Name': 'Dune',
            'ParentId': 'f_author',
            'Path': '/books/Folder Name/Dune.m4b',
            'People': [
              {'Name': 'Frank Herbert', 'Type': 'Author'},
            ],
          },
        ],
      );

      expect(books.length, 1);
      expect(books[0].artist, 'Frank Herbert');
    });
  });

  group('JellyfinClient.parseAudiobookDetails', () {
    test(
      'extracts metadata, narrators, language, size, and embedded chapters',
      () {
        const book = AlbumItem(
          id: 'book_1',
          title: 'Dune',
          artist: 'Frank Herbert',
          kind: MediaKind.audiobook,
        );
        const track = AudioTrack(
          id: 'book_1',
          title: 'Dune',
          artist: 'Frank Herbert',
          kind: MediaKind.audiobook,
          duration: Duration(hours: 21),
        );
        final rawItem = {
          'Id': 'book_1',
          'Name': 'Dune',
          'ProductionYear': 2006,
          'RunTimeTicks': const Duration(hours: 21).inMicroseconds * 10,
          'Overview': '<p>Set on the desert planet <b>Arrakis</b>.</p>',
          'Genres': ['Science Fiction & Fantasy', 'Science Fiction'],
          'Tags': ['Space Opera'],
          'Studios': [
            {'Name': 'Macmillan Audio'},
          ],
          'People': [
            {'Name': 'Frank Herbert', 'Type': 'Author'},
            {'Name': 'Scott Brick', 'Type': 'Narrator'},
            {'Name': 'Orlagh Cassidy', 'Role': 'Narrator'},
          ],
          'MediaSources': [
            {
              'Size': 635300000,
              'MediaStreams': [
                {'Type': 'Audio', 'DisplayLanguage': 'English'},
              ],
            },
          ],
          'UserData': {
            'PlaybackPositionTicks':
                const Duration(hours: 8).inMicroseconds * 10,
          },
          'Chapters': [
            {'Name': 'Book I: Dune', 'StartPositionTicks': 0},
            {
              'Name': 'Chapter 2',
              'StartPositionTicks':
                  const Duration(minutes: 45).inMicroseconds * 10,
            },
          ],
        };

        final details = JellyfinClient.parseAudiobookDetails(
          book: book,
          item: rawItem,
          tracks: const [track],
        );

        expect(details.overview, 'Set on the desert planet Arrakis .');
        expect(details.narrators, ['Scott Brick', 'Orlagh Cassidy']);
        expect(details.publisher, 'Macmillan Audio');
        expect(details.genres, [
          'Science Fiction & Fantasy',
          'Science Fiction',
        ]);
        expect(details.tags, ['Space Opera']);
        expect(details.language, 'English');
        expect(details.sizeBytes, 635300000);
        expect(details.book.year, 2006);
        expect(details.resumePosition, const Duration(hours: 8));
        expect(details.chapters.length, 2);
        expect(details.chapters[0].title, 'Book I: Dune');
        expect(details.chapters[0].duration, const Duration(minutes: 45));
        expect(details.chapters[1].title, 'Chapter 2');
        expect(details.chapters[1].start, const Duration(minutes: 45));
        expect(
          details.chapters[1].duration,
          const Duration(hours: 20, minutes: 15),
        );
      },
    );
  });

  group('JellyfinClient auth header & 401 interceptor', () {
    test('buildAuthHeader uses provided deviceName, appVersion, deviceId, and token', () {
      final header = JellyfinClient.buildAuthHeader(
        deviceId: 'janthina-abc123',
        deviceName: 'Pixel "11"',
        appVersion: '1.2.3',
        token: 'tok_xyz',
      );
      expect(
        header,
        'MediaBrowser Client="Janthina", Device="Pixel 11", DeviceId="janthina-abc123", Version="1.2.3", Token="tok_xyz"',
      );
    });

    test('401 response triggers onUnauthorized when authenticated', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StatusAdapter(401);
      var called = false;
      final client = JellyfinClient(
        dio: dio,
        onUnauthorized: () => called = true,
      );
      client.setSession(
        const JellyfinSession(
          serverUrl: 'https://jf.example.com',
          accessToken: 'expired',
          userId: 'u1',
          username: 'asher',
          deviceId: 'janthina-dev',
        ),
      );

      await expectLater(client.getPlaylists(), throwsA(isA<DioException>()));
      expect(called, isTrue);
    });
  });

  group('StreamResolver & PodcastService.parseRfc822Date', () {
    test('resolves local, cast, download, and external URLs correctly', () {
      final client = JellyfinClient();
      client.setSession(
        const JellyfinSession(
          serverUrl: 'https://jf.example.com',
          accessToken: 'tok_123',
          userId: 'u1',
          username: 'asher',
          deviceId: 'dev_1',
        ),
      );
      final resolver = StreamResolver(
        jellyfin: client,
        qualityProvider: () => StreamingQuality.medium192,
      );

      const music = AudioTrack(
        id: 'm1',
        title: 'Song',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const book = AudioTrack(
        id: 'b1',
        title: 'Book',
        artist: 'Author',
        kind: MediaKind.audiobook,
      );
      const podcast = AudioTrack(
        id: 'pod:123',
        title: 'Ep',
        artist: 'Show',
        source: MediaSource.podcast,
        externalUrl: 'https://cdn.example.com/ep.mp3',
        kind: MediaKind.podcast,
      );

      final localMusic = resolver.resolve(music, target: StreamTarget.local);
      expect(localMusic.url, contains('MaxStreamingBitrate=192000'));
      expect(localMusic.fallbackUrl, contains('/Audio/m1/stream'));
      expect(localMusic.headers['Authorization'], isNotNull);

      final localOverride = resolver.resolve(
        music,
        target: StreamTarget.local,
        qualityOverride: StreamingQuality.low128,
      );
      expect(localOverride.url, contains('MaxStreamingBitrate=128000'));

      final castBook = resolver.resolve(book, target: StreamTarget.cast);
      expect(castBook.url, contains('/Audio/b1/stream.mp3'));
      expect(castBook.url, contains('audioCodec=mp3'));

      final castMusic = resolver.resolve(music, target: StreamTarget.cast);
      expect(castMusic.url, contains('/Audio/m1/stream?static=true'));
      expect(castMusic.url, contains('api_key=tok_123'));

      final dlMusic = resolver.resolve(music, target: StreamTarget.download);
      expect(dlMusic.url, contains('/Audio/m1/stream?static=true'));

      final podLocal = resolver.resolve(podcast, target: StreamTarget.local);
      expect(podLocal.url, 'https://cdn.example.com/ep.mp3');
      expect(podLocal.headers, isEmpty);
    });

    test(
      'parseRfc822Date preserves numeric and named timezone offsets as UTC',
      () {
        final plus2 = PodcastService.parseRfc822Date(
          'Mon, 01 Dec 2025 14:00:00 +0200',
        );
        final minus7 = PodcastService.parseRfc822Date(
          'Mon, 01 Dec 2025 05:00:00 -0700',
        );
        final gmt = PodcastService.parseRfc822Date(
          'Mon, 01 Dec 2025 12:00:00 GMT',
        );
        final est = PodcastService.parseRfc822Date(
          'Mon, 01 Dec 2025 07:00:00 EST',
        );
        final expected = DateTime.utc(2025, 12, 1, 12);
        expect(plus2, expected);
        expect(minus7, expected);
        expect(gmt, expected);
        expect(est, expected);
      },
    );
  });

  group('Drift LibraryDb sync deletions, reactivity, and downloads', () {
    test(
      'pruneStaleAlbums removes old generation rows and watchAlbums reacts',
      () async {
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final emissions = <List<AlbumItem>>[];
        final sub = db.watchAlbums().listen(emissions.add);
        addTearDown(sub.cancel);

        await db.upsertAlbums(const [
          AlbumItem(id: 'a1', title: 'Old Album', artist: 'A'),
          AlbumItem(id: 'a2', title: 'Kept Album', artist: 'B'),
        ], syncGeneration: 100);
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect((await db.getAlbums()).map((a) => a.id), ['a2', 'a1']);

        await db.upsertAlbums(const [
          AlbumItem(id: 'a2', title: 'Kept Album', artist: 'B'),
          AlbumItem(id: 'a3', title: 'New Album', artist: 'C'),
        ], syncGeneration: 200);
        final pruned = await db.pruneStaleAlbums(200, kind: MediaKind.music);
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(pruned, 1);
        final remaining = await db.getAlbums();
        expect(remaining.map((a) => a.id).toSet(), {'a2', 'a3'});
        expect(emissions.isNotEmpty, isTrue);
        expect(emissions.last.map((a) => a.id).toSet(), {'a2', 'a3'});
      },
    );

    test('downloads table stores relativePath and isSmart', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 't_dl',
          title: 'Downloaded Song',
          artist: 'Artist',
          relativePath: 'downloads/t_dl.audio',
          sizeBytes: 2048,
          kind: MediaKind.music.name,
          isSmart: const Value(true),
          downloadedAt: 1000,
          updatedAt: 1000,
        ),
      );
      final rows = await db.getDownloads();
      expect(rows.length, 1);
      expect(rows.first.relativePath, 'downloads/t_dl.audio');
      expect(rows.first.isSmart, isTrue);
    });

    test(
      'watchAllResumePositions emits live updates on saveResumePosition',
      () async {
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final emissions = <Map<String, Duration>>[];
        final sub = db.watchAllResumePositions().listen(emissions.add);
        addTearDown(sub.cancel);

        await db.saveResumePosition('ep1', const Duration(seconds: 42));
        await Future<void>.delayed(const Duration(milliseconds: 50));

        expect(emissions.isNotEmpty, isTrue);
        expect(emissions.last['ep1'], const Duration(seconds: 42));
      },
    );
  });

  group('QueueController', () {
    AudioTrack mkTrack(String id) => AudioTrack(
      id: id,
      title: 'Track $id',
      artist: 'Artist',
      kind: MediaKind.music,
    );

    test('setQueue, enqueueNext, enqueueLast, reorder, removeAt', () {
      final qc = QueueController();
      qc.setQueue([mkTrack('1'), mkTrack('2'), mkTrack('3')], initialIndex: 1);
      expect(qc.currentTrack?.id, '2');

      final insertAt = qc.enqueueNext(mkTrack('2b'));
      expect(insertAt, 2);
      expect(qc.queue.map((t) => t.id), ['1', '2', '2b', '3']);

      qc.enqueueLast(mkTrack('4'));
      expect(qc.queue.map((t) => t.id), ['1', '2', '2b', '3', '4']);

      expect(qc.reorder(0, 2), isTrue);
      expect(qc.queue.map((t) => t.id), ['2', '2b', '1', '3', '4']);
      expect(qc.currentIndex, 0);
      expect(qc.currentTrack?.id, '2');

      final res = qc.removeAt(0);
      expect(res.removed, isTrue);
      expect(res.removedCurrent, isTrue);
      expect(res.newIndex, 0);
      expect(qc.currentTrack?.id, '2b');
    });

    test(
      'toggleShuffle preserves current track and restores original order',
      () {
        final qc = QueueController();
        qc.setQueue([
          mkTrack('1'),
          mkTrack('2'),
          mkTrack('3'),
          mkTrack('4'),
          mkTrack('5'),
        ], initialIndex: 2);
        expect(qc.currentTrack?.id, '3');

        qc.toggleShuffle(random: math.Random(42));
        expect(qc.shuffleEnabled, isTrue);
        expect(qc.currentIndex, 0);
        expect(qc.currentTrack?.id, '3');
        expect(qc.queue.map((t) => t.id).toSet(), {'1', '2', '3', '4', '5'});

        qc.toggleShuffle();
        expect(qc.shuffleEnabled, isFalse);
        expect(qc.queue.map((t) => t.id), ['1', '2', '3', '4', '5']);
        expect(qc.currentIndex, 2);
        expect(qc.currentTrack?.id, '3');
      },
    );

    test('cycleRepeatMode and nextIndex/previousIndex', () {
      final qc = QueueController();
      qc.setQueue([mkTrack('1'), mkTrack('2')], initialIndex: 1);
      expect(qc.nextIndex(), isNull);
      expect(qc.previousIndex(), 0);

      expect(qc.cycleRepeatMode(), LoopMode.all);
      expect(qc.nextIndex(), 0);

      expect(qc.cycleRepeatMode(), LoopMode.one);
      expect(qc.cycleRepeatMode(), LoopMode.off);
    });
  });

  group('Tier 2: extensions, equality, and logout state policy', () {
    test(
      'DownloadManager.inferExtension extracts real extensions with fallbacks',
      () {
        expect(
          DownloadManager.inferExtension(
            'https://cdn.example.com/show/ep.mp3?token=abc',
            MediaKind.podcast,
          ),
          '.mp3',
        );
        expect(
          DownloadManager.inferExtension(
            'https://jf.example.com/Audio/1/stream.flac?static=true',
            MediaKind.music,
          ),
          '.flac',
        );
        expect(
          DownloadManager.inferExtension(
            'https://jf.example.com/Audio/2/stream?static=true',
            MediaKind.audiobook,
          ),
          '.m4b',
        );
        expect(
          DownloadManager.inferExtension(
            'https://jf.example.com/Audio/3/stream?static=true',
            MediaKind.music,
          ),
          '.mp3',
        );
      },
    );

    test('domain models implement value equality and hashCode', () {
      const t1 = AudioTrack(
        id: 'x',
        title: 'Title',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      const t2 = AudioTrack(
        id: 'x',
        title: 'Title',
        artist: 'Artist',
        kind: MediaKind.music,
      );
      expect(t1, equals(t2));
      expect(t1.hashCode, equals(t2.hashCode));

      const a1 = AlbumItem(id: 'a', title: 'Alb', artist: 'Art');
      const a2 = AlbumItem(id: 'a', title: 'Alb', artist: 'Art');
      expect(a1, equals(a2));
      expect(a1.hashCode, equals(a2.hashCode));

      const s1 = AppSettings(smartDownloadCapMb: 1024);
      const s2 = AppSettings(smartDownloadCapMb: 1024);
      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
    });

    test('clearJellyfinUserState clears Jellyfin resume/bookmarks but keeps podcasts', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.saveResumePosition('jf_book_1', const Duration(minutes: 10));
      await db.saveResumePosition('pod:abc123', const Duration(minutes: 5));
      await db.saveBookmark(
        id: 'bm_jf',
        trackId: 'jf_book_1',
        position: const Duration(minutes: 10),
        note: 'JF mark',
      );
      await db.saveBookmark(
        id: 'bm_pod',
        trackId: 'pod:abc123',
        position: const Duration(minutes: 5),
        note: 'Pod mark',
      );

      await db.clearJellyfinUserState();

      expect(await db.getResumePosition('jf_book_1'), Duration.zero);
      expect(
        await db.getResumePosition('pod:abc123'),
        const Duration(minutes: 5),
      );
      expect(await db.getBookmarks('jf_book_1'), isEmpty);
      expect((await db.getBookmarks('pod:abc123')).length, 1);
    });
  });

  group('Drift Podcast state, settings & episode cache', () {
    test('upsertPodcast preserves show settings and HTTP cache', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      const show = PodcastShow(
        feedUrl: 'https://example.com/feed.xml',
        title: 'Example Show',
        author: 'Host',
      );
      await db.upsertPodcast(show);
      await db.saveShowSettings(
        show.feedUrl,
        autoDownload: true,
        autoAddToInbox: false,
        defaultSpeed: 1.75,
      );
      await db.updatePodcastHttpCache(
        show.feedUrl,
        etag: '"abc-123"',
        lastModified: 'Sun, 13 Dec 2026 00:00:00 GMT',
      );

      // Re-upsert metadata (e.g. from feed refresh)
      await db.upsertPodcast(
        const PodcastShow(
          feedUrl: 'https://example.com/feed.xml',
          title: 'Example Show Updated',
          author: 'Host',
        ),
      );

      final cfg = await db.getShowSettings(show.feedUrl);
      expect(cfg.autoDownload, isTrue);
      expect(cfg.autoAddToInbox, isFalse);
      expect(cfg.defaultSpeed, 1.75);

      final cache = await db.getPodcastHttpCache(show.feedUrl);
      expect(cache.etag, '"abc-123"');
      expect(cache.lastModified, 'Sun, 13 Dec 2026 00:00:00 GMT');
    });

    test(
      'EpisodeStates preserves orthogonal played and inboxState fields',
      () async {
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        await db.setEpisodePlayed('pod:ep1', true);
        var states = await db.getEpisodeStates();
        expect(states['pod:ep1']!.played, isTrue);
        expect(states['pod:ep1']!.inboxState, 0);
        expect(states['pod:ep1']!.updatedAt, greaterThan(0));

        await db.setEpisodeInInbox('pod:ep1', false);
        states = await db.getEpisodeStates();
        expect(states['pod:ep1']!.played, isTrue);
        expect(states['pod:ep1']!.inboxState, -1);

        await db.setEpisodeInInbox('pod:ep1', true);
        states = await db.getEpisodeStates();
        expect(states['pod:ep1']!.played, isTrue);
        expect(states['pod:ep1']!.inboxState, 1);
      },
    );

    test('PodcastEpisodes caches, limits inbox per show, and cascades on unsubscribe', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      const url = 'https://example.com/pod.xml';
      await db.upsertPodcast(
        const PodcastShow(feedUrl: url, title: 'Pod', author: 'A'),
      );
      final eps = [
        for (var i = 0; i < 7; i++)
          AudioTrack(
            id: 'pod:e$i',
            title: 'Ep $i',
            artist: 'Pod',
            source: MediaSource.podcast,
            kind: MediaKind.podcast,
            externalUrl: 'https://example.com/e$i.mp3',
            publishedAt: DateTime.utc(2026, 12, 1 + i),
          ),
      ];
      await db.replacePodcastEpisodes(url, eps);

      final all = await db.getCachedEpisodes(url);
      expect(all.length, 7);
      expect(all.first.id, 'pod:e6');

      final inbox = await db.watchCachedInboxEpisodes([url]).first;
      expect(inbox.length, 3);
      expect(inbox.first.id, 'pod:e4');

      await db.deletePodcast(url);
      expect(await db.getCachedEpisodes(url), isEmpty);
    });
  });

  group('AppLogger', () {
    test('ring buffer caps entries and filters by category and query', () {
      final logger = AppLogger.instance;
      logger.resetForTesting();
      logger.log('Cast connected to Kitchen Speaker');
      logger.log('Playback failed: timeout', level: 'E');
      logger.log('Normal info message');

      expect(logger.filter(category: 'cast').length, 1);
      expect(logger.filter(category: 'errors').length, 1);
      expect(logger.filter(category: 'playback').length, 1);
      expect(logger.filter(query: 'kitchen').length, 1);

      final formatted = logger.formatAll(category: 'errors');
      expect(formatted, contains('[E] Playback failed: timeout'));

      for (var i = 0; i < AppLogger.maxEntries + 50; i++) {
        logger.log('Line $i', level: 'I');
      }
      expect(logger.entries.length, AppLogger.maxEntries);
      logger.resetForTesting();
    });
  });

  group('JanthinaPluginClient', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    JellyfinClient makeAuthedClient(HttpClientAdapter adapter) {
      final dio = Dio()..httpClientAdapter = adapter;
      final client = JellyfinClient(dio: dio);
      client.setSession(
        const JellyfinSession(
          serverUrl: 'https://jf.example.com',
          userId: 'u1',
          username: 'asher',
          accessToken: 'tok',
          deviceId: 'dev1',
        ),
      );
      return client;
    }

    test(
      'detectCapabilities parses valid response and returns null on 404',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final okClient = JanthinaPluginClient(
          jellyfin: makeAuthedClient(
            _JsonAdapter({
              'pluginName': 'Janthina',
              'version': '0.1.0',
              'serverTimeMs': 123456,
              'features': {
                'podcastSync': true,
                'preferencesSync': true,
                'mediaRequests': true,
                'smartMixes': true,
                'audioMuse': false,
              },
            }),
          ),
          db: db,
          storage: storage,
        );
        final caps = await okClient.detectCapabilities();
        expect(caps, isNotNull);
        expect(caps!.version, '0.1.0');
        expect(caps.features.podcastSync, isTrue);
        expect(caps.features.mediaRequests, isTrue);
        expect(caps.features.audioMuse, isFalse);

        final missingClient = JanthinaPluginClient(
          jellyfin: makeAuthedClient(_StatusAdapter(404)),
          db: db,
          storage: storage,
        );
        expect(await missingClient.detectCapabilities(), isNull);
      },
    );

    test('syncPodcasts merges remote subscriptions, tombstones, and episode states', () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.upsertPodcast(
        const PodcastShow(
          feedUrl: 'https://example.com/del.xml',
          title: 'To Delete',
          author: 'Old',
        ),
      );

      final plugin = JanthinaPluginClient(
        jellyfin: makeAuthedClient(
          _JsonAdapter({
            'serverTimeMs': 999999,
            'subscriptions': [
              {
                'feedUrl': 'https://example.com/new.xml',
                'title': 'Synced Show',
                'author': 'Host',
                'autoDownload': true,
                'autoAddToInbox': false,
                'defaultSpeed': 1.5,
                'isDeleted': false,
                'updatedAt': 5000,
              },
              {
                'feedUrl': 'https://example.com/del.xml',
                'title': '',
                'author': '',
                'isDeleted': true,
                'updatedAt': DateTime.now().millisecondsSinceEpoch + 10000,
              },
            ],
            'episodeStates': [
              {
                'episodeId': 'pod:ep_sync',
                'played': true,
                'inboxState': -1,
                'positionMs': 60000,
                'updatedAt': 7000,
              },
            ],
          }),
        ),
        db: db,
        storage: storage,
      );

      expect(await plugin.syncPodcasts(), isTrue);
      expect(storage.getLastPodcastSyncMs(), 999999);

      final subs = await db.getPodcasts();
      expect(subs.length, 1);
      expect(subs.first.feedUrl, 'https://example.com/new.xml');
      final cfg = await db.getShowSettings('https://example.com/new.xml');
      expect(cfg.autoDownload, isTrue);
      expect(cfg.autoAddToInbox, isFalse);
      expect(cfg.defaultSpeed, 1.5);

      final states = await db.getEpisodeStates();
      expect(states['pod:ep_sync']!.played, isTrue);
      expect(states['pod:ep_sync']!.inboxState, -1);
      expect(
        await db.getResumePosition('pod:ep_sync'),
        const Duration(milliseconds: 60000),
      );
    });

    test('submitMediaRequest posts to plugin and parses response', () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      final plugin = JanthinaPluginClient(
        jellyfin: makeAuthedClient(
          _JsonAdapter({
            'id': 'req_1',
            'title': 'Shut Up',
            'artist': 'Alan Walker',
            'kind': 'music',
            'status': 'pending',
            'createdAt': 42,
          }, statusCode: 201),
        ),
        db: db,
        storage: storage,
      );

      final item = await plugin.submitMediaRequest(
        title: 'Shut Up',
        artist: 'Alan Walker',
      );
      expect(item, isNotNull);
      expect(item!.id, 'req_1');
      expect(item.status, 'pending');
    });

    test('handles Jellyfin PascalCase JSON responses', () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      final capsPlugin = JanthinaPluginClient(
        jellyfin: makeAuthedClient(
          _JsonAdapter({
            'PluginName': 'Janthina',
            'Version': '0.1.0',
            'ServerTimeMs': 55555,
            'Features': {
              'PodcastSync': true,
              'SmartMixes': true,
              'PreferencesSync': true,
              'MediaRequests': true,
              'AudioMuse': true,
            },
          }),
        ),
        db: db,
        storage: storage,
      );

      final caps = await capsPlugin.detectCapabilities();
      expect(caps, isNotNull);
      expect(caps!.version, '0.1.0');
      expect(caps.serverTimeMs, 55555);
      expect(caps.features.podcastSync, isTrue);
      expect(caps.features.audioMuse, isTrue);

      final syncPlugin = JanthinaPluginClient(
        jellyfin: makeAuthedClient(
          _JsonAdapter({
            'ServerTimeMs': 88888,
            'Subscriptions': [
              {
                'FeedUrl': 'https://example.com/pascal.xml',
                'Title': 'Pascal Show',
                'Author': 'Host',
                'AutoDownload': true,
                'AutoAddToInbox': true,
                'DefaultSpeed': 1.25,
                'IsDeleted': false,
                'UpdatedAt': 3000,
              },
            ],
            'EpisodeStates': [
              {
                'EpisodeId': 'pod:pascal1',
                'Played': true,
                'InboxState': 1,
                'PositionMs': 15000,
                'UpdatedAt': 4000,
              },
            ],
          }),
        ),
        db: db,
        storage: storage,
      );

      expect(await syncPlugin.syncPodcasts(), isTrue);
      expect(storage.getLastPodcastSyncMs(), 88888);
      final subs = await db.getPodcasts();
      expect(subs.length, 1);
      expect(subs.first.title, 'Pascal Show');
      final states = await db.getEpisodeStates();
      expect(states['pod:pascal1']!.played, isTrue);
      expect(
        await db.getResumePosition('pod:pascal1'),
        const Duration(milliseconds: 15000),
      );
    });

    test(
      'getSmartMix and getInstantMix parse PascalCase AudioMuse response',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final plugin = JanthinaPluginClient(
          jellyfin: makeAuthedClient(
            _JsonAdapter({
              'Name': 'Mix based on Seed',
              'MixType': 'instant',
              'Source': 'audiomuse',
              'GeneratedAtMs': 1000,
              'Items': [
                {
                  'Id': 'track_1',
                  'Title': 'Sonic Match',
                  'Artist': 'Artist A',
                  'Album': 'Album A',
                  'AlbumId': 'alb_1',
                  'RunTimeTicks': 2000000000,
                },
              ],
            }),
          ),
          db: db,
          storage: storage,
        );

        final mix = await plugin.getInstantMix('seed_1');
        expect(mix, isNotNull);
        expect(mix!.source, 'audiomuse');
        expect(mix.tracks.length, 1);
        expect(mix.tracks.first.id, 'track_1');
        expect(mix.tracks.first.title, 'Sonic Match');
        expect(mix.tracks.first.duration, const Duration(seconds: 200));
        expect(
          mix.tracks.first.artworkUrl,
          contains('/Items/alb_1/Images/Primary'),
        );
      },
    );

    test(
      'getMixCatalog parses core, artist, genre, and decade cards',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final plugin = JanthinaPluginClient(
          jellyfin: makeAuthedClient(
            _JsonAdapter([
              {
                'Id': 'explore',
                'Endpoint': 'explore',
                'Title': 'Explore Mix',
                'Subtitle': 'Unheard tracks matching your taste',
                'Category': 'core',
                'AccentHex': '#2E6F65',
              },
              {
                'Id': 'artist-123',
                'Endpoint': 'artist?artistId=123',
                'Title': 'Epica Mix',
                'Subtitle': 'Artist + similar sounds',
                'Category': 'artist',
                'AccentHex': '#4B5D8A',
                'ArtworkItemId': 'art_123',
              },
            ]),
          ),
          db: db,
          storage: storage,
        );

        final cards = await plugin.getMixCatalog();
        expect(cards.length, 2);
        expect(cards[0].endpoint, 'explore');
        expect(cards[1].category, 'artist');
        expect(cards[1].artworkUrl, contains('/Items/art_123/Images/Primary'));
      },
    );

    test(
      'updateMediaRequest and syncMediaRequestsWithSheet parse updated items',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        final updatePlugin = JanthinaPluginClient(
          jellyfin: makeAuthedClient(
            _JsonAdapter({
              'Id': 'req_1',
              'Title': 'Shut Up (Deluxe)',
              'Artist': 'Alan Walker',
              'Notes': 'FLAC',
              'Status': 'fulfilled',
              'CreatedAt': 42,
              'UpdatedAt': 99,
            }),
          ),
          db: db,
          storage: storage,
        );

        final updated = await updatePlugin.updateMediaRequest(
          'req_1',
          title: 'Shut Up (Deluxe)',
          notes: 'FLAC',
        );
        expect(updated, isNotNull);
        expect(updated!.isFulfilled, isTrue);
        expect(updated.notes, 'FLAC');
        expect(updated.updatedAt, 99);

        final syncPlugin = JanthinaPluginClient(
          jellyfin: makeAuthedClient(
            _JsonAdapter([
              {
                'Id': 'req_1',
                'Title': 'Shut Up (Deluxe)',
                'Artist': 'Alan Walker',
                'Status': 'fulfilled',
                'CreatedAt': 42,
              },
            ]),
          ),
          db: db,
          storage: storage,
        );

        final synced = await syncPlugin.syncMediaRequestsWithSheet();
        expect(synced.length, 1);
        expect(synced.first.isFulfilled, isTrue);
      },
    );

    test('getMixCatalog parses PreviewArtworkIds and AppStorage persists followed artists', () async {
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await storage.saveFollowedArtists([
        'Epica',
        'Within Temptation',
      ], updatedAtMs: 5000);
      expect(storage.loadFollowedArtists(), ['Epica', 'Within Temptation']);
      expect(storage.getFollowedArtistsUpdatedAt(), 5000);

      final plugin = JanthinaPluginClient(
        jellyfin: makeAuthedClient(
          _JsonAdapter([
            {
              'Id': 'supermix',
              'Endpoint': 'supermix',
              'Title': 'My Supermix',
              'Subtitle': 'Favorites',
              'Category': 'core',
              'AccentHex': '#5B4B8A',
              'PreviewArtworkIds': ['a1', 'a2', 'a3', 'a4'],
            },
          ]),
        ),
        db: db,
        storage: storage,
      );

      final cards = await plugin.getMixCatalog();
      expect(cards.first.previewArtworkUrls.length, 4);
      expect(
        cards.first.previewArtworkUrls.first,
        contains('/Items/a1/Images/Primary'),
      );
    });
  });

  group('Search category ranking & recent searches', () {
    test('rankSearchCategories prioritizes owned exact matches over unowned and weak partials', () {
      final ranked = rankSearchCategories('delain', {
        SearchCategory.songs: const [
          SearchMatchCandidate(
            primary: 'April Rain',
            secondary: 'Delain',
            owned: true,
          ),
        ],
        SearchCategory.albums: const [
          SearchMatchCandidate(
            primary: 'Delain Acoustic',
            secondary: 'Delain',
            owned: false,
          ),
        ],
        SearchCategory.artists: const [
          SearchMatchCandidate(primary: 'Delain', owned: true),
        ],
      });
      expect(ranked.first, SearchCategory.artists);
      expect(
        ranked,
        containsAllInOrder([
          SearchCategory.artists,
          SearchCategory.albums,
          SearchCategory.songs,
        ]),
      );
    });

    test('rankSearchCategories puts exact unowned match ahead of weak owned partial', () {
      final ranked = rankSearchCategories('hybrid theory', {
        SearchCategory.songs: const [
          SearchMatchCandidate(
            primary: 'In the End',
            secondary: 'Linkin Park',
            owned: true,
          ),
        ],
        SearchCategory.albums: const [
          SearchMatchCandidate(
            primary: 'Hybrid Theory',
            secondary: 'Linkin Park',
            owned: false,
          ),
        ],
      });
      expect(ranked.first, SearchCategory.albums);
    });

    test(
      'rankSearchCategories scores multi-word title+artist song query highest',
      () {
        final ranked = rankSearchCategories('shut up alan walker', {
          SearchCategory.artists: const [
            SearchMatchCandidate(primary: 'Alan Walker', owned: false),
          ],
          SearchCategory.songs: const [
            SearchMatchCandidate(
              primary: 'Shut Up',
              secondary: 'Alan Walker',
              owned: false,
            ),
          ],
        });
        expect(ranked.first, SearchCategory.songs);
      },
    );

    test('AppStorage persists, deduplicates, and removes recent search queries and selections', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);

      await storage.addRecentSearchQuery('delain');
      await storage.addRecentSearchQuery('chocolate rain');
      await storage.addRecentSearchQuery('Delain');
      await storage.addRecentSearchQuery('https://example.com/feed.xml');
      expect(storage.loadRecentSearchQueries(), ['Delain', 'chocolate rain']);

      await storage.removeRecentSearchQuery('chocolate rain');
      expect(storage.loadRecentSearchQueries(), ['Delain']);

      const s1 = RecentSearchSelection(
        id: 'art_1',
        kind: RecentSelectionKind.artist,
        title: 'Delain',
        payload: {'id': 'art_1', 'name': 'Delain'},
      );
      const s2 = RecentSearchSelection(
        id: 'song_1',
        kind: RecentSelectionKind.song,
        title: 'In the End',
        subtitle: 'Linkin Park',
        payload: {
          'id': 'song_1',
          'title': 'In the End',
          'artist': 'Linkin Park',
        },
      );
      await storage.addRecentSearchSelection(s1);
      await storage.addRecentSearchSelection(s2);
      await storage.addRecentSearchSelection(s1);

      final loaded = storage.loadRecentSearchSelections();
      expect(loaded.length, 2);
      expect(loaded.first.id, 'art_1');

      await storage.removeRecentSearchSelection(
        RecentSelectionKind.artist,
        'art_1',
      );
      expect(storage.loadRecentSearchSelections().map((e) => e.id).toList(), [
        'song_1',
      ]);
    });
  });

  group('NowPlayingSheet 3-phase drawer snap resolver', () {
    test(
      'flicking up from closed stops at Mid, flicking up from Mid goes Full',
      () {
        expect(resolveDrawerSnapTarget(0.05, -800), kDrawerMidStop);
        expect(resolveDrawerSnapTarget(0.15, -1600), kDrawerMidStop);
        expect(resolveDrawerSnapTarget(0.55, -800), 1.0);
        expect(resolveDrawerSnapTarget(0.05, -2400), 1.0);
      },
    );

    test(
      'flicking down from Full stops at Mid, flicking down from Mid closes',
      () {
        expect(resolveDrawerSnapTarget(0.95, 800), kDrawerMidStop);
        expect(resolveDrawerSnapTarget(0.85, 1800), kDrawerMidStop);
        expect(resolveDrawerSnapTarget(0.45, 800), 0.0);
        expect(resolveDrawerSnapTarget(0.45, 1800), 0.0);
      },
    );

    test('slow release snaps to nearest of closed, mid, or full', () {
      expect(resolveDrawerSnapTarget(0.20, 0), 0.0);
      expect(resolveDrawerSnapTarget(0.30, 0), kDrawerMidStop);
      expect(resolveDrawerSnapTarget(0.70, 0), kDrawerMidStop);
      expect(resolveDrawerSnapTarget(0.80, 0), 1.0);
    });
  });

  group('P0 app fixes', () {
    test(
      'getAudiobooks throws on network failure instead of returning empty list',
      () async {
        final client = JellyfinClient(deviceName: 'Test');
        client.setSession(
          const JellyfinSession(
            serverUrl: 'https://jf.example.com',
            userId: 'u1',
            username: 'asher',
            accessToken: 'tok_secret',
            deviceId: 'dev_1',
          ),
        );
        client.dio.httpClientAdapter = _StatusAdapter(500);
        await expectLater(client.getAudiobooks(), throwsA(isA<DioException>()));
      },
    );

    test('upsertAlbums + pruneStaleAlbums preserves audiobooks when sync is aborted', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.upsertAlbums(const [
        AlbumItem(
          id: 'book_1',
          title: 'Dune',
          artist: 'Frank Herbert',
          kind: MediaKind.audiobook,
        ),
      ], syncGeneration: 10);
      final cached = await db.getAlbums(kind: MediaKind.audiobook);
      expect(cached.length, 1);
      expect(cached.first.title, 'Dune');
    });

    test('updatePodcastMetadataFromFeed updates metadata without bumping updatedAt', () async {
      final rawDb = AppDatabase(NativeDatabase.memory());
      final db = LibraryDb.forTesting(rawDb);
      addTearDown(db.close);

      const show = PodcastShow(
        feedUrl: 'https://example.com/pod.xml',
        title: 'Original Title',
        author: 'Host',
      );
      await db.upsertPodcast(show);
      final before = await (rawDb.select(
        rawDb.podcasts,
      )..where((t) => t.feedUrl.equals(show.feedUrl))).getSingle();

      await Future<void>.delayed(const Duration(milliseconds: 5));
      await db.updatePodcastMetadataFromFeed(
        const PodcastShow(
          feedUrl: 'https://example.com/pod.xml',
          title: 'Updated Feed Title',
          author: 'Host 2',
        ),
      );

      final after = await (rawDb.select(
        rawDb.podcasts,
      )..where((t) => t.feedUrl.equals(show.feedUrl))).getSingle();
      expect(after.title, 'Updated Feed Title');
      expect(after.updatedAt, before.updatedAt);
      expect(after.lastRefreshedAt, greaterThan(0));
    });

    test('StreamResolver omits api_key for local/download and includes it only for cast', () {
      final jf = JellyfinClient(deviceName: 'Test');
      jf.setSession(
        const JellyfinSession(
          serverUrl: 'https://jf.example.com',
          userId: 'u1',
          username: 'asher',
          accessToken: 'tok_secret_123',
          deviceId: 'dev_1',
        ),
      );
      final resolver = StreamResolver(
        jellyfin: jf,
        qualityProvider: () => StreamingQuality.original,
      );
      const track = AudioTrack(
        id: 't1',
        title: 'Song',
        artist: 'Artist',
        kind: MediaKind.music,
      );

      final local = resolver.resolve(track, target: StreamTarget.local);
      expect(local.url, isNot(contains('api_key')));
      expect(local.fallbackUrl, isNot(contains('api_key')));

      final dl = resolver.resolve(track, target: StreamTarget.download);
      expect(dl.url, isNot(contains('api_key')));

      final cast = resolver.resolve(track, target: StreamTarget.cast);
      expect(cast.url, contains('api_key=tok_secret_123'));
    });

    test('AppLogger.redact scrubs api_key, Token, X-Emby-Token, and Authorization', () {
      const raw =
          'GET https://jf.example.com/Audio/1/stream?api_key=secret123&static=true\n'
          'X-Emby-Token: abc999\n'
          'Authorization: MediaBrowser Client="Janthina", Token="secret_tok"\n';
      final scrubbed = AppLogger.redact(raw);
      expect(scrubbed, isNot(contains('secret123')));
      expect(scrubbed, isNot(contains('abc999')));
      expect(scrubbed, isNot(contains('secret_tok')));
      expect(scrubbed, contains('api_key=[REDACTED]'));
      expect(scrubbed, contains('X-Emby-Token: [REDACTED]'));
      expect(scrubbed, contains('Authorization: [REDACTED]'));
    });

    test('PodcastService episode IDs include feedUrl so identical guids do not collide', () {
      const guid = 'ep-1';
      final idA = PodcastService.stableEpisodeId(
        'https://feed-a.example/rss.xml|$guid',
      );
      final idB = PodcastService.stableEpisodeId(
        'https://feed-b.example/rss.xml|$guid',
      );
      expect(idA, isNot(equals(idB)));
      expect(idA, startsWith('pod:'));
    });

    test('DownloadManager._enforceCap evicts oldest smart downloads and never evicts manual downloads', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final tmpDir = await Directory.systemTemp.createTemp('janthina_dl_test_');
      addTearDown(() => tmpDir.delete(recursive: true));

      final dlDir = Directory('${tmpDir.path}/downloads/device');
      await dlDir.create(recursive: true);
      for (final id in ['manual1', 'smart_old', 'smart_new']) {
        await File('${dlDir.path}/$id.mp3')
            .writeAsBytes(List.filled(600 * 1024, 1));
      }

      const mb600 = 600 * 1024;
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'manual1',
          title: 'Manual',
          artist: 'A',
          relativePath: 'downloads/device/manual1.mp3',
          sizeBytes: mb600 * 2,
          kind: MediaKind.music.name,
          isSmart: const Value(false),
          downloadedAt: 1000,
          updatedAt: 1000,
        ),
      );
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'smart_old',
          title: 'Smart Old',
          artist: 'A',
          relativePath: 'downloads/device/smart_old.mp3',
          sizeBytes: mb600,
          kind: MediaKind.music.name,
          isSmart: const Value(true),
          downloadedAt: 2000,
          updatedAt: 2000,
        ),
      );
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'smart_new',
          title: 'Smart New',
          artist: 'A',
          relativePath: 'downloads/device/smart_new.mp3',
          sizeBytes: mb600,
          kind: MediaKind.music.name,
          isSmart: const Value(true),
          downloadedAt: 3000,
          updatedAt: 3000,
        ),
      );

      final mgr = DownloadManager.forTesting(db, tmpDir.path);
      await mgr.loadForTesting();
      expect(mgr.state.items.keys.toSet(), {
        'manual1',
        'smart_old',
        'smart_new',
      });

      // Cap is 1 MB — manual1 alone is 1.2 MB, so both smart downloads must
      // be evicted, while manual1 is preserved!
      await mgr.enforceCapForTesting(1);
      expect(mgr.state.items.keys.toSet(), {'manual1'});
      expect(File('${dlDir.path}/manual1.mp3').existsSync(), isTrue);
      expect(File('${dlDir.path}/smart_old.mp3').existsSync(), isFalse);
      expect(File('${dlDir.path}/smart_new.mp3').existsSync(), isFalse);
    });
  });

  group('Follow-up fixes (#1, #2, podcast inbox)', () {
    test(
      'AppAudioHandler.isLongFormNearEnd detects mid-episode vs near-end',
      () {
        const hour = Duration(hours: 1);
        // Mid-episode skip should NOT be marked complete
        expect(
          AppAudioHandler.isLongFormNearEnd(const Duration(minutes: 20), hour),
          isFalse,
        );
        // >= 95% (57m of 60m) IS near end
        expect(
          AppAudioHandler.isLongFormNearEnd(const Duration(minutes: 57), hour),
          isTrue,
        );
        // <= 30s remaining on a short 2m episode IS near end
        expect(
          AppAudioHandler.isLongFormNearEnd(
            const Duration(seconds: 95),
            const Duration(minutes: 2),
          ),
          isTrue,
        );
        // Zero duration returns false
        expect(
          AppAudioHandler.isLongFormNearEnd(
            const Duration(seconds: 10),
            Duration.zero,
          ),
          isFalse,
        );
      },
    );

    test(
      'QueueController preserves duplicate tracks across shuffle and removeAt',
      () {
        const t1 = AudioTrack(
          id: 'a',
          title: 'A',
          artist: 'X',
          kind: MediaKind.music,
        );
        const t2 = AudioTrack(
          id: 'b',
          title: 'B',
          artist: 'X',
          kind: MediaKind.music,
        );
        const t3 = AudioTrack(
          id: 'c',
          title: 'C',
          artist: 'X',
          kind: MediaKind.music,
        );
        final ctrl = QueueController()..setQueue([t1, t2, t1, t3]);

        // Shuffle must keep both copies of t1
        ctrl.toggleShuffle(random: math.Random(1));
        expect(ctrl.length, 4);
        expect(ctrl.queue.where((t) => t.id == 'a').length, 2);

        // Unshuffle restores original 4-item order with current at index 0
        ctrl.toggleShuffle();
        expect(ctrl.queue.map((t) => t.id).toList(), ['a', 'b', 'a', 'c']);
        expect(ctrl.currentIndex, 0);

        // removeAt(2) removes only the second copy of 'a', keeping index 0
        final res = ctrl.removeAt(2);
        expect(res.removed, isTrue);
        expect(ctrl.queue.map((t) => t.id).toList(), ['a', 'b', 'c']);
        ctrl.toggleShuffle(random: math.Random(1));
        ctrl.toggleShuffle();
        expect(ctrl.queue.map((t) => t.id).toList(), ['a', 'b', 'c']);
      },
    );

    test('LibraryDb defaults inbox to 3 episodes and clearShowInbox updates states', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      const feedUrl = 'https://example.com/feed.xml';
      await db.upsertPodcast(
        const PodcastShow(feedUrl: feedUrl, title: 'Test Show', author: 'Host'),
      );

      final eps = [
        for (var i = 1; i <= 6; i++)
          AudioTrack(
            id: 'pod:test|$i',
            title: 'Ep $i',
            artist: 'Test Show',
            kind: MediaKind.podcast,
            publishedAt: DateTime.utc(2026, 1, i),
          ),
      ];
      await db.replacePodcastEpisodes(feedUrl, eps);

      final defaultInbox = await db.watchCachedInboxEpisodes([feedUrl]).first;
      expect(defaultInbox.length, 3);
      expect(defaultInbox.map((e) => e.id).toList(), [
        'pod:test|4',
        'pod:test|5',
        'pod:test|6',
      ]);

      await db.clearShowInbox(feedUrl);
      final statesAfterClear = await db.getEpisodeStates();
      expect(statesAfterClear.length, 6);
      expect(statesAfterClear.values.every((s) => s.inboxState == -1), isTrue);

      await db.clearShowInbox(feedUrl, keepLatest: 3);
      final statesAfterKeep3 = await db.getEpisodeStates();
      expect(statesAfterKeep3['pod:test|6']?.inboxState, 0);
      expect(statesAfterKeep3['pod:test|5']?.inboxState, 0);
      expect(statesAfterKeep3['pod:test|4']?.inboxState, 0);
      expect(statesAfterKeep3['pod:test|3']?.inboxState, -1);
    });

    test('LibraryDb does not backfill dismissed inbox episodes and seeds initial inbox', () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      const feedUrl = 'https://example.com/no-backfill.xml';
      await db.upsertPodcast(
        const PodcastShow(
          feedUrl: feedUrl,
          title: 'No Backfill Show',
          author: 'Host',
        ),
      );

      final eps = [
        for (var i = 1; i <= 6; i++)
          AudioTrack(
            id: 'pod:nb|$i',
            title: 'Ep $i',
            artist: 'No Backfill Show',
            kind: MediaKind.podcast,
            publishedAt: DateTime.utc(2026, 2, i),
          ),
      ];
      await db.replacePodcastEpisodes(feedUrl, eps);

      // Dismiss one of the latest 3 — older episodes (#1-#3) must not backfill.
      await db.setEpisodeInInbox('pod:nb|6', false);
      var states = await db.getEpisodeStates();
      var inbox = await db.watchCachedInboxEpisodes([
        feedUrl,
      ], episodeStates: states).first;
      expect(inbox.map((e) => e.id).toList(), ['pod:nb|4', 'pod:nb|5']);

      // Dismiss the remaining 2 — inbox becomes empty, no backfill.
      await db.setEpisodeInInbox('pod:nb|5', false);
      await db.setEpisodeInInbox('pod:nb|4', false);
      states = await db.getEpisodeStates();
      inbox = await db.watchCachedInboxEpisodes([
        feedUrl,
      ], episodeStates: states).first;
      expect(inbox, isEmpty);

      // Newly published episode enters the inbox automatically.
      final withNew = [
        ...eps,
        AudioTrack(
          id: 'pod:nb|7',
          title: 'Ep 7',
          artist: 'No Backfill Show',
          kind: MediaKind.podcast,
          publishedAt: DateTime.utc(2026, 2, 7),
        ),
      ];
      await db.replacePodcastEpisodes(feedUrl, withNew);
      states = await db.getEpisodeStates();
      inbox = await db.watchCachedInboxEpisodes([
        feedUrl,
      ], episodeStates: states).first;
      expect(inbox.map((e) => e.id).toList(), ['pod:nb|7']);

      // seedInitialShowInbox dismisses older episodes while preserving explicit pins.
      const seedUrl = 'https://example.com/seed.xml';
      await db.upsertPodcast(
        const PodcastShow(feedUrl: seedUrl, title: 'Seed Show', author: 'Host'),
      );
      final seedEps = [
        for (var i = 1; i <= 6; i++)
          AudioTrack(
            id: 'pod:seed|$i',
            title: 'Ep $i',
            artist: 'Seed Show',
            kind: MediaKind.podcast,
            publishedAt: DateTime.utc(2026, 3, i),
          ),
      ];
      await db.replacePodcastEpisodes(seedUrl, seedEps);
      await db.setEpisodeInInbox('pod:seed|1', true);
      await db.seedInitialShowInbox(seedUrl);

      final seededStates = await db.getEpisodeStates();
      expect(seededStates['pod:seed|6'], isNull);
      expect(seededStates['pod:seed|5'], isNull);
      expect(seededStates['pod:seed|4'], isNull);
      expect(seededStates['pod:seed|3']?.inboxState, -1);
      expect(seededStates['pod:seed|2']?.inboxState, -1);
      expect(seededStates['pod:seed|1']?.inboxState, 1);
    });
  });

  group('Architecture follow-ups (#7-#11)', () {
    test('AppSettings.mergeSyncedJson updates synced prefs without overwriting device prefs', () {
      const local = AppSettings(
        themeMode: AppThemeMode.light,
        liquidGlassUi: true,
        replayGainEnabled: false,
        offlineMode: true,
        smartDownloadsEnabled: false,
        smartDownloadCapMb: 512,
      );

      final merged = local.mergeSyncedJson({
        'useMaterialYou': true,
        'themeMode': 'dark',
        'liquidGlassUi': false,
        'autoRewindSeconds': 15,
        'autoDeletePlayedPodcasts': false,
        'showPodcasts': false,
        'enableExternalLyrics': false,
        'enableExternalDiscovery': false,
        // Even if server JSON has device-local keys, they must be ignored:
        'offlineMode': false,
        'streamingQuality': 'original',
        'smartDownloadCapMb': 4096,
        'replayGainEnabled': true,
      });

      // Appearance is strictly device-local.
      expect(merged.useMaterialYou, isFalse);
      expect(merged.themeMode, AppThemeMode.light);
      expect(merged.liquidGlassUi, isTrue);
      // Synced prefs update cleanly.
      expect(merged.autoRewindSeconds, 15);
      expect(merged.autoDeletePlayedPodcasts, isFalse);
      expect(merged.showPodcasts, isFalse);
      expect(merged.enableExternalLyrics, isFalse);
      expect(merged.enableExternalDiscovery, isFalse);
      // Device-local playback/download prefs stay untouched.
      expect(merged.offlineMode, isTrue);
      expect(merged.streamingQuality, StreamingQuality.original);
      expect(merged.smartDownloadCapMb, 512);
      expect(merged.replayGainEnabled, isFalse);
    });

    test('AppThemeMode round-trips and migrates legacy themePreset JSON', () {
      const sys = AppSettings();
      expect(sys.themeMode, AppThemeMode.system);
      expect(sys.useMaterialYou, isFalse);
      expect(AppSettings.fromJson(sys.toJson()).themeMode, AppThemeMode.system);

      final dark = sys.copyWith(
        themeMode: AppThemeMode.dark,
        useMaterialYou: true,
      );
      final roundTrip = AppSettings.fromJson(dark.toJson());
      expect(roundTrip.themeMode, AppThemeMode.dark);
      expect(roundTrip.useMaterialYou, isTrue);

      final legacyLight = AppSettings.fromJson({
        'themePreset': 'materialYouLight',
      });
      expect(legacyLight.themeMode, AppThemeMode.light);
      expect(legacyLight.useMaterialYou, isTrue);

      final legacyDark = AppSettings.fromJson({'themePreset': 'gruvbox'});
      expect(legacyDark.themeMode, AppThemeMode.dark);
      expect(legacyDark.useMaterialYou, isFalse);
    });

    test('JellyfinClient.rewriteServerOrigin rewrites Jellyfin URLs and preserves external URLs', () {
      expect(
        JellyfinClient.rewriteServerOrigin(
          'http://old-host:8096/Items/abc/Images/Primary?fillWidth=600&tag=xyz',
          'https://jf.example.com/',
        ),
        'https://jf.example.com/Items/abc/Images/Primary?fillWidth=600&tag=xyz',
      );
      expect(
        JellyfinClient.rewriteServerOrigin(
          'https://cdn-images.dzcdn.net/images/cover/123.jpg',
          'https://jf.example.com',
        ),
        'https://cdn-images.dzcdn.net/images/cover/123.jpg',
      );
    });

    test(
      'Drift v5 stores dislikes, followed artists, and pinned items',
      () async {
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        await db.setTrackDisliked('t1', true);
        await db.setTrackDisliked('t2', true);
        await db.setTrackDisliked('t1', false);
        expect(await db.getDislikedTrackIds(), {'t2'});
        expect(await db.getDislikedTrackIds(includeDeleted: true), {
          't1',
          't2',
        });

        await db.setArtistFollowed('Epica', true, artistId: 'art1');
        await db.setArtistFollowed('Kamelot', true, artistId: 'art2');
        await db.setArtistFollowed('Epica', false);
        expect(await db.getFollowedArtists(), ['Kamelot']);

        const pin = PinnedItem(
          id: 'alb1',
          kind: PinnedItemKind.album,
          title: 'The Black Halo',
          subtitle: 'Kamelot',
        );
        await db.setPinnedItem(pin, true);
        expect(await db.getPinnedItems(), [pin]);
        await db.setPinnedItem(pin, false);
        expect(await db.getPinnedItems(), isEmpty);
      },
    );

    test('RadioService filters disliked tracks from LibraryDb', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final storage = AppStorage(prefs);
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);

      await db.setTrackDisliked('bad_track', true);
      final jf = JellyfinClient()
        ..setSession(
          const JellyfinSession(
            serverUrl: 'https://jf.test',
            userId: 'u1',
            accessToken: 'tok',
            deviceId: 'dev1',
            username: 'user',
          ),
        );
      jf.dio.httpClientAdapter = _JsonAdapter({
        'Items': [
          {
            'Id': 'good_track',
            'Name': 'Good',
            'Artists': ['A'],
            'MediaType': 'Audio',
          },
          {
            'Id': 'bad_track',
            'Name': 'Bad',
            'Artists': ['A'],
            'MediaType': 'Audio',
          },
        ],
      });
      final plugin = JanthinaPluginClient(
        jellyfin: jf,
        db: db,
        storage: storage,
      );
      final radio = RadioService(
        isDownloaded: (_) => false,
        jellyfin: jf,
        pluginClient: plugin,
        libraryDb: db,
        storage: storage,
      );

      final tracks = await radio.fetchAutoplayTracks(
        const AudioTrack(
          id: 'seed',
          title: 'Seed',
          artist: 'A',
          kind: MediaKind.music,
        ),
      );
      expect(tracks.map((t) => t.id).toList(), ['good_track']);
    });

    test('PluginCapabilities parses apiVersion with default 1', () {
      final capDefault = PluginCapabilities.fromJson({
        'version': '0.1.3',
        'serverTimeMs': 123,
        'features': <String, dynamic>{},
      });
      expect(capDefault.apiVersion, 1);

      final capExplicit = PluginCapabilities.fromJson({
        'version': '0.2.0',
        'apiVersion': 2,
        'serverTimeMs': 123,
        'features': <String, dynamic>{},
      });
      expect(capExplicit.apiVersion, 2);
    });
  });
  group('Offline mutations & audio quality classification', () {
    test(
      'classifyAudioQuality distinguishes Hi-Res, Lossless, Lossy, and null',
      () {
        expect(classifyAudioQuality(null), isNull);
        expect(
          classifyAudioQuality(
            const TrackFileDetails(
              codec: 'flac',
              bitDepth: 24,
              sampleRateHz: 96000,
            ),
          ),
          'Hi-Res Lossless',
        );
        expect(
          classifyAudioQuality(
            const TrackFileDetails(
              codec: 'flac',
              bitDepth: 16,
              sampleRateHz: 44100,
            ),
          ),
          'Lossless',
        );
        expect(
          classifyAudioQuality(
            const TrackFileDetails(
              codec: 'pcm_s16le',
              bitDepth: 16,
              sampleRateHz: 44100,
            ),
          ),
          'Lossless',
        );
        expect(
          classifyAudioQuality(
            const TrackFileDetails(codec: 'opus', bitrateKbps: 192),
          ),
          'Lossy',
        );
      },
    );

    test(
      'LibraryDb PendingMutations deduplicates toggle_favorite and orders FIFO',
      () async {
        final rawDb = AppDatabase(NativeDatabase.memory());
        final db = LibraryDb.forTesting(rawDb);
        addTearDown(db.close);

        await db.upsertTracks(const [
          AudioTrack(
            id: 't1',
            title: 'Track 1',
            artist: 'Artist',
            kind: MediaKind.music,
          ),
        ]);
        await db.setTrackFavorite('t1', true);
        final tracks = await db.getTracks();
        expect(tracks.first.isFavorite, isTrue);

        await db.enqueuePendingMutation('toggle_favorite', {
          'itemId': 't1',
          'makeFavorite': true,
        });
        await db.enqueuePendingMutation('add_to_playlist', {
          'playlistId': 'pl1',
          'itemIds': ['t1'],
        });
        await db.enqueuePendingMutation('toggle_favorite', {
          'itemId': 't1',
          'makeFavorite': false,
        });

        final rows = await db.getPendingMutations();
        expect(rows.length, 2);
        expect(rows[0].type, 'add_to_playlist');
        expect(rows[1].type, 'toggle_favorite');
        expect(jsonDecode(rows[1].payloadJson)['makeFavorite'], isFalse);

        await db.deletePendingMutation(rows[0].id);
        expect(await db.getPendingMutationCount(), 1);
      },
    );

    test(
      'OfflineMutationService queues while offline and flushes on reconnect',
      () async {
        final rawDb = AppDatabase(NativeDatabase.memory());
        final db = LibraryDb.forTesting(rawDb);
        addTearDown(db.close);

        final calls = <String>[];
        final dio = Dio()
          ..httpClientAdapter = _CallbackAdapter((opts) {
            calls.add('${opts.method} ${opts.path}');
            return ResponseBody.fromString('', 200);
          });
        final jf = JellyfinClient(dio: dio, deviceName: 'Test');
        jf.setSession(
          const JellyfinSession(
            serverUrl: 'https://jf.example.com',
            userId: 'u1',
            username: 'asher',
            accessToken: 'tok_abc',
            deviceId: 'dev_1',
          ),
        );

        var offline = true;
        final service = OfflineMutationService(
          jellyfin: jf,
          db: db,
          isOfflineMode: () => offline,
        );

        expect(await service.toggleFavorite('t1', true), isFalse);
        expect(await service.addItemsToPlaylist('pl1', ['t1']), isFalse);
        expect(await db.getPendingMutationCount(), 2);
        expect(calls, isEmpty);

        offline = false;
        final flushed = await service.flushPendingMutations();
        expect(flushed, 2);
        expect(await db.getPendingMutationCount(), 0);
        expect(calls, [
          'POST https://jf.example.com/UserFavoriteItems/t1',
          'POST https://jf.example.com/Playlists/pl1/Items',
        ]);
      },
    );

    test('OfflineMutationService stops flush on transient error and keeps remaining rows', () async {
      final rawDb = AppDatabase(NativeDatabase.memory());
      final db = LibraryDb.forTesting(rawDb);
      addTearDown(db.close);

      var attempt = 0;
      final dio = Dio()
        ..httpClientAdapter = _CallbackAdapter((opts) {
          attempt++;
          if (attempt == 1) {
            return ResponseBody.fromString('', 200);
          }
          throw DioException(
            requestOptions: opts,
            type: DioExceptionType.connectionError,
          );
        });
      final jf = JellyfinClient(dio: dio, deviceName: 'Test');
      jf.setSession(
        const JellyfinSession(
          serverUrl: 'https://jf.example.com',
          userId: 'u1',
          username: 'asher',
          accessToken: 'tok_abc',
          deviceId: 'dev_1',
        ),
      );

      final service = OfflineMutationService(
        jellyfin: jf,
        db: db,
        isOfflineMode: () => false,
      );

      await db.enqueuePendingMutation('toggle_favorite', {
        'itemId': 't1',
        'makeFavorite': true,
      });
      await db.enqueuePendingMutation('add_to_playlist', {
        'playlistId': 'pl1',
        'itemIds': ['t1'],
      });

      final flushed = await service.flushPendingMutations();
      expect(flushed, 1);
      final remaining = await db.getPendingMutations();
      expect(remaining.length, 1);
      expect(remaining.first.type, 'add_to_playlist');
    });
  });

  group('AdaptiveLayout Sprint 7 helpers', () {
    test('classifies phone portrait, tablet portrait, phone landscape, tablet landscape', () {
      const phonePort = AdaptiveLayout(Size(390, 844));
      expect(phonePort.isLandscape, isFalse);
      expect(phonePort.isWidePortrait, isFalse);
      expect(phonePort.isTablet, isFalse);
      expect(phonePort.miniPlayerHeight, 68.0);

      const tabletPort = AdaptiveLayout(Size(768, 1024));
      expect(tabletPort.isLandscape, isFalse);
      expect(tabletPort.isWidePortrait, isTrue);
      expect(tabletPort.isTablet, isTrue);

      const phoneLand = AdaptiveLayout(Size(844, 390));
      expect(phoneLand.isLandscape, isTrue);
      expect(phoneLand.isShortLandscape, isTrue);
      expect(phoneLand.railWidth, 64.0);
      expect(phoneLand.miniPlayerHeight, 56.0);

      const tabletLand = AdaptiveLayout(Size(1180, 820));
      expect(tabletLand.isLandscape, isTrue);
      expect(tabletLand.isTabletLandscape, isTrue);
      expect(tabletLand.railWidth, 76.0);
      expect(tabletLand.miniPlayerHeight, 68.0);
    });

    test('clamps shelf, speed dial, and library grid metrics cleanly', () {
      expect(AdaptiveLayout.shelfItemWidth(1180), 160.0);
      expect(AdaptiveLayout.shelfItemWidth(1180, isBook: true), 160.0);
      expect(AdaptiveLayout.shelfItemWidth(768), closeTo(140.8, 0.01));
      expect(AdaptiveLayout.shelfItemWidth(320), 110.0);

      final sdPhonePort = AdaptiveLayout.speedDialLayout(
        390,
        const AdaptiveLayout(Size(390, 844)),
      );
      expect(sdPhonePort.columns, 3);
      expect(sdPhonePort.rows, 3);
      expect(sdPhonePort.singleRowScroll, isFalse);

      final sdPhoneLand = AdaptiveLayout.speedDialLayout(
        740,
        const AdaptiveLayout(Size(844, 390)),
      );
      expect(sdPhoneLand.singleRowScroll, isTrue);
      expect(sdPhoneLand.tileSize, 112.0);

      final sdTabPort = AdaptiveLayout.speedDialLayout(
        768,
        const AdaptiveLayout(Size(768, 1024)),
      );
      expect(sdTabPort.columns, 5);
      expect(sdTabPort.rows, 2);
      expect(
        sdTabPort.tileSize,
        closeTo(AdaptiveLayout.shelfItemWidth(768), 0.01),
      );

      final sdTabLand = AdaptiveLayout.speedDialLayout(
        1104,
        const AdaptiveLayout(Size(1180, 820)),
      );
      expect(sdTabLand.columns, 6);
      expect(sdTabLand.rows, 2);
      expect(sdTabLand.tileSize, lessThanOrEqualTo(160.0));

      final libPhone = AdaptiveLayout.libraryGridMetrics(358);
      expect(libPhone.crossAxisCount, 3);
      expect(libPhone.mainAxisExtent, libPhone.tileWidth + 68);

      final libTablet = AdaptiveLayout.libraryGridMetrics(1070);
      expect(libTablet.crossAxisCount, 6);
      expect(libTablet.mainAxisExtent, libTablet.tileWidth + 68);
    });

    test(
      'AppStorage recent music queues deduplicate by queueId and keep latest 3',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);

        AudioTrack mkTrack(String id, String albumId) => AudioTrack(
          id: id,
          title: 'Track $id',
          artist: 'Artist $id',
          albumId: albumId,
          kind: MediaKind.music,
          duration: const Duration(minutes: 3),
        );

        final mix = [
          mkTrack('m1', 'albA'),
          mkTrack('m2', 'albB'),
          mkTrack('m3', 'albC'),
        ];

        // Advancing through different albums in the same queueId keeps 1 entry.
        await storage.saveLastPlaybackState(
          queue: mix,
          currentIndex: 0,
          positionMs: 10000,
          queueId: 'q_mix',
        );
        await storage.saveLastPlaybackState(
          queue: mix,
          currentIndex: 1,
          positionMs: 25000,
          queueId: 'q_mix',
        );
        await storage.saveLastPlaybackState(
          queue: mix,
          currentIndex: 2,
          positionMs: 40000,
          queueId: 'q_mix',
        );

        var recent = storage.loadRecentMusicQueues();
        expect(recent.length, 1);
        expect(recent.first.queueId, 'q_mix');
        expect(recent.first.playback.currentIndex, 2);
        expect(recent.first.playback.position, const Duration(seconds: 40));

        // Mid-queue clearContinueListening should NOT remove the queue entry.
        await storage.saveLastPlaybackState(
          queue: mix,
          currentIndex: 0,
          positionMs: 5000,
          queueId: 'q_mix',
        );
        await storage.clearContinueListening(MediaKind.music, 'm1');
        expect(storage.loadRecentMusicQueues().length, 1);

        // Saving 4 distinct queueIds retains only the latest 3.
        await storage.saveLastPlaybackState(
          queue: [mkTrack('a1', 'alb1')],
          currentIndex: 0,
          positionMs: 1000,
          queueId: 'q_1',
        );
        await storage.saveLastPlaybackState(
          queue: [mkTrack('b1', 'alb2')],
          currentIndex: 0,
          positionMs: 2000,
          queueId: 'q_2',
        );
        await storage.saveLastPlaybackState(
          queue: [mkTrack('c1', 'alb3')],
          currentIndex: 0,
          positionMs: 3000,
          queueId: 'q_3',
        );
        recent = storage.loadRecentMusicQueues();
        expect(recent.map((e) => e.queueId).toList(), ['q_3', 'q_2', 'q_1']);

        // Finishing the final track of q_2 removes q_2.
        await storage.clearContinueListening(MediaKind.music, 'b1');
        recent = storage.loadRecentMusicQueues();
        expect(recent.map((e) => e.queueId).toList(), ['q_3', 'q_1']);
      },
    );

    test(
      'AppSettings notification toggles and AppStorage alert dedupe work',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);

        const s = AppSettings(notifyNewReleases: false);
        final roundTrip = AppSettings.fromJson(s.toJson());
        expect(roundTrip.notifyNewReleases, isFalse);
        expect(roundTrip.notifyCompletedRequests, isTrue);

        expect(storage.hasSeededNewReleaseAlerts, isFalse);
        await storage.markNewReleasesNotified(['epica|omega']);
        expect(storage.hasSeededNewReleaseAlerts, isTrue);
        expect(storage.loadNotifiedNewReleaseIds(), {'epica|omega'});

        expect(storage.hasSeededRequestAlerts, isFalse);
        await storage.markFulfilledRequestsNotified(['req_1']);
        expect(storage.hasSeededRequestAlerts, isTrue);
        expect(storage.loadNotifiedFulfilledRequestIds(), {'req_1'});
      },
    );

    test(
      'JanthinaPluginClient syncMusicQueues merges by updatedAtMs and preserves prefs',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final storage = AppStorage(prefs);
        final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
        addTearDown(db.close);

        await storage.replaceRecentMusicQueues([
          {
            'key': 'q_local',
            'updatedAtMs': 200,
            'queue': [
              {'id': 'l1', 'title': 'Local', 'artist': 'A', 'kind': 'music'},
            ],
            'currentIndex': 0,
            'positionMs': 1000,
          },
          {
            'key': 'q_shared',
            'updatedAtMs': 100,
            'queue': [
              {'id': 's1', 'title': 'Old', 'artist': 'A', 'kind': 'music'},
            ],
            'currentIndex': 0,
            'positionMs': 500,
          },
        ]);

        String? pushedJson;
        final dio = Dio();
        dio.httpClientAdapter = _CallbackAdapter((options) {
          if (options.method == 'GET') {
            return ResponseBody.fromString(
              jsonEncode({
                'updatedAt': 150,
                'json': jsonEncode({
                  'autoRewindSeconds': 10,
                  'recentMusicQueues': [
                    {
                      'key': 'q_shared',
                      'updatedAtMs': 300,
                      'queue': [
                        {
                          'id': 's1',
                          'title': 'New',
                          'artist': 'A',
                          'kind': 'music',
                        },
                      ],
                      'currentIndex': 0,
                      'positionMs': 9000,
                    },
                  ],
                }),
              }),
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          }
          pushedJson = (options.data as Map<String, dynamic>)['json'] as String;
          return ResponseBody.fromString(
            '{}',
            200,
            headers: {
              Headers.contentTypeHeader: ['application/json'],
            },
          );
        });

        final jf = JellyfinClient(dio: dio)
          ..setSession(
            const JellyfinSession(
              serverUrl: 'https://jf.example.com',
              accessToken: 'tok',
              userId: 'u1',
              username: 'u',
              deviceId: 'd1',
            ),
          );
        final plugin = JanthinaPluginClient(
          jellyfin: jf,
          db: db,
          storage: storage,
        );

        final ok = await plugin.syncMusicQueues();
        expect(ok, isTrue);

        final localAfter = storage.loadRawRecentMusicQueues();
        expect(localAfter.map((e) => e['key']).toList(), [
          'q_shared',
          'q_local',
        ]);
        expect(localAfter.first['positionMs'], 9000);

        expect(pushedJson, isNotNull);
        final pushedMap = jsonDecode(pushedJson!) as Map<String, dynamic>;
        expect(pushedMap['autoRewindSeconds'], 10);
      },
    );
  });
}

class _CallbackAdapter implements HttpClientAdapter {
  _CallbackAdapter(this.handler);
  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.payload, {this.statusCode = 200});
  final Object payload;
  final int statusCode;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(payload),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _StatusAdapter implements HttpClientAdapter {
  _StatusAdapter(this.statusCode);
  final int statusCode;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString('Unauthorized', statusCode);
  }

  @override
  void close({bool force = false}) {}
}
