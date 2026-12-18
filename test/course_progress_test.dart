import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/logic/course_progress.dart';

void main() {
  group('nextUnfinishedLesson', () {
    test('fresh course starts at lesson 1', () {
      expect(nextUnfinishedLesson({}, 12), 1);
    });

    test('returns first not-done lesson even when later ones are done', () {
      // User finished 1, 2, and (out of order) 8.
      expect(nextUnfinishedLesson({1: true, 2: true, 8: true}, 12), 3);
    });

    test(
      'backtracking does not change the answer (pure function of flags)',
      () {
        expect(nextUnfinishedLesson({1: true, 2: true, 3: true}, 12), 4);
      },
    );

    test('all done returns null', () {
      expect(
        nextUnfinishedLesson({for (var i = 1; i <= 12; i++) i: true}, 12),
        isNull,
      );
    });

    test('doneCount counts only true flags', () {
      expect(doneCount({1: true, 2: false, 5: true}), 2);
    });
  });
}
