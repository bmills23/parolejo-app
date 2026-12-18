import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/word.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/widgets/clickable_word.dart';

void main() {
  Finder _highlightAncestor(Finder wordText, Color color) {
    return find.ancestor(
      of: wordText,
      matching: find.byWidgetPredicate((widget) {
        if (widget is! DecoratedBox) return false;
        final decoration = widget.decoration;
        return decoration is BoxDecoration &&
            decoration.color == color &&
            decoration.borderRadius == BorderRadius.circular(4);
      }),
    );
  }

  Widget harness({
    required WordToken word,
    required List<String>? Function(String key) lookup,
    VoidCallback? onSpeak,
    List<Override>? overrides,
  }) {
    return ProviderScope(
      overrides:
          overrides ??
          [
            dictionaryProvider.overrideWith(
              (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
            ),
          ],
      child: MaterialApp(
        home: Scaffold(
          body: ClickableWord(word: word, lookup: lookup, onSpeak: onSpeak),
        ),
      ),
    );
  }

  testWidgets('tapping a word shows its translation', (tester) async {
    const word = WordToken(
      isPunct: false,
      text: 'amiko',
      morphemes: ['amik', 'o'],
    );
    await tester.pumpWidget(
      harness(word: word, lookup: (key) => key == 'amiko' ? ['friend'] : null),
    );
    await tester.tap(find.text('amiko'));
    await tester.pumpAndSettle();
    expect(find.text('friend'), findsOneWidget);
  });

  testWidgets(
    'ESPDIC fallback shows even when a grammatical-ending morpheme is in vocab',
    (tester) async {
      // A B1 reading word: not a course word, but its "o" ending IS a vocab
      // entry (finajxo). The dictionary fallback must still fire.
      const word = WordToken(
        isPunct: false,
        text: 'imperiestro',
        morphemes: ['imperiestr', 'o'],
      );
      await tester.pumpWidget(
        harness(
          word: word,
          lookup: (key) => key == 'o' ? ['noun ending'] : null,
          overrides: [
            dictionaryProvider.overrideWith(
              (ref) async => Dictionary.fromJson({
                'v': 1,
                'e': [
                  ['imperiestro', 'emperor'],
                ],
              }),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('imperiestro'));
      await tester.pumpAndSettle();
      expect(find.text('emperor'), findsOneWidget);
      expect(find.text('From ESPDIC dictionary'), findsOneWidget);
    },
  );

  testWidgets('word is highlighted while translation sheet is open', (
    tester,
  ) async {
    const word = WordToken(
      isPunct: false,
      text: 'amiko',
      morphemes: ['amik', 'o'],
    );
    await tester.pumpWidget(
      harness(word: word, lookup: (key) => key == 'amiko' ? ['friend'] : null),
    );

    await tester.tap(find.text('amiko'));
    await tester.pumpAndSettle();

    final wordText = find.descendant(
      of: find.byType(ClickableWord),
      matching: find.text('amiko'),
    );
    final color = Theme.of(
      tester.element(wordText),
    ).colorScheme.primaryContainer;
    expect(_highlightAncestor(wordText, color), findsOneWidget);

    Navigator.of(tester.element(find.text('friend'))).pop();
    await tester.pumpAndSettle();

    expect(_highlightAncestor(wordText, color), findsNothing);
  });

  testWidgets('punctuation is not tappable text-only', (tester) async {
    const word = WordToken(isPunct: true, text: '.', morphemes: []);
    await tester.pumpWidget(harness(word: word, lookup: (_) => null));
    expect(find.text('.'), findsOneWidget);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('speaker button in the sheet calls onSpeak when audio exists', (
    tester,
  ) async {
    var spoke = false;
    const word = WordToken(
      isPunct: false,
      text: 'amiko',
      morphemes: ['amik', 'o'],
    );
    await tester.pumpWidget(
      harness(word: word, lookup: (_) => null, onSpeak: () => spoke = true),
    );
    await tester.tap(find.text('amiko'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.volume_up));
    await tester.pump();
    expect(spoke, isTrue);
  });

  testWidgets('no speaker button when onSpeak is null', (tester) async {
    const word = WordToken(
      isPunct: false,
      text: 'amiko',
      morphemes: ['amik', 'o'],
    );
    await tester.pumpWidget(harness(word: word, lookup: (_) => null));
    await tester.tap(find.text('amiko'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.volume_up), findsNothing);
  });

  testWidgets('fallback sheet shows ESPDIC dictionary gloss', (tester) async {
    const word = WordToken(
      isPunct: false,
      text: 'hundoj',
      morphemes: ['hundoj'],
    );
    await tester.pumpWidget(
      harness(
        word: word,
        lookup: (_) => null,
        overrides: [
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({
              'v': 1,
              'e': [
                ['hundo', 'dog'],
              ],
            }),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('hundoj'));
    await tester.pumpAndSettle();

    expect(find.text('hundo'), findsOneWidget);
    expect(find.text('dog'), findsOneWidget);
    expect(find.text('From ESPDIC dictionary'), findsOneWidget);
  });
}
