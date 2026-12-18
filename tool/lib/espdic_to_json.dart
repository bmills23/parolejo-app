import 'dart:convert';

typedef EspdicEntry = ({String headword, String gloss});

typedef EspdicVetReport = ({
  int totalEntries,
  int skippedCommentOrBlankCount,
  int malformedLineCount,
  List<String> malformedLines,
  int emptyGlossCount,
  int duplicateMergeCount,
  List<String> headwordCharsetOutliers,
  List<String> xSystemLeftoverSuspects,
  List<EspdicEntry> glossesLongerThan500Chars,
});

const _separator = ' : ';
final _xSystem = RegExp(r'[cgjhsuCGJHSU]x');

String _withoutBom(String line) => line.replaceAll('\uFEFF', '');

String _clean(String line) => _withoutBom(line).trim();

bool _isCommentOrBlank(String line) {
  final clean = _clean(line);
  return clean.isEmpty || clean.startsWith('#');
}

EspdicEntry? parseEspdicLine(String line) {
  final withoutBom = _withoutBom(line);
  final clean = withoutBom.trim();
  if (clean.isEmpty || clean.startsWith('#')) return null;

  final separatorIndex = withoutBom.indexOf(_separator);
  if (separatorIndex < 0 ||
      withoutBom.indexOf(_separator, separatorIndex + _separator.length) >= 0) {
    return null;
  }

  final headword = withoutBom.substring(0, separatorIndex).trim();
  final gloss = withoutBom.substring(separatorIndex + _separator.length).trim();
  if (headword.isEmpty || gloss.isEmpty) return null;
  return (headword: headword, gloss: gloss);
}

List<EspdicEntry> mergeEntries(Iterable<EspdicEntry> entries) {
  final glossesByHeadword = <String, List<String>>{};
  for (final entry in entries) {
    final glosses = glossesByHeadword.putIfAbsent(entry.headword, () => []);
    if (!glosses.contains(entry.gloss)) {
      glosses.add(entry.gloss);
    }
  }

  final merged = glossesByHeadword.entries
      .map((entry) => (headword: entry.key, gloss: entry.value.join('; ')))
      .toList();
  merged.sort((a, b) {
    final byLower = a.headword.toLowerCase().compareTo(
      b.headword.toLowerCase(),
    );
    if (byLower != 0) return byLower;
    return a.headword.compareTo(b.headword);
  });
  return merged;
}

List<EspdicEntry> applyDictionaryOverrides(
  Iterable<Object?> entries,
  Map overrides,
) {
  final out = entries.map(_entryFromObject).toList();

  final fix = overrides['fix'];
  if (fix is Map) {
    fix.forEach((key, value) {
      final index = _caseInsensitiveEntryIndex(out, key.toString());
      if (index < 0) return;
      out[index] = (headword: out[index].headword, gloss: _gloss(value));
    });
  }

  final add = overrides['add'];
  if (add is Map) {
    add.forEach((key, value) {
      final headword = key.toString();
      final index = _caseInsensitiveEntryIndex(out, headword);
      final entry = (headword: headword, gloss: _gloss(value));
      if (index < 0) {
        out.add(entry);
      } else {
        out[index] = entry;
      }
    });
  }

  final suppress = overrides['suppress'];
  if (suppress is Iterable) {
    final suppressed = suppress
        .map((value) => value.toString().toLowerCase())
        .toSet();
    out.removeWhere(
      (entry) => suppressed.contains(entry.headword.toLowerCase()),
    );
  }

  return out;
}

EspdicEntry _entryFromObject(Object? entry) {
  if (entry case (headword: final String headword, gloss: final String gloss)) {
    return (headword: headword, gloss: gloss);
  }
  if (entry is List && entry.length >= 2) {
    return (headword: entry[0].toString(), gloss: entry[1].toString());
  }
  if (entry is Map) {
    return (
      headword: entry['headword'].toString(),
      gloss: entry['gloss'].toString(),
    );
  }
  throw ArgumentError.value(entry, 'entry', 'Expected ESPDIC entry or row');
}

int _caseInsensitiveEntryIndex(List<EspdicEntry> entries, String headword) {
  // Prefer an exact-case match so an override for "megero" does not land on a
  // case-variant headword like "Megero" (Megaera). Fall back to the first
  // case-insensitive match only when no exact match exists.
  final exact = entries.indexWhere((entry) => entry.headword == headword);
  if (exact >= 0) return exact;
  final lower = headword.toLowerCase();
  return entries.indexWhere((entry) => entry.headword.toLowerCase() == lower);
}

String _gloss(dynamic value) {
  if (value is List) return value.map((item) => item.toString()).join('; ');
  return value.toString();
}

EspdicVetReport vetEntries(Iterable<String> lines) {
  var skippedCommentOrBlankCount = 0;
  var malformedLineCount = 0;
  var emptyGlossCount = 0;
  final malformedLines = <String>[];
  final parsedEntries = <EspdicEntry>[];

  for (final line in lines) {
    final withoutBom = _withoutBom(line);
    final clean = _clean(line);
    if (_isCommentOrBlank(clean)) {
      skippedCommentOrBlankCount++;
      continue;
    }

    final separatorIndex = withoutBom.indexOf(_separator);
    if (separatorIndex < 0 ||
        withoutBom.indexOf(_separator, separatorIndex + _separator.length) >=
            0) {
      malformedLineCount++;
      malformedLines.add(clean);
      continue;
    }

    final headword = withoutBom.substring(0, separatorIndex).trim();
    final gloss = withoutBom
        .substring(separatorIndex + _separator.length)
        .trim();
    if (headword.isEmpty) {
      malformedLineCount++;
      malformedLines.add(clean);
      continue;
    }
    if (gloss.isEmpty) {
      emptyGlossCount++;
      continue;
    }
    parsedEntries.add((headword: headword, gloss: gloss));
  }

  final duplicateHeadwords = <String>{};
  final seenHeadwords = <String>{};
  for (final entry in parsedEntries) {
    if (!seenHeadwords.add(entry.headword)) {
      duplicateHeadwords.add(entry.headword);
    }
  }

  final headwordCharsetOutliers = <String>[];
  final xSystemLeftoverSuspects = <String>[];
  final glossesLongerThan500Chars = <EspdicEntry>[];
  final mergedEntries = mergeEntries(parsedEntries);
  for (final entry in mergedEntries) {
    if (_hasHeadwordOutlier(entry.headword)) {
      headwordCharsetOutliers.add(entry.headword);
    }
    if (_xSystem.hasMatch(entry.headword)) {
      xSystemLeftoverSuspects.add(entry.headword);
    }
    if (entry.gloss.length > 500) {
      glossesLongerThan500Chars.add(entry);
    }
  }

  return (
    totalEntries: mergedEntries.length,
    skippedCommentOrBlankCount: skippedCommentOrBlankCount,
    malformedLineCount: malformedLineCount,
    malformedLines: malformedLines,
    emptyGlossCount: emptyGlossCount,
    duplicateMergeCount: duplicateHeadwords.length,
    headwordCharsetOutliers: headwordCharsetOutliers,
    xSystemLeftoverSuspects: xSystemLeftoverSuspects,
    glossesLongerThan500Chars: glossesLongerThan500Chars,
  );
}

bool _hasHeadwordOutlier(String headword) {
  for (final rune in headword.runes) {
    final char = String.fromCharCode(rune);
    if (!_isAllowedHeadwordChar(char)) return true;
  }
  return false;
}

bool _isAllowedHeadwordChar(String char) {
  if (char.toLowerCase() != char.toUpperCase()) return true;
  if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) return true;
  return const {
    ' ',
    '-',
    "'",
    '’',
    '.',
    ',',
    '(',
    ')',
    '/',
    '!',
    '?',
    '\u2014',
  }.contains(char);
}

String encodeDictionary(Iterable<EspdicEntry> entries) => jsonEncode({
  'v': 1,
  'e': entries.map((entry) => [entry.headword, entry.gloss]).toList(),
});
