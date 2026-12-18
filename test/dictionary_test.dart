import 'package:esperanto12/logic/dictionary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final dictionary = Dictionary.fromJson({
    'v': 1,
    'e': [
      ['hundo', 'dog'],
      ['paroli', 'to speak'],
      ['ĉevalo', 'horse'],
    ],
  });

  test('looks up an exact headword', () {
    final entry = dictionary.lookup('hundo');

    expect(entry, isNotNull);
    expect(entry!.headword, 'hundo');
    expect(entry.gloss, 'dog');
    expect(entry.matchedForm, 'hundo');
  });

  test('looks up accusative nouns', () {
    expect(dictionary.lookup('hundon')?.headword, 'hundo');
  });

  test('looks up plural nouns', () {
    expect(dictionary.lookup('hundoj')?.headword, 'hundo');
  });

  test('looks up conjugated verbs by infinitive citation form', () {
    final entry = dictionary.lookup('parolas');

    expect(entry?.headword, 'paroli');
    expect(entry?.matchedForm, 'paroli');
  });

  test('normalizes x-system input before lookup', () {
    expect(dictionary.lookup('cxevalo')?.headword, 'ĉevalo');
  });

  test('returns null for misses', () {
    expect(dictionary.lookup('neekzistanta'), isNull);
  });

  test('parses a dictionary from a json string', () async {
    final parsed = await Dictionary.parse('{"v":1,"e":[["saluton","hello"]]}');

    expect(parsed.lookup('saluton')?.gloss, 'hello');
  });
}
