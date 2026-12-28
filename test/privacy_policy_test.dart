import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // Line breaks inside a sentence must not hide it from these checks.
  final policy = File(
    'assets/privacy-policy.md',
  ).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');

  final docsCopy = File('docs/privacy-policy.md');
  test(
    'the docs copy is the same text as the one in the app',
    () {
      expect(
        docsCopy.readAsStringSync(),
        File('assets/privacy-policy.md').readAsStringSync(),
      );
    },
    // The public source mirror ships without docs/ (tool/export_public.sh).
    skip: Directory('docs').existsSync() ? false : 'no docs/ in this copy',
  );

  test('does not call the app suitable for all ages', () {
    expect(policy, isNot(contains('all ages')));
  });

  test('says a phone backup may hold the data', () {
    // The manifest leaves Android's backup on, so shared preferences can be
    // part of the user's own backup.
    expect(policy, isNot(contains('never leaves your device')));
    expect(policy, isNot(contains('stays on your device')));
    expect(policy, contains('We never receive this data'));
    expect(policy, contains('in that backup'));
  });

  test('lists what the stores in lib/data save', () {
    for (final item in [
      'lessons you have completed', // lesson_done_
      'last lesson you opened', // last_lesson
      'last tab you opened in each lesson', // lesson_tab_
      'exercise answers', // ans_
      'course language', // course_lang
      'dark mode', // dark
      'text size', // text_scale
      'playback speed', // playback_speed
      'audio stopped in each lesson', // lesson_pos_
      "What's new", // last_seen_version
      'copies of the audio', // audio_cache_version
      'answers you missed', // review_
      'reminder settings', // reminder_state
      'last ignored', // reminder_state, lastIgnoredAt
      'asked your app store for your age range', // age_check.json
    ]) {
      expect(policy, contains(item));
    }
  });

  test('says the app asks for the age range and does not save it', () {
    expect(policy, contains('asks your app store (Google Play or the App'));
    expect(policy, contains('does not save the answer'));
  });

  test('does not overstate how rarely the network or the store is used', () {
    // The store's software may contact its servers for the age question, and
    // without an answer the question comes back at the next start.
    expect(policy, isNot(contains('The only time your device')));
    expect(policy, isNot(contains('at most once')));
    expect(policy, contains("app store's software on the phone may contact"));
    expect(policy, contains('gives no answer'));
  });
}
