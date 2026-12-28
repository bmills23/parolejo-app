import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/word.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/widgets/clickable_word.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const long = WordToken(
    isPunct: false,
    text: 'gelernantojn',
    morphemes: ['ge', 'lern', 'ant', 'o', 'j', 'n'],
  );
  const short = WordToken(isPunct: false, text: 'kaj', morphemes: ['kaj']);

  Future<void> open(WidgetTester tester, Size size, WordToken word) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ClickableWord(
              word: word,
              lookup: (key) => ['meaning of $key'],
              onSpeak: () {},
              onPlayFrom: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(word.text));
    await tester.pumpAndSettle();
  }

  for (final size in const [Size(360, 640), Size(320, 568), Size(640, 360)]) {
    testWidgets('every part of a long word can be reached at $size', (
      tester,
    ) async {
      await open(tester, size, long);
      expect(tester.takeException(), isNull);
      final sheet = tester.getRect(find.byType(BottomSheet));
      expect(sheet.height, lessThanOrEqualTo(size.height * 0.85 + 0.5));

      await tester.drag(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(SingleChildScrollView),
        ),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      final last = tester.getRect(find.text('meaning of n'));
      expect(last.bottom, lessThanOrEqualTo(size.height));
      expect(last.top, greaterThanOrEqualTo(sheet.top));
    });
  }

  testWidgets('the sheet of a short word stays small', (tester) async {
    await open(tester, const Size(360, 640), short);
    expect(tester.takeException(), isNull);
    // Its height before the sheet could scroll.
    expect(tester.getSize(find.byType(BottomSheet)).height, 200);
  });
}
