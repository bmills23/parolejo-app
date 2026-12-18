import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/flashcards_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  // The whole-course deck is built from the lessons' glossaries, and the
  // screen shuffles it with a time-based seed. Override allLessonsProvider
  // with a single one-word lesson so the deck is exactly ['tablo'] and the
  // test cannot depend on real content or shuffle order.
  final lesson = Lesson.fromJson({
    'index': 1,
    'titleText': 'T',
    'grammar': '',
    'title': [],
    'paragraphs': [
      [
        {
          'type': 'word',
          'morphemes': ['tabl', 'o'],
          'text': 'tablo',
        },
      ],
    ],
    'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
  });

  testWidgets('card face shows a speaker icon when the word has a clip', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allLessonsProvider.overrideWith((ref) async => [lesson]),
          vocabProvider.overrideWith(
            (ref) async => {
              'tablo': ['table'],
            },
          ),
          wordAudioProvider.overrideWith(
            (ref) async => {'tablo': 'words/abc.mp3'},
          ),
        ],
        child: const MaterialApp(home: FlashcardsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
  });
}
