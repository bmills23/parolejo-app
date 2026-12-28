import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:esperanto12/audio/lesson_audio_controller.dart';
import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/word_timings.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/tabs/text_tab.dart';
import 'package:esperanto12/ui/widgets/clickable_word.dart';

import 'support/fake_audio_engine.dart';
import 'support/fake_clip_player.dart';

class _FakeAudioController implements LessonAudioController {
  final calls = <String>[];
  final wordPositions = StreamController<Duration>.broadcast();

  @override
  Stream<Duration> get wordPositionStream => wordPositions.stream;

  @override
  int? loadedLesson;

  @override
  Stream<Duration?> get durationStream => const Stream.empty();

  @override
  Stream<bool> get playingStream => const Stream.empty();

  @override
  Stream<Duration> get positionStream => const Stream.empty();

  @override
  Duration get position => Duration.zero;

  @override
  Stream<double> get speedStream => const Stream.empty();

  @override
  Stream<bool> get loopStream => const Stream.empty();

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> setLoop(bool loop) async {}

  @override
  void forgetLesson() => loadedLesson = null;

  @override
  Future<void> loadLesson(int index, String title) async {
    loadedLesson = index;
  }

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek:${position.inMilliseconds}');
}

final _timings = WordTimings.fromJson({
  'tokens': [
    {'i': 0, 'text': 'amiko', 'startMs': 1000, 'endMs': 1500},
    {'i': 1, 'text': '\u0109u', 'startMs': 1500, 'endMs': 1800},
  ],
});

Lesson _lesson() => Lesson.fromJson({
  'index': 1,
  'titleText': 'L1',
  'grammar': '',
  'imageAlt': 'Junulo sidas ĉe skribotablo.',
  'title': [],
  'paragraphs': [
    [
      {
        'type': 'word',
        'morphemes': ['am', 'i', 'k', 'o'],
        'text': 'amiko',
      },
      {'type': 'punct', 'text': ','},
      {
        'type': 'word',
        'morphemes': ['cxu'],
        'text': '\u0109u',
      },
      {'type': 'punct', 'text': '?'},
    ],
  ],
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

Finder _highlightAncestor(Finder wordText, Color color) {
  return find.ancestor(
    of: wordText,
    matching: find.byWidgetPredicate((widget) {
      if (widget is! DecoratedBox) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration &&
          decoration.color == color &&
          decoration.borderRadius == BorderRadius.circular(4);
    }),
  );
}

void main() {
  Widget harness({String? highlightWord, List<Override>? overrides}) {
    return ProviderScope(
      overrides:
          overrides ??
          [
            audioHandlerProvider.overrideWithValue(_FakeAudioController()),
            wordAudioProvider.overrideWith(
              (ref) async => const <String, String>{},
            ),
            dictionaryProvider.overrideWith(
              (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
            ),
          ],
      child: MaterialApp(
        home: Scaffold(
          body: TextTab(
            lesson: _lesson(),
            lookup: (_) => null,
            highlightWord: highlightWord,
          ),
        ),
      ),
    );
  }

  testWidgets('highlight word renders the matching text token emphasized', (
    tester,
  ) async {
    await tester.pumpWidget(harness(highlightWord: 'cxu'));
    await tester.pumpAndSettle();

    final wordText = find.descendant(
      of: find.byType(ClickableWord),
      matching: find.text('\u0109u'),
    );
    final color = Theme.of(
      tester.element(wordText),
    ).colorScheme.primaryContainer;

    expect(_highlightAncestor(wordText, color), findsOneWidget);
  });

  testWidgets('the lesson picture is described for screen readers', (
    tester,
  ) async {
    await tester.pumpWidget(harness(highlightWord: 'amiko'));
    await tester.pumpAndSettle();
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.semanticLabel, 'Junulo sidas ĉe skribotablo.');
  });

  testWidgets('lesson text honors the textScaleProvider', (tester) async {
    await tester.pumpWidget(
      harness(
        highlightWord: 'amiko',
        overrides: [
          audioHandlerProvider.overrideWithValue(_FakeAudioController()),
          wordAudioProvider.overrideWith(
            (ref) async => const <String, String>{},
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
          textScaleProvider.overrideWith((ref) => 1.5),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final hint = find.text('Tap any word to see its translation.');
    expect(hint, findsOneWidget);
    expect(MediaQuery.textScalerOf(tester.element(hint)).scale(10), 15.0);
  });

  group('narrated words', () {
    late _FakeAudioController audio;
    late FakeClipPlayer clips;

    Future<void> pump(
      WidgetTester tester, {
      WordTimings? timings,
      LessonAudioController? controller,
    }) async {
      await tester.binding.setSurfaceSize(const Size(900, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      audio = _FakeAudioController();
      clips = FakeClipPlayer();
      await tester.pumpWidget(
        harness(
          overrides: [
            audioHandlerProvider.overrideWithValue(controller ?? audio),
            wordClipPlayerProvider.overrideWithValue(clips),
            wordAudioProvider.overrideWith(
              (ref) async => const {'amiko': 'words/x.m4a'},
            ),
            wordTimingsProvider.overrideWith(
              (ref, lesson) async => timings ?? _timings,
            ),
            dictionaryProvider.overrideWith(
              (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      audio.calls.clear();
    }

    testWidgets('"Play from here" starts the lesson at the tapped word', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('\u0109u'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play from here'));
      await tester.pumpAndSettle();

      expect(audio.calls, ['seek:1500', 'play']);
      expect(find.text('Play from here'), findsNothing); // sheet closed
    });

    testWidgets('"Play from here" does not start a lesson opened meanwhile', (
      tester,
    ) async {
      final slow = Completer<void>();
      final engine = FakeAudioEngine()..loading = slow;
      final handler = LessonAudioHandler(player: engine);
      await pump(tester, controller: handler);
      await tester.tap(find.text('\u0109u'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play from here'));
      await tester.pumpAndSettle();
      unawaited(handler.loadLesson(3, 'Tri'));
      slow.complete();
      await tester.pumpAndSettle();

      expect(handler.loadedLesson, 3);
      expect(engine.playing, isFalse);
      expect(engine.calls, isNot(contains('seek 1')));
      await handler.pause();
      await tester.pumpAndSettle();
    });

    testWidgets('"Hear the word" plays only that word from the recording', (
      tester,
    ) async {
      await pump(tester);
      await tester.tap(find.text('amiko'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hear the word'));
      await tester.pumpAndSettle();

      expect(audio.calls, ['pause']);
      expect(clips.calls, ['assets/audio/01.m4a 970-1500']);
      expect(find.text('Play from here'), findsOneWidget); // sheet stays
    });

    testWidgets('long-press says the word without opening the sheet', (
      tester,
    ) async {
      await pump(tester);
      await tester.longPress(find.text('amiko'));
      await tester.pumpAndSettle();
      expect(clips.calls, ['assets/audio/01.m4a 970-1500']);
      expect(find.text('Play from here'), findsNothing);
    });

    testWidgets('the word being spoken is highlighted as the lesson plays', (
      tester,
    ) async {
      await pump(tester);
      final color = Theme.of(
        tester.element(find.text('amiko')),
      ).colorScheme.tertiaryContainer;
      expect(_highlightAncestor(find.text('amiko'), color), findsNothing);

      audio.wordPositions.add(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(_highlightAncestor(find.text('amiko'), color), findsOneWidget);

      audio.wordPositions.add(const Duration(milliseconds: 1600));
      await tester.pumpAndSettle();
      expect(_highlightAncestor(find.text('amiko'), color), findsNothing);
      expect(_highlightAncestor(find.text('\u0109u'), color), findsOneWidget);
    });

    testWidgets('timings for other words are ignored, falling back to clips', (
      tester,
    ) async {
      await pump(
        tester,
        timings: WordTimings.fromJson({
          'tokens': [
            {'i': 0, 'text': 'alia', 'startMs': 0, 'endMs': 100},
          ],
        }),
      );
      await tester.tap(find.text('amiko'));
      await tester.pumpAndSettle();
      expect(find.text('Play from here'), findsNothing);
      await tester.tap(find.text('Hear the word'));
      await tester.pumpAndSettle();
      expect(clips.calls, ['words/x.m4a']);
    });
  });

  group('follow the spoken word', () {
    // 40 paragraphs of 6 words, each word 100 ms long.
    const perParagraph = 6, paragraphs = 40;
    String w(int i) => 'vorto$i';
    final long = Lesson.fromJson({
      'index': 1,
      'titleText': 'L1',
      'grammar': '',
      'imageAlt': '',
      'title': [],
      'paragraphs': [
        for (var p = 0; p < paragraphs; p++)
          [
            for (var k = 0; k < perParagraph; k++)
              {
                'type': 'word',
                'morphemes': [w(p * perParagraph + k)],
                'text': w(p * perParagraph + k),
              },
          ],
      ],
      'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
    });
    final timings = WordTimings.fromJson({
      'tokens': [
        for (var i = 0; i < paragraphs * perParagraph; i++)
          {'i': i, 'text': w(i), 'startMs': i * 100, 'endMs': i * 100 + 90},
      ],
    });
    Duration at(int word) => Duration(milliseconds: word * 100 + 40);

    late _FakeAudioController audio;

    Future<ScrollPosition> pump(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      audio = _FakeAudioController()..loadedLesson = 1;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            audioHandlerProvider.overrideWithValue(audio),
            wordClipPlayerProvider.overrideWithValue(FakeClipPlayer()),
            wordAudioProvider.overrideWith((ref) async => const {}),
            wordTimingsProvider.overrideWith((ref, lesson) async => timings),
            dictionaryProvider.overrideWith(
              (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: TextTab(lesson: long, lookup: (_) => null),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return Scrollable.of(tester.element(find.text(w(0)))).position;
    }

    bool onScreen(WidgetTester tester, int word) {
      final rect = tester.getRect(find.text(w(word)));
      return rect.top >= 0 && rect.bottom <= 800;
    }

    testWidgets('scrolls to keep the spoken word visible', (tester) async {
      final position = await pump(tester);
      expect(position.pixels, 0);
      audio.wordPositions.add(at(200));
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));
      expect(onScreen(tester, 200), isTrue);
    });

    testWidgets('does not scroll while the learner scrolls', (tester) async {
      final position = await pump(tester);
      await tester.drag(find.text(w(6)), const Offset(0, -150));
      await tester.pump(const Duration(milliseconds: 100));
      final held = position.pixels;
      audio.wordPositions.add(at(200));
      await tester.pump(const Duration(seconds: 1));
      expect(position.pixels, held);

      await tester.pump(const Duration(seconds: 5));
      audio.wordPositions.add(at(210));
      await tester.pumpAndSettle();
      expect(onScreen(tester, 210), isTrue);
    });

    testWidgets('a visible spoken word does not move the page', (tester) async {
      final position = await pump(tester);
      audio.wordPositions.add(at(1));
      await tester.pumpAndSettle();
      expect(position.pixels, 0);
    });

    // The last words are inside the follow margin even with the text scrolled
    // to its end, so each of them asks to be scrolled to.
    group('does not undo a move to another tab', () {
      const last = paragraphs * perParagraph - 2;

      Future<TabController> pumpTabs(WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        audio = _FakeAudioController()..loadedLesson = 1;
        final tabs = TabController(length: 2, vsync: tester);
        addTearDown(tabs.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              audioHandlerProvider.overrideWithValue(audio),
              wordClipPlayerProvider.overrideWithValue(FakeClipPlayer()),
              wordAudioProvider.overrideWith((ref) async => const {}),
              wordTimingsProvider.overrideWith((ref, lesson) async => timings),
              dictionaryProvider.overrideWith(
                (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: TabBarView(
                  controller: tabs,
                  children: [
                    TextTab(lesson: long, lookup: (_) => null),
                    const Text('Grammar page'),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        audio.wordPositions.add(at(last));
        await tester.pumpAndSettle();
        expect(onScreen(tester, last), isTrue);
        return tabs;
      }

      testWidgets('by a tap', (tester) async {
        final tabs = await pumpTabs(tester);
        tabs.animateTo(1);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        audio.wordPositions.add(at(last + 1));
        await tester.pumpAndSettle();
        expect(tabs.index, 1);
        expect(find.text('Grammar page'), findsOneWidget);
      });

      testWidgets('by a swipe', (tester) async {
        final tabs = await pumpTabs(tester);
        final swipe = await tester.startGesture(const Offset(350, 400));
        await swipe.moveBy(const Offset(-40, 0));
        await swipe.moveBy(const Offset(-220, 0));
        await tester.pump();
        audio.wordPositions.add(at(last + 1));
        await tester.pump(const Duration(milliseconds: 50));
        await swipe.moveBy(const Offset(-20, 0));
        await swipe.up();
        await tester.pumpAndSettle();
        expect(tabs.index, 1);
      });
    });
  });
}
