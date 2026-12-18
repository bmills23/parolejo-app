final _whitespaceRun = RegExp(r'\s+');
final _lettersOnly = RegExp(r'^[a-zĉĝĥĵŝŭ]+$');

const Set<String> functionWordsAndAffixes = {
  'al',
  'ajn',
  'ankoraŭ',
  'ankaŭ',
  'antaŭ',
  'apud',
  'aŭ',
  'baldaŭ',
  'ĉar',
  'ĉe',
  'ĉi',
  'ĉio',
  'ĉiom',
  'ĉion',
  'ĉiu',
  'ĉiuj',
  'ĉiun',
  'ĉu',
  'da',
  'de',
  'do',
  'dum',
  'ebl',
  'ec',
  'eg',
  'ej',
  'ek',
  'el',
  'em',
  'en',
  'estas',
  'et',
  'for',
  'ge',
  'ĝis',
  'iĝ',
  'ig',
  'il',
  'in',
  'ind',
  'inter',
  'ja',
  'je',
  'ju',
  'kaj',
  'ke',
  'kia',
  'kiam',
  'kie',
  'kiel',
  'kio',
  'kiom',
  'kion',
  'kiu',
  'kiuj',
  'kiun',
  'kun',
  'la',
  'li',
  'mal',
  'mem',
  'mi',
  'ne',
  'nek',
  'ni',
  'nun',
  'ol',
  'oni',
  'per',
  'pli',
  'plej',
  'po',
  'por',
  'post',
  'pri',
  'pro',
  're',
  'se',
  'sed',
  'sen',
  'ŝi',
  'sub',
  'super',
  'sur',
  'tamen',
  'tial',
  'tiam',
  'tie',
  'tiel',
  'tio',
  'tion',
  'tiu',
  'tiuj',
  'tiun',
  'tra',
  'tre',
  'tuj',
  'ul',
  'um',
  'vi',
};

class GrammarSignature {
  final String wordClass;
  final bool plural;
  final bool accusative;
  final String? verbEnding;

  const GrammarSignature({
    required this.wordClass,
    this.plural = false,
    this.accusative = false,
    this.verbEnding,
  });

  @override
  bool operator ==(Object other) {
    return other is GrammarSignature &&
        other.wordClass == wordClass &&
        other.plural == plural &&
        other.accusative == accusative &&
        other.verbEnding == verbEnding;
  }

  @override
  int get hashCode => Object.hash(wordClass, plural, accusative, verbEnding);

  @override
  String toString() {
    return 'GrammarSignature($wordClass, plural: $plural, accusative: $accusative, verbEnding: $verbEnding)';
  }
}

GrammarSignature? grammarSignature(String surfaceWord) {
  final word = _fold(surfaceWord);
  if (word.isEmpty || word.contains(' ') || !_lettersOnly.hasMatch(word)) {
    return null;
  }
  if (isFunctionWordOrAffix(word)) return null;

  for (final ending in const ['as', 'is', 'os', 'us']) {
    if (word.length > ending.length + 1 && word.endsWith(ending)) {
      return GrammarSignature(wordClass: 'verb', verbEnding: ending);
    }
  }

  if (word.length > 2 && word.endsWith('i')) {
    return const GrammarSignature(wordClass: 'verb', verbEnding: 'i');
  }
  if (word.length > 2 && word.endsWith('u')) {
    return const GrammarSignature(wordClass: 'verb', verbEnding: 'u');
  }

  var base = word;
  var accusative = false;
  var plural = false;

  if (base.length > 2 && base.endsWith('n')) {
    accusative = true;
    base = base.substring(0, base.length - 1);
  }
  if (base.length > 2 && base.endsWith('j')) {
    plural = true;
    base = base.substring(0, base.length - 1);
  }

  if (base.length <= 2) return null;

  final last = base[base.length - 1];
  if (last == 'o') {
    return GrammarSignature(
      wordClass: 'noun',
      plural: plural,
      accusative: accusative,
    );
  }
  if (last == 'a') {
    return GrammarSignature(
      wordClass: 'adjective',
      plural: plural,
      accusative: accusative,
    );
  }
  if (last == 'e') {
    return GrammarSignature(
      wordClass: 'adverb',
      plural: plural,
      accusative: accusative,
    );
  }

  return null;
}

String? citationPosForHeadword(String headword) {
  final word = _fold(headword);
  if (word.length <= 2) return null;
  if (word.endsWith('o')) return 'noun';
  if (word.endsWith('a')) return 'adjective';
  if (word.endsWith('e')) return 'adverb';
  if (word.endsWith('i')) return 'verb';
  return null;
}

bool isFunctionWordOrAffix(String word) {
  return functionWordsAndAffixes.contains(_fold(word));
}

bool isEligibleContentWord(String word) {
  final folded = _fold(word);
  if (folded.isEmpty || folded.contains(' ')) return false;
  if (isFunctionWordOrAffix(folded)) return false;
  return grammarSignature(folded) != null;
}

String _fold(String value) {
  return value.trim().toLowerCase().replaceAll(_whitespaceRun, ' ');
}
