import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/cast/cast_manager.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/lyrics/lyrics_service.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';

void main() {
  group('MediaModels ownership & serialization', () {
    test('AudioTrack distinguishes owned vs unowned preview tracks', () {
      const owned = AudioTrack(
        id: 'jf_123',
        title: 'Owned',
        artist: 'Artist',
        streamUrl: 'https://example.com/1',
        kind: MediaKind.music,
      );
      const unowned = AudioTrack(
        id: 'preview:dz_456',
        title: 'Unowned',
        artist: 'Artist',
        streamUrl: 'https://example.com/2',
        kind: MediaKind.music,
      );
      expect(owned.isOwned, isTrue);
      expect(owned.isUnowned, isFalse);
      expect(unowned.isOwned, isFalse);
      expect(unowned.isUnowned, isTrue);
    });

    test('AlbumItem and ArtistItem distinguish owned vs unowned', () {
      const ownedAlbum = AlbumItem(id: 'jf_a1', title: 'A', artist: 'Art');
      const unownedAlbum =
          AlbumItem(id: 'unowned_album:99', title: 'B', artist: 'Art');
      const unownedBook = AlbumItem(
        id: 'unowned_book:88',
        title: 'Book',
        artist: 'Author',
        kind: MediaKind.audiobook,
      );
      const ownedArtist = ArtistItem(id: 'jf_art1', name: 'Art');
      const unownedArtist = ArtistItem(id: 'unowned_artist:42', name: 'Art');

      expect(ownedAlbum.isOwned, isTrue);
      expect(unownedAlbum.isUnownedAlbum, isTrue);
      expect(unownedAlbum.isUnownedBook, isFalse);
      expect(unownedBook.isUnownedBook, isTrue);
      expect(unownedBook.isUnowned, isTrue);
      expect(ownedArtist.isOwned, isTrue);
      expect(unownedArtist.isUnowned, isTrue);
    });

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
      expect(lines[1].start, const Duration(minutes: 1, seconds: 5, milliseconds: 500));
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
      const input = 'guid-12345|https://cdn.example.com/very/long/path/episode.mp3?token=abcdef123456';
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
        localPath: '/tmp/t1.audio',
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
}
