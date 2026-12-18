/// One flashcard: an Esperanto term and its English glosses.
class Flashcard {
  final String eo;
  final List<String> en;
  final String? pos;
  const Flashcard({required this.eo, required this.en, this.pos});
}

enum CardDirection { eoToEn, enToEo, mixed }

enum CardRating { again, good }

/// A resolved front/back for a card in a given direction.
class FlashcardFace {
  final String prompt;
  final String answer;
  const FlashcardFace(this.prompt, this.answer);
}
