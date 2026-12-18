import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/logic/search_index.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/shell.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  Future<void> pumpShell(WidgetTester tester, {required bool chosen}) async {
    await tester.binding.setSurfaceSize(const Size(600, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          langChosenProvider.overrideWith((ref) => chosen),
          languagesProvider.overrideWith(
            (ref) async => [
              {'code': 'en', 'native': 'English', 'esperante': 'angla'},
              {'code': 'es', 'native': 'Espanol', 'esperante': 'hispana'},
              {
                'code': 'eu',
                'native': 'Euskara',
                'esperante': 'eŭska',
                'aiTranslated': 'true',
              },
            ],
          ),
          // Isolate the chooser test from the offstage Shell tabs' content
          // loading. These providers transitively watch courseLangProvider, so
          // without the overrides, picking a language refetches them and trips
          // a Riverpod 3.x internal pause-state assert during test teardown.
          // The app's release build (asserts stripped) and the shipping
          // Settings picker do the same cascade without issue.
          lessonTitlesProvider.overrideWith((ref) async => ['Leciono 1']),
          allLessonsProvider.overrideWith((ref) async => <Lesson>[]),
          vocabProvider.overrideWith((ref) async => <String, List<String>>{}),
          searchIndexProvider.overrideWith((ref) async => <SearchEntry>[]),
        ],
        child: const MaterialApp(home: Shell()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('first run shows the language chooser', (tester) async {
    await pumpShell(tester, chosen: false);
    expect(find.text('Choose your language'), findsOneWidget);
    expect(find.text('English'), findsWidgets);
  });

  testWidgets('machine-translated languages say so', (tester) async {
    await pumpShell(tester, chosen: false);
    expect(find.text('eŭska · AI-translated'), findsOneWidget);
    expect(find.text('hispana'), findsOneWidget);
  });

  testWidgets('already chosen: no prompt', (tester) async {
    await pumpShell(tester, chosen: true);
    expect(find.text('Choose your language'), findsNothing);
  });

  testWidgets('picking a language dismisses the chooser', (tester) async {
    await pumpShell(tester, chosen: false);
    await tester.tap(find.text('Espanol'));
    await tester.pumpAndSettle();
    expect(find.text('Choose your language'), findsNothing);
  });
}
