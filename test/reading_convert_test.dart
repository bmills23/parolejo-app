import 'package:flutter_test/flutter_test.dart';
import '../tool/lib/reading_to_json.dart';

Map<String, dynamic> authoring() => {
  'id': 'ci-b1-test',
  'title': 'Provo',
  'level': 'B1',
  'series': '',
  'characterThread': '',
  'source': {
    'originalTitle': 'T',
    'author': 'A',
    'translator': null,
    'sourceUrl': 'https://e.org',
    'license': 'public-domain',
    'publicDomainBasis': 'died 1875',
    'adaptationNote': 'retelling',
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
  test('validates and emits canonical reading JSON', () {
    final out = buildReadingAsset(authoring());
    expect(out['id'], 'ci-b1-test');
    expect((out['paragraphs'] as List).first, isNotEmpty);
  });

  test('rejects a word whose text does not equal joined morphemes', () {
    final a = authoring();
    ((a['paragraphs'] as List).first as List).first['text'] = 'malsama';
    expect(() => buildReadingAsset(a), throwsFormatException);
  });

  test('rejects empty morphemes on a word token', () {
    final a = authoring();
    ((a['paragraphs'] as List).first as List).first['morphemes'] = [];
    expect(() => buildReadingAsset(a), throwsFormatException);
  });

  test('rejects leftover x-system in word text', () {
    final a = authoring();
    ((a['paragraphs'] as List).first as List).first
      ..['text'] = 'cxevalo'
      ..['morphemes'] = ['cxeval', 'o'];
    expect(() => buildReadingAsset(a), throwsFormatException);
  });
}
