import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/ui/shell.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // rootBundle caches asset Futures per key; a Future created in an earlier
    // test's FakeAsync zone never delivers to a later test, so the home tab
    // would spin forever on the second pump. Clear between tests.
    rootBundle.clear();
  });

  Future<void> pumpShell(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: Shell())),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the four destinations', (tester) async {
    await pumpShell(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Courses'), findsOneWidget);
    expect(find.text('Practice'), findsOneWidget);
    expect(find.text('Dictionary'), findsOneWidget);
    expect(find.text('Reference'), findsOneWidget);
  });

  testWidgets('starts on Course and switches tabs', (tester) async {
    await pumpShell(tester);
    expect(find.text('Parolejo'), findsOneWidget); // Course app bar
    await tester.tap(find.text('Reference'));
    await tester.pumpAndSettle();
    expect(find.text('Appendices'), findsOneWidget); // Reference row
  });
}
