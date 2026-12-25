import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/ui/screens/details/playlist_detail_screen.dart';
import 'package:janthina/ui/widgets/media_track_tile.dart';

class _Playback extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _Downloads extends DownloadsNotifier {
  @override
  DownloadsState build() => const DownloadsState();
}

class _Progress extends DownloadProgressNotifier {
  @override
  Map<String, double> build() => {};
}

class _Fixture extends JellyfinClient {
  _Fixture(this.rights) {
    setSession(
      const JellyfinSession(
        serverUrl: 'https://example.invalid',
        userId: 'me',
        username: 'me',
        accessToken: 'fixture',
        deviceId: 'test',
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (options.uri.path == '/Playlists/list/Users') {
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: 200,
                data: const [],
              ),
            );
            return;
          }
          expect(options.uri.path, '/Playlists/list/Users/me');
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: rights,
            ),
          );
        },
      ),
    );
  }

  final Map<String, dynamic> rights;
  final writes = <String>[];
  final rejected = <String>{};

  @override
  Future<
    List<
      ({
        AudioTrack track,
        String entryId,
        DateTime? dateAdded,
        DateTime? releaseDate,
      })
    >
  >
  getPlaylistEntries(String playlistId) async => [
    for (final id in ['first', 'second', 'third'])
      (
        track: AudioTrack(
          id: 'same-song',
          title: id,
          artist: 'Artist',
          kind: MediaKind.music,
        ),
        entryId: id,
        dateAdded: null,
        releaseDate: null,
      ),
  ];

  @override
  Future<void> removeItemsFromPlaylist(
    String playlistId,
    List<String> entryIds,
  ) async {
    writes.addAll(entryIds);
    if (entryIds.any(rejected.contains)) throw StateError('denied');
  }
}

Future<_Fixture> _open(
  WidgetTester tester, {
  Map<String, dynamic> rights = const {'UserId': 'me', 'CanEdit': true},
  VoidCallback? onRefresh,
}) async {
  final client = _Fixture(rights);
  await tester.binding.setSurfaceSize(const Size(800, 1100));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        jellyfinClientProvider.overrideWithValue(client),
        playlistsProvider.overrideWith((ref) {
          onRefresh?.call();
          return Stream.value(const <PlaylistItem>[]);
        }),
        playbackProvider.overrideWith(_Playback.new),
        downloadsProvider.overrideWith(_Downloads.new),
        downloadProgressProvider.overrideWith(_Progress.new),
      ],
      child: MaterialApp(
        home: Consumer(
          builder: (context, ref, _) {
            ref.watch(playlistsProvider);
            return Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const PlaylistDetailScreen(
                      playlist: PlaylistItem(id: 'list', name: 'Fixture'),
                    ),
                  ),
                ),
                child: const Text('Open playlist'),
              ),
            );
          },
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open playlist'));
  await tester.pumpAndSettle();
  return client;
}

Future<void> swipe(WidgetTester tester, String name) async {
  await tester.drag(find.text(name), const Offset(-600, 0));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pump();
}

void main() {
  testWidgets(
    'rejected write after pop reports failure without a second undo',
    (tester) async {
      final client = await _open(tester, rights: {'OwnerUserId': 'me'});
      client.rejected.add('first');
      await swipe(tester, 'first');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(client.writes, ['first']);
      expect(find.textContaining('Could not remove'), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
    },
  );

  testWidgets('pop refreshes the playlist list after the write', (
    tester,
  ) async {
    var loads = 0;
    final client = await _open(tester, onRefresh: () => loads++);
    expect(find.byTooltip('Delete playlist'), findsOneWidget);
    await swipe(tester, 'second');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(client.writes, ['second']);
    expect(loads, 2);
  });

  testWidgets('leaving flushes only pending entries once', (tester) async {
    final client = await _open(tester);
    await swipe(tester, 'first');
    await swipe(tester, 'second');
    await tester.tap(find.text('UNDO').first);
    await tester.pumpWidget(const SizedBox());
    expect(client.writes, ['second']);
    await tester.pump(const Duration(seconds: 10));
    expect(client.writes, ['second']);
  });

  testWidgets('menu removal survives sort and rejection restores its row', (
    tester,
  ) async {
    final client = await _open(
      tester,
      rights: {'UserId': 'me', 'CanEdit': true},
    );
    client.rejected.add('first');
    final remove = tester
        .widget<MediaTrackTile>(find.byType(MediaTrackTile).first)
        .onRemoveFromPlaylist!;
    remove();
    remove();
    await tester.pump();
    expect(find.text('UNDO'), findsOneWidget);
    await tester.tap(find.byTooltip('Sort playlist'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Date added'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(client.writes, isEmpty);
    expect(find.text('UNDO'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(client.writes, ['first']);
    expect(find.textContaining('Could not remove'), findsOneWidget);
    expect(find.text('UNDO'), findsNothing);
    expect(
      tester.getTopLeft(find.text('first')).dy,
      greaterThan(tester.getTopLeft(find.text('second')).dy),
    );
  });

  testWidgets('read-only playlist has no removal actions', (tester) async {
    final client = await _open(
      tester,
      rights: {'UserId': 'me', 'CanEdit': false},
    );
    expect(
      tester
          .widget<MediaTrackTile>(find.byType(MediaTrackTile).first)
          .onRemoveFromPlaylist,
      isNull,
    );
    expect(find.byTooltip('Delete playlist'), findsNothing);
    await swipe(tester, 'first');
    expect(find.text('UNDO'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(client.writes, isEmpty);
  });

  testWidgets('logout cancels pending removal', (tester) async {
    final client = await _open(tester);
    await swipe(tester, 'first');
    client.setSession(null);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(const SizedBox());
    expect(client.writes, isEmpty);
  });

  testWidgets('rapid removals of duplicate songs: undo only the second', (
    tester,
  ) async {
    final client = await _open(tester);
    await swipe(tester, 'first');
    await swipe(tester, 'second');
    expect(find.text('UNDO'), findsNWidgets(2));
    await tester.tap(find.text('UNDO').last);
    await tester.pump();
    expect(client.writes, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump();
    expect(client.writes, ['first']);
    expect(find.text('second'), findsOneWidget);
    expect(find.text('UNDO'), findsNothing);
    expect(find.byType(SnackBarAction), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(client.writes, ['first']);
  });
}
