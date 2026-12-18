import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/answer_check.dart';
import 'package:esperanto12/logic/synonym_index.dart';

void main() {
  final synonyms = parseSynonymGroups(
    '[["hospitalo","malsanulejo"],["loĝejo","domicilo","loĝloko"]]',
  );
  final eo = AnswerCheckContext.eoContentWord(synonyms: synonyms);

  test('accepts a curated synonym both directions', () {
    expect(isCorrect('malsanulejo', 'hospitalo', context: eo), isTrue);
    expect(isCorrect('hospitalo', 'malsanulejo', context: eo), isTrue);
  });

  test('accepts matching inflections', () {
    expect(isCorrect('malsanulejon', 'hospitalon', context: eo), isTrue);
  });

  test('multi-member group cross-accepts', () {
    expect(isCorrect('domicilo', 'loĝejo', context: eo), isTrue);
    expect(isCorrect('loĝloko', 'domicilo', context: eo), isTrue);
  });

  test('rejects words not in any curated group (no open matching)', () {
    expect(isCorrect('homo', 'viro', context: eo), isFalse);
    expect(isCorrect('pulso', 'tempo', context: eo), isFalse);
    expect(isCorrect('sata', 'kontenta', context: eo), isFalse);
    expect(isCorrect('brulmarko', 'Marko', context: eo), isFalse);
  });

  test('rejects a grammar-signature mismatch even within a group', () {
    expect(isCorrect('malsanulejoj', 'hospitalon', context: eo), isFalse);
  });

  test('exact mode does not synonym-match', () {
    expect(isCorrect('malsanulejo', 'hospitalo'), isFalse);
  });

  test('empty synonym map never matches', () {
    const empty = AnswerCheckContext.eoContentWord(
      synonyms: <String, Set<String>>{},
    );
    expect(isCorrect('malsanulejo', 'hospitalo', context: empty), isFalse);
  });
}
