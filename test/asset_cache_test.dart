import 'dart:async';
import 'dart:io';

import 'package:esperanto12/audio/asset_cache.dart';
import 'package:esperanto12/audio/lesson_audio_handler.dart';
import 'package:esperanto12/audio/word_clip_player.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';

/// A player whose loads fail while [damaged] is true.
class _FakePlayer implements AudioPlayer {
  _FakePlayer(this.damaged);
  bool Function() damaged;
  final calls = <String>[];

  Future<Duration?> _load(String what) async {
    calls.add(what);
    if (damaged()) throw PlayerException(0, 'Source error', null);
    return null;
  }

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) => _load('load $assetPath');

  @override
  Future<Duration?> setAudioSource(
    AudioSource audioSource, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
  }) => _load('load segment');

  @override
  Future<void> play() async => calls.add('play');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a damaged copy in the cache', () {
    test('is replaced when a lesson fails to load', () async {
      var damaged = true;
      final player = _FakePlayer(() => damaged);
      final engine = JustAudioLessonAudioEngine(
        player: player,
        loader: AssetLoader(removeDamaged: (_) async => damaged = false),
      );
      await engine.setAsset('assets/audio/12.m4a');
      expect(player.calls, [
        'load assets/audio/12.m4a',
        'load assets/audio/12.m4a',
      ]);
    });

    test('is replaced when a word or a sentence fails to load', () async {
      var damaged = true;
      final player = _FakePlayer(() => damaged);
      final clips = WordClipPlayer(
        player: player,
        loader: AssetLoader(removeDamaged: (_) async => damaged = false),
      );
      await clips.play('words/x.mp3');
      expect(player.calls, [
        'load assets/audio/words/x.mp3',
        'load assets/audio/words/x.mp3',
        'play',
      ]);

      damaged = true;
      player.calls.clear();
      await clips.playSegment('a.m4a', Duration.zero, const Duration(days: 1));
      expect(player.calls, ['load segment', 'load segment', 'play']);
    });

    test('that cannot be replaced still reports the failure', () async {
      var loads = 0, clears = 0;
      await expectLater(
        AssetLoader(removeDamaged: (_) async => clears++).run(
          'a.m4a',
          () async {
            loads++;
            throw const FileSystemException('No space left on device');
          },
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect((loads, clears), (2, 1));
    });

    test('leaves the player to a newer request', () async {
      final loader = AssetLoader(removeDamaged: (_) async {});
      var firstLoads = 0;
      final failing = Completer<void>();
      final first = loader.run('a.m4a', () {
        firstLoads++;
        return failing.future;
      });
      final failed = expectLater(first, throwsStateError);
      await loader.run('a.m4a', () async {});
      failing.completeError(StateError('cannot decode'));
      await failed;
      expect(firstLoads, 1);
    });

    test('is not suspected when a newer load interrupts', () async {
      var clears = 0;
      await expectLater(
        AssetLoader(removeDamaged: (_) async => clears++).run(
          'a.m4a',
          () async => throw PlayerInterruptedException('Loading interrupted'),
        ),
        throwsA(isA<PlayerInterruptedException>()),
      );
      expect(clears, 0);
    });
  });

  group('clearAudioCache', () {
    late Directory temp;
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    setUp(() {
      temp = Directory.systemTemp.createTempSync('audio_cache_test');
      messenger.setMockMethodCallHandler(channel, (call) async => temp.path);
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      temp.deleteSync(recursive: true);
    });

    group('one failed load', () {
      const lesson = 'assets/audio/03.m4a';
      late String clip;
      late File clipCopy, lessonCopy;

      setUp(() async {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        clip = manifest.listAssets().firstWhere(
          (a) => a.startsWith('assets/audio/words/'),
        );
        Future<File> copy(String asset) async =>
            File('${temp.path}/just_audio_cache/assets/$asset')
              ..createSync(recursive: true)
              ..writeAsBytesSync(
                Uint8List.sublistView(await rootBundle.load(asset)),
              );
        clipCopy = await copy(clip);
        lessonCopy = await copy(lesson);
      });

      test('replaces the damaged copy and no other', () async {
        clipCopy.writeAsBytesSync([1, 2, 3]);
        final player = _FakePlayer(clipCopy.existsSync);
        await WordClipPlayer(
          player: player,
        ).play(clip.substring('assets/audio/'.length));
        expect(player.calls, ['load $clip', 'load $clip', 'play']);
        expect(clipCopy.existsSync(), isFalse); // just_audio makes a new one
        expect(lessonCopy.existsSync(), isTrue);
      });

      test('keeps a good copy the other player may have open', () async {
        final player = _FakePlayer(() => true);
        await expectLater(
          WordClipPlayer(
            player: player,
          ).playSegment(lesson, Duration.zero, const Duration(seconds: 1)),
          throwsA(isA<PlayerException>()),
        );
        expect(lessonCopy.existsSync(), isTrue);
      });
    });

    test('removes the copies', () async {
      final copy = File('${temp.path}/just_audio_cache/assets/audio/12.m4a')
        ..createSync(recursive: true);
      await clearAudioCache();
      expect(copy.existsSync(), isFalse);
    });

    test('is fine with no cache yet', () => clearAudioCache());
  });

  group('after an update', () {
    test('copies made by the old version are cleared, once', () async {
      String? cachedBy;
      var clears = 0;
      Future<void> start(String version) => refreshAudioCache(
        version: version,
        cachedBy: () async => cachedBy,
        setCachedBy: (v) async => cachedBy = v,
        clearCache: () async => clears++,
      );
      await start('0.7.0'); // from 0.6.0, which recorded nothing
      expect((clears, cachedBy), (1, '0.7.0'));
      await start('0.7.0');
      expect(clears, 1);
      await start('0.8.0');
      expect((clears, cachedBy), (2, '0.8.0'));
    });

    test('a failed clear does not stop the app and is tried again', () async {
      String? cachedBy;
      await refreshAudioCache(
        version: '0.7.0',
        cachedBy: () async => cachedBy,
        setCachedBy: (v) async => cachedBy = v,
        clearCache: () async => throw const FileSystemException('busy'),
      );
      expect(cachedBy, isNull);
    });
  });
}
