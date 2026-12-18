import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/ui/tabs/new_words_tab.dart';

void main() {
  testWidgets('New words shows full word form, not the bare stem', (
    tester,
  ) async {
    final lesson = Lesson.fromJson({
      'index': 1,
      'titleText': 'T',
      'grammar': '',
      'title': [],
      'paragraphs': [
        [
          {
            'type': 'word',
            'morphemes': ['amik', 'o'],
            'text': 'amiko',
          },
          {'type': 'punct', 'text': '.'},
        ],
      ],
      'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
    });

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: NewWordsTab(
              lesson: lesson,
              lookup: (k) => k == 'amik' ? ['friend'] : null,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('amiko'), findsOneWidget); // full form shown
    expect(find.text('amik'), findsNothing); // bare stem not shown
    expect(find.text('friend'), findsOneWidget); // translation via stem lookup
  });
}
