import 'package:esperanto12/logic/answer_check.dart' show esperantigu;
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/morphology.dart';

class TokenResolution {
  final bool resolved;
  final String source;
  final String? headword;
  final List<String> glosses;

  const TokenResolution({
    required this.resolved,
    required this.source,
    required this.headword,
    required this.glosses,
  });

  Map<String, dynamic> toJson() => {
    'resolved': resolved,
    'source': source,
    'headword': headword,
    'glosses': glosses,
  };
}

final _wordPattern = RegExp(
  r"[A-Za-zĈĉĜĝĤĥĴĵŜŝŬŭ]+(?:[-'][A-Za-zĈĉĜĝĤĥĴĵŜŝŬŭ]+)*",
);

List<String> extractLessonTokens(List<Map> lessonJsons) {
  final out = <String>[];
  final seen = <String>{};

  void addToken(String token) {
    final clean = token.trim();
    if (clean.isEmpty) return;
    if (seen.add(clean.toLowerCase())) out.add(clean);
  }

  void addTokenRows(dynamic rows) {
    if (rows is! Iterable) return;
    for (final row in rows) {
      if (row is Map && row['type'] != 'punct') {
        final text = row['text'];
        if (text != null) addToken(text.toString());
      }
    }
  }

  void addTextTokens(String text) {
    for (final match in _wordPattern.allMatches(text)) {
      addToken(match.group(0)!);
    }
  }

  for (final lesson in lessonJsons) {
    addTokenRows(lesson['title']);
    final paragraphs = lesson['paragraphs'];
    if (paragraphs is Iterable) {
      for (final paragraph in paragraphs) {
        addTokenRows(paragraph);
      }
    }

    final exercises = lesson['exercises'];
    if (exercises is! Map) continue;

    final translate = exercises['translate'];
    if (translate is Iterable) {
      for (final row in translate) {
        if (row is Map && row['prompt'] != null) {
          addTextTokens(row['prompt'].toString());
        }
      }
    }

    final complete = exercises['complete'];
    if (complete is Iterable) {
      for (final row in complete) {
        if (row is! Map || row['segments'] is! Iterable) continue;
        addTextTokens(_completePrompt(row['segments'] as Iterable));
      }
    }

    final translateAnswer = exercises['translateAnswer'];
    if (translateAnswer is Iterable) {
      for (final row in translateAnswer) {
        if (row is! Map || row['parts'] is! Iterable) continue;
        for (final part in row['parts'] as Iterable) {
          if (part is Map && part['solvo'] != null) {
            addTextTokens(part['solvo'].toString());
          }
        }
      }
    }
  }

  return out;
}

const _suffixBlanks = {
  'a',
  'ad',
  'an',
  'aĵon',
  'ar',
  'as',
  'ebl',
  'ec',
  'ejo',
  'ej',
  'e',
  'estr',
  'ig',
  'iĝ',
  'ilo',
  'il',
  'in',
  'inda',
  'inde',
  'i',
  'jn',
  'ĵon',
  'n',
  'oj',
  'on',
  'o',
  'ujon',
  'uj',
  'ulin',
  'um',
  'u',
};

const _prefixBlanks = {'dis', 'ek', 'ge', 'mal', 're'};

String _completePrompt(Iterable segments) {
  final parts = <({bool blank, String text})>[];
  for (final segment in segments) {
    if (segment is! Map) continue;
    final blank = segment['kind'] == 'blank';
    final value = blank ? segment['solvo'] : segment['text'];
    if (value == null) continue;
    final text = value.toString();
    if (text.isEmpty) continue;
    parts.add((blank: blank, text: text));
  }

  final buffer = StringBuffer();
  for (var i = 0; i < parts.length; i++) {
    final part = parts[i];
    final attachLeft = part.blank
        ? _blankAttachesLeft(parts, i)
        : _previousBlankAttachesRight(parts, i);
    if (buffer.isNotEmpty &&
        !attachLeft &&
        _needsSpace(buffer.toString(), part.text)) {
      buffer.write(' ');
    }
    buffer.write(part.text);
  }
  return buffer.toString();
}

bool _blankAttachesLeft(List<({bool blank, String text})> parts, int index) {
  final part = parts[index];
  if (!part.blank) return false;
  final previous = _previousPart(parts, index);
  if (previous == null || !_endsWithWord(previous.text)) return false;
  if (part.text == 'ajn' && _lastWord(previous.text).toLowerCase() == 'iu') {
    return false;
  }
  return _suffixBlanks.contains(part.text.toLowerCase());
}

bool _previousBlankAttachesRight(
  List<({bool blank, String text})> parts,
  int index,
) {
  final previousIndex = _previousPartIndex(parts, index);
  if (previousIndex == null) return false;
  final previous = parts[previousIndex];
  if (!previous.blank || !_startsWithWord(parts[index].text)) return false;
  if (_prefixBlanks.contains(previous.text.toLowerCase())) return true;
  if (_blankAttachesLeft(parts, previousIndex)) {
    return _suffixBlanks.contains(_firstWord(parts[index].text).toLowerCase());
  }
  return false;
}

({bool blank, String text})? _previousPart(
  List<({bool blank, String text})> parts,
  int index,
) {
  final previousIndex = _previousPartIndex(parts, index);
  return previousIndex == null ? null : parts[previousIndex];
}

int? _previousPartIndex(List<({bool blank, String text})> parts, int index) {
  for (var i = index - 1; i >= 0; i--) {
    if (parts[i].text.isNotEmpty) return i;
  }
  return null;
}

bool _needsSpace(String left, String right) =>
    _endsWithWord(left) && _startsWithWord(right);

bool _endsWithWord(String text) =>
    text.isNotEmpty && _wordCharPattern.hasMatch(text[text.length - 1]);

bool _startsWithWord(String text) =>
    text.isNotEmpty && _wordCharPattern.hasMatch(text[0]);

String _lastWord(String text) {
  final matches = _wordPattern.allMatches(text).toList();
  return matches.isEmpty ? '' : matches.last.group(0)!;
}

String _firstWord(String text) {
  final match = _wordPattern.firstMatch(text);
  return match == null ? '' : match.group(0)!;
}

final _wordCharPattern = RegExp(r"[A-Za-zĈĉĜĝĤĥĴĵŜŝŬŭ]");

TokenResolution resolveToken(
  String surface,
  Map<String, List<String>> vocab,
  Dictionary dict,
) {
  final exact = vocab[surface];
  if (exact != null) {
    return TokenResolution(
      resolved: true,
      source: 'vocab:exact',
      headword: surface,
      glosses: exact,
    );
  }

  final lowerSurface = surface.toLowerCase();
  final lower = vocab[lowerSurface];
  if (lower != null) {
    return TokenResolution(
      resolved: true,
      source: 'vocab:lowercase',
      headword: lowerSurface,
      glosses: lower,
    );
  }

  final normalized = esperantigu(surface).toLowerCase();
  final candidates = <String>[];
  final seen = <String>{};
  for (final candidate in candidateHeadwords(normalized)) {
    if (seen.add(candidate)) candidates.add(candidate);
  }

  // Course vocab is authoritative, so do a full vocab pass over all candidates
  // before falling back to the bulk ESPDIC dictionary (whose own lookup expands
  // morphology and would otherwise win on an earlier candidate).
  for (final candidate in candidates) {
    final vocabHit = vocab[candidate] ?? vocab[candidate.toLowerCase()];
    if (vocabHit != null) {
      return TokenResolution(
        resolved: true,
        source: 'vocab:candidate',
        headword: candidate,
        glosses: vocabHit,
      );
    }
  }

  for (final candidate in candidates) {
    final dictHit = dict.lookup(candidate);
    if (dictHit != null) {
      return TokenResolution(
        resolved: true,
        source: 'dict:candidate',
        headword: dictHit.headword,
        glosses: [dictHit.gloss],
      );
    }
  }

  return const TokenResolution(
    resolved: false,
    source: 'unresolved',
    headword: null,
    glosses: [],
  );
}
