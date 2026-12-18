import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/word_timings.dart';

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  final timings = WordTimings.fromJson({
    'tokens': [
      {'i': 0, 'text': 'Li', 'startMs': 1000, 'endMs': 1200},
      {'i': 1, 'text': 'estas', 'startMs': 1200, 'endMs': 1600},
      {'i': 2, 'text': 'Marko', 'startMs': 3000, 'endMs': 3500},
    ],
  });

  test('finds the word being spoken', () {
    expect(timings.indexAt(ms(0)), isNull);
    expect(timings.indexAt(ms(1000)), 0);
    expect(timings.indexAt(ms(1199)), 0);
    expect(timings.indexAt(ms(1200)), 1);
    expect(timings.indexAt(ms(3100)), 2);
  });

  test('holds a word briefly into a pause, then lets go', () {
    expect(timings.indexAt(ms(1700)), 1);
    expect(timings.indexAt(ms(2500)), isNull);
    expect(timings.indexAt(ms(9000)), isNull);
  });

  test('a clip takes in the fading tail but never the neighbouring word', () {
    final joined = timings.clip(0); // "estas" starts where "Li" ends
    expect(joined.end, ms(1200));
    final beforePause = timings.clip(1);
    expect(beforePause.start, ms(1200));
    expect(beforePause.end, ms(1720));
    final afterPause = timings.clip(2);
    expect(afterPause.start, ms(2970));
  });

  test('fits only a lesson with exactly these words', () {
    expect(timings.matches(['Li', 'estas', 'Marko']), isTrue);
    expect(timings.matches(['Li', 'estas']), isFalse);
    expect(timings.matches(['Li', 'estas', 'Ana']), isFalse);
  });

  group('bundled timings', () {
    for (var n = 1; n <= 12; n++) {
      final nn = n.toString().padLeft(2, '0');
      test('lesson $nn times every word of the text, in order', () {
        final timings = WordTimings.fromJson(
          jsonDecode(File('assets/content/align/$nn.json').readAsStringSync())
              as Map,
        );
        for (final path in [
          'assets/content/lessons/$nn.json',
          'assets/content/lang/en/lessons/$nn.json',
          'assets/content/lang/ja/lessons/$nn.json',
        ]) {
          final lesson = Lesson.fromJson(
            jsonDecode(File(path).readAsStringSync()) as Map,
          );
          final words = [
            for (final p in lesson.paragraphs)
              for (final w in p)
                if (!w.isPunct) w.text,
          ];
          expect(timings.matches(words), isTrue, reason: path);
        }
        var previous = Duration.zero;
        for (final w in timings.words) {
          expect(w.start, greaterThanOrEqualTo(previous), reason: w.text);
          expect(
            w.end - w.start,
            greaterThanOrEqualTo(ms(50)),
            reason: '${w.text} is too short to be a word',
          );
          previous = w.end;
        }
      });
    }
  });
}
