import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/translator_credit.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/about_screen.dart';

void main() {
  // Use a tall viewport so the whole credits ListView builds (ListView still
  // virtualizes off-screen children), letting us assert presence and absence.
  Future<void> pumpAbout(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets('discloses that the bundled ESPDIC is modified (CC BY 3.0)', (
    tester,
  ) async {
    await pumpAbout(tester);

    // The required attribution: ESPDIC modifications must be disclosed in-app.
    expect(find.textContaining('a small number of explicit'), findsOneWidget);
    // The old inaccurate claim must be gone.
    expect(find.textContaining('reproduced as published'), findsNothing);
  });

  testWidgets('does not call the app suitable for all ages', (tester) async {
    // The Play target audience is 13 and over; the credits must not say more.
    await pumpAbout(tester);

    expect(find.textContaining('all ages'), findsNothing);
  });

  testWidgets('discloses how the CC BY narration is changed', (tester) async {
    await pumpAbout(tester);

    expect(find.textContaining('cut into single-word clips'), findsOneWidget);
    expect(find.textContaining('Emilio Cid'), findsWidgets);
    expect(find.textContaining('espeak'), findsNothing);
  });

  testWidgets('discloses the changed exercise answers (CC BY 4.0)', (
    tester,
  ) async {
    await pumpAbout(tester);

    expect(
      find.textContaining('one vulgar exercise answer in lesson 12 replaced'),
      findsOneWidget,
    );
  });

  testWidgets('discloses the other changes to the CC BY material', (
    tester,
  ) async {
    await pumpAbout(tester);

    for (final change in [
      'links fixed and HTML tags replaced with plain text',
      'one place-name meaning (Montokalva) added to the English vocabulary',
      'illustrations converted to WebP',
    ]) {
      expect(find.textContaining(change), findsOneWidget, reason: change);
    }
  });

  testWidgets('states the CC BY-ND lesson texts are not changed', (
    tester,
  ) async {
    await pumpAbout(tester);

    expect(find.textContaining('verbatim'), findsOneWidget);
    expect(find.textContaining('do not change the text'), findsOneWidget);
  });

  testWidgets('credits AI assistance for the reading and appendix extras', (
    tester,
  ) async {
    await pumpAbout(tester);

    // Both pieces were drafted with an AI model; the credit must say so.
    expect(
      find.textContaining('written by Bryan Mills with AI assistance'),
      findsOneWidget,
    );
    expect(
      find.textContaining('written for this app with AI assistance'),
      findsOneWidget,
    );
    expect(
      find.textContaining('comprehension questions in Refresh'),
      findsOneWidget,
    );
  });

  testWidgets('the Translators row opens the names for each language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          translatorsProvider.overrideWith(
            (ref) async => [
              const TranslatorCredit(
                native: 'Hrvatski',
                people: ['Mea Bombardelli', 'Zlatko Tišljar'],
              ),
              const TranslatorCredit(native: 'Euskara', ai: ['OpenAI']),
            ],
          ),
        ],
        child: const MaterialApp(home: AboutScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'https://github.com/Esperanto/kurso-zagreba-metodo/blob/master/AUTHORS.md',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Translators'));
    await tester.pumpAndSettle();

    expect(find.text('Hrvatski'), findsOneWidget);
    expect(find.text('Mea Bombardelli, Zlatko Tišljar'), findsOneWidget);
    expect(find.text('Euskara'), findsOneWidget);
    expect(find.text('AI-translated (OpenAI)'), findsOneWidget);
  });

  test('bundled reading discloses AI assistance in its source note', () {
    final json = File(
      'assets/content/texts/ci-b1-andersen-imperiestro-vestoj.json',
    ).readAsStringSync();
    expect(json, contains('artefarita inteligenteco'));
  });
}
