/// The audio surface the UI depends on. Implemented by [LessonAudioHandler]
/// (just_audio + audio_service) and faked in tests, so the player widget is
/// unit-testable without the platform audio engine.
abstract class LessonAudioController {
  Stream<Duration> get positionStream;
  Stream<Duration?> get durationStream;

  /// Position updates frequent enough to follow single words (every 40 ms
  /// while playing, whatever the lesson length).
  Stream<Duration> get wordPositionStream;
  Stream<bool> get playingStream;

  /// Current playback speed (1.0 = normal) and whether the lesson loops.
  Stream<double> get speedStream;
  Stream<bool> get loopStream;

  /// Latest known playback position (for save-on-pause / replay).
  Duration get position;

  /// Which lesson is currently loaded (null if none). Lets the UI avoid
  /// reloading the same lesson.
  int? get loadedLesson;

  Future<void> loadLesson(int index, String title);

  /// Lets go of the loaded lesson without touching the sound: its position is
  /// no longer saved, and opening it again loads it anew.
  void forgetLesson();
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);

  /// Playback speed; values below 1.0 slow the narration without changing
  /// pitch (handled by the audio engine).
  Future<void> setSpeed(double speed);

  /// Repeat the current lesson when it finishes.
  Future<void> setLoop(bool loop);
}
