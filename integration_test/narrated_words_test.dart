import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:esperanto12/main.dart' as app;
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/widgets/clickable_word.dart';

/// On a real device or simulator: the word sheet, "Play from here" with the
/// real audio engine, and the spoken-word highlight. Screenshots go to the
/// driver's output folder.
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/narrated_words_test.dart -d DEVICE_ID
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('play from a word, and the highlight follows the narrator', (
    tester,
  ) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    if (find.text('English').evaluate().isNotEmpty) {
      await tester.tap(find.text('English').first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Amiko Marko').first);
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // "sportisto" is the 9th word of lesson 1; the narrator says it at ~12.3 s.
    final word = find.descendant(
      of: find.byType(ClickableWord),
      matching: find.text('sportisto'),
    );
    await tester.ensureVisible(word.first);
    await tester.tap(word.first);
    await tester.pumpAndSettle();
    expect(find.text('Hear the word'), findsOneWidget);
    // Android captures the Flutter surface only after this switch.
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
    await tester.pump();
    await binding.takeScreenshot('narrated-01-sheet');

    await tester.tap(find.text('Hear the word'));
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.text('Play from here'));
    await tester.pump(const Duration(milliseconds: 700));
    await binding.takeScreenshot('narrated-02-playing');

    final audio = ProviderScope.containerOf(
      tester.element(find.byType(ClickableWord).first),
    ).read(audioHandlerProvider);
    final at = audio.position;
    final highlighted = tester
        .widgetList<ClickableWord>(find.byType(ClickableWord))
        .where((w) => w.index != null && w.spokenIndex?.value == w.index)
        .map((w) => w.word.text)
        .toList();
    debugPrint(
      'NARRATED position=${at.inMilliseconds}ms highlighted=$highlighted',
    );
    expect(at.inMilliseconds, inInclusiveRange(12200, 13800));
    expect(highlighted, ['sportisto']);
    await audio.pause();
  });
}
