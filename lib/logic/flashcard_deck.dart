import 'dart:math';
import '../models/flashcard.dart';
import '../models/lesson.dart';
import 'word_extraction.dart';

/// POS categories that should NOT become flashcards (mirrors the source's
/// generi.py exclusions): grammatical endings, abbreviations, interjections,
/// and proper nouns.
const nonCardPos = {'finajxo', 'mallongigo', 'interjekcio', 'nomo'};

/// A deck of every translated word that appears in a lesson's text.
List<Flashcard> deckFromLesson(Lesson lesson, VocabLookup lookup) =>
    lessonGlossary(
      lesson,
      lookup,
    ).map((e) => Flashcard(eo: e.text, en: e.translation)).toList();

/// A deck of the full, valid word forms used across all lessons (deduped,
/// sorted). Uses the inflected forms from the texts (e.g. "tablo"), NOT the
/// bare dictionary roots (e.g. "tabl"), which aren't standalone words.
List<Flashcard> deckFromLessons(List<Lesson> lessons, VocabLookup lookup) {
  final seen = <String>{};
  final cards = <Flashcard>[];
  for (final lesson in lessons) {
    for (final e in lessonGlossary(lesson, lookup)) {
      if (seen.add(e.text.toLowerCase())) {
        cards.add(Flashcard(eo: e.text, en: e.translation));
      }
    }
  }
  cards.sort((a, b) => a.eo.toLowerCase().compareTo(b.eo.toLowerCase()));
  return cards;
}

/// A deck from the full dictionary, excluding non-card POS categories.
List<Flashcard> deckFromVocab(
  Map<String, List<String>> vocab,
  Map<String, String> pos, {
  int? max,
}) {
  final keys =
      vocab.keys.where((k) => !nonCardPos.contains(pos[k] ?? '')).toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  final limited = (max != null && max < keys.length)
      ? keys.sublist(0, max)
      : keys;
  return [
    for (final k in limited) Flashcard(eo: k, en: vocab[k]!, pos: pos[k]),
  ];
}

/// Deterministic shuffle for a given seed (stable tests + reproducible sessions).
List<Flashcard> shuffled(List<Flashcard> cards, {required int seed}) {
  final copy = List<Flashcard>.of(cards);
  copy.shuffle(Random(seed));
  return copy;
}

/// Resolves the prompt/answer for a card given a direction. For [CardDirection.mixed]
/// the side is chosen by [rng].
FlashcardFace faceFor(
  Flashcard card,
  CardDirection dir, {
  required Random rng,
}) {
  final en = card.en.join(', ');
  final eoFirst = switch (dir) {
    CardDirection.eoToEn => true,
    CardDirection.enToEo => false,
    CardDirection.mixed => rng.nextBool(),
  };
  return eoFirst ? FlashcardFace(card.eo, en) : FlashcardFace(en, card.eo);
}
