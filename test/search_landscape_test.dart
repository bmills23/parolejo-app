import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/logic/search_index.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/search_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    Size size, {
    double keyboard = 0,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          searchIndexProvider.overrideWith(
            (ref) async => [
              for (var i = 10; i < 40; i++)
                SearchEntry('amiko$i', ['friend $i'], const [1]),
            ],
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
        ],
        child: const MaterialApp(home: SearchScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> search(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  testWidgets('results can be reached in landscape with the keyboard open', (
    tester,
  ) async {
    await pump(tester, const Size(844, 390), keyboard: 220);
    await search(tester, 'amiko');
    expect(tester.takeException(), isNull);

    await tester.dragFrom(const Offset(420, 140), const Offset(0, -150));
    await tester.pumpAndSettle();
    expect(find.byType(ListTile).hitTestable(), findsWidgets);
    expect(
      tester.getRect(find.byType(ListTile).first).top,
      lessThan(390 - 220 - 40),
    );
    expect(tester.takeException(), isNull);

    // The query is still there after the field scrolled away and back.
    await tester.dragFrom(const Offset(420, 100), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'amiko'), findsOneWidget);
  });

  testWidgets('no matches can be read in landscape with the keyboard open', (
    tester,
  ) async {
    await pump(tester, const Size(844, 390), keyboard: 220);
    await search(tester, 'zzz');
    expect(tester.takeException(), isNull);
    final message = find.textContaining('No course matches');
    await tester.scrollUntilVisible(
      message,
      50,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(message.hitTestable(), findsOneWidget);
  });

  testWidgets('portrait shows the controls with results under them', (
    tester,
  ) async {
    await pump(tester, const Size(390, 844));
    await search(tester, 'amiko');
    final controls = tester.getRect(find.text('Course'));
    final first = tester.getRect(find.byType(ListTile).first);
    expect(first.top, greaterThan(controls.bottom));
    expect(find.byType(ListTile).hitTestable(), findsAtLeastNWidgets(5));
    expect(tester.takeException(), isNull);
  });
}
