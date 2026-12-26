import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/audio/app_audio_handler.dart';
import 'package:janthina/core/downloads/download_manager.dart';
import 'package:janthina/core/models/app_settings.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/services/offline_mutation_service.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/l10n/l10n.dart';
import 'package:janthina/ui/widgets/artwork_image.dart';
import 'package:janthina/ui/widgets/detail_shared_widgets.dart';
import 'package:janthina/ui/widgets/external_links.dart';
import 'package:janthina/ui/widgets/simple_input_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _track = AudioTrack(
  id: 'tr-1',
  title: 'Morning Echoes',
  artist: 'Solstice',
  kind: MediaKind.music,
);

class _MockDownloadManager extends Fake implements DownloadManager {
  @override
  final ValueNotifier<DownloadsState> stateNotifier = ValueNotifier(
    const DownloadsState(),
  );

  @override
  final ValueNotifier<Map<String, double>> progressNotifier = ValueNotifier(
    const {},
  );

  final List<String> cancelledIds = [];
  final List<String> startedIds = [];

  @override
  Future<void> cancelDownload(String trackId) async {
    cancelledIds.add(trackId);
    final next = Map<String, double>.from(progressNotifier.value)
      ..remove(trackId);
    progressNotifier.value = next;
  }

  @override
  Future<String?> downloadTrack(
    AudioTrack track, {
    bool isSmart = false,
    int maxCapMb = 2048,
  }) async {
    startedIds.add(track.id);
    return null;
  }
}

class _FakeMediaRequestsNotifier extends MediaRequestsNotifier {
  _FakeMediaRequestsNotifier(this._initial);

  final List<MediaRequestItem> _initial;
  String? lastSubmittedNotes;
  int toggleCalls = 0;

  @override
  List<MediaRequestItem> build() => _initial;

  void setItems(List<MediaRequestItem> next) => state = next;

  @override
  Future<bool> toggleRequest({
    required String title,
    String artist = '',
    String? album,
    String kind = 'music',
    String? externalId,
    String? sourceUrl,
    String? notes,
  }) async {
    toggleCalls++;
    lastSubmittedNotes = notes;
    return true;
  }
}

class _FakePlaybackNotifier extends PlaybackNotifier {
  @override
  PlaybackSnapshot build() => const PlaybackSnapshot();
}

class _FakeOfflineMutationService extends Fake
    implements OfflineMutationService {
  String? createdPlaylistName;
  List<String>? createdItemIds;

  @override
  Future<bool> createPlaylist({
    required String name,
    List<String> itemIds = const [],
  }) async {
    createdPlaylistName = name;
    createdItemIds = itemIds;
    return true;
  }
}

Widget _wrapApp(
  Widget child, {
  required AppStorage storage,
  _MockDownloadManager? downloadManager,
  List<MediaRequestItem> requests = const [],
  OfflineMutationService? mutations,
}) {
  final dlMgr = downloadManager ?? _MockDownloadManager();
  return ProviderScope(
    overrides: [
      appStorageProvider.overrideWithValue(storage),
      downloadManagerProvider.overrideWithValue(dlMgr),
      mediaRequestsProvider.overrideWith(
        () => _FakeMediaRequestsNotifier(requests),
      ),
      playlistsProvider.overrideWith((_) => Stream.value(const [])),
      playbackProvider.overrideWith(_FakePlaybackNotifier.new),
      if (mutations != null)
        offlineMutationServiceProvider.overrideWithValue(mutations),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  late AppStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    storage = AppStorage(await SharedPreferences.getInstance());
    await storage.saveSettings(const AppSettings());
  });

  testWidgets(
    'DownloadActionButton renders idle, progress/cancel, smart, and manual states',
    (tester) async {
      final dlMgr = _MockDownloadManager();
      await tester.pumpWidget(
        _wrapApp(
          const Center(child: DownloadActionButton(track: _track)),
          storage: storage,
          downloadManager: dlMgr,
        ),
      );

      expect(find.byIcon(Icons.download_for_offline_outlined), findsOneWidget);

      // Transition to active download progress and tap to cancel.
      dlMgr.progressNotifier.value = {_track.id: 0.45};
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      await tester.tap(find.byType(IconButton));
      await tester.pump();
      expect(dlMgr.cancelledIds, [_track.id]);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Transition to smart downloaded.
      dlMgr.stateNotifier.value = DownloadsState(
        items: {
          _track.id: DownloadedItem(
            trackId: _track.id,
            title: _track.title,
            artist: _track.artist,
            localPath: '/tmp/a.mp3',
            relativePath: 'a.mp3',
            sizeBytes: 1024,
            kind: MediaKind.music,
            downloadedAt: DateTime(2026),
            isSmart: true,
          ),
        },
      );
      await tester.pump();
      expect(find.byIcon(Icons.offline_bolt_rounded), findsOneWidget);

      // Transition to manual downloaded.
      dlMgr.stateNotifier.value = DownloadsState(
        items: {
          _track.id: DownloadedItem(
            trackId: _track.id,
            title: _track.title,
            artist: _track.artist,
            localPath: '/tmp/a.mp3',
            relativePath: 'a.mp3',
            sizeBytes: 1024,
            kind: MediaKind.music,
            downloadedAt: DateTime(2026),
          ),
        },
      );
      await tester.pump();
      expect(find.byIcon(Icons.download_done_rounded), findsOneWidget);
    },
  );

  testWidgets(
    'QueueSwipeDismissible respects edge-back margin and invokes swipe callbacks',
    (tester) async {
      tester.view.physicalSize = const Size(400, 300);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var playNextCount = 0;
      var queueCount = 0;

      await tester.pumpWidget(
        _wrapApp(
          QueueSwipeDismissible(
            key: const ValueKey('swipe_row'),
            onPlayNext: () async => playNextCount++,
            onAddToQueue: () async => queueCount++,
            child: const SizedBox(
              width: 400,
              height: 72,
              child: Center(child: Text('Swipeable Track')),
            ),
          ),
          storage: storage,
        ),
      );

      // Drag starting in the 36px left edge-back zone should be ignored.
      await tester.dragFrom(const Offset(10, 36), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(playNextCount, 0);

      // Drag starting from the center rightwards triggers Play Next.
      await tester.dragFrom(const Offset(120, 36), const Offset(280, 0));
      await tester.pumpAndSettle();
      expect(playNextCount, 1);

      // Drag starting from the center leftwards triggers Add to Queue.
      await tester.dragFrom(const Offset(280, 36), const Offset(-280, 0));
      await tester.pumpAndSettle();
      expect(queueCount, 1);
    },
  );

  testWidgets('MediaRequestButton toggles between Request and Requested UI', (
    tester,
  ) async {
    late WidgetRef capturedRef;
    await tester.pumpWidget(
      _wrapApp(
        Consumer(
          builder: (_, ref, _) {
            capturedRef = ref;
            return const MediaRequestButton(
              title: 'Discovery Album',
              artist: 'Solstice',
              externalId: 'alb-1',
            );
          },
        ),
        storage: storage,
      ),
    );
    expect(find.text('Request'), findsOneWidget);
    expect(find.byIcon(Icons.add_circle_outline_rounded), findsOneWidget);

    final notifier = capturedRef.read(
      mediaRequestsProvider.notifier,
    ) as _FakeMediaRequestsNotifier;
    notifier.setItems(const [
      MediaRequestItem(
        id: 'req-1',
        title: 'Discovery Album',
        artist: 'Solstice',
        kind: 'album',
        externalId: 'alb-1',
        status: 'pending',
        createdAt: 1000,
      ),
    ]);
    await tester.pump();
    expect(find.text('Requested'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets(
    'SimpleInputDialog prefills initialText, submits trimmed value, and disposes cleanly',
    (tester) async {
      String? result;
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<String>(
                  context: context,
                  builder: (_) => const SimpleInputDialog(
                    title: 'New playlist',
                    hintText: 'Playlist name',
                    labelText: 'Playlist name',
                    actionLabel: 'Create',
                    initialText: '  Initial Mix  ',
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
          storage: storage,
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('  Initial Mix  '), findsOneWidget);

      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(result, 'Initial Mix');
    },
  );

  testWidgets(
    'external_links showAddToPlaylistSheet New playlist dialog submits via SimpleInputDialog cleanly',
    (tester) async {
      final mutations = _FakeOfflineMutationService();
      await tester.pumpWidget(
        _wrapApp(
          Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => showAddToPlaylistSheet(context, ref, _track),
              child: const Text('Add'),
            ),
          ),
          storage: storage,
          mutations: mutations,
        ),
      );

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('New playlist'));
      await tester.pumpAndSettle();
      expect(find.byType(SimpleInputDialog), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Evening Mix');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      expect(mutations.createdPlaylistName, 'Evening Mix');
      expect(mutations.createdItemIds, [_track.id]);
    },
  );

  testWidgets('ArtworkImage supports optional rectangular height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapApp(
        const ArtworkImage(url: null, size: 100, height: 150),
        storage: storage,
      ),
    );
    final box = tester.getSize(find.byType(ArtworkImage));
    expect(box, const Size(100, 150));
  });

  testWidgets(
    'toggleMediaRequest notes dialog disposes controller only after pop transition with active composing range',
    (tester) async {
      late WidgetRef capturedRef;
      await tester.pumpWidget(
        _wrapApp(
          Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return TextButton(
                onPressed: () => toggleMediaRequest(
                  context,
                  ref,
                  title: 'Discovery Album',
                  artist: 'Solstice',
                  externalId: 'alb-1',
                ),
                child: const Text('Request Item'),
              );
            },
          ),
          storage: storage,
        ),
      );

      final notifier = capturedRef.read(
        mediaRequestsProvider.notifier,
      ) as _FakeMediaRequestsNotifier;

      // 1. Cancel with active IME composing range during pop animation.
      await tester.tap(find.text('Request Item'));
      await tester.pumpAndSettle();
      expect(find.byType(SimpleInputDialog), findsOneWidget);

      final cancelField = tester.widget<TextField>(find.byType(TextField));
      cancelField.controller!.value = const TextEditingValue(
        text: 'Draft note',
        selection: TextSelection.collapsed(offset: 10),
        composing: TextRange(start: 6, end: 10),
      );
      await tester.pump();

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(notifier.toggleCalls, 0);

      // 2. Submit with active IME composing range during pop animation.
      await tester.tap(find.text('Request Item'));
      await tester.pumpAndSettle();

      final submitField = tester.widget<TextField>(find.byType(TextField));
      submitField.controller!.value = const TextEditingValue(
        text: 'Vinyl edition',
        selection: TextSelection.collapsed(offset: 13),
        composing: TextRange(start: 6, end: 13),
      );
      await tester.pump();

      await tester.tap(find.text('Request'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(notifier.toggleCalls, 1);
      expect(notifier.lastSubmittedNotes, 'Vinyl edition');
    },
  );
}
