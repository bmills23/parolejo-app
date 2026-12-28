import 'dart:async';

import 'package:esperanto12/app.dart';
import 'package:esperanto12/audio/lesson_audio_controller.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/widgets/answer_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

class FakeLessonAudioController implements LessonAudioController {
  @override
  Stream<Duration> get wordPositionStream => const Stream.empty();

  final _pos = StreamController<Duration>.broadcast();
  final _dur = StreamController<Duration?>.broadcast();
  final _playing = StreamController<bool>.broadcast();
  final calls = <String>[];

  @override
  int? loadedLesson;

  @override
  Stream<Duration> get positionStream => _pos.stream;

  @override
  Stream<Duration?> get durationStream => _dur.stream;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Duration get position => Duration.zero;

  @override
  Stream<double> get speedStream => const Stream.empty();

  @override
  Stream<bool> get loopStream => const Stream.empty();

  @override
  Future<void> setSpeed(double speed) async => calls.add('setSpeed:$speed');

  @override
  Future<void> setLoop(bool loop) async => calls.add('setLoop:$loop');

  @override
  void forgetLesson() => loadedLesson = null;

  @override
  Future<void> loadLesson(int index, String title) async {
    loadedLesson = index;
    calls.add('load:$index');
  }

  @override
  Future<void> play() async => calls.add('play');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> seek(Duration position) async {
    calls.add('seek:${position.inSeconds}');
  }

  Future<void> dispose() async {
    await _pos.close();
    await _dur.close();
    await _playing.close();
  }
}

void resetAppFlowTest({
  Map<String, Object> preferences = const <String, Object>{},
}) {
  SharedPreferences.setMockInitialValues(preferences);
  rootBundle.clear();
}

Future<FakeLessonAudioController> pumpAppFlow(
  WidgetTester tester, {
  bool langChosen = true,
  String courseLang = 'en',
  List<Override> overrides = const <Override>[],
}) async {
  await tester.binding.setSurfaceSize(const Size(900, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final audio = FakeLessonAudioController();
  addTearDown(audio.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        audioHandlerProvider.overrideWithValue(audio),
        courseLangProvider.overrideWith((ref) => courseLang),
        langChosenProvider.overrideWith((ref) => langChosen),
        ...overrides,
      ],
      child: const App(),
    ),
  );
  await tester.pumpAndSettle();
  return audio;
}

Future<void> tapBottomNav(WidgetTester tester, String label) async {
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

String textFieldValue(WidgetTester tester, int index) {
  return tester
      .widget<TextField>(find.byType(TextField).at(index))
      .controller!
      .text;
}

void expectAnswerFieldIcon(int index, IconData icon) {
  expect(
    find.descendant(
      of: find.byType(AnswerField).at(index),
      matching: find.byIcon(icon),
    ),
    findsOneWidget,
  );
}
