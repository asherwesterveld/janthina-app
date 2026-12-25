import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/core/storage/app_database.dart';
import 'package:janthina/core/storage/app_storage.dart';
import 'package:janthina/core/storage/library_db.dart';
import 'package:janthina/ui/screens/debug/mix_inspector_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

const session = JellyfinSession(
  serverUrl: 'https://example.test',
  userId: 'u',
  username: 'u',
  accessToken: 'token',
  deviceId: 'd',
);

class Auth extends AuthNotifier {
  @override
  JellyfinSession? build() => session;
}

void main() {
  testWidgets(
    'inspector shows actual scores and marks absent values unavailable',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = AppStorage(await SharedPreferences.getInstance());
      final db = LibraryDb.forTesting(AppDatabase(NativeDatabase.memory()));
      addTearDown(db.close);
      var wrongGeneration = false;
      final dio = Dio()
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (o, h) {
              h.resolve(
                Response(
                  requestOptions: o,
                  data: {
                    'MixId': 'chill',
                    'GeneratedAtMs': wrongGeneration ? 11 : 10,
                    'Items': [
                      {'Id': 'track', 'Title': 'Song'},
                    ],
                    'Debug': {
                      'Recipe': 'Deep Cuts',
                      'Lane': 'kids',
                      'FetchedCount': 12,
                      'IncludedTracks': [
                        {
                          'ItemId': 'track',
                          'Title': 'Song',
                          'Artist': 'Artist',
                          'Score': 0.74,
                          'Affinity': 0.31,
                          'Slice': 'Discovery',
                        },
                      ],
                    },
                  },
                ),
              );
            },
          ),
        );
      final client = JanthinaPluginClient(
        jellyfin: JellyfinClient(dio: dio)..setSession(session),
        db: db,
        storage: storage,
      );
      const selection = SmartMixResult(
        name: 'Chill',
        mixType: 'chill',
        source: 'fixture',
        generatedAtMs: 10,
        tracks: [
          AudioTrack(
            id: 'track',
            title: 'Song',
            artist: 'Artist',
            kind: MediaKind.music,
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(Auth.new),
            appStorageProvider.overrideWithValue(storage),
            janthinaPluginClientProvider.overrideWithValue(client),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showMixInspectorSheet(
                    context,
                    route: (id: 'chill', recommendation: true),
                    mixTitle: 'Chill',
                    selection: selection,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Deep Cuts'), findsOneWidget);
      expect(find.text('KIDS'), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Unavailable'), findsWidgets);
      await tester.tap(find.text('Included'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0.31'), findsOneWidget);
      expect(find.textContaining('Discovery'), findsOneWidget);
      expect(find.text('0.74'), findsOneWidget);
      expect(find.textContaining('0.00'), findsNothing);
      Navigator.of(tester.element(find.text('Why "Chill"?'))).pop();
      await tester.pumpAndSettle();
      wrongGeneration = true;
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text('No report is available for this exact mix selection.'),
        findsOneWidget,
      );
    },
  );
}
