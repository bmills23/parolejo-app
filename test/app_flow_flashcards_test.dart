import 'package:esperanto12/ui/widgets/flip_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('practice flashcards flip and complete the real deck', (
    tester,
  ) async {
    await pumpAppFlow(tester);

    await tapBottomNav(tester, 'Practice');
    expect(find.text('Flashcards'), findsOneWidget);
    expect(find.text('No cards for this deck.'), findsNothing);
    expect(find.byType(FlipCard), findsOneWidget);
    expect(find.text('Tap the card to reveal'), findsOneWidget);

    final total = _visibleDeckTotal(tester);
    expect(total, greaterThan(0));

    // Tap off-centre: the card's centre holds a WordAudioButton that would
    // otherwise absorb the tap instead of flipping the card.
    await tester.tapAt(
      tester.getTopLeft(find.byType(FlipCard)) + const Offset(12, 12),
    );
    await tester.pumpAndSettle();
    expect(find.text('How did you do?'), findsOneWidget);

    for (var i = 0; i < total; i++) {
      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();
    }

    expect(find.textContaining('Reviewed $total cards'), findsOneWidget);
    expect(find.textContaining('Good $total'), findsOneWidget);
  });
}

int _visibleDeckTotal(WidgetTester tester) {
  final progress = tester
      .widget<Text>(find.textContaining('learned').first)
      .data!;
  final match = RegExp(r'^\d+/(\d+) learned').firstMatch(progress);
  return int.parse(match!.group(1)!);
}
