import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/refresh_picker.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/word_extraction.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/refresh_question.dart';

Lesson load(int n, {String? lang}) {
  final nn = n.toString().padLeft(2, '0');
  final path = lang == null
      ? 'assets/content/lessons/$nn.json'
      : 'assets/content/lang/$lang/lessons/$nn.json';
  return Lesson.fromJson(jsonDecode(File(path).readAsStringSync()));
}

final vocab =
    (jsonDecode(File('assets/content/vocab.json').readAsStringSync()) as Map)
        .map(
          (k, v) => MapEntry(k as String, [
            for (final t in (v as Map)['t'] as List) '$t',
          ]),
        );
List<String>? lookup(String key) => vocab[key];

List<String> wordsOf(Lesson l) => [
  for (final p in l.paragraphs)
    for (final w in p)
      if (!w.isPunct) w.text,
];

void main() {
  final l1 = load(1), l2 = load(2), l3 = load(3);
  final spans3 = sentenceSpans(l3);

  RefreshQuestion q(String id, WordSpan evidence) => RefreshQuestion(
    id: id,
    question: 'Kio?',
    options: const ['a', 'b', 'c'],
    answer: 0,
    evidenceStart: evidence.start,
    evidenceEnd: evidence.end,
    reviewed: true,
  );

  final questions = [
    q('03-a', spans3[1]),
    q('03-b', spans3[4]),
    q('03-c', spans3[8]),
  ];
  final done3 = markDone(3, DateTime(2027, 1, 1));

  RefreshPlan pick({
    LessonReviewState? state,
    List<RefreshQuestion>? qs,
    int seed = 1,
  }) => pickRefresh(
    lesson: l3,
    earlier: [l1, l2],
    questions: qs ?? questions,
    state: state ?? done3,
    lookup: lookup,
    rng: Random(seed),
  );

  test('sentenceSpans covers every word once', () {
    for (final l in [l1, l3, load(12)]) {
      final spans = sentenceSpans(l);
      expect(spans.first.start, 0);
      expect(spans.last.end, wordsOf(l).length - 1);
      for (var i = 1; i < spans.length; i++) {
        expect(spans[i].start, spans[i - 1].end + 1);
        expect(spans[i].end, greaterThanOrEqualTo(spans[i].start));
      }
    }
  });

  test('introducedForms are new to this lesson', () {
    final forms = introducedForms(l3, [l1, l2]);
    final earlier = {
      for (final l in [l1, l2]) ...wordsOf(l).map((w) => w.toLowerCase()),
    };
    expect(forms, isNotEmpty);
    expect(forms.intersection(earlier), isEmpty);
  });

  test('listen never overlaps the question evidence', () {
    for (var seed = 0; seed < 50; seed++) {
      final p = pick(seed: seed);
      final e = p.question!;
      final overlaps =
          p.listen.start <= e.evidenceEnd && e.evidenceStart <= p.listen.end;
      expect(overlaps, isFalse, reason: 'seed $seed');
    }
  });

  test('avoids last sentence and last question', () {
    final first = pick();
    final state = recordRefresh(
      done3,
      DateTime(2027, 1, 2),
      wasDue: true,
      missedWords: const [],
      sentenceStart: first.listen.start,
      questionId: first.question!.id,
    );
    for (var seed = 0; seed < 20; seed++) {
      final next = pick(state: state, seed: seed);
      expect(next.listen.start, isNot(first.listen.start));
      expect(next.question!.id, isNot(first.question!.id));
    }
  });

  test('prefers the missed question and missed complete row', () {
    final state = recordRefresh(
      done3,
      DateTime(2027, 1, 2),
      wasDue: true,
      missedWords: const [],
      missedQuestionId: '03-c',
      missedCompleteRow: 2,
      sentenceStart: 0,
      questionId: '03-c',
    );
    for (var seed = 0; seed < 10; seed++) {
      final p = pick(state: state, seed: seed);
      expect(p.question!.id, '03-c');
      expect(p.completeRow, 2);
    }
  });

  test('no questions still gives a plan', () {
    final p = pick(qs: const []);
    expect(p.question, isNull);
    expect(p.words, isNotEmpty);
  });

  test(
    'words are inside the listen span, at most 4, distinct, translatable',
    () {
      final words = wordsOf(l3);
      final tokens = [
        for (final p in l3.paragraphs)
          for (final w in p)
            if (!w.isPunct) w,
      ];
      for (var seed = 0; seed < 30; seed++) {
        final p = pick(seed: seed);
        expect(p.words.length, inInclusiveRange(1, 4));
        final forms = p.words.map((i) => words[i].toLowerCase()).toSet();
        expect(forms.length, p.words.length);
        for (final i in p.words) {
          expect(i, inInclusiveRange(p.listen.start, p.listen.end));
          expect(translateWord(tokens[i], lookup), isNotNull);
        }
      }
    },
  );

  test('complete row index is valid in another course language', () {
    final de = load(3, lang: 'de');
    for (var seed = 0; seed < 10; seed++) {
      final p = pick(seed: seed);
      expect(p.completeRow, isNotNull);
      expect(p.completeRow!, lessThan(de.complete.length));
    }
  });

  test('reminderLine is a 4 to 12 word sentence from the story', () {
    final line = reminderLine(l1);
    final n = line.split(' ').length;
    expect(n, inInclusiveRange(4, 12));
    final story = wordsOf(l1).join(' ');
    final bare = line.replaceAll(RegExp(r'[.,!?;:]'), '');
    expect(story.contains(bare), isTrue, reason: line);
  });
}
