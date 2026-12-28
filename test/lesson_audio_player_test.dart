import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/audio/lesson_audio_controller.dart';
import 'package:esperanto12/ui/widgets/lesson_audio_player.dart';

class FakeController implements LessonAudioController {
  @override
  Stream<Duration> get wordPositionStream => const Stream.empty();

  final _pos = StreamController<Duration>.broadcast();
  final _dur = StreamController<Duration?>.broadcast();
  final _playing = StreamController<bool>.broadcast();
  final _speed = StreamController<double>.broadcast();
  final _loop = StreamController<bool>.broadcast();
  final calls = <String>[];

  /// Holds loadLesson open until completed.
  Completer<void>? loading;

  /// The lesson another request loaded while this one was loading.
  int? overtakenBy;

  @override
  int? loadedLesson;
  @override
  Duration position = Duration.zero;

  @override
  Stream<Duration> get positionStream => _pos.stream;
  @override
  Stream<Duration?> get durationStream => _dur.stream;
  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<double> get speedStream => _speed.stream;
  @override
  Stream<bool> get loopStream => _loop.stream;

  @override
  void forgetLesson() => loadedLesson = null;

  @override
  Future<void> loadLesson(int index, String title) async {
    await loading?.future;
    loadedLesson = overtakenBy ?? index;
    calls.add('load:$index');
  }

  @override
  Future<void> play() async => calls.add('play');
  @override
  Future<void> pause() async => calls.add('pause');
  @override
  Future<void> seek(Duration position) async =>
      calls.add('seek:${position.inSeconds}');
  @override
  Future<void> setSpeed(double speed) async => calls.add('setSpeed:$speed');
  @override
  Future<void> setLoop(bool loop) async => calls.add('setLoop:$loop');
}

Future<void> pumpPlayer(
  WidgetTester tester,
  FakeController c, {
  ValueChanged<double>? onSpeedChanged,
  Future<int> Function()? loadResumeSeconds,
  ValueChanged<int>? onSavePosition,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: LessonAudioPlayer(
          controller: c,
          lessonIndex: 1,
          title: 'Amiko',
          onSpeedChanged: onSpeedChanged,
          loadResumeSeconds: loadResumeSeconds,
          onSavePosition: onSavePosition,
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('loads the lesson, plays, and shows time', (tester) async {
    final c = FakeController();
    await pumpPlayer(tester, c);
    expect(c.loadedLesson, 1);

    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 10));
    c._playing.add(false);
    await tester.pump();
    await tester.pump();

    expect(find.text('0:10 / 1:00'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle), findsOneWidget);

    await tester.tap(find.byIcon(Icons.play_circle));
    await tester.pump();
    expect(c.calls, contains('play'));
  });

  testWidgets('dragging the slider seeks', (tester) async {
    final c = FakeController();
    await pumpPlayer(tester, c);
    c._dur.add(const Duration(seconds: 100));
    c._pos.add(Duration.zero);
    c._playing.add(false);
    await tester.pump();
    await tester.pump();

    await tester.tapAt(tester.getCenter(find.byType(Slider)));
    await tester.pump();
    expect(c.calls.any((s) => s.startsWith('seek:')), isTrue);
  });

  testWidgets('replay button seeks back 10 seconds', (tester) async {
    final c = FakeController();
    await pumpPlayer(tester, c);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 30));
    c._playing.add(true);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.replay_10));
    await tester.pump();
    expect(c.calls, contains('seek:20'));
  });

  testWidgets('loop toggle calls setLoop', (tester) async {
    final c = FakeController();
    await pumpPlayer(tester, c);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(Duration.zero);
    c._loop.add(false);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.repeat));
    await tester.pump();
    expect(c.calls, contains('setLoop:true'));
  });

  testWidgets('speed menu sets speed and notifies the parent', (tester) async {
    final c = FakeController();
    double? chosen;
    await pumpPlayer(tester, c, onSpeedChanged: (v) => chosen = v);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(Duration.zero);
    c._speed.add(1.0);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.speed));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0.5x'));
    await tester.pumpAndSettle();

    expect(c.calls, contains('setSpeed:0.5'));
    expect(chosen, 0.5);
  });

  testWidgets('applies the initial speed and resumes saved position', (
    tester,
  ) async {
    final c = FakeController();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LessonAudioPlayer(
            controller: c,
            lessonIndex: 1,
            title: 'Amiko',
            initialSpeed: 0.75,
            loadResumeSeconds: () async => 42,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(c.calls, contains('setSpeed:0.75'));
    expect(c.calls, contains('seek:42'));
  });

  testWidgets('pausing saves the current mid-lesson position', (tester) async {
    final c = FakeController();
    int? saved;
    await pumpPlayer(tester, c, onSavePosition: (s) => saved = s);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 25));
    c._playing.add(true);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.pause_circle));
    await tester.pump();

    expect(c.calls, contains('pause'));
    expect(saved, 25);
  });

  testWidgets('pausing near the end saves 0 so the lesson restarts', (
    tester,
  ) async {
    final c = FakeController();
    int? saved;
    await pumpPlayer(tester, c, onSavePosition: (s) => saved = s);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 59));
    c._playing.add(true);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.pause_circle));
    await tester.pump();

    expect(saved, 0);
  });

  testWidgets('disposing the player saves the last position', (tester) async {
    final c = FakeController();
    int? saved;
    await pumpPlayer(tester, c, onSavePosition: (s) => saved = s);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 30));
    c._playing.add(false);
    await tester.pump();
    await tester.pump();

    // Replacing the widget tree disposes the player.
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox())),
    );

    expect(saved, 30);
  });

  testWidgets('a resume of zero does not seek so a finished lesson restarts', (
    tester,
  ) async {
    final c = FakeController();
    await pumpPlayer(tester, c, loadResumeSeconds: () async => 0);
    await tester.pump();
    await tester.pump();

    expect(c.calls.any((s) => s.startsWith('seek:')), isFalse);
  });

  testWidgets('replay clamps to zero near the start of the lesson', (
    tester,
  ) async {
    final c = FakeController();
    await pumpPlayer(tester, c);
    c._dur.add(const Duration(seconds: 60));
    c._pos.add(const Duration(seconds: 4));
    c._playing.add(true);
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byIcon(Icons.replay_10));
    await tester.pump();

    expect(c.calls, contains('seek:0'));
  });

  Future<void> removePlayer(WidgetTester tester) =>
      tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));

  testWidgets('coming back to the loaded lesson does not move the audio', (
    tester,
  ) async {
    final c = FakeController()..loadedLesson = 1;
    await pumpPlayer(tester, c, loadResumeSeconds: () async => 60);
    await tester.pumpAndSettle();

    expect(c.calls.where((s) => s.startsWith('seek:')), isEmpty);
  });

  testWidgets('leaving while the lesson loads keeps its saved position', (
    tester,
  ) async {
    final c = FakeController()..loading = Completer<void>();
    final saves = <int>[];
    await pumpPlayer(
      tester,
      c,
      loadResumeSeconds: () async => 130,
      onSavePosition: saves.add,
    );
    // The player still reports the start, or the previous lesson's place.
    c._dur.add(const Duration(seconds: 200));
    c._pos.add(const Duration(seconds: 7));
    await tester.pump();
    await tester.pump();
    await removePlayer(tester);
    expect(saves, isEmpty);

    // The lesson still ends up at its saved place, because reopening it
    // finds it loaded and leaves the position alone.
    c.loading!.complete();
    await tester.pump();
    expect(c.calls, contains('seek:130'));
  });

  testWidgets('a load overtaken by another lesson does not seek it', (
    tester,
  ) async {
    final c = FakeController()..loading = Completer<void>();
    await pumpPlayer(tester, c, loadResumeSeconds: () async => 130);
    await removePlayer(tester);
    c.overtakenBy = 2;
    c.loading!.complete();
    await tester.pump();
    expect(c.calls.where((s) => s.startsWith('seek:')), isEmpty);
  });

  testWidgets('another lesson\'s position is not saved under this one', (
    tester,
  ) async {
    final c = FakeController();
    final saves = <int>[];
    await pumpPlayer(tester, c, onSavePosition: saves.add);
    c.loadedLesson = 2;
    c._dur.add(const Duration(seconds: 200));
    c._pos.add(const Duration(seconds: 50));
    await tester.pump();
    await tester.pump();
    await removePlayer(tester);
    expect(saves, isEmpty);
  });
}
