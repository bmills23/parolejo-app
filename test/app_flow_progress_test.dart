import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('marking lesson done refreshes Home continue progress', (
    tester,
  ) async {
    await pumpAppFlow(tester);

    expect(find.textContaining('Start · 1.'), findsOneWidget);
    expect(find.text('0/12'), findsOneWidget);

    await tester.tap(find.textContaining('Start · 1.').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Mark lesson done'));
    await tester.pumpAndSettle();
    // The first lesson marked done offers refresh reminders once.
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Continue · 2. La amikino de Marko'),
      findsOneWidget,
    );
    expect(find.text('1/12'), findsOneWidget);
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Amiko Marko'),
        matching: find.byIcon(Icons.check_circle),
      ),
      findsOneWidget,
    );
  });
}
