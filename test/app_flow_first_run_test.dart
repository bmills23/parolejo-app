import 'package:esperanto12/data/settings_store.dart';
import 'package:esperanto12/ui/first_run_language_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('first run language choice opens the real course home', (
    tester,
  ) async {
    await pumpAppFlow(tester, langChosen: false);

    expect(find.byType(FirstRunLanguageScreen), findsOneWidget);
    expect(find.text('Choose your language'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'English'), findsOneWidget);

    await tester.tap(find.widgetWithText(ListTile, 'English'));
    await tester.pumpAndSettle();

    expect(find.byType(FirstRunLanguageScreen), findsNothing);
    expect(find.text('Parolejo'), findsOneWidget);
    expect(find.textContaining('Start · 1. Amiko Marko'), findsOneWidget);
    expect(find.text('0/12'), findsOneWidget);

    final settings = SettingsStore();
    expect(await settings.hasCourseLang(), isTrue);
    expect(await settings.courseLang(), 'en');
  });
}
