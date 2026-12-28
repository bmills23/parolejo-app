import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio/word_clip_player.dart';
import '../logic/answer_check.dart';
import '../logic/refresh_picker.dart';
import '../logic/refresh_schedule.dart';
import '../logic/word_extraction.dart';
import '../models/lesson.dart';
import '../models/word.dart';
import '../models/word_timings.dart';
import '../state/providers.dart';
import '../state/refresh_providers.dart';
import 'widgets/answer_field.dart';
import 'widgets/clickable_word.dart';
import 'widgets/punctuated_units.dart';
import 'widgets/reminder_prompt.dart';

enum _Step { listen, words, ending, question }

/// A two-minute look back at a finished lesson: hear a sentence, meet four of
/// its words again, complete one ending, answer one question about the story.
class RefreshScreen extends ConsumerStatefulWidget {
  const RefreshScreen({super.key, required this.lesson});
  final int lesson;

  @override
  ConsumerState<RefreshScreen> createState() => RefreshScreenState();
}

class RefreshScreenState extends ConsumerState<RefreshScreen> {
  RefreshPlan? _plan;
  Lesson? _lesson;
  List<WordToken> _words = const [];
  WordTimings _timings = WordTimings.none;
  LessonReviewState? _state;
  bool _wasDue = false;
  bool _saving = false;

  int _step = 0;
  List<_Step> _steps = const [];

  final _spoken = ValueNotifier<int?>(null);
  StreamSubscription<Duration>? _positions;
  late final WordClipPlayer _clips;
  ({int start, int end})? _playing;

  final _revealed = <int>{};
  List<TextEditingController> _blanks = const [];
  bool? _endingCorrect;
  int? _chosen;

  @visibleForTesting
  RefreshPlan? get plan => _plan;

  @override
  void initState() {
    super.initState();
    _clips = ref.read(wordClipPlayerProvider);
    _positions = _clips.segmentPositions.listen((position) {
      final span = _playing;
      // The player rests on the segment's last instant when it finishes;
      // that is the end of the sentence, not its last word.
      final finished = span != null && position >= _timings.words[span.end].end;
      final i = span == null || finished ? null : _timings.indexAt(position);
      _spoken.value = i != null && i >= span!.start && i <= span.end ? i : null;
    });
    _load();
  }

  @override
  void dispose() {
    _positions?.cancel();
    _clips.stop();
    _spoken.dispose();
    for (final c in _blanks) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final n = widget.lesson;
    final lesson = await ref.read(lessonProvider(n).future);
    final all = await ref.read(allLessonsProvider.future);
    final questions = await ref.read(refreshQuestionsProvider.future);
    final states = await ref.read(reviewStatesProvider.future);
    final vocab = await ref.read(vocabProvider.future);
    final timings = await ref.read(wordTimingsProvider(n).future);
    if (!mounted) return;
    final state = states[n] ?? LessonReviewState(lesson: n);
    final plan = pickRefresh(
      lesson: lesson,
      earlier: [
        for (final l in all)
          if (l.index < n) l,
      ],
      questions: questions[n] ?? const [],
      state: state,
      lookup: (k) => vocab[k],
      rng: ref.read(refreshRandomProvider),
    );
    final words = [
      for (final p in lesson.paragraphs)
        for (final w in p)
          if (!w.isPunct) w,
    ];
    final row = plan.completeRow == null
        ? null
        : lesson.complete[plan.completeRow!];
    setState(() {
      _lesson = lesson;
      _words = words;
      _timings = timings.matches([for (final w in words) w.text])
          ? timings
          : WordTimings.none;
      _state = state;
      // From the clock now, not a cached list that may predate a new day.
      _wasDue = dueLessons([state], ref.read(clockProvider)()).isNotEmpty;
      _plan = plan;
      _blanks = [
        for (final s in row?.segments ?? const [])
          if (s.isBlank) TextEditingController(),
      ];
      _steps = [
        _Step.listen,
        _Step.words,
        if (row != null) _Step.ending,
        if (plan.question != null) _Step.question,
      ];
    });
    await _playSpan(plan.listen);
  }

  List<String>? _lookup(String key) => ref.read(vocabProvider).value?[key];

  Future<void> _playSpan(({int start, int end}) span) async {
    if (_timings.isEmpty) return;
    await ref.read(audioHandlerProvider).pause();
    if (!mounted) return;
    _playing = span;
    final nn = widget.lesson.toString().padLeft(2, '0');
    await _clips.playSegment(
      'assets/audio/$nn.m4a',
      _timings.words[span.start].start,
      _timings.words[span.end].end,
    );
  }

  Future<void> _sayWord(int i) async {
    if (_timings.isEmpty) return;
    await ref.read(audioHandlerProvider).pause();
    if (!mounted) return;
    _playing = null;
    final clip = _timings.clip(i);
    final nn = widget.lesson.toString().padLeft(2, '0');
    await _clips.playSegment('assets/audio/$nn.m4a', clip.start, clip.end);
  }

  /// The story tokens of [span], punctuation included, as tappable words.
  Widget _sentence(({int start, int end}) span, {int? emphasize}) {
    final tokens = <WordToken>[];
    final indexOf = <WordToken, int>{};
    var index = 0;
    for (final p in _lesson!.paragraphs) {
      for (final t in p) {
        if (t.isPunct) {
          if (index > span.start &&
              index <= span.end + 1 &&
              tokens.isNotEmpty) {
            tokens.add(t);
          }
          continue;
        }
        if (index >= span.start && index <= span.end) {
          tokens.add(t);
          indexOf[t] = index;
        }
        index++;
      }
    }
    // Drop punctuation that opens the next sentence (e.g. a quote mark).
    while (tokens.isNotEmpty &&
        tokens.last.isPunct &&
        !RegExp(r'[.!?,;:]').hasMatch(tokens.last.text)) {
      tokens.removeLast();
    }
    return Wrap(
      spacing: 4,
      runSpacing: 6,
      children: punctuatedUnits(tokens, (w) {
        final i = indexOf[w]!;
        return ClickableWord(
          word: w,
          lookup: _lookup,
          index: i,
          spokenIndex: _spoken,
          emphasized: i == emphasize,
          onSpeak: _timings.isEmpty ? null : () => _sayWord(i),
        );
      }),
    );
  }

  Widget _plainWords(String text) => Wrap(
    spacing: 4,
    runSpacing: 6,
    children: [
      for (final w in text.split(' '))
        if (w.isNotEmpty)
          ClickableWord(
            word: WordToken(isPunct: false, text: w, morphemes: [w]),
            lookup: _lookup,
          ),
    ],
  );

  Future<void> _done() async {
    final plan = _plan!;
    setState(() => _saving = true);
    final question = plan.question;
    final updated = recordRefresh(
      _state!,
      ref.read(clockProvider)(),
      wasDue: _wasDue,
      missedWords: [for (final i in _revealed) _words[i].text.toLowerCase()],
      missedQuestionId: question != null && _chosen != question.answer
          ? question.id
          : null,
      missedCompleteRow: _endingCorrect == true ? null : plan.completeRow,
      sentenceStart: plan.listen.start,
      questionId: question?.id,
    );
    final controller = ref.read(refreshControllerProvider);
    await ref.read(reviewStoreProvider).save(updated);
    await controller.afterRefresh(
      askReminders: mounted ? () => askForReminders(context) : null,
    );
    if (mounted) Navigator.of(context).maybePop();
  }

  void _next() {
    if (_step + 1 < _steps.length) {
      _clips.stop();
      _playing = null;
      _spoken.value = null;
      setState(() => _step++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    final plan = _plan;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          lesson == null
              ? 'Refresh'
              : 'Refresh · ${lesson.index}. ${lesson.titleText}',
        ),
      ),
      body: plan == null || lesson == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Step ${_step + 1} of ${_steps.length}',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: (_step + 1) / _steps.length),
                  const SizedBox(height: 20),
                  ..._body(context, plan, lesson),
                  const SizedBox(height: 24),
                  _footer(),
                ],
              ),
            ),
    );
  }

  Widget _footer() {
    final last = _step == _steps.length - 1;
    final step = _steps[_step];
    final ready = switch (step) {
      _Step.ending => _endingCorrect != null,
      _Step.question => _chosen != null,
      _ => true,
    };
    return Align(
      alignment: Alignment.centerRight,
      child: FilledButton(
        onPressed: !ready || _saving ? null : (last ? _done : _next),
        child: Text(last ? 'Done' : 'Next'),
      ),
    );
  }

  List<Widget> _body(BuildContext context, RefreshPlan plan, Lesson lesson) {
    final theme = Theme.of(context);
    Widget heading(String text) =>
        Text(text, style: theme.textTheme.titleLarge);
    switch (_steps[_step]) {
      case _Step.listen:
        return [
          heading('Listen'),
          const SizedBox(height: 8),
          const Text('Tap any word for its meaning.'),
          const SizedBox(height: 16),
          _sentence(plan.listen),
          const SizedBox(height: 12),
          if (!_timings.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                icon: const Icon(Icons.replay),
                label: const Text('Play again'),
                onPressed: () => _playSpan(plan.listen),
              ),
            ),
        ];
      case _Step.words:
        return [
          heading('Words'),
          const SizedBox(height: 8),
          const Text('Do you remember these? Tap to check.'),
          const SizedBox(height: 12),
          for (final i in plan.words)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The button drops to its own line when large text leaves
                    // no room for it beside the word.
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  _words[i].text,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              if (!_timings.isEmpty)
                                IconButton(
                                  tooltip: 'Hear the word',
                                  icon: const Icon(Icons.volume_up),
                                  onPressed: () => _sayWord(i),
                                ),
                            ],
                          ),
                          if (!_revealed.contains(i))
                            TextButton(
                              onPressed: () => setState(() => _revealed.add(i)),
                              child: const Text('Show meaning'),
                            ),
                        ],
                      ),
                    ),
                    _sentence(plan.listen, emphasize: i),
                    if (_revealed.contains(i)) ...[
                      const SizedBox(height: 8),
                      Text(
                        (translateWord(_words[i], _lookup) ?? const []).join(
                          ', ',
                        ),
                        style: theme.textTheme.bodyLarge,
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ];
      case _Step.ending:
        final row = lesson.complete[plan.completeRow!];
        var blank = 0;
        return [
          heading('Complete the ending'),
          const SizedBox(height: 16),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 8,
            children: [
              for (final s in row.segments)
                if (s.isBlank)
                  AnswerField(controller: _blanks[blank++], solvo: s.solvo)
                else
                  Text(s.text, style: theme.textTheme.bodyLarge),
            ],
          ),
          const SizedBox(height: 12),
          if (_endingCorrect == null)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: () => setState(() {
                  var i = 0;
                  _endingCorrect = row.segments
                      .where((s) => s.isBlank)
                      .every((s) => isCorrect(_blanks[i++].text, s.solvo));
                }),
                child: const Text('Check'),
              ),
            )
          else ...[
            Text(
              _endingCorrect! ? 'Right.' : 'Not quite.',
              style: theme.textTheme.titleMedium,
            ),
            if (!_endingCorrect!)
              Text(
                'Answer: ${[for (final s in row.segments) s.isBlank ? s.solvo.split(' | ').first : s.text].join()}',
              ),
            if (row.translation != null) ...[
              const SizedBox(height: 4),
              Text(row.translation!),
            ],
          ],
        ];
      case _Step.question:
        final q = plan.question!;
        return [
          heading('Question'),
          const SizedBox(height: 16),
          _plainWords(q.question),
          const SizedBox(height: 16),
          for (var i = 0; i < q.options.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _chosen == null
                  ? OutlinedButton(
                      key: ValueKey('option-$i'),
                      style: OutlinedButton.styleFrom(
                        alignment: Alignment.centerLeft,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () {
                        setState(() => _chosen = i);
                        _playSpan((start: q.evidenceStart, end: q.evidenceEnd));
                      },
                      child: Text(q.options[i]),
                    )
                  : Row(
                      children: [
                        Icon(
                          i == q.answer
                              ? Icons.check_circle
                              : i == _chosen
                              ? Icons.cancel
                              : Icons.circle_outlined,
                          color: i == q.answer
                              ? Colors.green
                              : i == _chosen
                              ? theme.colorScheme.error
                              : null,
                          semanticLabel: i == q.answer
                              ? 'right'
                              : i == _chosen
                              ? 'wrong'
                              : null,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: _plainWords(q.options[i])),
                      ],
                    ),
            ),
          if (_chosen != null) ...[
            const SizedBox(height: 12),
            Text('From the story:', style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            _sentence((start: q.evidenceStart, end: q.evidenceEnd)),
            if (!_timings.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.replay),
                  label: const Text('Play again'),
                  onPressed: () =>
                      _playSpan((start: q.evidenceStart, end: q.evidenceEnd)),
                ),
              ),
          ],
        ];
    }
  }
}
