// STARTER wordlist for broker review, not final. This scanner is a first-pass
// report generator and must not be treated as a complete safety classifier.

typedef ProfanityEntry = ({String headword, String gloss});
typedef ProfanityFlag = ({String headword, String gloss, String reason});

const englishProfanityTerms = <String>{
  'arsehole',
  'bastard',
  'bitch',
  'blow job',
  'blowjob',
  'bollocks',
  'bullshit',
  'cock',
  'cocksucker',
  'cunt',
  'dick',
  'dildo',
  'dyke',
  'fag',
  'faggot',
  'fuck',
  'fucker',
  'fucking',
  'handjob',
  'motherfucker',
  'nigger',
  'porn',
  'porno',
  'pussy',
  'rape',
  'rapist',
  'shit',
  'shitty',
  'slut',
  'spic',
  'twat',
  'wank',
  'whore',
};

const esperantoVulgarRoots = <String>{
  'fek',
  'fik',
  'kac',
  'kak',
  'merd',
  'pis',
  'putin',
};

List<ProfanityFlag> scanEntries(Iterable<Object?> entries) {
  final flags = <ProfanityFlag>[];
  for (final entry in entries.map(_entryFromObject)) {
    for (final term in englishProfanityTerms) {
      if (_containsEnglishTerm(entry.gloss, term)) {
        flags.add((
          headword: entry.headword,
          gloss: entry.gloss,
          reason: 'english:$term',
        ));
      }
    }

    final lowerHeadword = entry.headword.toLowerCase();
    for (final root in esperantoVulgarRoots) {
      if (lowerHeadword.startsWith(root)) {
        flags.add((
          headword: entry.headword,
          gloss: entry.gloss,
          reason: 'esperanto-root:$root',
        ));
      }
    }
  }
  return flags;
}

ProfanityEntry _entryFromObject(Object? entry) {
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
  throw ArgumentError.value(entry, 'entry', 'Expected headword and gloss');
}

bool _containsEnglishTerm(String gloss, String term) {
  final escaped = RegExp.escape(term).replaceAll(r'\ ', r'\s+');
  return RegExp(r'\b' + escaped + r'\b', caseSensitive: false).hasMatch(gloss);
}
