import 'dart:convert';

final _whitespaceRun = RegExp(r'\s+');

String _normalizeWord(String s) =>
    s.trim().toLowerCase().replaceAll(_whitespaceRun, ' ');

/// Parses answer_synonyms.json (a JSON array of arrays of interchangeable
/// Esperanto base words) into word -> set of its group-mates (excluding itself).
/// Returns {} on any parse error or malformed shape.
Map<String, Set<String>> parseSynonymGroups(String jsonString) {
  Object? decoded;
  try {
    decoded = jsonDecode(jsonString);
  } catch (_) {
    return const {};
  }
  if (decoded is! List) return const {};
  final out = <String, Set<String>>{};
  for (final group in decoded) {
    if (group is! List) continue;
    final words = <String>{
      for (final w in group)
        if (_normalizeWord(w.toString()).isNotEmpty)
          _normalizeWord(w.toString()),
    };
    if (words.length < 2) continue;
    for (final w in words) {
      out.putIfAbsent(w, () => <String>{}).addAll(words.where((o) => o != w));
    }
  }
  return out;
}
