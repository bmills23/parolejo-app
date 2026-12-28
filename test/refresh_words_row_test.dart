import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/data/review_store.dart';
import 'package:esperanto12/logic/refresh_schedule.dart';
import 'package:esperanto12/logic/reminder_plan.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/state/refresh_providers.dart';
import 'package:esperanto12/ui/refresh_screen.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_clip_player.dart';
import 'support/roboto.dart';

final now = DateTime(2027, 1, 20, 18);

void main() {
  setUpAll(loadRoboto);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  Future<void> pumpWords(WidgetTester tester, double scale) async {
    await tester.binding.setSurfaceSize(const Size(360, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await ReviewStore().save(markDone(3, DateTime(2027, 1, 1)));
    await ReviewStore().saveReminder(
      const ReminderState(permissionAsked: true),
    );
    final audio = FakeLessonAudioController();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(audio),
          wordClipPlayerProvider.overrideWithValue(
            FakeClipPlayer(log: audio.calls),
          ),
          clockProvider.overrideWithValue(() => now),
          refreshRandomProvider.overrideWith((ref) => Random(1)),
        ],
        child: const MaterialApp(home: RefreshScreen(lesson: 3)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Show meaning'), findsWidgets);
  }

  for (final scale in [1.5, 2.0]) {
    testWidgets('the words step fits 360 px at text scale $scale', (
      tester,
    ) async {
      await pumpWords(tester, scale);
      expect(tester.takeException(), isNull);
      for (final button in find.text('Show meaning').evaluate()) {
        final box = button.renderObject! as RenderBox;
        expect(
          box.localToGlobal(Offset(box.size.width, 0)).dx,
          lessThanOrEqualTo(360),
        );
      }
    });
  }

  testWidgets('at normal size the word, speaker and button share one line', (
    tester,
  ) async {
    await pumpWords(tester, 1);
    expect(tester.takeException(), isNull);
    final speakers = find.byIcon(Icons.volume_up);
    final buttons = find.text('Show meaning');
    expect(speakers, findsNWidgets(buttons.evaluate().length));
    for (var i = 0; i < buttons.evaluate().length; i++) {
      expect(
        tester.getCenter(buttons.at(i)).dy,
        moreOrLessEquals(tester.getCenter(speakers.at(i)).dy, epsilon: 1),
      );
      // The button stays at the right edge of the card.
      expect(tester.getTopRight(buttons.at(i)).dx, greaterThan(300));
    }
  });
}
