import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/services/offline_mutation_service.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

class _FakeJellyfinClient extends JellyfinClient {
  _FakeJellyfinClient() : super();

  final List<String> calls = [];
  DioException? Function(String itemId, bool makeFavorite)? onToggleFavorite;

  @override
  bool get isAuthenticated => true;

  @override
  Future<void> toggleFavorite(
    String itemId,
    bool makeFavorite, {
    bool recordOverride = true,
  }) async {
    calls.add('$itemId:$makeFavorite');
    final err = onToggleFavorite?.call(itemId, makeFavorite);
    if (err != null) throw err;
  }
}

DioException _httpError(int statusCode, {String? retryAfter}) {
  final headers = Headers();
  if (retryAfter != null) headers.add('retry-after', retryAfter);
  final opts = RequestOptions(path: '/test');
  return DioException(
    requestOptions: opts,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: opts,
      statusCode: statusCode,
      headers: headers,
    ),
  );
}

void main() {
  late AppDatabase appDb;
  late LibraryDb db;
  late _FakeJellyfinClient jf;
  late OfflineMutationService service;

  setUp(() {
    appDb = AppDatabase(NativeDatabase.memory());
    db = LibraryDb.forTesting(appDb);
    jf = _FakeJellyfinClient();
    service = OfflineMutationService(
      jellyfin: jf,
      db: db,
      isOfflineMode: () => false,
    );
  });

  tearDown(() => appDb.close());

  test('isPermanentClientError excludes 401, 408, and 429', () {
    expect(
      OfflineMutationService.isPermanentClientError(_httpError(401)),
      isFalse,
    );
    expect(
      OfflineMutationService.isPermanentClientError(_httpError(408)),
      isFalse,
    );
    expect(
      OfflineMutationService.isPermanentClientError(_httpError(429)),
      isFalse,
    );
    expect(
      OfflineMutationService.isPermanentClientError(_httpError(404)),
      isTrue,
    );
    expect(
      OfflineMutationService.isPermanentClientError(_httpError(400)),
      isTrue,
    );
  });

  test('429 pauses replay, retains both edits, honors Retry-After, then replays FIFO', () async {
    await db.enqueuePendingMutation('toggle_favorite', {
      'itemId': 'track-1',
      'makeFavorite': true,
    });
    await db.enqueuePendingMutation('toggle_favorite', {
      'itemId': 'track-2',
      'makeFavorite': false,
    });

    final t0 = DateTime.utc(2026, 12, 26, 12);
    jf.onToggleFavorite = (_, _) => _httpError(429, retryAfter: '10');

    final flushed1 = await service.flushPendingMutations(now: t0);
    expect(flushed1, 0);
    expect(service.lastDiscardedCount, 0);
    expect(jf.calls, ['track-1:true']);
    expect((await db.getPendingMutations()).length, 2);
    expect(service.retryAfterUntil, t0.add(const Duration(seconds: 10)));

    // Within Retry-After window: no request sent
    final flushedDuringBackoff = await service.flushPendingMutations(
      now: t0.add(const Duration(seconds: 5)),
    );
    expect(flushedDuringBackoff, 0);
    expect(jf.calls, ['track-1:true']);

    // After Retry-After expires and server recovers: replays both in FIFO order
    jf.calls.clear();
    jf.onToggleFavorite = null;
    final flushed2 = await service.flushPendingMutations(
      now: t0.add(const Duration(seconds: 11)),
    );
    expect(flushed2, 2);
    expect(service.lastDiscardedCount, 0);
    expect(jf.calls, ['track-1:true', 'track-2:false']);
    expect(await db.getPendingMutations(), isEmpty);
  });

  test('401 and 408 retain queued rows and stop the replay loop', () async {
    await db.enqueuePendingMutation('toggle_favorite', {
      'itemId': 'track-1',
      'makeFavorite': true,
    });
    await db.enqueuePendingMutation('toggle_favorite', {
      'itemId': 'track-2',
      'makeFavorite': true,
    });

    for (final code in [401, 408]) {
      jf.calls.clear();
      jf.onToggleFavorite = (_, _) => _httpError(code);
      expect(await service.flushPendingMutations(), 0);
      expect(service.lastDiscardedCount, 0);
      expect(jf.calls, hasLength(1));
      expect((await db.getPendingMutations()).length, 2);
    }
  });

  test('permanent 404 is counted as discarded, not flushed', () async {
    await db.enqueuePendingMutation('toggle_favorite', {
      'itemId': 'gone',
      'makeFavorite': true,
    });
    jf.onToggleFavorite = (_, _) => _httpError(404);
    expect(await service.flushPendingMutations(), 0);
    expect(service.lastDiscardedCount, 1);
    expect(await db.getPendingMutations(), isEmpty);
  });
}
