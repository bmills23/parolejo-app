import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/word_extraction.dart';
import 'package:esperanto12/models/word.dart';

void main() {
  // A vocab map keyed with source-original case, like assets/content/vocab.json.
  final vocab = <String, List<String>>{
    'S-ro': ['Mr.'],
    'Marko': ['Marko (name)'],
    'Vera': ['Vera (name)'],
    'vera': ['true', 'real'],
    'ŝipo': ['ship'],
    'amiko': ['friend'],
  };
  List<String>? lookup(String k) => vocab[k];

  WordToken w(String text, [List<String>? m]) =>
      WordToken(isPunct: false, text: text, morphemes: m ?? [text]);

  test('lookupCI resolves an upper-case abbreviation key', () {
    expect(lookupCI(lookup, 'S-ro'), ['Mr.']);
  });

  test('exact case wins: name vs lower-case word', () {
    expect(lookupCI(lookup, 'Vera'), ['Vera (name)']);
    expect(lookupCI(lookup, 'vera'), ['true', 'real']);
  });

  test('falls back to lower-case for a sentence-capitalized word', () {
    expect(lookupCI(lookup, 'Ŝipo'), ['ship']);
  });

  test('translateWord resolves S-ro and a proper name', () {
    expect(translateWord(w('S-ro'), lookup), ['Mr.']);
    expect(translateWord(w('Marko'), lookup), ['Marko (name)']);
  });

  test('translateWord still resolves an ordinary word', () {
    expect(translateWord(w('amiko'), lookup), ['friend']);
  });
}
