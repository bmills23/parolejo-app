import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/lib/lesson_text.dart';

// The lesson texts are CC BY-ND: they must stay as upstream wrote them. The
// checksums in test/data/ were recorded from the upstream YAML, so this runs
// without that checkout. After a deliberate content sync, record them again:
//   dart run tool/lesson_text_checksums.dart <path to kurso-zagreba-metodo>
void main() {
  final record =
      jsonDecode(
            File('test/data/lesson_text_checksums.json').readAsStringSync(),
          )
          as Map;
  final checksums = (record['lessons'] as Map).cast<String, String>();

  test('the record names its upstream commit and covers 12 lessons', () {
    expect(record['commit'], matches(RegExp(r'^[0-9a-f]{40}$')));
    expect(checksums.keys, [
      for (var i = 1; i <= 12; i++) '$i'.padLeft(2, '0'),
    ]);
  });

  test('every bundled copy of every lesson text matches upstream', () {
    final folders = [
      'assets/content/lessons',
      for (final dir in Directory(
        'assets/content/lang',
      ).listSync().whereType<Directory>())
        '${dir.path}/lessons',
    ];
    expect(folders.length, greaterThan(30));
    final changed = <String>[];
    for (final folder in folders) {
      for (final entry in checksums.entries) {
        final path = '$folder/${entry.key}.json';
        final lesson = jsonDecode(File(path).readAsStringSync()) as Map;
        if (bundledTextChecksum(lesson) != entry.value) changed.add(path);
      }
    }
    expect(changed, isEmpty);
  });

  group('the checksum changes with the text', () {
    Map lesson() =>
        jsonDecode(File('assets/content/lessons/01.json').readAsStringSync())
            as Map;
    final recorded = checksums['01'];

    test('a changed word', () {
      final changed = lesson();
      final word = (changed['paragraphs'] as List).first.first as Map;
      word['text'] = 'Karlo';
      word['morphemes'] = ['Karlo'];
      expect(bundledTextChecksum(changed), isNot(recorded));
    });

    test('a word shown differently from its morphemes', () {
      final changed = lesson();
      ((changed['paragraphs'] as List).first.first as Map)['text'] = 'Karlo';
      expect(bundledTextChecksum(changed), isNot(recorded));
    });

    test('a dropped punctuation mark', () {
      final changed = lesson();
      ((changed['paragraphs'] as List).first as List).removeWhere(
        (t) => (t as Map)['type'] == 'punct',
      );
      expect(bundledTextChecksum(changed), isNot(recorded));
    });

    test('a changed title', () {
      final changed = lesson();
      changed['titleText'] = 'Amiko Karlo';
      expect(bundledTextChecksum(changed), isNot(recorded));
    });
  });
}
