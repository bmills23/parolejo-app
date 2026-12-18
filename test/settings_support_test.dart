import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/settings_screen.dart';

void main() {
  setUp(() {
    // Avoid the cached-rootBundle Future trap across asset-loading tests.
    rootBundle.clear();
  });

  testWidgets('shows the support rows', (tester) async {
    // Tall enough for the whole list, reminder rows included.
    await tester.binding.setSurfaceSize(const Size(800, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: SettingsScreen())),
    );
    await tester.pumpAndSettle();

    expect(find.text('Help & FAQ'), findsOneWidget);
    expect(find.text('Contact support'), findsOneWidget);
    expect(find.text('support@parolejo.app'), findsOneWidget);
    expect(find.text('Report an issue'), findsOneWidget);
    expect(find.text('Parolejo on Mia Vivo'), findsOneWidget);
  });

  testWidgets('hides the Support row when no donation URL is set', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [donationUrlProvider.overrideWithValue('')],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Support Parolejo'), findsNothing);
  });

  testWidgets('shows the Support row when a donation URL is configured', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          donationUrlProvider.overrideWithValue('https://ko-fi.com/parolejo'),
        ],
        child: const MaterialApp(home: SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Support Parolejo'), findsOneWidget);
  });
}
