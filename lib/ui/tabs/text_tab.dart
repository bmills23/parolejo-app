import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../logic/answer_check.dart';
import '../../models/lesson.dart';
import '../../models/word_timings.dart';
import '../../logic/word_extraction.dart';
import '../../state/providers.dart';
import '../widgets/clickable_word.dart';
import '../widgets/combined_text_scaler.dart';
import '../widgets/lesson_audio_player.dart';
import '../widgets/punctuated_units.dart';

class TextTab extends ConsumerStatefulWidget {
  final Lesson lesson;
  final VocabLookup lookup;
  final String? highlightWord;
  const TextTab({
    super.key,
    required this.lesson,
    required this.lookup,
    this.highlightWord,
  });

  @override
  ConsumerState<TextTab> createState() => _TextTabState();
}

class _TextTabState extends ConsumerState<TextTab> {
  final _highlightKey = GlobalKey();
  final _spokenIndex = ValueNotifier<int?>(null);
  StreamSubscription<Duration>? _positions;
  WordTimings _timings = WordTimings.none;
  String? _scheduledScrollTarget;

  /// Following the spoken word pauses while the learner scrolls, and for a
  /// while after, so it never fights their finger.
  static const _followPause = Duration(seconds: 4);
  bool _learnerScrolling = false;
  Timer? _followResume;

  @override
  void initState() {
    super.initState();
    final audio = ref.read(audioHandlerProvider);
    _positions = audio.wordPositionStream.listen((position) {
      // Until this lesson is loaded, positions belong to the previous one.
      _spokenIndex.value = audio.loadedLesson == widget.lesson.index
          ? _timings.indexAt(position)
          : null;
    });
  }

  @override
  void dispose() {
    _followResume?.cancel();
    _positions?.cancel();
    _spokenIndex.dispose();
    super.dispose();
  }

  Future<void> _playFrom(int word) async {
    final audio = ref.read(audioHandlerProvider);
    final lesson = widget.lesson.index;
    await audio.loadLesson(lesson, _audioTitle);
    // Another lesson was opened while this one was loading.
    if (audio.loadedLesson != lesson) return;
    await audio.seek(_timings.words[word].start);
    await audio.play();
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.direction == ScrollDirection.idle) {
      _followResume?.cancel();
      _followResume = Timer(_followPause, () => _learnerScrolling = false);
    } else {
      _followResume?.cancel();
      _learnerScrolling = true;
    }
    return false;
  }

  /// Scrolls the spoken word back into view when it nears an edge.
  void _follow(BuildContext wordContext) {
    if (_learnerScrolling || !mounted) return;
    final word = wordContext.findRenderObject() as RenderBox?;
    final scrollable = Scrollable.maybeOf(wordContext);
    final view = scrollable?.context.findRenderObject() as RenderBox?;
    if (word == null || view == null || !word.attached || !view.attached) {
      return;
    }
    final top = word.localToGlobal(Offset.zero, ancestor: view).dy;
    final bottom = top + word.size.height;
    final margin = view.size.height * 0.15;
    if (top >= margin && bottom <= view.size.height - margin) return;
    // Only the text: Scrollable.ensureVisible would also scroll the pages of
    // the tabs around it, undoing a tab change in progress.
    scrollable!.position.ensureVisible(
      word,
      alignment: 0.3,
      duration: const Duration(milliseconds: 250),
    );
  }

  Future<void> _sayWord(int word) async {
    await ref.read(audioHandlerProvider).pause();
    final clip = _timings.clip(word);
    final nn = widget.lesson.index.toString().padLeft(2, '0');
    await ref
        .read(wordClipPlayerProvider)
        .playSegment('assets/audio/$nn.m4a', clip.start, clip.end);
  }

  Future<void> _sayClip(String clip) async {
    final player = ref.read(wordClipPlayerProvider);
    await ref.read(audioHandlerProvider).pause();
    await player.play(clip);
  }

  String get _audioTitle =>
      '${widget.lesson.index}. ${widget.lesson.titleText}';

  @override
  void didUpdateWidget(TextTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.highlightWord != widget.highlightWord) {
      _scheduledScrollTarget = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lesson = widget.lesson;
    final nn = lesson.index.toString().padLeft(2, '0');
    final audio = ref.watch(audioHandlerProvider);
    final clips = ref.watch(wordAudioProvider).value ?? const {};
    final timings = ref.watch(wordTimingsProvider(lesson.index)).value;
    _timings =
        timings != null &&
            timings.matches([
              for (final p in lesson.paragraphs)
                for (final w in p)
                  if (!w.isPunct) w.text,
            ])
        ? timings
        : WordTimings.none;
    final timed = !_timings.isEmpty;
    final textScale = ref.watch(textScaleProvider);
    final speed = ref.watch(playbackSpeedProvider);
    final settings = ref.read(settingsStoreProvider);
    final highlightWord = widget.highlightWord;
    final highlightTargets = highlightWord == null
        ? const <String>{}
        : {
            highlightWord.toLowerCase(),
            esperantigu(highlightWord).toLowerCase(),
          };

    final paragraphs = <Widget>[];
    var foundHighlight = false;
    var wordIndex = 0;
    for (final p in lesson.paragraphs) {
      // Attach punctuation to the preceding word so commas and periods do not
      // float in the 4px inter-word spacing (shared with the reading screen).
      final units = punctuatedUnits(p, (w) {
        final index = wordIndex++;
        final clip = clips[w.text.toLowerCase()];
        final emphasized =
            !foundHighlight && highlightTargets.contains(w.text.toLowerCase());
        if (emphasized) foundHighlight = true;
        return ClickableWord(
          key: emphasized ? _highlightKey : null,
          word: w,
          lookup: widget.lookup,
          emphasized: emphasized,
          index: index,
          spokenIndex: _spokenIndex,
          onSpoken: _follow,
          onPlayFrom: timed ? () => _playFrom(index) : null,
          onSpeak: timed
              ? () => _sayWord(index)
              : clip == null
              ? null
              : () => _sayClip(clip),
        );
      });
      paragraphs.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(spacing: 4, runSpacing: 6, children: units),
        ),
      );
    }
    if (foundHighlight && highlightWord != _scheduledScrollTarget) {
      _scheduledScrollTarget = highlightWord;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final context = _highlightKey.currentContext;
        if (context == null) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.2,
          duration: const Duration(milliseconds: 300),
        );
      });
    }

    return NotificationListener<UserScrollNotification>(
      onNotification: _onScroll,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/img/$nn.webp',
                semanticLabel: lesson.imageAlt,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 8),
            LessonAudioPlayer(
              controller: audio,
              lessonIndex: lesson.index,
              title: _audioTitle,
              initialSpeed: speed,
              onSpeedChanged: (v) {
                ref.read(playbackSpeedProvider.notifier).state = v;
                settings.setPlaybackSpeed(v);
              },
              loadResumeSeconds: () => settings.lessonPosition(lesson.index),
              onSavePosition: (s) =>
                  settings.setLessonPosition(lesson.index, s),
            ),
            const SizedBox(height: 8),
            // Lesson text honors the phone's font size and the Settings text
            // size together; the audio controls above follow the phone's only.
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: CombinedTextScaler(
                  MediaQuery.textScalerOf(context),
                  textScale,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    clips.isEmpty && !timed
                        ? 'Tap any word to see its translation.'
                        : timed
                        ? 'Tap a word for its translation or to play from there. '
                              'Long-press to hear it.'
                        : 'Tap a word for its translation, long-press to hear it.',
                    style: const TextStyle(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 12),
                  ...paragraphs,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
