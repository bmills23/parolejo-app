import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/flashcard.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/logic/flashcard_deck.dart';

Lesson _lesson(int i, List<(String, List<String>)> words) => Lesson.fromJson({
  'index': i,
  'titleText': 'L$i',
  'grammar': '',
  'title': [],
  'paragraphs': [
    [
      for (final w in words) {'type': 'word', 'morphemes': w.$2, 'text': w.$1},
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

void main() {
  group('deckFromLessons', () {
    test('uses full inflected forms (tablo), not bare roots (tabl)', () {
      final lessons = [
        _lesson(1, [
          ('tablo', ['tabl', 'o']),
          ('amiko', ['amik', 'o']),
        ]),
      ];
      final vocab = {
        'tabl': ['table'],
        'amik': ['friend'],
      };
      final deck = deckFromLessons(lessons, (k) => vocab[k]);
      final eos = deck.map((c) => c.eo).toList();
      expect(eos, contains('tablo'));
      expect(eos, contains('amiko'));
      expect(eos, isNot(contains('tabl'))); // no bare root
      expect(deck.firstWhere((c) => c.eo == 'tablo').en, ['table']);
    });

    test('dedupes the same form across lessons', () {
      final lessons = [
        _lesson(1, [
          ('amiko', ['amik', 'o']),
        ]),
        _lesson(2, [
          ('amiko', ['amik', 'o']),
        ]),
      ];
      final deck = deckFromLessons(
        lessons,
        (k) => {
          'amik': ['friend'],
        }[k],
      );
      expect(deck.where((c) => c.eo == 'amiko').length, 1);
    });
  });

  group('deckFromVocab', () {
    final vocab = {
      'amik': ['friend'],
      'a': ['Adjective'], // grammatical ending pseudo-entry
      'Anna': ['Anna'], // proper noun
      'kaj': ['and'],
    };
    final pos = {
      'amik': 'radiko',
      'a': 'finajxo',
      'Anna': 'nomo',
      'kaj': 'konjunkcio',
    };

    test('drops non-card POS (endings, proper nouns), keeps real words', () {
      final deck = deckFromVocab(vocab, pos);
      final eos = deck.map((c) => c.eo).toList();
      expect(eos, containsAll(['amik', 'kaj']));
      expect(eos, isNot(contains('a')));
      expect(eos, isNot(contains('Anna')));
    });

    test('respects max', () {
      final deck = deckFromVocab(vocab, pos, max: 1);
      expect(deck.length, 1);
    });
  });

  group('shuffled', () {
    final cards = List.generate(
      20,
      (i) => Flashcard(eo: 'w$i', en: ['t$i'], pos: 'radiko'),
    );
    test('is deterministic for a given seed', () {
      final a = shuffled(cards, seed: 42).map((c) => c.eo).toList();
      final b = shuffled(cards, seed: 42).map((c) => c.eo).toList();
      expect(a, b);
    });
    test('different seeds differ', () {
      final a = shuffled(cards, seed: 1).map((c) => c.eo).toList();
      final b = shuffled(cards, seed: 2).map((c) => c.eo).toList();
      expect(a, isNot(b));
    });
  });

  group('faceFor', () {
    final card = Flashcard(eo: 'amiko', en: ['friend', 'pal'], pos: 'radiko');
    test('eoToEn puts Esperanto on the prompt', () {
      final f = faceFor(card, CardDirection.eoToEn, rng: Random(0));
      expect(f.prompt, 'amiko');
      expect(f.answer, 'friend, pal');
    });
    test('enToEo puts English on the prompt', () {
      final f = faceFor(card, CardDirection.enToEo, rng: Random(0));
      expect(f.prompt, 'friend, pal');
      expect(f.answer, 'amiko');
    });
    test('mixed is deterministic for a fixed rng', () {
      final f1 = faceFor(card, CardDirection.mixed, rng: Random(7));
      final f2 = faceFor(card, CardDirection.mixed, rng: Random(7));
      expect(f1.prompt, f2.prompt);
    });
  });
}
