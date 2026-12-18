import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/flashcard.dart';
import 'package:esperanto12/state/flashcard_session.dart';

List<Flashcard> _cards(int n) =>
    List.generate(n, (i) => Flashcard(eo: 'w$i', en: ['t$i'], pos: 'radiko'));

void main() {
  test('flip toggles the face', () {
    final s = FlashcardSession(_cards(2), CardDirection.eoToEn, seed: 0);
    expect(s.showingFront, isTrue);
    s.flip();
    expect(s.showingFront, isFalse);
  });

  test('rate(good) advances and counts; deck completes', () {
    final s = FlashcardSession(_cards(2), CardDirection.eoToEn, seed: 0);
    expect(s.isDone, isFalse);
    s.rate(CardRating.good);
    s.rate(CardRating.good);
    expect(s.goodCount, 2);
    expect(s.isDone, isTrue);
  });

  test('rate(again) requeues the card to the end and counts', () {
    final s = FlashcardSession(_cards(2), CardDirection.eoToEn, seed: 0);
    final first = s.current!.face.prompt;
    s.rate(CardRating.again); // first card goes to back
    expect(s.againCount, 1);
    expect(s.isDone, isFalse);
    // now the other card is current
    expect(s.current!.face.prompt, isNot(first));
    s.rate(CardRating.good);
    // requeued card returns
    expect(s.current!.face.prompt, first);
    s.rate(CardRating.good);
    expect(s.isDone, isTrue);
  });

  test('setDirection keeps progress + remaining and re-faces cards', () {
    final s = FlashcardSession(_cards(3), CardDirection.eoToEn, seed: 0);
    expect(s.current!.face.prompt, 'w0'); // eo on front
    s.rate(CardRating.good);
    expect(s.goodCount, 1);
    expect(s.remaining, 2);
    s.setDirection(CardDirection.enToEo);
    expect(s.goodCount, 1); // progress preserved
    expect(s.remaining, 2); // queue preserved
    expect(s.direction, CardDirection.enToEo);
    expect(s.current!.face.prompt, 't1'); // now English on front, same card
  });

  test('flip resets to front on advance', () {
    final s = FlashcardSession(_cards(1), CardDirection.eoToEn, seed: 0);
    s.flip();
    expect(s.showingFront, isFalse);
    s.rate(CardRating.good);
    // after completing the only card, showingFront resets
    expect(s.showingFront, isTrue);
  });
}
