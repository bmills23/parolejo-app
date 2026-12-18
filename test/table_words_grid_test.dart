import 'package:esperanto12/ui/widgets/table_words_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pumpGrid(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: TableWordsGrid(data: _tableWordsData())),
      ),
    );
    await tester.pump();
  }

  testWidgets('stem column stays put while endings scroll', (tester) async {
    await pumpGrid(tester);

    final stemFinder = find.text('ki-');
    final rightCellFinder = find.text('kio');
    final stemBefore = tester.getTopLeft(stemFinder);
    final rightCellBefore = tester.getTopLeft(rightCellFinder);

    await tester.drag(rightCellFinder, const Offset(-200, 0));
    await tester.pump();

    final stemAfter = tester.getTopLeft(stemFinder);
    final rightCellAfter = tester.getTopLeft(rightCellFinder);

    expect(stemAfter, stemBefore);
    expect(rightCellAfter.dx, lessThan(rightCellBefore.dx));
  });

  testWidgets('cells are not tappable', (tester) async {
    await pumpGrid(tester);

    await tester.tap(find.text('kio'));
    await tester.pumpAndSettle();

    expect(find.byType(BottomSheet), findsNothing);
  });
}

Map<String, dynamic> _tableWordsData() {
  final rows = [
    {'stem': 'ki', 'meaning': 'question'},
    {'stem': 'ti', 'meaning': 'that'},
  ];
  final cols = [
    {'ending': 'o', 'meaning': 'thing'},
    {'ending': 'u', 'meaning': 'person'},
    {'ending': 'a', 'meaning': 'kind'},
    {'ending': 'e', 'meaning': 'place'},
    {'ending': 'am', 'meaning': 'time'},
    {'ending': 'om', 'meaning': 'amount'},
  ];
  final cells = <String, Map<String, Map<String, String>>>{};

  for (final row in rows) {
    final stem = row['stem']!;
    cells[stem] = {
      for (final col in cols)
        col['ending']!: {
          'eo': '$stem${col['ending']}',
          'en': '${row['meaning']} ${col['meaning']}',
        },
    };
  }

  return {'rows': rows, 'cols': cols, 'cells': cells};
}
