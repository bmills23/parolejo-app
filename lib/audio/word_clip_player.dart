import 'package:just_audio/just_audio.dart';

/// Says single words. Separate from the lesson player so a word tap doesn't
/// lose the learner's place in the lesson.
class WordClipPlayer {
  final _player = AudioPlayer();

  /// [assetPath] is relative to assets/audio (e.g. "words/<hash>.mp3").
  Future<void> play(String assetPath) async {
    await _player.setAsset('assets/audio/$assetPath');
    await _player.play();
  }

  Duration _segmentStart = Duration.zero;

  /// Plays [start]..[end] of a longer recording.
  Future<void> playSegment(String asset, Duration start, Duration end) async {
    _segmentStart = start;
    await _player.setAudioSource(
      ClippingAudioSource(
        child: AudioSource.asset(asset),
        start: start,
        end: end,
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
