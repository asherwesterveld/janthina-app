import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/logging/app_logger.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/podcasts/podcast_service.dart';

class _AlwaysFailAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      message: 'Failed fetching ${options.uri}',
      response: Response<dynamic>(requestOptions: options, statusCode: 403),
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('sanitizeUrlForLog strips path, query, and userinfo secrets', () {
    expect(
      AppLogger.sanitizeUrlForLog(
        'https://user:pw@feeds.example.com/private/SUBSCRIBER_PATH_TOKEN/rss.xml?sig=QUERY_SECRET_123',
      ),
      'feeds.example.com',
    );
    expect(AppLogger.sanitizeUrlForLog('not a url'), '<invalid-url>');
  });

  test('redact masks sig/signature/token/key/auth query params', () {
    final redacted = AppLogger.redact(
      'GET https://feeds.example.com/rss?sig=SECRET1&signature=SECRET2&token=SECRET3&auth=SECRET4',
    );
    expect(redacted, isNot(contains('SECRET1')));
    expect(redacted, isNot(contains('SECRET2')));
    expect(redacted, isNot(contains('SECRET3')));
    expect(redacted, isNot(contains('SECRET4')));
  });

  test('chapter & transcript failures never log private path or query tokens', () async {
    final dio = Dio()..httpClientAdapter = _AlwaysFailAdapter();
    final svc = PodcastService(dio: dio);
    final beforeCount = AppLogger.instance.entries.length;

    const ep = AudioTrack(
      id: 'ep-secret',
      title: 'Private Ep',
      artist: 'Private Show',
      kind: MediaKind.podcast,
      source: MediaSource.podcast,
    );
    const chapterUrl =
        'https://private.example.com/u/SUBSCRIBER_PATH_TOKEN/chapters.json?sig=QUERY_SECRET_123';
    const transcriptUrl =
        'https://private.example.com/u/SUBSCRIBER_PATH_TOKEN/transcript.vtt?sig=QUERY_SECRET_123';

    await svc.fetchChapters(ep, const Podcast20Extras(chaptersUrl: chapterUrl));
    await svc.fetchTranscript(
      const Podcast20Extras(transcriptUrl: transcriptUrl),
    );

    final newLogs = AppLogger.instance.entries
        .skip(beforeCount)
        .map((e) => e.message)
        .join('\n');
    expect(newLogs, contains('private.example.com'));
    expect(newLogs, contains('status=403'));
    expect(newLogs, isNot(contains('SUBSCRIBER_PATH_TOKEN')));
    expect(newLogs, isNot(contains('QUERY_SECRET_123')));
  });
}
