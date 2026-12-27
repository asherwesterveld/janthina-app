import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:janthina/ui/widgets/liquid_glass.dart';

void main() {
  testWidgets('LiquidGlassSurface renders in dark and light modes', (
    tester,
  ) async {
    for (final brightness in [Brightness.dark, Brightness.light]) {
      for (final variant in LiquidGlassVariant.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: Center(
                child: LiquidGlassSurface(
                  variant: variant,
                  tintColor: Colors.deepPurple,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Glass'),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(find.text('Glass'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('LiquidGlassSurface respects highContrast accessibility', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: Scaffold(
            body: Center(
              child: LiquidGlassSurface(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('High Contrast Glass'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('High Contrast Glass'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LiquidGlassInteractive handles tap cleanly', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: LiquidGlassInteractive(
              onTap: () => tapped = true,
              child: const SizedBox(width: 100, height: 48),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(LiquidGlassInteractive));
    await tester.pumpAndSettle();
    expect(tapped, isTrue);
  });

  testWidgets('LiquidGlassPill, IconButton, and BackButton meet 48dp targets', (
    tester,
  ) async {
    var pillTapped = false;
    var iconTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              LiquidGlassPill(
                label: 'Music',
                selected: true,
                onTap: () => pillTapped = true,
              ),
              LiquidGlassIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Search',
                active: true,
                onPressed: () => iconTapped = true,
              ),
              const LiquidGlassBackButton(enabled: true),
            ],
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(LiquidGlassPill)).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byType(LiquidGlassIconButton).first).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(find.byType(LiquidGlassBackButton)).height, greaterThanOrEqualTo(48));
    await tester.tap(find.byType(LiquidGlassPill));
    await tester.tap(find.byType(LiquidGlassIconButton).first);
    await tester.pumpAndSettle();
    expect(pillTapped, isTrue);
    expect(iconTapped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
