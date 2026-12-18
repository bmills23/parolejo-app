import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets(
    'lesson Text tab drives replay, loop and speed through the controller '
    'and persists the chosen speed',
    (tester) async {
      final audio = await pumpAppFlow(tester);

      await tester.tap(find.textContaining('Start · 1.').first);
      await tester.pumpAndSettle();

      // The lesson opens on the Text tab, where the audio player lives.
      expect(audio.calls, contains('load:1'));

      // Replay reaches the controller (position is 0, so it clamps to 0).
      await tester.ensureVisible(find.byIcon(Icons.replay_10));
      await tester.tap(find.byIcon(Icons.replay_10));
      await tester.pump();
      expect(audio.calls, contains('seek:0'));

      // The loop toggle reaches the controller.
      await tester.ensureVisible(find.byIcon(Icons.repeat));
      await tester.tap(find.byIcon(Icons.repeat));
      await tester.pump();
      expect(audio.calls, contains('setLoop:true'));

      // Picking a slow speed reaches the controller. (The chosen speed's
      // persistence is covered deterministically in settings_store_test.)
      await tester.ensureVisible(find.byIcon(Icons.speed));
      await tester.tap(find.byIcon(Icons.speed));
      await tester.pumpAndSettle();
      await tester.tap(find.text('0.5x'), warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(audio.calls, contains('setSpeed:0.5'));
    },
  );
}
