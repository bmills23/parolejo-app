import 'dart:convert';

import 'dictionary.dart';
import 'gloss.dart';

final _whitespaceRun = RegExp(r'\s+');

/// Parses `answer_equivalences.json` (`{ "<eo headword>": ["<variant>", ...] }`)
/// into normalized curated English answer variants per Esperanto headword.
Map<String, Set<String>> parseAnswerEquivalences(String jsonString) {
  Object? decoded;
  try {
    decoded = jsonDecode(jsonString);
  } catch (_) {
    // A corrupt curated asset must not take down the whole dictionary bundle.
    return const {};
  }
  if (decoded is! Map) return const {};
  final out = <String, Set<String>>{};
  decoded.forEach((key, value) {
    if (value is! List) return;
    final headword = _normalizeHeadword(key.toString());
    if (headword.isEmpty) return;
    for (final raw in value) {
      final variant = raw.toString().trim().toLowerCase().replaceAll(
        _whitespaceRun,
        ' ',
      );
      if (variant.isEmpty) continue;
      out.putIfAbsent(headword, () => <String>{}).add(variant);
    }
  });
  return out;
}

/// English-answer gloss variants per Esperanto headword, used by englishAnswer
/// grading (the translate-to-English direction). Esperanto-answer synonym
/// matching uses the curated synonym allowlist, not this index.
class SemanticAnswerIndex {
  final Map<String, Set<String>> eoToEnglishAnswerVariants;

  const SemanticAnswerIndex({required this.eoToEnglishAnswerVariants});

  factory SemanticAnswerIndex.fromRows(
    Iterable<DictionaryRow> rows, {
    Map<String, Set<String>> curatedEnglishVariants = const {},
  }) {
    final eoToEnglishAnswerVariants = <String, Set<String>>{};

    for (final row in rows) {
      final headword = _normalizeHeadword(row.headword);
      if (headword.isEmpty) continue;
      final englishVariants = englishAnswerGlossVariants(row.gloss);
      if (englishVariants.isNotEmpty) {
        eoToEnglishAnswerVariants
            .putIfAbsent(headword, () => <String>{})
            .addAll(englishVariants);
      }
    }

    curatedEnglishVariants.forEach((headword, variants) {
      final key = _normalizeHeadword(headword);
      if (key.isEmpty || variants.isEmpty) return;
      eoToEnglishAnswerVariants
          .putIfAbsent(key, () => <String>{})
          .addAll(variants);
    });

    return SemanticAnswerIndex(
      eoToEnglishAnswerVariants: _freezeSetMap(eoToEnglishAnswerVariants),
    );
  }
}

Map<String, Set<String>> _freezeSetMap(Map<String, Set<String>> source) {
  return Map.unmodifiable({
    for (final entry in source.entries)
      entry.key: Set.unmodifiable(entry.value),
  });
}

String _normalizeHeadword(String value) {
  return value.trim().toLowerCase().replaceAll(_whitespaceRun, ' ');
}
