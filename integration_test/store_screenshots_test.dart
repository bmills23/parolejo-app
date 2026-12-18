import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:esperanto12/main.dart' as app;

/// Walks the main screens and captures store-listing screenshots.
/// Run with:
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/store_screenshots_test.dart -d DEVICE_ID
///
/// On a fresh install the app opens the first-run language picker; this
/// harness dismisses it (English) before screenshotting. Each tap is guarded
/// so a single missing finder does not abort the whole run.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shoot(WidgetTester tester, String name) async {
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    await binding.takeScreenshot(name);
  }

  Future<bool> tapText(
    WidgetTester tester,
    String text, {
    Duration settle = const Duration(seconds: 2),
  }) async {
    final finder = find.text(text);
    if (finder.evaluate().isEmpty) return false;
    await tester.tap(finder.first);
    await tester.pumpAndSettle(settle);
    return true;
  }

  testWidgets('capture store screenshots', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // Android requires converting the Flutter surface to an image before
    // binding.takeScreenshot will work; without it every shot throws.
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    // Fresh install opens the first-run language picker; choose English.
    await tapText(tester, 'English');

    await shoot(tester, '01-home');

    if (await tapText(tester, 'Amiko Marko')) {
      await shoot(tester, '02-lesson');
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    await tapText(tester, 'Practice');
    await shoot(tester, '03-flashcards');

    await tapText(tester, 'Dictionary');
    final field = find.byType(TextField);
    if (field.evaluate().isNotEmpty) {
      await tester.enterText(field.first, 'amiko');
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }
    await shoot(tester, '04-dictionary');

    await tapText(tester, 'Reference');
    await tapText(tester, 'Appendices');
    await shoot(tester, '05-appendices');
  });
}
