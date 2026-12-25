import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const raw = 'ABCDEF01-2345-6789-ABCD-EF0123456789';
  const id = 'abcdef0123456789abcdef0123456789';
  JellyfinSession account(String user) => JellyfinSession(
    serverUrl: 'https://fixture.invalid',
    userId: user,
    username: user,
    accessToken: 'fixture',
    deviceId: 'dev1',
  );
  late AppStorage storage, other;
  late ProviderContainer container;
  late List<RequestOptions> requests;
  late Map<String, dynamic> response;
  Completer<void>? pendingRead;
  late int status;
  final provider = excludedRecommendationsProvider;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    storage = AppStorage(prefs, session: account('one'));
    other = AppStorage(prefs, session: account('two'));
    final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    pendingRead = null;
    requests = [];
    response = {'ItemIds': <String>[]};
    status = 200;
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (req, handler) async {
          requests.add(req);
          final snapshot = response;
          if (req.method == 'GET') await pendingRead?.future;
          handler.resolve(
            Response(requestOptions: req, statusCode: status, data: snapshot),
          );
        },
      ),
    );
    final client = JellyfinClient(dio: dio)..setSession(account('one'));
    container = ProviderContainer(
      overrides: [
        appStorageProvider.overrideWithValue(storage),
        libraryDbProvider.overrideWithValue(db),
        jellyfinClientProvider.overrideWithValue(client),
      ],
    );
    addTearDown(container.dispose);
  });

  test('typed artist snapshot is replaced on second-device unhide; errors retain it', () async {
    response = {
      'ItemIds': [raw],
      'Items': [
        {'ItemKind': 'Artist', 'ItemId': raw},
      ],
    };
    final notifier = container.read(provider.notifier);
    await notifier.refresh();
    expect(container.read(provider), {id});
    expect(notifier.contains(raw, 'artist'), isTrue);
    expect(notifier.contains(raw, 'song'), isFalse);
    expect(storage.loadRecommendationExclusions(), {(kind: 'artist', id: id)});
    expect(other.loadExcludedRecommendationIds(), isEmpty);
    response = {};
    await notifier.refresh();
    expect(container.read(provider), {id});
    response = {'items': [], 'itemIds': []};
    await notifier.refresh();
    expect(container.read(provider), isEmpty);
    expect(storage.loadExcludedRecommendationIds(), isEmpty);
  });

  test(
    'failed write leaves no local change; retry and typed delete use N GUID',
    () async {
      final notifier = container.read(provider.notifier);
      await notifier.refresh();
      status = 500;
      expect(await notifier.toggle(raw, itemKind: 'album'), isFalse);
      expect(container.read(provider), isEmpty);
      expect(storage.loadExcludedRecommendationIds(), isEmpty);
      status = 200;
      response = {'ItemId': id, 'Excluded': false};
      expect(await notifier.toggle(raw, itemKind: 'album'), isFalse);
      expect(container.read(provider), isEmpty);
      response = {'ItemId': id, 'Excluded': true};
      expect(await notifier.toggle(raw, itemKind: 'album'), isTrue);
      expect(requests.last.method, 'POST');
      expect(requests.last.uri.path, '/Janthina/Exclusions/$id');
      expect(requests.last.data, {'itemKind': 'album'});
      expect(storage.loadExcludedRecommendationIds(), {id});
      expect(other.loadExcludedRecommendationIds(), isEmpty);
      response = {'itemId': id, 'excluded': false};
      expect(await notifier.toggle(raw, itemKind: 'album'), isTrue);
      expect(requests.last.method, 'DELETE');
      expect(requests.last.queryParameters, {'itemKind': 'album'});
      expect(container.read(provider), isEmpty);
    },
  );

  test('a GET started before a confirmed hide cannot undo it', () async {
    pendingRead = Completer<void>();
    final notifier = container.read(provider.notifier);
    final loading = notifier.refresh();
    await pumpEventQueue();
    expect(requests.single.method, 'GET');
    response = {'itemId': id, 'excluded': true};
    expect(await notifier.toggle(raw), isTrue);
    pendingRead!.complete();
    await loading;
    expect(container.read(provider), {id});
    expect(storage.loadExcludedRecommendationIds(), {id});
  });

  test(
    'offline uses the account snapshot without pretending a write succeeded',
    () async {
      await storage.saveSettings(
        storage.loadSettings().copyWith(offlineMode: true),
      );
      await storage.saveExcludedRecommendationIds({raw});
      final notifier = container.read(provider.notifier);
      await notifier.refresh();
      expect(await notifier.toggle(raw), isFalse);
      expect(requests, isEmpty);
      expect(container.read(provider), {id});
      expect(other.loadExcludedRecommendationIds(), isEmpty);
    },
  );

  test('legacy bare IDs are normalized and retained when GET fails', () async {
    await storage.saveExcludedRecommendationIds({raw});
    status = 503;
    final notifier = container.read(provider.notifier);
    await notifier.refresh();
    expect(container.read(provider), {id});
    expect(notifier.contains(raw, 'artist'), isTrue);
    status = 200;
    response = {
      'itemIds': [raw],
    };
    await notifier.refresh();
    expect(container.read(provider), {id});
    expect(notifier.contains(raw, 'album'), isTrue);
  });
}
