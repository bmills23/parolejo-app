import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The scanner lives in tool/, outside the app package.
// ignore: avoid_relative_lib_imports
import '../tool/lib/profanity.dart';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// The bundled exercise answers: no vulgar words, and every correction in
/// tool/data/exercise_overrides.json is what the app ships.
void main() {
  test('no English exercise has a vulgar word', () {
    for (final dir in [
      'assets/content/lessons',
      'assets/content/lang/en/lessons',
    ]) {
      for (var i = 1; i <= 12; i++) {
        final path = '$dir/${'$i'.padLeft(2, '0')}.json';
        final flags = scanEntries(
          exerciseEntries([_json(path)]),
        ).where((f) => f.reason.startsWith('english:'));
        expect(flags, isEmpty, reason: path);
      }
    }
  });

  test('the vulgar answers for virinaĉo are gone in every language', () {
    const removed = {
      'cs': 'mrcha',
      'da': 'kælling',
      'de': 'Schlampe',
      'en': 'bitch',
      'es': 'mujerzuela',
      'hu': 'ringyó',
      'id': 'jalang',
      'ms': 'jalang',
      'pt': 'rameira',
      'sk': 'mrcha',
      'tr': 'fahişe',
      'vi': 'đĩ',
      'zh': '婊子',
      'zh-tw': '婊子',
    };
    removed.forEach((lang, word) {
      final row = _translateRows(
        'assets/content/lang/$lang/lessons/12.json',
      )[8];
      expect(row['prompt'], 'virinaĉo', reason: lang);
      expect(row['solvo'], isNot(contains(word)), reason: lang);
      expect(row['solvo'], isNotEmpty, reason: lang);
    });
  });

  test('the bundled lessons carry every exercise correction', () {
    final overrides = _json('tool/data/exercise_overrides.json');
    expect(overrides, isNotEmpty);
    overrides.forEach((lang, lessons) {
      (lessons as Map).forEach((lesson, rows) {
        final paths = [
          'assets/content/lang/$lang/lessons/$lesson.json',
          if (lang == 'en') 'assets/content/lessons/$lesson.json',
        ];
        (rows as Map).forEach((prompt, solvo) {
          for (final path in paths) {
            final row = _translateRows(
              path,
            ).singleWhere((r) => r['prompt'] == prompt);
            expect(row['solvo'], solvo, reason: '$path $prompt');
          }
        });
      });
    });
  });
}

List _translateRows(String path) =>
    (_json(path)['exercises'] as Map)['translate'] as List;
