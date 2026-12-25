import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/main.dart' show createSessionClient;
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

JellyfinSession user(
  String id, {
  String url = 'https://example.org/jf',
  String token = 'secret',
}) => JellyfinSession(
  serverUrl: url,
  userId: id,
  username: id,
  accessToken: token,
  deviceId: 'phone',
);

const home = HomeFeedData(
  quickPicks: [],
  latestAlbums: [],
  continueListening: [],
  favorites: [],
  audiobooks: [
    AlbumItem(
      id: 'b0',
      title: 'Private book',
      artist: 'Me',
      kind: MediaKind.audiobook,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<AppStorage> login(JellyfinSession session) async {
    final storage = AppStorage(prefs, session: session);
    await storage.saveSession(session);
    return storage;
  }

  test('logout hides Home, podcast deletes, and sync freshness; returning restores them', () async {
    final a = await login(user('A'));
    await a.saveCachedHomeFeed(home);
    await a.setLastWarmSyncMs(100);
    await a.recordDeletedPodcast('feed', 5);
    await a.saveCachedLibraryIds(musicId: 'mine');
    await a.clearSession();
    expect(AppStorage(prefs).loadCachedHomeFeed(), isNull);
    final b = await login(user('B'));
    expect(b.loadCachedHomeFeed(), isNull);
    expect(b.loadCachedLibraryIds().musicId, isNull);
    expect(b.getDeletedPodcastTombstones(), isEmpty);
    await a.setLastWarmSyncMs(200); // a late refresh must never bind to B
    expect(b.getLastWarmSyncMs(), 0);
    await b.clearSession();
    final other = await login(user('A', url: 'https://example.org/other'));
    expect(other.getLastWarmSyncMs(), 0);
    await other.clearSession();
    final back = await login(
      user('A', url: 'https://EXAMPLE.org:443/jf/', token: 'rotated'),
    );
    expect(back.loadCachedHomeFeed()!.audiobooks.single.id, 'b0');
    expect(back.getDeletedPodcastTombstones(), {'feed': 5});
    expect(back.getLastWarmSyncMs(), 200);
  });

  test('an old logout cannot revoke a newer login for the same user', () async {
    final old = await login(user('A'));
    await login(user('A', token: 'renewed'));
    await old.clearSession();
    expect(
      (await AppStorage.restore(prefs)).loadSession()?.accessToken,
      'renewed',
    );
    await expectLater(old.saveSession(user('A')), throwsStateError);
  });

  for (final quick in [false, true]) {
    test(
      'login (quick=$quick) never lends credentials to device services',
      () async {
        final dio = Dio();
        dio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              handler.resolve(
                Response<Map<String, dynamic>>(
                  requestOptions: options,
                  data: {
                    'User': {'Id': 'B'},
                    'AccessToken': 'fixture',
                  },
                ),
              );
            },
          ),
        );
        final client = JellyfinClient(dio: dio);
        final container = ProviderContainer(
          overrides: [
            appStorageProvider.overrideWithValue(AppStorage(prefs)),
            jellyfinClientProvider.overrideWithValue(client),
          ],
        );
        addTearDown(container.dispose);
        final auth = container.read(authProvider.notifier);
        if (quick) {
          await auth.loginWithQuickConnect(
            serverUrl: 'https://example.org',
            secret: 'x',
            deviceId: 'phone',
          );
        } else {
          await auth.login(
            serverUrl: 'https://example.org',
            username: 'B',
            password: 'fixture',
          );
        }
        expect(client.session, isNull);
        expect(container.read(authProvider), isNull);
        expect((await AppStorage.restore(prefs)).loadSession()?.userId, 'B');
      },
    );
  }

  test('a stale sign-in cannot replace a newer account', () async {
    final device = AppStorage(prefs);
    await login(user('B'));
    await expectLater(
      () => device.forSession(user('A')).saveSession(user('A')),
      throwsStateError,
    );
    expect((await AppStorage.restore(prefs)).loadSession()?.userId, 'B');
  });

  test(
    'logout replaces the runtime without sharing queue or artwork',
    () async {
      final a = await login(user('A'));
      await a.saveLastPlaybackState(
        queue: const [
          AudioTrack(
            id: 'same',
            title: 'Private',
            artist: 'A',
            kind: MediaKind.music,
          ),
        ],
        currentIndex: 0,
        positionMs: 5000,
      );
      final client = createSessionClient(a, 'phone', '1');
      final art = client.artworkUrl('same');
      final replacements = <AppStorage>[];
      final container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(a),
          jellyfinClientProvider.overrideWithValue(client),
          replaceRuntimeProvider.overrideWithValue((next, expired) async {
            expect(expired, isFalse);
            replacements.add(next);
          }),
        ],
      );
      addTearDown(container.dispose);
      final auth = container.read(authProvider.notifier);
      final stale401 = client.onUnauthorized!;
      await auth.logout();
      expect(replacements.single.loadLastPlaybackState(), isNull);
      expect(client.onLibraryIdsResolved, isNull);
      final b = await login(user('B'));
      stale401();
      final next = createSessionClient(
        await AppStorage.restore(prefs),
        'phone',
        '1',
      );
      addTearDown(next.detach);
      expect(next.session?.userId, 'B');
      expect(next.artworkUrl('same'), isNot(art));
      expect(b.scope.databaseName, isNot(a.scope.databaseName));
      expect(b.loadLastPlaybackState(), isNull);
      await b.clearSession();
      final back = await login(user('A'));
      expect(back.loadLastPlaybackState()?.queue.single.title, 'Private');
    },
  );

  test(
    '401 detaches the expired client and revokes the stored login',
    () async {
      final storage = await login(user('A'));
      final client = JellyfinClient()..setSession(storage.loadSession());
      final container = ProviderContainer(
        overrides: [
          appStorageProvider.overrideWithValue(storage),
          jellyfinClientProvider.overrideWithValue(client),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(authProvider)?.userId, 'A');
      await container.read(authProvider.notifier).handleUnauthorized();
      expect(client.session, isNull);
      expect(client.onUnauthorized, isNull);
      expect((await AppStorage.restore(prefs)).loadSession(), isNull);
    },
  );

  test(
    'device-only downloads reject a path belonging to another profile',
    () async {
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      final dir = await Directory.systemTemp.createTemp('account-test-');
      addTearDown(() => dir.delete(recursive: true));
      await db.upsertDownload(
        DownloadsCompanion.insert(
          trackId: 'same',
          title: 'Private',
          artist: 'A',
          relativePath: 'downloads/other/same.mp3',
          sizeBytes: 10,
          kind: 'music',
          downloadedAt: 1,
          updatedAt: 1,
        ),
      );
      final manager = DownloadManager.forTesting(db, dir.path);
      await manager.loadForTesting();
      expect(manager.getLocalPath('same'), isNull);
      expect(await db.getDownloads(), hasLength(1));
    },
  );

  test('unowned legacy data stays on disk but does not join a newly restored profile', () async {
    await prefs.setInt('last_warm_sync_ms_v1', 42);
    await prefs.setString('jf_session_v1', jsonEncode(user('A').toJson()));
    final storage = await AppStorage.restore(prefs);
    expect(storage.loadSession()?.userId, 'A');
    expect(storage.getLastWarmSyncMs(), 0);
    expect(prefs.getInt('last_warm_sync_ms_v1'), 42);
    expect(prefs.getString('jf_session_v1'), isNot(contains('secret')));
    expect(
      (await AppStorage.restore(prefs)).loadSession()?.accessToken,
      'secret',
    );
    await storage.clearSession();
    expect((await AppStorage.restore(prefs)).loadSession(), isNull);
  });
}
