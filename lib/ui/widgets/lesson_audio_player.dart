import 'package:flutter/material.dart';
import '../../audio/lesson_audio_controller.dart';
import '../../audio/resume_point.dart';
import '../../logic/time_format.dart';

/// A scrubbable lesson audio player: replay, play/pause, seek slider, time,
/// a loop toggle, and a playback-speed menu (slow the narration to hear
/// pronunciation). Audio keeps playing in the background (the controller is
/// backed by audio_service).
///
/// Persistence is delegated to the parent via callbacks so this widget stays
/// pure and unit-testable: [onSpeedChanged] (remember the chosen speed),
/// [loadResumeSeconds] (where to resume this lesson), and [onSavePosition]
/// (called on pause / when leaving, so playback resumes next time).
class LessonAudioPlayer extends StatefulWidget {
  final LessonAudioController controller;
  final int lessonIndex;
  final String title;
  final double initialSpeed;
  final ValueChanged<double>? onSpeedChanged;
  final Future<int> Function()? loadResumeSeconds;
  final ValueChanged<int>? onSavePosition;

  const LessonAudioPlayer({
    super.key,
    required this.controller,
    required this.lessonIndex,
    required this.title,
    this.initialSpeed = 1.0,
    this.onSpeedChanged,
    this.loadResumeSeconds,
    this.onSavePosition,
  });

  @override
  State<LessonAudioPlayer> createState() => _LessonAudioPlayerState();
}

class _LessonAudioPlayerState extends State<LessonAudioPlayer> {
  static const _speeds = [0.25, 0.5, 0.75, 1.0];

  double? _dragSeconds; // local override while dragging the slider
  Duration _duration = Duration.zero;

  /// The last position shown; null until there is one.
  Duration? _lastPosition;

  /// Whether the player is at this lesson's own place. Until then it reports
  /// the start, or wherever the previous lesson was, which must not be saved.
  bool _placed = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  /// Runs to the end even if the learner leaves this tab meanwhile: coming
  /// back finds the lesson loaded and leaves the position alone.
  Future<void> _init() async {
    final c = widget.controller;
    final lesson = widget.lessonIndex;
    final title = widget.title;
    final speed = widget.initialSpeed;
    final loadResumeSeconds = widget.loadResumeSeconds;
    if (c.loadedLesson == lesson) {
      _placed = true;
      await c.setSpeed(speed);
      return;
    }
    // Read before anything can save a new position for this lesson.
    final saved = loadResumeSeconds?.call();
    await c.loadLesson(lesson, title);
    await c.setSpeed(speed);
    // Another lesson was asked for while this one was loading.
    if (c.loadedLesson != lesson) return;
    final resume = await saved ?? 0;
    if (resume > 0) {
      final position = Duration(seconds: resume);
      await c.seek(position);
      _lastPosition = position;
    }
    _placed = true;
  }

  void _savePosition() {
    final position = _lastPosition;
    if (!_placed ||
        position == null ||
        widget.controller.loadedLesson != widget.lessonIndex) {
      return;
    }
    widget.onSavePosition?.call(resumeSeconds(position, _duration));
  }

  @override
  void dispose() {
    _savePosition();
    super.dispose();
  }

  String _fmtSpeed(double s) =>
      s == s.roundToDouble() ? '${s.toInt()}x' : '${s}x';

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return StreamBuilder<Duration?>(
      stream: c.durationStream,
      builder: (context, durSnap) {
        final duration = durSnap.data ?? Duration.zero;
        _duration = duration;
        return StreamBuilder<Duration>(
          stream: c.positionStream,
          builder: (context, posSnap) {
            final position = posSnap.data ?? Duration.zero;
            if (posSnap.hasData) _lastPosition = position;
            final maxSec = duration.inSeconds.toDouble();
            final posSec = position.inSeconds.toDouble().clamp(0.0, maxSec);
            final sliderValue = _dragSeconds ?? posSec;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.replay_10),
                      tooltip: 'Back 10 seconds',
                      onPressed: () {
                        final t = (posSec - 10).clamp(0.0, maxSec);
                        c.seek(Duration(seconds: t.round()));
                      },
                    ),
                    StreamBuilder<bool>(
                      stream: c.playingStream,
                      builder: (context, playSnap) {
                        final playing = playSnap.data ?? false;
                        return IconButton(
                          iconSize: 44,
                          tooltip: playing ? 'Pause' : 'Play',
                          icon: Icon(
                            playing ? Icons.pause_circle : Icons.play_circle,
                          ),
                          onPressed: () {
                            if (playing) {
                              c.pause();
                              _savePosition();
                            } else {
                              c.play();
                            }
                          },
                        );
                      },
                    ),
                    Expanded(
                      child: Slider(
                        value: sliderValue.clamp(
                          0.0,
                          maxSec == 0 ? 1.0 : maxSec,
                        ),
                        max: maxSec == 0 ? 1.0 : maxSec,
                        onChanged: maxSec == 0
                            ? null
                            : (v) => setState(() => _dragSeconds = v),
                        onChangeEnd: (v) {
                          c.seek(Duration(seconds: v.round()));
                          setState(() => _dragSeconds = null);
                        },
                      ),
                    ),
                    Text(
                      '${formatDuration(Duration(seconds: sliderValue.round()))}'
                      ' / ${formatDuration(duration)}',
                    ),
                  ],
                ),
                Row(
                  children: [
                    StreamBuilder<bool>(
                      stream: c.loopStream,
                      builder: (context, loopSnap) {
                        final loop = loopSnap.data ?? false;
                        return IconButton(
                          isSelected: loop,
                          icon: const Icon(Icons.repeat),
                          selectedIcon: const Icon(Icons.repeat_on),
                          tooltip: loop ? 'Looping lesson' : 'Repeat lesson',
                          onPressed: () => c.setLoop(!loop),
                        );
                      },
                    ),
                    const Spacer(),
                    StreamBuilder<double>(
                      stream: c.speedStream,
                      initialData: widget.initialSpeed,
                      builder: (context, speedSnap) {
                        final speed = speedSnap.data ?? widget.initialSpeed;
                        return PopupMenuButton<double>(
                          tooltip: 'Playback speed',
                          onSelected: (v) {
                            c.setSpeed(v);
                            widget.onSpeedChanged?.call(v);
                          },
                          itemBuilder: (context) => [
                            for (final s in _speeds)
                              CheckedPopupMenuItem<double>(
                                value: s,
                                checked: (s - speed).abs() < 0.001,
                                child: Text(_fmtSpeed(s)),
                              ),
                          ],
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.speed, size: 20),
                                const SizedBox(width: 4),
                                Text(_fmtSpeed(speed)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}
