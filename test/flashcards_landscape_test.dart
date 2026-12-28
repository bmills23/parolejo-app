import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/flashcards_screen.dart';
import 'package:esperanto12/ui/widgets/flip_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _lesson = Lesson.fromJson({
  'index': 1,
  'titleText': 'L1',
  'grammar': '',
  'title': [],
  'paragraphs': [
    [
      {
        'type': 'word',
        'morphemes': ['amik', 'o'],
        'text': 'amiko',
      },
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

void main() {
  Future<void> pump(WidgetTester tester, Size size) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allLessonsProvider.overrideWith((ref) async => [_lesson]),
          vocabProvider.overrideWith(
            (ref) async => {
              'amik': ['friend'],
            },
          ),
          wordAudioProvider.overrideWith(
            (ref) async => {'amiko': 'words/x.m4a'},
          ),
        ],
        child: const MaterialApp(home: FlashcardsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('eo→en'));
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(800, 360), Size(844, 390)]) {
    testWidgets('the card is readable and Good is reachable at $size', (
      tester,
    ) async {
      await pump(tester, size);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(FlipCard)).height,
        greaterThanOrEqualTo(160),
      );
      await tester.ensureVisible(find.text('amiko'));
      await tester.pumpAndSettle();
      expect(find.text('amiko').hitTestable(), findsOneWidget);

      await tester.ensureVisible(find.text('Good'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();
      expect(find.text('Reviewed 1 cards'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('portrait keeps its layout and does not scroll', (tester) async {
    await pump(tester, const Size(360, 800));
    expect(tester.takeException(), isNull);
    // Measured before landscape scrolling was added.
    expect(
      tester.getRect(find.byType(FlipCard)),
      const Rect.fromLTRB(16, 204, 344, 700),
    );
    final scrollable = find.byType(Scrollable);
    if (scrollable.evaluate().isNotEmpty) {
      final position = tester.state<ScrollableState>(scrollable.first).position;
      expect(position.maxScrollExtent, 0);
    }
  });
}
