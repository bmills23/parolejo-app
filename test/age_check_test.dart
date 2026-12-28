import 'dart:async';
import 'dart:io';

import 'package:esperanto12/age/age_check.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  late int asked;
  late Future<Object?> Function() store;
  late Directory folder;
  late DateTime today;
  late AgeCheck check;

  AgeCheck started({String version = '0.7.0'}) {
    final started = AgeCheck(version: version, now: () => today);
    addTearDown(started.dispose);
    return started;
  }

  setUp(() {
    asked = 0;
    store = () async => {'status': 'notApplicable'};
    folder = Directory.systemTemp.createTempSync('age_check');
    today = DateTime(2027, 1, 5, 20);
    messenger.setMockMethodCallHandler(AgeCheck.channel, (call) {
      if (call.method == 'folder') return Future.value(folder.path);
      expect(call.method, 'ask');
      asked++;
      return store();
    });
    check = started();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(AgeCheck.channel, null);
    folder.deleteSync(recursive: true);
  });

  /// Everything the check has on disk.
  List<String> saved() => [
    for (final entry in folder.listSync(recursive: true))
      if (entry is File) entry.readAsStringSync(),
  ];

  Map<String, Object?> shared(int? lower, int? upper) => {
    'status': 'shared',
    'lower': lower,
    'upper': upper,
  };

  group('the answer', () {
    final cases = <(Object?, AgeAnswer)>[
      (shared(18, null), AgeAnswer.adult),
      (shared(21, 30), AgeAnswer.adult),
      (shared(0, 12), AgeAnswer.minor),
      (shared(null, 12), AgeAnswer.minor),
      (shared(13, 15), AgeAnswer.minor),
      (shared(16, 17), AgeAnswer.minor),
      (shared(null, null), AgeAnswer.unknown),
      // Spans 18, so it settles nothing.
      (shared(13, null), AgeAnswer.unknown),
      (shared(13, 20), AgeAnswer.unknown),
      ({'status': 'notApplicable'}, AgeAnswer.notApplicable),
      ({'status': 'declined'}, AgeAnswer.unknown),
      ({'status': 'unavailable'}, AgeAnswer.unknown),
      ({'status': 'something new'}, AgeAnswer.unknown),
      (null, AgeAnswer.unknown),
    ];
    for (final (reply, answer) in cases) {
      test('$reply is ${answer.name}', () async {
        store = () async => reply;
        await check.ask();
        expect(asked, 1);
        expect(check.answer, answer);
      });
    }

    test('an error from the store is unknown', () async {
      store = () async => throw PlatformException(code: 'x');
      await check.ask();
      expect(check.answer, AgeAnswer.unknown);
    });

    test('a system without the check is unknown', () async {
      messenger.setMockMethodCallHandler(AgeCheck.channel, null);
      await check.ask();
      expect(check.answer, AgeAnswer.unknown);
    });

    test('is unknown until a late answer arrives', () async {
      final late = Completer<Object?>();
      store = () => late.future;
      final asking = check.ask();
      expect(check.answer, AgeAnswer.unknown);
      late.complete(shared(18, null));
      await asking;
      expect(check.answer, AgeAnswer.adult);
    });
  });

  group('how often', () {
    Future<void> startAgain({String version = '0.7.0'}) =>
        started(version: version).ask();

    for (final (name, reply) in [
      ('an adult', shared(18, null)),
      ('a minor', shared(13, 15)),
      ('a refusal', {'status': 'declined'}),
    ]) {
      test('$name is not asked again for 12 months', () async {
        store = () async => reply;
        await check.ask();
        await startAgain();
        await startAgain(version: '0.8.0');
        today = DateTime(2028, 1, 4, 23);
        await startAgain();
        expect(asked, 1);
        today = DateTime(2028, 1, 5);
        await startAgain();
        expect(asked, 2);
        await startAgain();
        expect(asked, 2);
      });
    }

    test('no answer is asked again at the next start', () async {
      store = () async => {'status': 'unavailable'};
      await check.ask();
      store = () async => throw PlatformException(code: 'x');
      await startAgain();
      store = () async => shared(18, null);
      await startAgain();
      expect(asked, 3);
      await startAgain();
      expect(asked, 3);
    });

    test('where no law applies, asks once per app version', () async {
      await check.ask();
      await startAgain();
      expect(asked, 1);
      await startAgain(version: '0.8.0');
      expect(asked, 2);
      await startAgain(version: '0.8.0');
      expect(asked, 2);
    });

    test('a damaged record counts as not asked', () async {
      await check.ask();
      for (final entry in folder.listSync()) {
        (entry as File).writeAsStringSync('{"asked');
      }
      await startAgain();
      expect(asked, 2);
    });

    test('without a place for the date, does not ask', () async {
      messenger.setMockMethodCallHandler(AgeCheck.channel, (call) async {
        if (call.method == 'ask') asked++;
        return null;
      });
      await check.ask();
      expect(asked, 0);
      expect(check.answer, AgeAnswer.unknown);
    });

    test('two calls at once ask once', () async {
      store = () async => {'status': 'unavailable'};
      await Future.wait([check.ask(), check.ask()]);
      expect(asked, 1);
    });
  });

  // audio_service keeps the Flutter engine after the Android activity is
  // gone, so opening the app again does not run main() again.
  group('opening the app again on a kept engine', () {
    void close() =>
        check.didChangeAppLifecycleState(AppLifecycleState.detached);
    void open() => check.didChangeAppLifecycleState(AppLifecycleState.resumed);

    test('is a start: no answer is asked again', () async {
      store = () async => {'status': 'unavailable'};
      await check.ask();
      close();
      open();
      await pumpEventQueue();
      expect(asked, 2);
    });

    test('does not ask again within 12 months', () async {
      store = () async => shared(18, null);
      await check.ask();
      close();
      open();
      await pumpEventQueue();
      expect(asked, 1);
    });

    test('drops an answer meant for the closed activity', () async {
      final old = Completer<Object?>();
      store = () => old.future;
      final asking = check.ask();
      await pumpEventQueue();
      close();
      store = () async => shared(13, 15);
      open();
      await pumpEventQueue();
      old.complete(shared(18, null));
      await asking;
      expect(asked, 2);
      expect(check.answer, AgeAnswer.minor);
    });
  });

  // The store's own sheet pauses and resumes the app.
  test('coming back to the app is not a start', () async {
    store = () async => {'status': 'unavailable'};
    await check.ask();
    check.didChangeAppLifecycleState(AppLifecycleState.paused);
    check.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(asked, 1);
  });

  testWidgets('start asks once, after the first screen is drawn', (
    tester,
  ) async {
    check.start();
    await tester.idle();
    expect(asked, 0);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(asked, 1);
    await tester.pump();
    expect(asked, 1);
  });

  testWidgets('start listens for the app being opened again', (tester) async {
    store = () async => {'status': 'unavailable'};
    check.start();
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(pumpEventQueue);
    expect(asked, 2);
  });

  group('the age range is not kept', () {
    test('only the date is saved, the same for every answer', () async {
      SharedPreferences.setMockInitialValues({});
      for (final reply in [
        shared(18, null),
        shared(0, 12),
        shared(13, 15),
        shared(null, null),
        {'status': 'declined'},
      ]) {
        for (final entry in folder.listSync()) {
          entry.deleteSync();
        }
        store = () async => reply;
        await started().ask();
        expect(saved(), ['{"askedOn":"2027-01-05"}']);
      }
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });

    test('where no law applies, only the app version is saved', () async {
      await check.ask();
      expect(saved(), ['{"notNeededIn":"0.7.0"}']);
    });

    test('nothing is saved without an answer', () async {
      store = () async => {'status': 'unavailable'};
      await check.ask();
      expect(saved(), isEmpty);
    });

    test('a restart begins without an answer', () async {
      store = () async => shared(13, 15);
      await check.ask();
      expect(check.answer, AgeAnswer.minor);
      final restarted = started();
      await restarted.ask();
      expect(restarted.answer, AgeAnswer.unknown);
    });

    test('none of the three parts can log or use backed-up storage', () {
      const files = [
        'lib/age/age_check.dart',
        'android/app/src/main/kotlin/com/bryanmills/parolejo/AgeCheck.kt',
        'ios/Runner/AgeCheck.swift',
      ];
      final leaks = RegExp(
        r'SharedPreferences|SettingsStore|UserDefaults|\bLog\.|println|\bprint\(|debugPrint|NSLog|os_log|Logger',
      );
      for (final file in files) {
        expect(File(file).readAsStringSync(), isNot(matches(leaks)));
      }
    });
  });

  test('the app itself does not ask for network access', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, isNot(contains('android.permission.INTERNET')));
  });
}
