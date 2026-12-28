import 'answer_grammar.dart';
import 'morphology.dart';
import 'semantic_answer_index.dart';

const _xMap = {
  'cx': 'ĉ',
  'gx': 'ĝ',
  'jx': 'ĵ',
  'hx': 'ĥ',
  'sx': 'ŝ',
  'ux': 'ŭ',
  'Cx': 'Ĉ',
  'Gx': 'Ĝ',
  'Jx': 'Ĵ',
  'Hx': 'Ĥ',
  'Sx': 'Ŝ',
  'Ux': 'Ŭ',
};

const _leadingEnglishArticles = {'a', 'an', 'the'};

final _surroundingPunctuation = RegExp(
  r'''^[\s\.,!?:;"'()\[\]]+|[\s\.,!?:;"'()\[\]]+$''',
);
// Phone keyboards type curly apostrophes; the course content uses both kinds.
final _curlyApostrophe = RegExp('[\u2018\u2019\u02BC]');
final _whitespaceRun = RegExp(r'\s+');
final _anyWhitespace = RegExp(r'\s');

enum AnswerCheckMode { exact, eoContentWord, englishAnswer }

class AnswerCheckContext {
  final AnswerCheckMode mode;
  final SemanticAnswerIndex? answerIndex;
  final Map<String, Set<String>>? synonyms;
  final String? promptHeadword;

  const AnswerCheckContext.exact()
    : mode = AnswerCheckMode.exact,
      answerIndex = null,
      synonyms = null,
      promptHeadword = null;

  const AnswerCheckContext.eoContentWord({required this.synonyms})
    : mode = AnswerCheckMode.eoContentWord,
      answerIndex = null,
      promptHeadword = null;

  const AnswerCheckContext.englishAnswer({
    this.answerIndex,
    this.promptHeadword,
  }) : mode = AnswerCheckMode.englishAnswer,
       synonyms = null;
}

/// Converts x-system digraphs (cx, gx, ...) to Esperanto diacritics.
String esperantigu(String s) {
  var out = s;
  _xMap.forEach((k, v) => out = out.replaceAll(k, v));
  return out;
}

/// Layer 1 answer normalization.
String normalize(String s) {
  final converted = esperantigu(
    s.replaceAll(_curlyApostrophe, "'").trim().toLowerCase(),
  );
  final stripped = converted.replaceAll(_surroundingPunctuation, '');
  return stripped.replaceAll(_whitespaceRun, ' ').trim();
}

/// English-answer normalization: same as [normalize] but without x-system
/// conversion, so English words with cx/gx/ux digraphs are not mangled
/// (for example `auxiliary` stays `auxiliary`, not `aŭiliary`).
String normalizeEnglish(String s) {
  final lowered = s.replaceAll(_curlyApostrophe, "'").trim().toLowerCase();
  final stripped = lowered.replaceAll(_surroundingPunctuation, '');
  return stripped.replaceAll(_whitespaceRun, ' ').trim();
}

Set<String> englishAnswerLeniencyVariants(String value) {
  final normalized = normalizeEnglish(value);
  if (normalized.isEmpty) return const {};

  final variants = <String>{normalized};
  final withoutArticle = _withoutLeadingEnglishArticle(normalized);
  if (withoutArticle.isNotEmpty) {
    variants.add(withoutArticle);
  }

  if (withoutArticle.isNotEmpty && !withoutArticle.startsWith('to ')) {
    for (final article in _leadingEnglishArticles) {
      variants.add('$article $withoutArticle');
    }
  }

  if (normalized.startsWith('to ') && normalized.length > 3) {
    variants.add(normalized.substring(3));
  }

  variants.remove('');
  return variants;
}

String _withoutLeadingEnglishArticle(String value) {
  final parts = value.split(' ');
  if (parts.length <= 1) return value;
  if (!_leadingEnglishArticles.contains(parts.first)) return value;
  return parts.skip(1).join(' ');
}

/// True when [input] matches [solvo]; [solvo] may hold several answers
/// separated by " | ".
bool isCorrect(String input, String solvo, {AnswerCheckContext? context}) {
  final english = context?.mode == AnswerCheckMode.englishAnswer;
  final ni = english ? normalizeEnglish(input) : normalize(input);
  if (ni.isEmpty) return false;

  final candidates = english
      ? _solutionCandidatesEnglish(solvo)
      : _solutionCandidates(solvo);
  for (final candidate in candidates) {
    if (candidate == ni) return true;
    if (english && englishAnswerLeniencyVariants(candidate).contains(ni)) {
      return true;
    }
  }

  if (context == null) return false;

  if (context.mode == AnswerCheckMode.englishAnswer) {
    return _matchesIndexedEnglishVariant(ni, context);
  }

  if (context.mode == AnswerCheckMode.eoContentWord) {
    for (final candidate in _solutionCandidates(solvo)) {
      if (semanticMatch(ni, candidate, context)) return true;
    }
  }

  return false;
}

bool semanticMatch(String input, String solvo, AnswerCheckContext context) {
  if (context.mode != AnswerCheckMode.eoContentWord) return false;
  final synonyms = context.synonyms;
  if (synonyms == null || synonyms.isEmpty) return false;

  final left = normalize(input);
  final right = normalize(solvo);
  if (left.isEmpty || right.isEmpty) return false;
  if (_anyWhitespace.hasMatch(left) || _anyWhitespace.hasMatch(right)) {
    return false;
  }
  if (!isEligibleContentWord(left) || !isEligibleContentWord(right)) {
    return false;
  }
  if (isFunctionWordOrAffix(left) || isFunctionWordOrAffix(right)) return false;

  final leftSignature = grammarSignature(left);
  final rightSignature = grammarSignature(right);
  if (leftSignature == null || rightSignature == null) return false;
  if (leftSignature != rightSignature) return false;

  final leftBase = _synonymKey(left, synonyms);
  final rightBase = _synonymKey(right, synonyms);
  if (leftBase == null || rightBase == null) return false;
  return synonyms[leftBase]!.contains(rightBase);
}

String? _synonymKey(String surface, Map<String, Set<String>> synonyms) {
  for (final cand in candidateHeadwords(surface)) {
    if (synonyms.containsKey(cand)) return cand;
  }
  return null;
}

Set<String> _solutionCandidates(String solvo) {
  return <String>{
    solvo,
    ...solvo.split(RegExp(r'\s*\|\s*')),
  }.map(normalize).where((s) => s.isNotEmpty).toSet();
}

Set<String> _solutionCandidatesEnglish(String solvo) {
  return <String>{
    solvo,
    ...solvo.split(RegExp(r'\s*\|\s*')),
  }.map(normalizeEnglish).where((s) => s.isNotEmpty).toSet();
}

bool _matchesIndexedEnglishVariant(
  String normalizedInput,
  AnswerCheckContext context,
) {
  final index = context.answerIndex;
  final promptHeadword = context.promptHeadword;
  if (index == null || promptHeadword == null) return false;

  final promptKey = normalize(promptHeadword);
  if (promptKey.isEmpty) return false;

  final candidateHeadwordKeys = <String>{promptKey};
  if (!_anyWhitespace.hasMatch(promptKey)) {
    candidateHeadwordKeys.addAll(candidateHeadwords(promptKey));
  }

  for (final key in candidateHeadwordKeys) {
    final variants = index.eoToEnglishAnswerVariants[key];
    if (variants == null) continue;
    for (final variant in variants) {
      if (englishAnswerLeniencyVariants(variant).contains(normalizedInput)) {
        return true;
      }
    }
  }

  return false;
}
