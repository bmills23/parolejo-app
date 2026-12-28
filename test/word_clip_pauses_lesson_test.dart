import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/word_timings.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/text_tab.dart';
import 'package:esperanto12/ui/widgets/word_audio_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';
import 'support/fake_clip_player.dart';

final _lesson = Lesson.fromJson({
  'index': 1,
  'titleText': 'L1',
  'grammar': '',
  'imageAlt': '',
  'title': [],
  'paragraphs': [
    [
      {
        'type': 'word',
        'morphemes': ['amik', 'o'],
        'text': 'amiko',
      },
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

void main() {
  late List<String> calls;

  Future<void> pump(WidgetTester tester, Widget body) async {
    final audio = FakeLessonAudioController();
    addTearDown(audio.dispose);
    calls = audio.calls;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(audio),
          wordClipPlayerProvider.overrideWithValue(FakeClipPlayer(log: calls)),
          wordAudioProvider.overrideWith(
            (ref) async => const {'amiko': 'words/x.m4a'},
          ),
          wordTimingsProvider.overrideWith(
            (ref, lesson) async => WordTimings.none,
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
        ],
        child: MaterialApp(home: Scaffold(body: body)),
      ),
    );
    await tester.pumpAndSettle();
    calls.clear();
  }

  testWidgets('the speaker button pauses the lesson, then says the word', (
    tester,
  ) async {
    await pump(tester, const WordAudioButton(word: 'amiko'));
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(calls, ['pause', 'words/x.m4a']);
  });

  testWidgets('a word in a text without timings pauses the lesson too', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await pump(tester, TextTab(lesson: _lesson, lookup: (_) => null));
    await tester.longPress(find.text('amiko'));
    await tester.pumpAndSettle();
    expect(calls, ['pause', 'words/x.m4a']);
  });
}
