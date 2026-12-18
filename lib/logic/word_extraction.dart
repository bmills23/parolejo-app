import '../models/word.dart';
import '../models/lesson.dart';

typedef VocabLookup = List<String>? Function(String key);

/// Case-insensitive vocab lookup: try the exact surface form first (so
/// upper-case keys like "S-ro" and proper names "Marko" resolve, and a name
/// like "Vera" wins over the word "vera"), then fall back to the lower-cased
/// form (so sentence-capitalized common words like "Ŝipo" -> "ŝipo" resolve).
List<String>? lookupCI(VocabLookup lookup, String key) =>
    lookup(key) ?? lookup(key.toLowerCase());

/// Translation for a word: try the whole form, then progressively shorter
/// morpheme-prefix stems (e.g. "amiko" -> "amik") since the dictionary is
/// keyed by roots.
List<String>? translateWord(WordToken word, VocabLookup lookup) {
  final whole = lookupCI(lookup, word.text);
  if (whole != null) return whole;
  for (var i = word.morphemes.length; i >= 1; i--) {
    final stem = word.morphemes.take(i).join();
    final hit = lookupCI(lookup, stem);
    if (hit != null) return hit;
  }
  return null;
}

/// Unique full-word forms appearing in a lesson's text (deduped case-insensitively,
/// sorted, punctuation skipped), each with its translation. Words with no
/// translation are dropped.
List<({String text, List<String> translation})> lessonGlossary(
  Lesson lesson,
  VocabLookup lookup,
) {
  final seen = <String>{};
  final entries = <({String text, List<String> translation})>[];
  for (final p in lesson.paragraphs) {
    for (final w in p) {
      if (w.isPunct) continue;
      if (!seen.add(w.text.toLowerCase())) continue;
      final t = translateWord(w, lookup);
      if (t != null) entries.add((text: w.text, translation: t));
    }
  }
  entries.sort((a, b) => a.text.toLowerCase().compareTo(b.text.toLowerCase()));
  return entries;
}
