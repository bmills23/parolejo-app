import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/synonym_index.dart';

void main() {
  test('the shipped synonym asset parses and contains seed groups', () {
    final raw = File('assets/content/answer_synonyms.json').readAsStringSync();
    final m = parseSynonymGroups(raw);
    expect(m['hospitalo'], contains('malsanulejo'));
    expect(m['malsanulejo'], contains('hospitalo'));
    expect(m['aŭto'], contains('aŭtomobilo'));
    expect(m['denove'], containsAll(['ree', 'refoje', 'ankoraŭfoje']));
    // 21 seed groups, every member is a key
    expect(m.keys.length, greaterThanOrEqualTo(40));
  });
}
