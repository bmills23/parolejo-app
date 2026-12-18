import 'dart:async';

import 'package:esperanto12/audio/word_clip_player.dart';

/// Records what the word player was asked to do. Pass [log] to interleave its
/// calls with another fake's, to check ordering.
class FakeClipPlayer implements WordClipPlayer {
  FakeClipPlayer({List<String>? log}) : calls = log ?? <String>[];

  final List<String> calls;
  final positions = StreamController<Duration>.broadcast();

  @override
  Future<void> play(String assetPath) async => calls.add(assetPath);

  @override
  Future<void> playSegment(String asset, Duration start, Duration end) async =>
      calls.add('$asset ${start.inMilliseconds}-${end.inMilliseconds}');

  @override
  Stream<Duration> get segmentPositions => positions.stream;

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  void dispose() {}
}
