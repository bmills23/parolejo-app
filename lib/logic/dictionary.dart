import 'dart:convert';

import 'answer_check.dart' show esperantigu;
import 'morphology.dart';

class DictEntry {
  final String headword;
  final String gloss;
  final String matchedForm;

  const DictEntry({
    required this.headword,
    required this.gloss,
    required this.matchedForm,
  });
}

class DictionaryRow {
  final String headword;
  final String gloss;

  const DictionaryRow({required this.headword, required this.gloss});
}

class Dictionary {
  final List<DictionaryRow> _entries;
  final Map<String, int> _headwordIndex;

  const Dictionary._(this._entries, this._headwordIndex);

  Iterable<DictionaryRow> get rows => _entries;

  factory Dictionary.fromJson(Map json) {
    final entries = <DictionaryRow>[];
    final headwordIndex = <String, int>{};
    for (final row in (json['e'] as List? ?? const [])) {
      if (row is! List || row.length < 2) continue;
      final headword = row[0].toString();
      final gloss = row[1].toString();
      final index = entries.length;
      entries.add(DictionaryRow(headword: headword, gloss: gloss));
      headwordIndex.putIfAbsent(headword.toLowerCase(), () => index);
    }
    return Dictionary._(entries, headwordIndex);
  }

  static Future<Dictionary> parse(String jsonString) async {
    return Dictionary.fromJson(jsonDecode(jsonString) as Map);
  }

  DictEntry? lookup(String surfaceWord) {
    final normalized = esperantigu(surfaceWord).toLowerCase();
    if (normalized.isEmpty) return null;

    final tried = <String>{};
    for (final form in [normalized, ...candidateHeadwords(normalized)]) {
      if (!tried.add(form)) continue;
      final index = _headwordIndex[form];
      if (index == null) continue;
      final entry = _entries[index];
      return DictEntry(
        headword: entry.headword,
        gloss: entry.gloss,
        matchedForm: form,
      );
    }
    return null;
  }
}
