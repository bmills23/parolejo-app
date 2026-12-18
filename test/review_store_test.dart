import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('save and load a lesson state', () async {
    final store = ReviewStore();
    expect(await store.all(), isEmpty);
    final s = markDone(4, DateTime(2027, 1, 2, 9));
    await store.save(s);
    final all = await store.all();
    expect(all.keys, [4]);
    expect(all[4]!.doneAt, DateTime(2027, 1, 2, 9));
  });

  test('reminder defaults to disabled, 19:00, 0 ignored', () async {
    final r = await ReviewStore().reminder();
    expect(r.enabled, isFalse);
    expect(r.minutesOfDay, 19 * 60);
    expect(r.ignoredCount, 0);
  });

  test('reminder state round-trips', () async {
    final store = ReviewStore();
    final r = (await store.reminder()).copyWith(
      enabled: true,
      minutesOfDay: 480,
    );
    await store.saveReminder(r);
    final back = await store.reminder();
    expect(back.enabled, isTrue);
    expect(back.minutesOfDay, 480);
  });

  test('migrateLegacy staggers done lessons once', () async {
    final store = ReviewStore();
    final now = DateTime(2027, 1, 10, 9);
    await store.migrateLegacy({1: false, 2: true, 5: true}, now);
    final all = await store.all();
    expect(all.keys.toSet(), {2, 5});
    expect(dueLessons(all.values, now), [2]);
    expect(dueLessons(all.values, DateTime(2027, 1, 11)), [2, 5]);

    await store.migrateLegacy({
      2: true,
      5: true,
      7: true,
    }, DateTime(2027, 2, 1));
    final again = await store.all();
    expect(again.keys.toSet(), {2, 5});
    expect(again[2]!.doneAt, all[2]!.doneAt);
  });
}
