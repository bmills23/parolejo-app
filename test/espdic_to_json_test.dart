import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../tool/lib/espdic_to_json.dart';

void main() {
  group('line parsing', () {
    test('parseEspdicLine strips BOMs anywhere and trims fields', () {
      expect(parseEspdicLine('\uFEFF hu\uFEFFndo  :  d\uFEFFog  '), (
        headword: 'hundo',
        gloss: 'dog',
      ));
    });

    test('parseEspdicLine skips comments and blanks', () {
      expect(parseEspdicLine('# ESPDIC header'), isNull);
      expect(parseEspdicLine('   '), isNull);
    });

    test('parseEspdicLine parses the single separator', () {
      expect(parseEspdicLine('kato : cat'), (headword: 'kato', gloss: 'cat'));
    });

    test('parseEspdicLine rejects missing separators and empty fields', () {
      expect(parseEspdicLine('kato cat'), isNull);
      expect(parseEspdicLine('kato : '), isNull);
      expect(parseEspdicLine(' : cat'), isNull);
    });
  });

  group('entry merging', () {
    test('mergeEntries merges duplicate headwords with distinct glosses', () {
      final r = mergeEntries([
        (headword: 'hundo', gloss: 'dog'),
        (headword: 'hundo', gloss: 'hound'),
        (headword: 'hundo', gloss: 'dog'),
      ]);
      expect(r, [(headword: 'hundo', gloss: 'dog; hound')]);
    });

    test('mergeEntries sorts case-insensitively by headword', () {
      final r = mergeEntries([
        (headword: 'zebro', gloss: 'zebra'),
        (headword: 'Abelo', gloss: 'bee'),
        (headword: 'bela', gloss: 'beautiful'),
      ]);
      expect(r.map((e) => e.headword), ['Abelo', 'bela', 'zebro']);
    });
  });

  group('vetting', () {
    test('vetEntries distinguishes skipped comments from malformed lines', () {
      final longGloss = List.filled(501, 'x').join();
      final report = vetEntries([
        '# comment',
        '',
        'hundo dog',
        'kato : ',
        'hundo : dog',
        'hundo : dog',
        'Cx : x-system',
        'bad@ : at sign',
        'longa : $longGloss',
      ]);

      expect(report.totalEntries, 4);
      expect(report.skippedCommentOrBlankCount, 2);
      expect(report.malformedLineCount, 1);
      expect(report.malformedLines, ['hundo dog']);
      expect(report.emptyGlossCount, 1);
      expect(report.duplicateMergeCount, 1);
      expect(report.headwordCharsetOutliers, ['bad@']);
      expect(report.xSystemLeftoverSuspects, ['Cx']);
      expect(report.glossesLongerThan500Chars, [
        (headword: 'longa', gloss: longGloss),
      ]);
    });
  });

  group('encoding', () {
    test('encodeDictionary emits compact versioned pair JSON', () {
      expect(
        encodeDictionary([
          (headword: 'hundo', gloss: 'dog'),
          (headword: 'kato', gloss: 'cat'),
        ]),
        '{"v":1,"e":[["hundo","dog"],["kato","cat"]]}',
      );
    });
  });

  group('golden (requires generated assets)', () {
    test('dictionary contains ESPDIC canary entries', () {
      final f = File('assets/content/dictionary.json');
      if (!f.existsSync() || f.readAsStringSync().trim() == '{}') {
        return;
      }

      final json = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      expect(json['v'], 1);
      final entries = (json['e'] as List)
          .map((e) => e as List)
          .map((e) => MapEntry(e[0] as String, e[1] as String));
      final dictionary = Map.fromEntries(entries);

      expect(dictionary.length, greaterThan(60000));
      final canaries = <String, String>{
        'akvo': 'water',
        'amiko': 'friend',
        'amo': 'love',
        'bela': 'beautiful',
        'birdo': 'bird',
        'bona': 'good',
        'ĉevalo': 'horse',
        'domo': 'house',
        'dormi': 'sleep',
        'floro': 'flower',
        'frato': 'brother',
        'granda': 'large',
        'hundo': 'dog',
        'infano': 'child',
        'iri': 'go',
        'kato': 'cat',
        'labori': 'work',
        'legi': 'read',
        'lernejo': 'school',
        'lerni': 'learn',
        'libro': 'book',
        'lingvo': 'language',
        'manĝi': 'eat',
        'nokto': 'night',
        'pano': 'bread',
        'paroli': 'speak',
        'patrino': 'mother',
        'patro': 'father',
        'rapida': 'rapid',
        'skribi': 'write',
        'tago': 'day',
        'trinki': 'drink',
        'urbo': 'city',
        'veni': 'come',
        'verda': 'green',
        'vorto': 'word',
      };
      for (final c in canaries.entries) {
        expect(dictionary[c.key], contains(c.value), reason: c.key);
      }
    });
  });
}
