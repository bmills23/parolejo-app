import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/word.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/logic/word_extraction.dart';

WordToken _w(String text, List<String> morphemes) =>
    WordToken(isPunct: false, text: text, morphemes: morphemes);

void main() {
  group('translateWord', () {
    final lookup = (String k) => {
      'amiko': ['friend'],
      'amik': ['friend (stem)'],
      'lern': ['to learn'],
    }[k];

    test('prefers the whole-word form', () {
      expect(translateWord(_w('amiko', ['amik', 'o']), lookup), ['friend']);
    });
    test('falls back to a shorter morpheme-prefix stem', () {
      expect(translateWord(_w('lernanto', ['lern', 'ant', 'o']), lookup), [
        'to learn',
      ]);
    });
    test('returns null when nothing matches', () {
      expect(translateWord(_w('xyz', ['xyz']), lookup), isNull);
    });
  });

  group('lessonGlossary', () {
    test('unique full-word forms, sorted, punct skipped, only translated', () {
      final lesson = Lesson.fromJson({
        'index': 1,
        'titleText': 'T',
        'grammar': '',
        'title': [],
        'paragraphs': [
          [
            {
              'type': 'word',
              'morphemes': ['amik', 'o'],
              'text': 'amiko',
            },
            {'type': 'punct', 'text': '.'},
            {
              'type': 'word',
              'morphemes': ['amik', 'o'],
              'text': 'amiko',
            },
            {
              'type': 'word',
              'morphemes': ['kaj'],
              'text': 'kaj',
            },
            {
              'type': 'word',
              'morphemes': ['xyz'],
              'text': 'xyz',
            },
          ],
        ],
        'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
      });
      final lookup = (String k) => {
        'amiko': ['friend'],
        'kaj': ['and'],
      }[k];
      final g = lessonGlossary(lesson, lookup);
      expect(g.map((e) => e.text).toList(), [
        'amiko',
        'kaj',
      ]); // deduped, sorted, xyz dropped
      expect(g.first.translation, ['friend']);
    });
  });
}
