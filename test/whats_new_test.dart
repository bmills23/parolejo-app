import 'package:esperanto12/app_version.dart';
import 'package:esperanto12/data/settings_store.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/whats_new.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

void main() {
  setUp(resetAppFlowTest);

  testWidgets('after an update, What\'s new shows once and is remembered', (
    tester,
  ) async {
    await pumpAppFlow(
      tester,
      overrides: [lastSeenVersionProvider.overrideWith((ref) => '0.6.0')],
    );

    expect(find.text("What's new in $appVersion"), findsOneWidget);
    expect(find.textContaining('two-minute review'), findsOneWidget);
    expect(await SettingsStore().lastSeenVersion(), appVersion);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    expect(find.text("What's new in $appVersion"), findsNothing);
  });

  testWidgets('an install from before 0.6.0 sees this version\'s notes', (
    tester,
  ) async {
    await pumpAppFlow(
      tester,
      overrides: [lastSeenVersionProvider.overrideWith((ref) => null)],
    );
    expect(find.text("What's new in $appVersion"), findsOneWidget);
  });

  testWidgets('"All changes" opens the full list', (tester) async {
    await pumpAppFlow(
      tester,
      overrides: [lastSeenVersionProvider.overrideWith((ref) => '0.5.0')],
    );
    await tester.tap(find.text('All changes'));
    await tester.pumpAndSettle();

    expect(find.byType(ChangelogScreen), findsOneWidget);
    expect(find.textContaining('0.6.0  ·  '), findsOneWidget);
    expect(find.textContaining('0.5.0  ·  '), findsOneWidget);
  });

  testWidgets('nothing pops up when this version was already seen', (
    tester,
  ) async {
    await pumpAppFlow(tester);
    expect(find.textContaining("What's new"), findsNothing);
  });

  testWidgets('a fresh install skips What\'s new and records the version', (
    tester,
  ) async {
    await pumpAppFlow(
      tester,
      langChosen: false,
      overrides: [lastSeenVersionProvider.overrideWith((ref) => null)],
    );
    expect(find.textContaining("What's new"), findsNothing);
    expect(await SettingsStore().lastSeenVersion(), appVersion);
  });

  testWidgets("Settings lists the version and opens What's new", (
    tester,
  ) async {
    await pumpAppFlow(tester);
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();

    expect(find.text('Version $appVersion'), findsOneWidget);
    await tester.tap(find.text("What's new"));
    await tester.pumpAndSettle();
    expect(find.byType(ChangelogScreen), findsOneWidget);
  });
}
