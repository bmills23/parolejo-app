import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/flashcards_screen.dart';
import 'package:esperanto12/ui/widgets/flip_card.dart';

Lesson _lesson({
  int index = 1,
  String title = 'L1',
  String word = 'amiko',
  List<String> morphemes = const ['amik', 'o'],
}) => Lesson.fromJson({
  'index': index,
  'titleText': title,
  'grammar': '',
  'title': [],
  'paragraphs': [
    [
      {'type': 'word', 'morphemes': morphemes, 'text': word},
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

final _testVocabProvider = StateProvider<Map<String, List<String>>>(
  (ref) => {
    'amik': ['friend'],
  },
);

void main() {
  Widget harness() => ProviderScope(
    overrides: [
      allLessonsProvider.overrideWith(
        (ref) async => [
          _lesson(),
          _lesson(
            index: 2,
            title: 'L2',
            word: 'tablo',
            morphemes: const ['tabl', 'o'],
          ),
        ],
      ),
      vocabProvider.overrideWith(
        (ref) async => {
          'amik': ['friend'],
          'tabl': ['table'],
        },
      ),
    ],
    child: const MaterialApp(home: FlashcardsScreen()),
  );

  testWidgets('renders a card with Again/Good controls', (tester) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    expect(find.byType(FlipCard), findsOneWidget);
    expect(find.text('Again'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
  });

  testWidgets('eo→en direction shows an Esperanto prompt', (tester) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tester.tap(find.text('eo→en'));
    await tester.pumpAndSettle();
    final hasEo =
        find.text('amiko').evaluate().isNotEmpty ||
        find.text('tablo').evaluate().isNotEmpty;
    expect(hasEo, isTrue);
    // never a bare root
    expect(find.text('amik'), findsNothing);
    expect(find.text('tabl'), findsNothing);
  });

  testWidgets('rating Good through the deck reaches the summary', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.text('Good'));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Reviewed'), findsOneWidget);
  });

  testWidgets('rebuilds the session when deck translations change', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allLessonsProvider.overrideWith((ref) async => [_lesson()]),
          vocabProvider.overrideWith(
            (ref) async => ref.watch(_testVocabProvider),
          ),
        ],
        child: const MaterialApp(home: FlashcardsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('en→eo'));
    await tester.pumpAndSettle();
    expect(find.text('friend'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(FlashcardsScreen)),
      listen: false,
    );
    container.read(_testVocabProvider.notifier).state = {
      'amik': ['amigo'],
    };
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('amigo'), findsOneWidget);
    expect(find.text('friend'), findsNothing);
  });
}
