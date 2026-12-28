import 'package:just_audio/just_audio.dart';

import 'asset_cache.dart';

/// Says single words. Separate from the lesson player so a word tap doesn't
/// lose the learner's place in the lesson.
class WordClipPlayer {
  WordClipPlayer({AudioPlayer? player, AssetLoader? loader})
    : _player = player ?? AudioPlayer(),
      _loader = loader ?? AssetLoader();

  final AudioPlayer _player;
  final AssetLoader _loader;

  /// [assetPath] is relative to assets/audio (e.g. "words/<hash>.mp3").
  Future<void> play(String assetPath) async {
    final asset = 'assets/audio/$assetPath';
    await _loader.run(asset, () => _player.setAsset(asset));
    await _player.play();
  }

  Duration _segmentStart = Duration.zero;

  /// Plays [start]..[end] of a longer recording.
  Future<void> playSegment(String asset, Duration start, Duration end) async {
    _segmentStart = start;
    await _loader.run(
      asset,
      () => _player.setAudioSource(
        ClippingAudioSource(
          child: AudioSource.asset(asset),
          start: start,
          end: end,
        ),
      ),
    );
    await _player.play();
  }

  /// Where playback is in the source recording of the last segment.
  Stream<Duration> get segmentPositions =>
      _player.positionStream.map((p) => _segmentStart + p);

  Future<void> stop() => _player.stop();

  void dispose() => _player.dispose();
}
