import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../logic/answer_check.dart';
import '../../logic/answer_grammar.dart';
import '../../models/exercise.dart';
import '../../state/providers.dart';
import '../widgets/answer_field.dart';
import '../widgets/exercise_field_group.dart';

/// Answer: an English question, then a guided word-by-word translation into Esperanto.
class ExerciseTranslateAnswerTab extends ConsumerStatefulWidget {
  final List<TranslateAnswerRow> rows;
  final int lessonIndex;
  const ExerciseTranslateAnswerTab({
    super.key,
    required this.rows,
    required this.lessonIndex,
  });

  @override
  ConsumerState<ExerciseTranslateAnswerTab> createState() =>
      _ExerciseTranslateAnswerTabState();
}

class _ExerciseTranslateAnswerTabState
    extends ConsumerState<ExerciseTranslateAnswerTab> {
  late final ExerciseFields _fields;

  @override
  void initState() {
    super.initState();
    _fields = ExerciseFields(
      lesson: widget.lessonIndex,
      exerciseKey: 'translateAnswer',
      revealValues: [
        for (final row in widget.rows)
          for (final p in row.parts)
            if (p.kind == 'blank') p.solvo,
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
    var k = 0;
    final cards = <Widget>[];
    for (final row in widget.rows) {
      final parts = <Widget>[];
      for (final p in row.parts) {
        if (p.kind == 'punct') {
          parts.add(Text(p.text));
        } else {
          // The prompt stands above the field, where a long one can wrap; as
          // the field's own label it was cut off.
          parts.add(
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.label.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    // Read out as the field's name instead.
                    child: ExcludeSemantics(child: Text(p.label)),
                  ),
                Semantics(
                  label: p.label,
                  child: AnswerField(
                    controller: _fields.controllers[k],
                    solvo: p.solvo,
                    context: isEligibleContentWord(p.solvo)
                        ? AnswerCheckContext.eoContentWord(synonyms: synonyms)
                        : const AnswerCheckContext.exact(),
                    width: 130,
                  ),
                ),
              ],
            ),
          );
          k++;
        }
      }
      cards.add(
        Card(
          margin: const EdgeInsets.symmetric(vertical: 6),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.demando,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 8,
                  // Fields and punctuation line up under prompts of any height.
                  crossAxisAlignment: WrapCrossAlignment.end,
                  children: parts,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ...cards,
        SolvuForiguBar(
          onSolvu: () => setState(_fields.solveAll),
          onForigu: () => setState(_fields.clearAll),
        ),
      ],
    );
  }
}
