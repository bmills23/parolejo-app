import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/synonym_index.dart';

void main() {
  test('builds bidirectional group-mate sets', () {
    final m = parseSynonymGroups('[["hospitalo","malsanulejo"]]');
    expect(m['hospitalo'], {'malsanulejo'});
    expect(m['malsanulejo'], {'hospitalo'});
  });

  test('multi-member group maps each word to the others', () {
    final m = parseSynonymGroups('[["a","b","c"]]');
    expect(m['a'], {'b', 'c'});
    expect(m['b'], {'a', 'c'});
    expect(m['c'], {'a', 'b'});
  });

  test('normalizes and de-dupes words', () {
    final m = parseSynonymGroups('[[" Hospitalo ","malsanulejo","HOSPITALO"]]');
    expect(m.keys, containsAll(['hospitalo', 'malsanulejo']));
    expect(m['hospitalo'], {'malsanulejo'});
  });

  test('skips groups with fewer than two distinct words', () {
    expect(parseSynonymGroups('[["solo"]]'), isEmpty);
    expect(parseSynonymGroups('[["x","x"]]'), isEmpty);
  });

  test('returns empty for corrupt or non-list JSON', () {
    expect(parseSynonymGroups('{ not json'), isEmpty);
    expect(parseSynonymGroups('{"a":["b"]}'), isEmpty);
    expect(parseSynonymGroups('[]'), isEmpty);
  });
}
