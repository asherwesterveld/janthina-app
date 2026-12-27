import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

class _DynamicAdapter implements HttpClientAdapter {
  _DynamicAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _xmlBody(String xml, {String? etag, String? lastModified}) {
  return ResponseBody.fromBytes(
    Uint8List.fromList(utf8.encode(xml)),
    200,
    headers: {
      Headers.contentTypeHeader: ['application/xml; charset=utf-8'],
      if (etag != null) 'etag': [etag],
      if (lastModified != null) 'last-modified': [lastModified],
    },
  );
}

String _rssWithEpisode(String guid, String title) =>
    '''
<rss version="2.0"><channel>
  <title>Test Show</title>
  <item>
    <guid>$guid</guid>
    <title>$title</title>
    <enclosure url="https://cdn.example.com/$guid.mp3" type="audio/mpeg"/>
  </item>
</channel></rss>
''';

String _rssItemsNoEnclosures() => '''
<rss version="2.0"><channel>
  <title>Test Show</title>
  <item><guid>broken-1</guid><title>No enclosure</title></item>
  <item><guid>broken-2</guid><title>Also no enclosure</title></item>
</channel></rss>
''';

String _rssEmpty() => '''
<rss version="2.0"><channel>
  <title>Test Show</title>
</channel></rss>
''';

void main() {
  late AppDatabase appDb;
  late LibraryDb db;

  setUp(() {
    appDb = AppDatabase(NativeDatabase.memory());
    db = LibraryDb.forTesting(appDb);
  });

  tearDown(() => appDb.close());

  test('bad feed with items lacking enclosures retains cached episodes and validators', () async {
    const feedUrl = 'https://feeds.example.com/show.xml';
    await db.upsertPodcast(
      const PodcastShow(feedUrl: feedUrl, title: 'Test Show', author: 'Host'),
    );

    var stage = 0;
    final dio = Dio()
      ..httpClientAdapter = _DynamicAdapter((_) async {
        if (stage == 0) {
          return _xmlBody(
            _rssWithEpisode('ep1', 'Good Ep 1'),
            etag: '"v1"',
            lastModified: 'Sat, 26 Dec 2026 00:00:00 GMT',
          );
        } else if (stage == 1) {
          return _xmlBody(_rssItemsNoEnclosures(), etag: '"broken"');
        } else if (stage == 2) {
          return _xmlBody(
            _rssWithEpisode('ep2', 'Repaired Ep 2'),
            etag: '"v2"',
          );
        } else {
          return _xmlBody(_rssEmpty(), etag: '"empty"');
        }
      });
    final svc = PodcastService(dio: dio);

    // 1. Good initial feed
    await svc.refreshFeedIntoDb(feedUrl, db);
    expect((await db.getCachedEpisodes(feedUrl)).map((e) => e.title), [
      'Good Ep 1',
    ]);
    expect((await db.getPodcastHttpCache(feedUrl)).etag, '"v1"');

    // 2. Bad feed with items lacking enclosures -> preserves old episodes & ETag
    stage = 1;
    final badRes = await svc.refreshFeedIntoDb(feedUrl, db);
    expect(badRes?.allItemsRejected, isTrue);
    expect((await db.getCachedEpisodes(feedUrl)).map((e) => e.title), [
      'Good Ep 1',
    ]);
    expect((await db.getPodcastHttpCache(feedUrl)).etag, '"v1"');

    // 3. Repaired feed -> replaces episodes and updates ETag
    stage = 2;
    await svc.refreshFeedIntoDb(feedUrl, db);
    expect((await db.getCachedEpisodes(feedUrl)).map((e) => e.title), [
      'Repaired Ep 2',
    ]);
    expect((await db.getPodcastHttpCache(feedUrl)).etag, '"v2"');

    // 4. Genuinely empty feed (0 items) -> explicitly updates
    stage = 3;
    final emptyRes = await svc.refreshFeedIntoDb(feedUrl, db);
    expect(emptyRes?.allItemsRejected, isFalse);
    expect(await db.getCachedEpisodes(feedUrl), isEmpty);
  });

  test(
    'refreshFeedsBounded enforces maxConcurrency and shares in-flight requests',
    () async {
      var active = 0;
      var peak = 0;
      final hits = <String, int>{};

      final dio = Dio()
        ..httpClientAdapter = _DynamicAdapter((opts) async {
          final url = opts.uri.toString();
          hits[url] = (hits[url] ?? 0) + 1;
          active++;
          if (active > peak) peak = active;
          await Future<void>.delayed(const Duration(milliseconds: 25));
          active--;
          return _xmlBody(_rssWithEpisode('e1', 'Ep 1'));
        });
      final svc = PodcastService(dio: dio);

      final urls = [
        for (var i = 0; i < 20; i++) 'https://feeds.example.com/feed-$i.xml',
      ];
      await svc.refreshFeedsBounded(urls, db);
      expect(peak, lessThanOrEqualTo(4));
      expect(hits.length, 20);

      // Concurrent calls for same feed share one in-flight request
      hits.clear();
      const shared = 'https://feeds.example.com/shared.xml';
      await Future.wait([
        svc.refreshFeedIntoDb(shared, db),
        svc.refreshFeedIntoDb(shared, db),
        svc.refreshFeedIntoDb(shared, db),
      ]);
      expect(hits[shared], 1);
    },
  );

  test('decodeFeedBytes handles plain UTF-8 XML and valid gzip bytes', () {
    const sample = '<rss version="2.0"><channel><title>Hi</title></channel></rss>';
    final plain = utf8.encode(sample);
    final gzipped = gzip.encode(plain);
    expect(PodcastService.decodeFeedBytes(plain), sample);
    expect(PodcastService.decodeFeedBytes(gzipped), sample);
  });
}
