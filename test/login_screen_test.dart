import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/api/jellyfin_client.dart';
import 'package:janthina/core/api/jellyfin_discovery.dart';
import 'package:janthina/core/models/media_models.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/l10n/app_localizations.dart';
import 'package:janthina/ui/screens/login_screen.dart';
import 'package:janthina/ui/screens/logs_screen.dart';

class _FakeJellyfinClient extends JellyfinClient {
  String? lastResolvedInput;

  @override
  Future<({String serverUrl, String serverName})> resolveServer(
    String input,
  ) async {
    lastResolvedInput = input;
    return (serverUrl: input, serverName: 'Homelab Jellyfin');
  }

  @override
  Future<List<PublicUser>> getPublicUsers(String serverUrl) async => const [];

  @override
  Future<bool> isQuickConnectEnabled(String serverUrl) async => false;
}

Widget _wrap(Widget child, {JellyfinClient? client}) {
  return ProviderScope(
    overrides: [
      if (client != null) jellyfinClientProvider.overrideWithValue(client),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: child,
    ),
  );
}

void main() {
  testWidgets('shows full text logo and exact tagline without snail gif', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const LoginScreen(autoDiscover: false)));
    await tester.pumpAndSettle();

    expect(
      find.text('Music, audiobook & podcasts player for Jellyfin'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('janthina_full_logo_'),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('janthina_snail'),
      ),
      findsNothing,
    );
  });

  testWidgets('discreet logs button opens LogsScreen', (tester) async {
    await tester.pumpWidget(_wrap(const LoginScreen(autoDiscover: false)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.receipt_long_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(LogsScreen), findsOneWidget);
  });

  testWidgets('tapping a discovered LAN server connects to it', (tester) async {
    final fakeClient = _FakeJellyfinClient();
    await tester.pumpWidget(
      _wrap(
        LoginScreen(
          discoverServers: () async => const [
            DiscoveredJellyfinServer(
              id: 'srv-1',
              name: 'Homelab',
              address: 'http://192.168.1.42:8096',
            ),
          ],
        ),
        client: fakeClient,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Homelab'), findsOneWidget);
    await tester.tap(find.text('Homelab'));
    await tester.pumpAndSettle();

    expect(fakeClient.lastResolvedInput, 'http://192.168.1.42:8096');
    expect(find.text('Homelab Jellyfin'), findsOneWidget);
  });
}
