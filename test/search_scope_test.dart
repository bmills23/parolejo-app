import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/logic/search_index.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/search_screen.dart';

void main() {
  setUp(() {
    rootBundle.clear();
  });

  final entries = [
    SearchEntry('tablo', ['table'], [1]),
    SearchEntry('amiko', ['friend'], [1]),
    SearchEntry('zebro', ['zebra'], [], source: SearchEntry.dictSource),
  ];

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [searchIndexProvider.overrideWith((ref) async => entries)],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'defaults to Course scope and lists course vocab on empty query',
    (tester) async {
      await pump(tester);
      expect(find.text('amiko'), findsOneWidget); // alphabetized course list
      expect(find.text('tablo'), findsOneWidget);
      expect(find.text('zebro'), findsNothing); // dict entry hidden in Course
    },
  );

  testWidgets('All scope with empty query shows the hint, not a list', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Type to search'), findsOneWidget);
    expect(find.text('amiko'), findsNothing);
  });

  testWidgets('zero course hits offers one-tap switch to ESPDIC', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'zebro');
    await tester.pump(const Duration(milliseconds: 300)); // past debounce
    await tester.pumpAndSettle();
    expect(find.textContaining('Search all of ESPDIC'), findsOneWidget);
    await tester.tap(find.textContaining('Search all of ESPDIC'));
    await tester.pumpAndSettle();
    // find.text would also match the query inside the TextField, so
    // assert on the result tile specifically.
    expect(find.widgetWithText(ListTile, 'zebro'), findsOneWidget);
    expect(find.text('ESPDIC'), findsOneWidget);
  });
}
