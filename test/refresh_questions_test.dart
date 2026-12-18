import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/refresh_question.dart';

/// Words a question may use even if no story has them yet.
const questionWords = {
  'kiu', 'kio', 'kie', 'kiam', 'kiel', 'kial', 'kiom', 'kia', 'kies', 'ĉu', //
  'kiun', 'kion', 'kiuj', 'kiujn', 'kian', 'kien',
};

Lesson loadLesson(int n) => Lesson.fromJson(
  jsonDecode(
    File(
      'assets/content/lessons/${n.toString().padLeft(2, '0')}.json',
    ).readAsStringSync(),
  ),
);

List<String> words(Lesson l) => [
  for (final p in l.paragraphs)
    for (final w in p)
      if (!w.isPunct) w.text.toLowerCase(),
];

bool containsRun(List<String> haystack, List<String> needle) {
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    var ok = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

List<String> split(String s) => s
    .toLowerCase()
    .replaceAll(RegExp(r'[?.,!:;"«»]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList();

void main() {
  test('parses the schema', () {
    final parsed = parseRefreshQuestions('''
{"lessons": {"3": [{"id": "03-a", "question": "Kie?", "options": ["a", "b c", "d"],
 "answer": 1, "evidence": {"start": 4, "end": 9}, "reviewed": true}]}}''');
    final q = parsed[3]!.single;
    expect(q.id, '03-a');
    expect(q.question, 'Kie?');
    expect(q.options, ['a', 'b c', 'd']);
    expect(q.answer, 1);
    expect(q.evidenceStart, 4);
    expect(q.evidenceEnd, 9);
    expect(q.reviewed, isTrue);
  });

  group('bundled refresh_questions.json', () {
    final all = parseRefreshQuestions(
      File('assets/content/refresh_questions.json').readAsStringSync(),
    );
    final lessons = {for (var n = 1; n <= 12; n++) n: loadLesson(n)};

    test('every lesson 1-12 has exactly 3 questions with NN-a..c ids', () {
      expect(all.keys.toSet(), {for (var n = 1; n <= 12; n++) n});
      for (final e in all.entries) {
        final nn = e.key.toString().padLeft(2, '0');
        expect(e.value.map((q) => q.id), ['$nn-a', '$nn-b', '$nn-c']);
      }
    });

    test('exactly 3 options and answer in range', () {
      for (final q in all.values.expand((v) => v)) {
        expect(q.options, hasLength(3), reason: q.id);
        expect(q.answer, inInclusiveRange(0, 2), reason: q.id);
      }
    });

    test('options are verbatim story text', () {
      for (final e in all.entries) {
        final story = words(lessons[e.key]!);
        for (final q in e.value) {
          for (final o in q.options) {
            expect(
              containsRun(story, split(o)),
              isTrue,
              reason: '${q.id}: "$o"',
            );
          }
        }
      }
    });

    test('evidence is inside the text and contains the right option', () {
      for (final e in all.entries) {
        final story = words(lessons[e.key]!);
        for (final q in e.value) {
          expect(q.evidenceStart, greaterThanOrEqualTo(0), reason: q.id);
          expect(q.evidenceEnd, greaterThanOrEqualTo(q.evidenceStart));
          expect(q.evidenceEnd, lessThan(story.length), reason: q.id);
          final span = story.sublist(q.evidenceStart, q.evidenceEnd + 1);
          expect(
            containsRun(span, split(q.options[q.answer])),
            isTrue,
            reason: '${q.id}: ${span.join(' ')}',
          );
        }
      }
    });

    test('question words come from this or earlier lessons', () {
      final forms = <String>{};
      final stems = <String>{};
      for (var n = 1; n <= 12; n++) {
        for (final p in lessons[n]!.paragraphs) {
          for (final w in p) {
            if (w.isPunct) continue;
            forms.add(w.text.toLowerCase());
            for (var i = 1; i <= w.morphemes.length; i++) {
              stems.add(w.morphemes.take(i).join().toLowerCase());
            }
          }
        }
        for (final q in all[n]!) {
          for (final w in split(q.question)) {
            final ok =
                questionWords.contains(w) ||
                forms.contains(w) ||
                stems.any((s) => s.length >= 3 && w.startsWith(s));
            expect(ok, isTrue, reason: '${q.id}: "$w"');
          }
        }
      }
    });
  });
}
