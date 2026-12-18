import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/word.dart';
import 'package:esperanto12/ui/widgets/punctuated_units.dart';

WordToken _word(String t) => WordToken(isPunct: false, text: t, morphemes: [t]);
WordToken _punct(String t) => WordToken(isPunct: true, text: t, morphemes: []);

Widget _buildWord(WordToken w) => Text(w.text, key: ValueKey('w-${w.text}'));

void main() {
  test('punctuation attaches to the preceding word in one tight Row', () {
    final units = punctuatedUnits([_word('saluton'), _punct(',')], _buildWord);
    // word + comma collapse into a single unit (a Row), not two Wrap children.
    expect(units.length, 1);
    expect(units.single, isA<Row>());
    final row = units.single as Row;
    expect(row.mainAxisSize, MainAxisSize.min);
    expect(row.children.length, 2);
  });

  test('separate words stay as separate units', () {
    final units = punctuatedUnits([_word('mi'), _word('estas')], _buildWord);
    expect(units.length, 2);
    expect(units.every((u) => u is! Row), isTrue);
  });

  test('a trailing period rides with its word, next word is its own unit', () {
    final units = punctuatedUnits([
      _word('jes'),
      _punct('.'),
      _word('Ne'),
    ], _buildWord);
    expect(units.length, 2);
    expect(units.first, isA<Row>()); // jes + .
    expect(units.last, isA<Text>()); // Ne alone
  });

  test('leading punctuation with no preceding word stands alone', () {
    final units = punctuatedUnits([_punct('"'), _word('Saluton')], _buildWord);
    expect(units.length, 2);
    expect(units.first, isA<Text>());
    expect((units.first as Text).data, '"');
  });
}
