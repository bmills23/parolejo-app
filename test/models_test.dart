import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/word.dart';
import 'package:esperanto12/models/lesson.dart';

void main() {
  test('WordToken.fromJson word type', () {
    final w = WordToken.fromJson({
      'type': 'word',
      'morphemes': ['lern', 'ant', 'o'],
      'text': 'lernanto',
    });
    expect(w.isPunct, isFalse);
    expect(w.text, 'lernanto');
    expect(w.morphemes, ['lern', 'ant', 'o']);
  });

  test('WordToken.fromJson punct type', () {
    final w = WordToken.fromJson({'type': 'punct', 'text': '.'});
    expect(w.isPunct, isTrue);
    expect(w.text, '.');
    expect(w.morphemes, isEmpty);
  });

  test('Lesson.fromJson parses index + exercises buckets', () {
    final lesson = Lesson.fromJson({
      'index': 1,
      'titleText': 'Amiko Marko',
      'grammar': '# G',
      'title': [],
      'paragraphs': [],
      'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
    });
    expect(lesson.index, 1);
    expect(lesson.titleText, 'Amiko Marko');
    expect(lesson.grammar, '# G');
    expect(lesson.translate, isEmpty);
  });
}
