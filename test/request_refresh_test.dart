import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/core/plugin/janthina_plugin_client.dart';
import 'package:janthina/core/providers/app_providers.dart';
import 'package:janthina/ui/screens/media_requests_screen.dart';

class _Requests extends Fake implements JanthinaPluginClient {
  int reads = 0;

  @override
  Future<List<MediaRequestItem>> getMediaRequests() async {
    reads++;
    return const [];
  }
}

void main() {
  testWidgets('refresh reads my requests without invoking admin sync', (
    tester,
  ) async {
    final client = _Requests();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [janthinaPluginClientProvider.overrideWithValue(client)],
        child: const MaterialApp(home: MediaRequestsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(client.reads, 1);
    expect(find.byTooltip('Sync with Google Sheet'), findsNothing);
    await tester.tap(find.byTooltip('Refresh requests'));
    await tester.pumpAndSettle();
    expect(client.reads, 2);
  });
}
