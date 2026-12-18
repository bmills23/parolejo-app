import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/search_index.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/search_screen.dart';

void main() {
  setUp(() {
    rootBundle.clear();
  });

  testWidgets('typing filters search results', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchIndexProvider.overrideWith(
            (ref) async => [
              SearchEntry('amiko', ['friend'], [1]),
              SearchEntry('tablo', ['table'], const <int>[]),
            ],
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
        ],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // empty query in Course scope lists course words.
    expect(find.text('amiko'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'friend');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('amiko'), findsOneWidget);
    expect(find.text('tablo'), findsNothing);
    expect(find.widgetWithText(ActionChip, 'L1'), findsOneWidget);
  });

  testWidgets('dictionary rows render ESPDIC badge and open a sheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchIndexProvider.overrideWith(
            (ref) async => [
              SearchEntry('hundo', ['dog'], const <int>[], source: 'dict'),
            ],
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({
              'v': 1,
              'e': [
                ['hundo', 'dog'],
              ],
            }),
          ),
        ],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dog');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('hundo'), findsOneWidget);
    // The query text field also contains 'dog', so scope to the result tile.
    expect(find.widgetWithText(ListTile, 'dog'), findsOneWidget);
    expect(find.text('ESPDIC'), findsOneWidget);

    await tester.tap(find.text('hundo'));
    await tester.pumpAndSettle();

    expect(find.text('From ESPDIC dictionary · CC BY 3.0'), findsOneWidget);
  });

  testWidgets('direction chips filter which side search can match', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchIndexProvider.overrideWith(
            (ref) async => [
              SearchEntry('hundo', ['dog'], [1]),
              SearchEntry('doge', ['venetian magistrate'], [2]),
            ],
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
        ],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'dog');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('hundo'), findsOneWidget);
    expect(find.text('doge'), findsOneWidget);

    await tester.tap(find.text('English \u2192 EO'));
    await tester.pumpAndSettle();

    expect(find.text('hundo'), findsOneWidget);
    expect(find.text('doge'), findsNothing);
  });
}
