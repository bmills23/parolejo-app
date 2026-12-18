import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/search_index.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/search_screen.dart';

const _greek = {'code': 'el', 'native': 'Ελληνικά', 'esperante': 'greka'};

Future<void> _pump(WidgetTester tester, String code) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        courseLangProvider.overrideWith((ref) => code),
        languagesProvider.overrideWith((ref) async => [_greek]),
        // Avoid loading the real 2 MB dictionary (an animating spinner would
        // stop pumpAndSettle from ever settling); labels do not need the index.
        searchIndexProvider.overrideWith((ref) async => <SearchEntry>[]),
        dictionaryProvider.overrideWith(
          (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
        ),
      ],
      child: const MaterialApp(home: SearchScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('direction toggle and hint use the native course language name', (
    tester,
  ) async {
    await _pump(tester, 'el');
    expect(find.text('EO → Ελληνικά'), findsOneWidget);
    expect(find.text('Ελληνικά → EO'), findsOneWidget);
    expect(find.text('Both'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, 'Search Esperanto or Ελληνικά');
  });

  testWidgets('English course shows English labels', (tester) async {
    await _pump(tester, 'en');
    expect(find.text('EO → English'), findsOneWidget);
    expect(find.text('English → EO'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.decoration!.hintText, 'Search Esperanto or English');
  });

  testWidgets('back-again: course-language query returns the Esperanto entry', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseLangProvider.overrideWith((ref) => 'el'),
          languagesProvider.overrideWith((ref) async => [_greek]),
          searchIndexProvider.overrideWith(
            (ref) async => [
              SearchEntry('hundo', const ['σκύλος'], const [1]),
            ],
          ),
        ],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();
    // Lang -> EO
    await tester.tap(find.text('Ελληνικά → EO'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'σκύλος');
    await tester.pumpAndSettle();
    expect(find.text('hundo'), findsOneWidget);
  });

  testWidgets(
    'All scope marks ESPDIC results as English for non-English course',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            courseLangProvider.overrideWith((ref) => 'el'),
            languagesProvider.overrideWith((ref) async => [_greek]),
            searchIndexProvider.overrideWith(
              (ref) async => [
                SearchEntry('hundo', const ['σκύλος'], const [1]),
                SearchEntry(
                  'abcdo',
                  const ['gloss'],
                  const [],
                  source: SearchEntry.dictSource,
                ),
              ],
            ),
          ],
          child: const MaterialApp(home: SearchScreen()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('All'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'abcdo');
      await tester.pumpAndSettle();
      expect(find.byTooltip('English (ESPDIC)'), findsOneWidget);
    },
  );

  testWidgets('ESPDIC sheet marks dictionary source as English', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          courseLangProvider.overrideWith((ref) => 'el'),
          languagesProvider.overrideWith((ref) async => [_greek]),
          searchIndexProvider.overrideWith(
            (ref) async => [
              SearchEntry('hundo', const ['σκύλος'], const [1]),
              SearchEntry(
                'abcdo',
                const ['gloss'],
                const [],
                source: SearchEntry.dictSource,
              ),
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
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'abcdo');
    await tester.pumpAndSettle();
    // 'abcdo' also appears in the search field; tap the result tile specifically.
    await tester.tap(find.widgetWithText(ListTile, 'abcdo'));
    await tester.pumpAndSettle();
    expect(
      find.text('From ESPDIC dictionary (English) · CC BY 3.0'),
      findsOneWidget,
    );
  });
}
