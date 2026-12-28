// The text of a lesson reduced to one string, so that the bundled copies can be
// compared with the upstream YAML by checksum. Word, morpheme and punctuation
// boundaries are kept; upstream's empty items (the spaces) are not.
import 'dart:convert';

import 'package:crypto/crypto.dart';

String _checksum(Iterable<String> lines) =>
    sha256.convert(utf8.encode(lines.join('\n'))).toString();

/// [titolo] and [paragrafoj] as parsed from `enhavo/netradukenda/tekstoj`:
/// a word is a list of morphemes, punctuation is a string, a space is null.
String upstreamTextChecksum(List titolo, List paragrafoj) => _checksum([
  for (final paragraph in [titolo, ...paragrafoj.whereType<List>()])
    [
      for (final token in paragraph)
        if (token != null)
          token is List ? token.map((m) => '$m').join('+') : '$token',
    ].join(' '),
]);

/// The same for a bundled lesson JSON. It also covers the two places where the
/// app holds the text a second time: each word's `text` and `titleText`.
String bundledTextChecksum(Map lesson) {
  String token(dynamic t) {
    final word = t as Map;
    if (word['type'] != 'word') return '${word['text']}';
    final morphemes = (word['morphemes'] as List).join('+');
    return word['text'] == morphemes.replaceAll('+', '')
        ? morphemes
        : '$morphemes≠${word['text']}';
  }

  final title = (lesson['title'] as List);
  final expectedTitle = title
      .map((w) => (w as Map)['text'])
      .join(' ')
      .replaceAll(' .', '')
      .trim();
  return _checksum([
    for (final paragraph in [title, ...lesson['paragraphs'] as List])
      (paragraph as List).map(token).join(' '),
    if (lesson['titleText'] != expectedTitle) '≠${lesson['titleText']}',
  ]);
}
