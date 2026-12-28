import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../app_version.dart';

/// What the app store says about the user's age.
///
/// [unknown] covers an error, a system without the check, a refusal, and a
/// question that was not asked at this start or is not answered yet.
enum AgeAnswer { adult, minor, notApplicable, unknown }

/// Asks the app store for the user's age range where a law requires it, once
/// for every user, new or existing.
///
/// The laws allow the question at the first start, when the app changes
/// significantly, and otherwise at most once in 12 months. So the date is
/// kept, and the next question waits 12 months. Without an answer the question
/// is asked at the next start. Where no law applies, no age was given, and the
/// next app version looks again.
///
/// Parolejo does nothing with the answer: the app is the same for everybody.
/// It is held in memory only. Never save, log, show or send it, or anything
/// worked out from it: the laws and both stores forbid other uses.
///
/// The Android side is AgeCheck.kt and the iOS side is AgeCheck.swift.
class AgeCheck with WidgetsBindingObserver {
  AgeCheck({this.version = appVersion, this.now = DateTime.now});

  static const channel = MethodChannel('com.bryanmills.parolejo/age_check');

  final String version;
  final DateTime Function() now;

  AgeAnswer _answer = AgeAnswer.unknown;
  bool _asking = false;
  bool _closed = false;

  /// Goes up when the activity a question belongs to is gone, so that a late
  /// answer to it is dropped.
  int _opening = 0;

  AgeAnswer get answer => _answer;

  /// Asks once the first screen is drawn, so the app never waits for the
  /// store. A store sheet also needs a screen to appear on.
  void start() {
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(ask()));
  }

  void dispose() => WidgetsBinding.instance.removeObserver(this);

  Future<void> ask() async {
    if (_asking) return;
    _asking = true;
    final opening = _opening;
    try {
      // A folder no backup includes, unlike shared preferences on Android.
      final folder = await channel.invokeMethod<String>('folder');
      if (folder == null || opening != _opening) return;
      final record = File('$folder/age_check.json');
      if (!_isDue(record)) return;
      final reply = await channel.invokeMapMethod<String, Object?>('ask');
      if (opening != _opening) return;
      _answer = _read(reply);
      switch (reply?['status']) {
        case 'shared' || 'declined':
          final date = now().toIso8601String().substring(0, 10);
          record.writeAsStringSync(jsonEncode({'askedOn': date}));
        case 'notApplicable':
          record.writeAsStringSync(jsonEncode({'notNeededIn': version}));
      }
    } on PlatformException {
      // Not asked: the next start tries again.
    } on MissingPluginException {
      // No app store on this system.
    } on FileSystemException {
      // The date could not be saved, so the next start asks again.
    } finally {
      if (opening == _opening) _asking = false;
    }
  }

  bool _isDue(File record) {
    if (!record.existsSync()) return true;
    try {
      final saved = jsonDecode(record.readAsStringSync()) as Map;
      if (saved['notNeededIn'] case final String asked) return asked != version;
      final asked = DateTime.parse(saved['askedOn'] as String);
      final next = DateTime(asked.year + 1, asked.month, asked.day);
      return !now().isBefore(next);
    } on FormatException {
      return true;
    } on TypeError {
      return true;
    }
  }

  static AgeAnswer _read(Map<String, Object?>? reply) {
    switch (reply?['status']) {
      case 'notApplicable':
        return AgeAnswer.notApplicable;
      case 'shared':
        final lower = reply!['lower'] as int?;
        final upper = reply['upper'] as int?;
        if (lower != null && lower >= 18) return AgeAnswer.adult;
        if (upper != null && upper < 18) return AgeAnswer.minor;
    }
    return AgeAnswer.unknown;
  }

  /// audio_service keeps the engine when Android closes the activity. Opening
  /// the app again is then a new start, but main() does not run.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached) {
      _closed = true;
      _opening++;
      _asking = false;
      _answer = AgeAnswer.unknown;
    } else if (state == AppLifecycleState.resumed && _closed) {
      _closed = false;
      unawaited(ask());
    }
  }
}
