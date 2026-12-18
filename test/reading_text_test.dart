import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/reading_text.dart';

Map<String, dynamic> validJson() => {
  'id': 'ci-b1-test',
  'title': 'Provo',
  'level': 'B1',
  'series': 'Test series',
  'characterThread': 'self-contained',
  'source': {
    'originalTitle': 'The Test',
    'author': 'A. Author',
    'translator': null,
    'sourceUrl': 'https://example.org',
    'license': 'public-domain',
    'publicDomainBasis': 'Author died 1875',
    'adaptationNote': 'Original Esperanto retelling by Bryan Mills.',
  },
  'titleTokens': [
    {
      'type': 'word',
      'text': 'Provo',
      'morphemes': ['Prov', 'o'],
    },
  ],
  'paragraphs': [
    [
      {
        'type': 'word',
        'text': 'hundo',
        'morphemes': ['hund', 'o'],
      },
      {'type': 'punct', 'text': '.'},
    ],
  ],
  'audioAssetRef': null,
  'grammarNote': '',
};

void main() {
  test('parses a valid reading text', () {
    final rt = ReadingText.fromJson(validJson());
    expect(rt.id, 'ci-b1-test');
    expect(rt.level, 'B1');
    expect(rt.source.license, 'public-domain');
    expect(rt.source.adaptationNote, contains('retelling'));
    expect(rt.paragraphs.first.first.text, 'hundo');
    expect(rt.paragraphs.first.last.isPunct, true);
    expect(rt.audioAssetRef, isNull);
  });

  test('toLesson adapter fills a renderable Lesson with empty exercises', () {
    final lesson = ReadingText.fromJson(validJson()).toLesson();
    expect(lesson.titleText, 'Provo');
    expect(lesson.paragraphs.first.first.text, 'hundo');
    expect(lesson.grammar, '');
    expect(lesson.translate, isEmpty);
    expect(lesson.complete, isEmpty);
    expect(lesson.translateAnswer, isEmpty);
  });

  test('rejects an invalid level', () {
    final j = validJson()..['level'] = 'Z9';
    expect(() => ReadingText.fromJson(j), throwsFormatException);
  });

  test('rejects missing source provenance', () {
    final j = validJson()..remove('source');
    expect(() => ReadingText.fromJson(j), throwsFormatException);
  });

  test('rejects a source missing its license', () {
    final j = validJson();
    (j['source'] as Map).remove('license');
    expect(() => ReadingText.fromJson(j), throwsFormatException);
  });
}
