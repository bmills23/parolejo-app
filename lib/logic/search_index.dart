import '../models/lesson.dart';
import 'answer_check.dart';
import 'dictionary.dart';
import 'morphology.dart';
import 'word_extraction.dart';

/// A searchable entry: an Esperanto word, its translations, source, and lesson
/// appearances when the word is tied to course text.
class SearchEntry {
  static const courseSource = 'course';
  static const dictSource = 'dict';

  final String eo;
  final List<String> translations;
  final List<int> lessons;
  final String source;
  final String eoLower;
  final String eoXFold;
  final String stem;
  final String _stemXFold;

  SearchEntry(
    this.eo,
    this.translations,
    this.lessons, {
    this.source = courseSource,
  }) : eoLower = eo.toLowerCase(),
       eoXFold = xFold(eo),
       stem = _entryStem(eo),
       _stemXFold = xFold(_entryStem(eo));
}

enum SearchDirection { all, eoToEn, enToEo }

/// Converts Esperanto diacritics to x-system ASCII after lowercasing.
String xFold(String s) {
  var out = s.toLowerCase();
  const map = {
    'ĉ': 'cx',
    'ĝ': 'gx',
    'ĥ': 'hx',
    'ĵ': 'jx',
    'ŝ': 'sx',
    'ŭ': 'ux',
  };
  map.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

/// Builds a flat, searchable course index from every lesson's glossary plus
/// the course vocabulary. Words appearing in lessons carry lesson numbers.
List<SearchEntry> buildSearchIndex(
  List<Lesson> lessons,
  Map<String, List<String>> vocab,
) {
  List<String>? lookup(String k) => vocab[k];
  final byKey = <String, ({String eo, List<String> tr, Set<int> lessons})>{};

  for (final lesson in lessons) {
    for (final e in lessonGlossary(lesson, lookup)) {
      final key = e.text.toLowerCase();
      final entry = byKey.putIfAbsent(
        key,
        () => (eo: e.text, tr: e.translation, lessons: <int>{}),
      );
      entry.lessons.add(lesson.index);
    }
  }
  vocab.forEach((eo, tr) {
    byKey.putIfAbsent(
      eo.toLowerCase(),
      () => (eo: eo, tr: tr, lessons: <int>{}),
    );
  });

  final entries =
      byKey.values
          .map(
            (e) => SearchEntry(
              e.eo,
              e.tr,
              e.lessons.toList()..sort(),
              source: SearchEntry.courseSource,
            ),
          )
          .toList()
        ..sort((a, b) => a.eo.toLowerCase().compareTo(b.eo.toLowerCase()));
  return entries;
}

/// Builds searchable ESPDIC entries without reparsing dictionary data.
List<SearchEntry> buildDictionaryEntries(Object dictionaryOrRows) {
  final Iterable<DictionaryRow> rows;
  if (dictionaryOrRows is Dictionary) {
    rows = dictionaryOrRows.rows;
  } else if (dictionaryOrRows is Iterable<DictionaryRow>) {
    rows = dictionaryOrRows;
  } else {
    throw ArgumentError.value(
      dictionaryOrRows,
      'dictionaryOrRows',
      'Expected Dictionary or Iterable<DictionaryRow>',
    );
  }

  return [
    for (final row in rows)
      SearchEntry(
        row.headword,
        [row.gloss],
        const <int>[],
        source: SearchEntry.dictSource,
      ),
  ];
}

/// Tiered search over Esperanto words, stems, and translations.
List<SearchEntry> searchEntries(
  List<SearchEntry> entries,
  String query, {
  int limit = 200,
  SearchDirection direction = SearchDirection.all,
}) {
  final variants = _queryVariants(query);
  if (variants.isEmpty || limit <= 0) return const [];

  // Bare roots of the query itself, so a full-form query like 'amiko'
  // still stem-matches same-root words (amikino, malamiko) at tier 2.
  final queryStems = {for (final v in variants) _entryStem(v)}..remove('');

  final ranked = <({SearchEntry entry, int index, int tier})>[];
  for (var i = 0; i < entries.length; i++) {
    final tier = _tier(entries[i], variants, queryStems, direction);
    if (tier == null) continue;
    ranked.add((entry: entries[i], index: i, tier: tier));
  }

  ranked.sort((a, b) {
    var result = a.tier.compareTo(b.tier);
    if (result != 0) return result;

    result = _sourceRank(a.entry).compareTo(_sourceRank(b.entry));
    if (result != 0) return result;

    result = a.entry.eo.length.compareTo(b.entry.eo.length);
    if (result != 0) return result;

    result = a.entry.eoLower.compareTo(b.entry.eoLower);
    if (result != 0) return result;

    return a.index.compareTo(b.index);
  });

  return ranked.take(limit).map((r) => r.entry).toList();
}

Set<String> _queryVariants(String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const {};

  final variants = <String>{q, esperantigu(q).toLowerCase(), _hSystem(q)};
  for (final variant in variants.toList()) {
    variants.add(xFold(variant));
  }
  variants.remove('');
  return variants;
}

String _hSystem(String s) {
  var out = s;
  const map = {'ch': 'ĉ', 'gh': 'ĝ', 'hh': 'ĥ', 'jh': 'ĵ', 'sh': 'ŝ'};
  map.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

int? _tier(
  SearchEntry entry,
  Set<String> variants,
  Set<String> queryStems,
  SearchDirection direction,
) {
  return switch (direction) {
    SearchDirection.all => _allTier(entry, variants, queryStems),
    SearchDirection.eoToEn => _esperantoTier(entry, variants, queryStems),
    SearchDirection.enToEo => _translationDirectionTier(entry, variants),
  };
}

int? _allTier(SearchEntry entry, Set<String> variants, Set<String> queryStems) {
  final eoTier = _esperantoTier(entry, variants, queryStems);
  if (eoTier != null) return eoTier;
  if (_anyTranslation(entry, variants, _translationWordMatches)) {
    return 4;
  }
  if (_anyTranslation(entry, variants, _translationContains)) {
    return 5;
  }
  return null;
}

int? _esperantoTier(
  SearchEntry entry,
  Set<String> variants,
  Set<String> queryStems,
) {
  if (_anyForm(variants, (q) => entry.eoLower == q || entry.eoXFold == q)) {
    return 0;
  }
  if (_anyForm(
    variants,
    (q) => entry.eoLower.startsWith(q) || entry.eoXFold.startsWith(q),
  )) {
    return 1;
  }
  if (_anyForm(variants, (q) => _stemMatches(entry, q)) ||
      _anyForm(queryStems, (q) => _stemMatches(entry, q))) {
    return 2;
  }
  if (_anyForm(
    variants,
    (q) => entry.eoLower.contains(q) || entry.eoXFold.contains(q),
  )) {
    return 3;
  }
  return null;
}

int? _translationDirectionTier(SearchEntry entry, Set<String> variants) {
  if (_anyTranslation(entry, variants, _translationWordMatches)) {
    return 0;
  }
  if (_translationSubstringMatches(entry, variants)) {
    return 1;
  }
  return null;
}

bool _stemMatches(SearchEntry entry, String q) {
  return entry.stem == q ||
      entry._stemXFold == q ||
      (q.length >= 3 &&
          (entry.stem.startsWith(q) || entry._stemXFold.startsWith(q)));
}

bool _anyForm(Set<String> variants, bool Function(String q) test) {
  for (final q in variants) {
    if (test(q)) return true;
  }
  return false;
}

bool _anyTranslation(
  SearchEntry entry,
  Set<String> variants,
  bool Function(String translation, Set<String> variants) test,
) {
  for (final translation in entry.translations) {
    if (test(translation, variants)) return true;
  }
  return false;
}

bool _translationWordMatches(String translation, Set<String> variants) {
  final words = translation.toLowerCase().split(_wordSeparator);
  for (final word in words) {
    if (word.isEmpty) continue;
    if (variants.contains(word) || variants.contains(xFold(word))) return true;
  }
  return false;
}

bool _translationContains(String translation, Set<String> variants) {
  final lower = translation.toLowerCase();
  final folded = xFold(lower);
  for (final q in variants) {
    if (lower.contains(q) || folded.contains(q)) return true;
  }
  return false;
}

bool _translationSubstringMatches(SearchEntry entry, Set<String> variants) {
  for (final translation in entry.translations) {
    final lower = translation.toLowerCase();
    final folded = xFold(lower);
    final echoesHeadword = lower == entry.eoLower || folded == entry.eoXFold;
    if (echoesHeadword) continue;
    if (_translationContains(translation, variants)) {
      return true;
    }
  }
  return false;
}

int _sourceRank(SearchEntry entry) =>
    entry.source == SearchEntry.dictSource ? 1 : 0;

String _entryStem(String eo) {
  final candidates = candidateLemmas(eo.toLowerCase());
  if (candidates.isEmpty) return eo.toLowerCase();
  return candidates.reduce(
    (best, candidate) => candidate.length <= best.length ? candidate : best,
  );
}

final _wordSeparator = RegExp(r"[^0-9A-Za-zÀ-ÖØ-öø-ÿĈĉĜĝĤĥĴĵŜŝŬŭ']+");
