import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/storage/account_scope.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/library_db.dart';

AccountScope profile(String user) => AccountScope.of(
  JellyfinSession(
    userId: user,
    username: user,
    serverUrl: 'https://example.org',
    deviceId: 'phone',
    accessToken: 'token',
  ),
);

void main() {
  test(
    'same track ID cannot claim a foreign callback or escape its folder',
    () {
      final a = profile('a');
      final b = profile('b');
      String meta(String path) =>
          jsonEncode({'trackId': 'same', 'relativePath': path});
      final valid = meta('${a.directory}/same.mp3');
      expect(a.downloadMeta(a.taskId('same'), valid)?['trackId'], 'same');
      expect(b.downloadMeta(a.taskId('same'), valid), isNull);
      expect(b.downloadMeta(b.taskId('same'), valid), isNull);
      expect(a.downloadMeta('same', valid), isNull);
      expect(a.downloadMeta(a.taskId('different'), valid), isNull);
      expect(
        a.downloadMeta(a.taskId('same'), meta('${a.directory}/../other/x')),
        isNull,
      );
    },
  );

  test('detaching releases the map without removing files or rows', () async {
    final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
    addTearDown(db.close);
    final root = await Directory.systemTemp.createTemp('janthina-profile-');
    addTearDown(() => root.delete(recursive: true));
    final a = profile('a');
    final rel = '${a.directory}/same.mp3';
    final file = await File('${root.path}/$rel').create(recursive: true);
    await db.upsertDownload(
      DownloadsCompanion.insert(
        trackId: 'same',
        title: 'Private',
        artist: 'A',
        relativePath: rel,
        sizeBytes: 1,
        kind: 'music',
        downloadedAt: 1,
        updatedAt: 1,
      ),
    );
    final manager = DownloadManager.forTesting(db, root.path, scope: a);
    await manager.loadForTesting();
    expect(manager.getLocalPath('same'), file.path);
    await manager.detach();
    await manager.clearAll();
    expect(manager.getLocalPath('same'), isNull);
    expect(file.existsSync(), isTrue);
    expect(await db.getDownloads(), hasLength(1));
  });
}
