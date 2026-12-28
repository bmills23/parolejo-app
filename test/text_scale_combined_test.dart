import 'package:esperanto12/logic/dictionary.dart';
import 'package:esperanto12/models/lesson.dart';
import 'package:esperanto12/models/reading_text.dart';
import 'package:esperanto12/models/word_timings.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/reading_screen.dart';
import 'package:esperanto12/ui/tabs/text_tab.dart';
import 'package:esperanto12/ui/widgets/combined_text_scaler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app_flow_harness.dart';

const _paragraphs = [
  [
    {
      'type': 'word',
      'morphemes': ['ge', 'lern', 'ant', 'o', 'j', 'n'],
      'text': 'gelernantojn',
    },
    {'type': 'punct', 'text': '.'},
  ],
];

final _lesson = Lesson.fromJson({
  'index': 1,
  'titleText': 'L1',
  'grammar': '',
  'imageAlt': '',
  'title': [],
  'paragraphs': _paragraphs,
  'exercises': {'translate': [], 'complete': [], 'translateAnswer': []},
});

final _reading = ReadingText.fromJson({
  'id': 't',
  'title': 'Provo',
  'level': 'B1',
  'series': '',
  'characterThread': '',
  'source': {
    'originalTitle': 'T',
    'author': 'A',
    'translator': null,
    'sourceUrl': 'https://e.org',
    'license': 'public-domain',
    'publicDomainBasis': 'died 1875',
    'adaptationNote': 'retelling',
  },
  'titleTokens': [],
  'paragraphs': _paragraphs,
  'audioAssetRef': null,
  'grammarNote': '',
});

/// Like Android 14's font sizes: large text grows less than small text.
class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();
  @override
  double scale(double fontSize) => fontSize < 20 ? fontSize * 2 : fontSize + 20;
  @override
  double get textScaleFactor => 2;
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    required TextScaler phone,
    required double app,
    double width = 900,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final audio = FakeLessonAudioController();
    addTearDown(audio.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioHandlerProvider.overrideWithValue(audio),
          wordAudioProvider.overrideWith((ref) async => const {}),
          wordTimingsProvider.overrideWith(
            (ref, lesson) async => WordTimings.none,
          ),
          dictionaryProvider.overrideWith(
            (ref) async => Dictionary.fromJson({'v': 1, 'e': const []}),
          ),
          textScaleProvider.overrideWith((ref) => app),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: phone),
            child: child!,
          ),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final screens = <String, Widget>{
    'lesson': Scaffold(
      body: TextTab(lesson: _lesson, lookup: (_) => null),
    ),
    'reading': ReadingScreen(reading: _reading, lookup: (_) => null),
  };

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final (phone, app, expected) in [
      (2.0, 1.0, 2.0),
      (1.0, 1.5, 1.5),
      (2.0, 1.5, 3.0),
    ]) {
      testWidgets('$name text at phone size $phone and app size $app', (
        tester,
      ) async {
        await pump(tester, screen, phone: TextScaler.linear(phone), app: app);
        final word = find.text('gelernantojn');
        final drawn = tester.widget<RichText>(
          find.descendant(of: word, matching: find.byType(RichText)),
        );
        expect(drawn.textScaler.scale(10), 10 * expected);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('a word wider than a phone wraps at the largest sizes', (
    tester,
  ) async {
    await pump(
      tester,
      screens['reading']!,
      phone: const TextScaler.linear(2),
      app: 1.5,
      width: 360,
    );
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.text('.')).right, lessThanOrEqualTo(360));
  });

  test('large text keeps the smaller growth the phone gives it', () {
    const scaler = CombinedTextScaler(_NonlinearScaler(), 1.5);
    expect(scaler.scale(10), 30);
    expect(scaler.scale(40), 90);
    expect(scaler, const CombinedTextScaler(_NonlinearScaler(), 1.5));
    expect(scaler, isNot(const CombinedTextScaler(_NonlinearScaler(), 1)));
  });
}
