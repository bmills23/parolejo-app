import 'dart:async';
import 'dart:typed_data';

import 'package:esperanto12/notifications/reminder_scheduler.dart';

typedef Scheduled = ({
  DateTime at,
  int lesson,
  String title,
  String body,
  Uint8List? picture,
});

class FakeReminderScheduler implements ReminderScheduler {
  bool grant = true;
  int? launch;
  final calls = <String>[];
  final scheduled = <Scheduled>[];
  final _taps = StreamController<int>.broadcast();

  void tap(int lesson) => _taps.add(lesson);

  @override
  Future<bool> requestPermission() async {
    calls.add('request');
    return grant;
  }

  @override
  Future<void> schedule({
    required DateTime at,
    required int lesson,
    required String title,
    required String body,
    Uint8List? picture,
  }) async {
    calls.add('schedule');
    scheduled.add((
      at: at,
      lesson: lesson,
      title: title,
      body: body,
      picture: picture,
    ));
  }

  @override
  Future<void> cancel() async => calls.add('cancel');

  @override
  Future<int?> launchLesson() async => launch;

  @override
  Stream<int> get taps => _taps.stream;
}
