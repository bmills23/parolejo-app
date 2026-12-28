// Pure transforms from the source YAML shapes to the app's JSON contract.
// Imported by both the converter driver (tool/convert.dart) and tests.

Map<String, dynamic> parseWord(dynamic word) {
  if (word is String) {
    return {'type': 'punct', 'text': word};
  }
  final morphemes = (word as List).map((m) => m.toString()).toList();
  return {'type': 'word', 'morphemes': morphemes, 'text': morphemes.join()};
}

List<Map<String, dynamic>> parseParagraph(dynamic paragraph) =>
    (paragraph as List).where((w) => w != null).map(parseWord).toList();

String _joinSolutions(dynamic v) => v is List
    ? v.map((e) => e.toString().trim()).join(' | ')
    : v.toString().trim();

/// Exercise 1 — Translate. Rows are single-key maps {esperanto: translation(s)}.
List<Map<String, dynamic>> parseTranslate(dynamic rows) => (rows as List).map((
  row,
) {
  final entry = (row as Map).entries.first;
  return {'prompt': entry.key.toString(), 'solvo': _joinSolutions(entry.value)};
}).toList();

/// Replaces the answers of the Translate rows named in [overrides], a map of
/// prompt to answer, keeping the row order (saved answers are stored by row).
/// Throws when a named row is missing, so a correction cannot be lost quietly.
List<Map<String, dynamic>> applyExerciseOverrides(
  List<Map<String, dynamic>> rows,
  Map? overrides,
) {
  if (overrides == null) return rows;
  final prompts = {for (final row in rows) row['prompt']};
  final missing = overrides.keys.where((k) => !prompts.contains(k));
  if (missing.isNotEmpty) {
    throw ArgumentError('exercise override without a row: $missing');
  }
  return [
    for (final row in rows)
      {...row, 'solvo': overrides[row['prompt']] ?? row['solvo']},
  ];
}

/// The full Esperanto sentence of an exercise-2 row, as upstream spells it
/// to key that row's translation: an empty `videbla` separates words, and
/// punctuation sits against the word before it.
String completeSentence(dynamic row) => (row as List)
    .map((part) {
      final e = (part as Map).entries.first;
      final v = (e.value ?? '').toString();
      return e.key == 'videbla' && v.isEmpty ? ' ' : v;
    })
    .join()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r' (?=[.,!?;:])'), '')
    .trim();

/// Exercise 2 — Complete the sentences. Rows are lists of {videbla|solvo}.
/// [translations] is the course language's list of {sentence: translation};
/// when given, every row must have one.
List<Map<String, dynamic>> parseComplete(dynamic rows, {List? translations}) {
  final byText = <String, String>{
    for (final t in translations ?? const [])
      for (final e in (t as Map).entries) e.key.toString(): e.value.toString(),
  };
  return (rows as List).map((row) {
    final out = _parseCompleteRow(row);
    if (translations != null) {
      final text = completeSentence(row);
      final translation = byText[text];
      if (translation == null) {
        throw StateError('no translation for complete-row "$text"');
      }
      out['translation'] = translation;
    }
    return out;
  }).toList();
}

Map<String, dynamic> _parseCompleteRow(dynamic row) {
  {
    final segments = (row as List).map((part) {
      final e = (part as Map).entries.first;
      if (e.key == 'solvo') {
        return {'kind': 'blank', 'solvo': e.value.toString()};
      }
      return {'kind': 'text', 'text': (e.value ?? '').toString()};
    }).toList();
    return {'segments': segments};
  }
}

/// Exercise 3 — Translate and answer. Rows are {demando, rektatraduko[]}.
List<Map<String, dynamic>> parseTranslateAnswer(dynamic rows) =>
    (rows as List).map((row) {
      final m = row as Map;
      final parts = (m['rektatraduko'] as List).map((item) {
        if (item is String) return {'kind': 'punct', 'text': item};
        final e = (item as Map).entries.first; // {esperanto: english}
        return {
          'kind': 'blank',
          'label': e.value.toString(),
          'solvo': e.key.toString(),
        };
      }).toList();
      return {'demando': m['demando'].toString(), 'parts': parts};
    }).toList();

/// Merges the POS-named vortaro files into a vocab map that records, per word,
/// its translations (`t`) and part-of-speech category (`pos`, the source
/// filename). The `novaj` (new-words) pseudo-category never overrides a word
/// that already has a real POS; otherwise last writer wins.
Map<String, Map<String, dynamic>> mergeVocab(
  List<({String category, Map data})> categories,
) {
  final out = <String, Map<String, dynamic>>{};
  for (final c in categories) {
    c.data.forEach((k, v) {
      final key = k.toString();
      if (out.containsKey(key) && c.category == 'novaj') return;
      out[key] = {
        't': v is List ? v.map((e) => e.toString()).toList() : [v.toString()],
        'pos': c.category,
      };
    });
  }
  return out;
}

Map<String, Map<String, dynamic>> applyVocabOverrides(
  Map vocab,
  Map overrides,
) {
  final out = <String, Map<String, dynamic>>{};
  vocab.forEach((key, value) {
    final entry = Map<String, dynamic>.from(value as Map);
    entry['t'] = _translations(entry['t']);
    out[key.toString()] = entry;
  });

  final fix = overrides['fix'];
  if (fix is Map) {
    fix.forEach((key, value) {
      final existingKey = _caseInsensitiveKey(out.keys, key.toString());
      if (existingKey == null) return;
      out[existingKey] = {...out[existingKey]!, 't': _translations(value)};
    });
  }

  final add = overrides['add'];
  if (add is Map) {
    add.forEach((key, value) {
      out[key.toString()] = {'t': _translations(value), 'pos': 'override'};
    });
  }

  final suppress = overrides['suppress'];
  if (suppress is Iterable) {
    final suppressed = suppress
        .map((value) => value.toString().toLowerCase())
        .toSet();
    out.removeWhere((key, _) => suppressed.contains(key.toLowerCase()));
  }

  return out;
}

List<String> _translations(dynamic value) {
  if (value is List) return value.map((item) => item.toString()).toList();
  return [value.toString()];
}

String? _caseInsensitiveKey(Iterable<String> keys, String key) {
  final lower = key.toLowerCase();
  for (final existing in keys) {
    if (existing.toLowerCase() == lower) return existing;
  }
  return null;
}

Map<String, String> mergeUi(List<Map> maps) {
  final out = <String, String>{};
  for (final m in maps) {
    m.forEach((k, v) => out[k.toString()] = v.toString());
  }
  return out;
}

String _enValue(dynamic v) =>
    v is List ? v.map((e) => e.toString()).join(', ') : v.toString();

/// eo->translation map (translation may be a string or list) to ordered pairs.
List<Map<String, String>> orderedTable(dynamic map) => (map as Map).entries
    .map((e) => {'eo': e.key.toString(), 'en': _enValue(e.value)})
    .toList();

/// Bare ordered list of Esperanto terms (numbers, months) to eo-only pairs.
List<Map<String, String>> orderedList(dynamic list) =>
    (list as List).map((e) => {'eo': e.toString(), 'en': ''}).toList();

/// The structured 5x9 Esperanto correlative ("table words") grid built from the
/// correlatives map ([tabelvorto]) and the legend ([klarigo], keyed by 'ki-' ...
/// and '-o' ...). Returns rows (the 5 stems + meanings), cols (the 9 endings +
/// meanings), and cells[stem][ending] = {eo, en}.
Map<String, dynamic> buildTableWords(dynamic tabelvorto, dynamic klarigo) {
  const stems = ['ki', 'ti', 'i', 'ĉi', 'neni'];
  const endings = ['o', 'u', 'a', 'e', 'es', 'el', 'al', 'am', 'om'];
  final tv = tabelvorto as Map;
  final kl = klarigo as Map;
  String meaning(String key) => kl.containsKey(key) ? _enValue(kl[key]) : '';

  final rows = [
    for (final s in stems) {'stem': s, 'meaning': meaning('$s-')},
  ];
  final cols = [
    for (final e in endings) {'ending': e, 'meaning': meaning('-$e')},
  ];
  final cells = <String, Map<String, Map<String, String>>>{};
  for (final s in stems) {
    final row = <String, Map<String, String>>{};
    for (final e in endings) {
      final word = '$s$e';
      row[e] = {
        'eo': word,
        'en': tv.containsKey(word) ? _enValue(tv[word]) : '',
      };
    }
    cells[s] = row;
  }
  return {'rows': rows, 'cols': cols, 'cells': cells};
}

/// Upstream credits machine translations to the model's maker as the
/// language's author (agordoj/lingvoj.yml); flag those for the AI notice.
bool isAiTranslated(Map info) {
  final authors = info['aŭtoroj'];
  return authors is List && authors.any(_isAiMaker);
}

bool _isAiMaker(Object? author) {
  const makers = {'openai', 'anthropic', 'claude', 'google-gemini', 'deepl'};
  return author is Map &&
      makers.contains(
        (author['github'] ?? author['nomo'] ?? '').toString().toLowerCase(),
      );
}

/// The names upstream lists for one language in agordoj/lingvoj.yml, as spelled
/// there, with AI makers kept apart from people. GitHub handles are left out.
Map<String, dynamic> translatorCredit(String code, String native, Map info) {
  final authors = info['aŭtoroj'];
  final named = [
    if (authors is List)
      for (final a in authors)
        if (a is Map && a['nomo'] != null) a,
  ];
  List<String> names(bool ai) => [
    for (final a in named)
      if (_isAiMaker(a) == ai) a['nomo'].toString(),
  ];
  return {
    'code': code,
    'native': native,
    'people': names(false),
    'ai': names(true),
  };
}
