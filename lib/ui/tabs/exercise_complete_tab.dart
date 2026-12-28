import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../logic/answer_check.dart';
import '../../logic/answer_grammar.dart';
import '../../models/exercise.dart';
import '../../state/providers.dart';
import '../widgets/answer_field.dart';
import '../widgets/exercise_field_group.dart';

/// Complete the sentences: fill the missing morpheme(s).
class ExerciseCompleteTab extends ConsumerStatefulWidget {
  final List<CompleteRow> rows;
  final int lessonIndex;
  const ExerciseCompleteTab({
    super.key,
    required this.rows,
    required this.lessonIndex,
  });

  @override
  ConsumerState<ExerciseCompleteTab> createState() =>
      _ExerciseCompleteTabState();
}

class _ExerciseCompleteTabState extends ConsumerState<ExerciseCompleteTab> {
  late final ExerciseFields _fields;

  @override
  void initState() {
    super.initState();
    _fields = ExerciseFields(
      lesson: widget.lessonIndex,
      exerciseKey: 'complete',
      revealValues: [
        for (final row in widget.rows)
          for (final s in row.segments)
            if (s.isBlank) s.solvo,
      ],
      store: ref.read(exerciseAnswerStoreProvider),
    );
    _fields.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _fields.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final synonyms = ref.watch(synonymGroupsProvider).value ?? const {};
    var k = 0; // running blank index, matches revealValues order
    final rowWidgets = <Widget>[];
    for (var i = 0; i < widget.rows.length; i++) {
      final segs = <Widget>[];
      final blanks = widget.rows[i].segments.where((s) => s.isBlank).length;
      var blank = 0;
      for (var j = 0; j < widget.rows[i].segments.length; j++) {
        final s = widget.rows[i].segments[j];
        if (s.isBlank) {
          final useSemantic =
              _blankIsStandalone(widget.rows[i].segments, j) &&
              isEligibleContentWord(s.solvo);
          final field = AnswerField(
            controller: _fields.controllers[k],
            solvo: s.solvo,
            context: useSemantic
                ? AnswerCheckContext.eoContentWord(synonyms: synonyms)
                : const AnswerCheckContext.exact(),
            width: 80,
          );
          // A single blank is read out with its sentence. Several blanks in
          // one sentence have no name of their own, so number them.
          blank++;
          segs.add(
            blanks > 1
                ? Semantics(label: 'Blank $blank of $blanks', child: field)
                : field,
          );
          k++;
        } else {
          segs.add(Text(s.text));
        }
      }
      rowWidgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 28, child: Text('${i + 1}.')),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 2,
                      runSpacing: 4,
                      children: segs,
                    ),
                    if (widget.rows[i].translation case final t?)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          t,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Fill in the blanks. You may type cx, gx, hx, jx, sx, ux.',
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ),
        ...rowWidgets,
        SolvuForiguBar(
          onSolvu: () => setState(_fields.solveAll),
          onForigu: () => setState(_fields.clearAll),
        ),
      ],
    );
  }
}

final _edgeLetter = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿĈĉĜĝĤĥĴĵŜŝŬŭ]');

bool _blankIsStandalone(List<CompleteSegment> segments, int index) {
  final before = index > 0 && !segments[index - 1].isBlank
      ? segments[index - 1].text
      : '';
  final after = index + 1 < segments.length && !segments[index + 1].isBlank
      ? segments[index + 1].text
      : '';
  return _leftBoundary(before) && _rightBoundary(after);
}

bool _leftBoundary(String text) {
  if (text.isEmpty) return true;
  return !_edgeLetter.hasMatch(text[text.length - 1]);
}

bool _rightBoundary(String text) {
  if (text.isEmpty) return true;
  return !_edgeLetter.hasMatch(text[0]);
}
