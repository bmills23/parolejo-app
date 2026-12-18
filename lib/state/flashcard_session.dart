import 'dart:math';
import '../models/flashcard.dart';
import '../logic/flashcard_deck.dart';

/// A card with its resolved (direction-fixed) face.
class SessionCard {
  final Flashcard card;
  final FlashcardFace face;
  const SessionCard(this.card, this.face);
}

/// A flashcard review session: a working queue the user empties by rating
/// each card. "Good" removes the card; "Again" sends it to the back.
/// Changing direction re-faces the remaining cards in place without losing
/// progress or order.
class FlashcardSession {
  final List<SessionCard> _queue = [];
  final int _total;
  final Random _rng;
  CardDirection _direction;
  bool showingFront = true;
  int goodCount = 0;
  int againCount = 0;

  FlashcardSession(
    List<Flashcard> cards,
    CardDirection direction, {
    required int seed,
  }) : _total = cards.length,
       _rng = Random(seed),
       _direction = direction {
    for (final c in cards) {
      _queue.add(SessionCard(c, faceFor(c, direction, rng: _rng)));
    }
  }

  SessionCard? get current => _queue.isEmpty ? null : _queue.first;
  bool get isDone => _queue.isEmpty;
  int get total => _total;
  int get remaining => _queue.length;
  CardDirection get direction => _direction;

  void flip() => showingFront = !showingFront;

  /// Re-resolves the faces of the remaining cards for a new direction. Keeps
  /// the queue order and the good/again counts (no restart).
  void setDirection(CardDirection dir) {
    _direction = dir;
    for (var i = 0; i < _queue.length; i++) {
      final card = _queue[i].card;
      _queue[i] = SessionCard(card, faceFor(card, dir, rng: _rng));
    }
    showingFront = true;
  }

  void rate(CardRating rating) {
    if (_queue.isEmpty) return;
    final card = _queue.removeAt(0);
    if (rating == CardRating.again) {
      againCount++;
      _queue.add(card);
    } else {
      goodCount++;
    }
    showingFront = true;
  }
}
