class _Candidate {
  final String text;
  final bool bare;

  const _Candidate(this.text, {this.bare = false});
}

/// Candidate lemmas for [w], most-specific first.
///
/// The order mirrors the donor lookup algorithm: the word as-is, accusative
/// `-n` stripped, plural `-j` stripped from those bases, then verb endings and
/// final part-of-speech vowels stripped to expose bare roots.
List<String> candidateLemmas(String w) => [
  for (final candidate in _candidates(w)) candidate.text,
];

/// Candidate ESPDIC headwords for [w], most-specific first.
///
/// ESPDIC cites verbs as infinitives and nouns, adjectives, and adverbs with
/// their part-of-speech vowels, so bare candidates also get `-i`, `-o`, `-a`,
/// and `-e` citation forms.
List<String> candidateHeadwords(String w) {
  final out = <String>[];
  final seen = <String>{};

  void add(String value) {
    if (seen.add(value)) out.add(value);
  }

  final candidates = _candidates(w);
  for (final candidate in candidates) {
    add(candidate.text);
  }
  for (final candidate in candidates) {
    if (!candidate.bare) continue;
    for (final suffix in const ['i', 'o', 'a', 'e']) {
      add('${candidate.text}$suffix');
    }
  }
  return out;
}

List<_Candidate> _candidates(String w) {
  final bases = <String>[w];
  if (w.length > 2 && w.endsWith('n')) {
    bases.add(w.substring(0, w.length - 1));
  }
  for (final b in List<String>.of(bases)) {
    if (b.length > 2 && b.endsWith('j')) {
      bases.add(b.substring(0, b.length - 1));
    }
  }

  final candidates = <_Candidate>[for (final b in bases) _Candidate(b)];
  for (final b in bases) {
    for (final ending in const ['as', 'is', 'os', 'us']) {
      if (b.length > ending.length + 1 && b.endsWith(ending)) {
        candidates.add(
          _Candidate(b.substring(0, b.length - ending.length), bare: true),
        );
      }
    }
    if (b.length > 2 && 'oaeiu'.contains(b[b.length - 1])) {
      candidates.add(_Candidate(b.substring(0, b.length - 1), bare: true));
    }
  }
  return candidates;
}
