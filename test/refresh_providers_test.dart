import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/state/refresh_providers.dart';

const _source = '''
{"lessons": {"1": [
 {"id": "01-a", "question": "Kie?", "options": ["a","b","c"], "answer": 0,
  "evidence": {"start": 0, "end": 3}, "reviewed": true},
 {"id": "01-b", "question": "Kiu?", "options": ["a","b","c"], "answer": 1,
  "evidence": {"start": 4, "end": 8}, "reviewed": false}
]}}''';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  ProviderContainer container({required bool showUnreviewed}) {
    final c = ProviderContainer(
      overrides: [
        refreshQuestionsSourceProvider.overrideWith((ref) async => _source),
        showUnreviewedProvider.overrideWithValue(showUnreviewed),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('release build hides unreviewed questions', () async {
    final q = await container(
      showUnreviewed: false,
    ).read(refreshQuestionsProvider.future);
    expect(q[1]!.map((e) => e.id), ['01-a']);
  });

  test('debug build shows every question', () async {
    final q = await container(
      showUnreviewed: true,
    ).read(refreshQuestionsProvider.future);
    expect(q[1]!.map((e) => e.id), ['01-a', '01-b']);
  });

  test('setLessonDone records and clears the done date', () async {
    final now = DateTime(2027, 3, 1, 10);
    final c = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(c.dispose);
    final controller = c.read(refreshControllerProvider);

    await controller.setLessonDone(2, true);
    expect((await c.read(reviewStatesProvider.future))[2]!.doneAt, now);
    expect(await c.read(dueLessonsProvider.future), isEmpty);

    await controller.setLessonDone(2, false);
    expect((await c.read(reviewStatesProvider.future))[2]!.doneAt, isNull);
  });
}
