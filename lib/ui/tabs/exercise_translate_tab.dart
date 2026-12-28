import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../logic/answer_check.dart';
import '../../models/exercise.dart';
import '../../state/providers.dart';
import '../widgets/answer_field.dart';
import '../widgets/exercise_field_group.dart';

/// Translate: label is an Esperanto word, type the translation.
class ExerciseTranslateTab extends ConsumerStatefulWidget {
  final List<TranslateItem> items;
  final int lessonIndex;
  const ExerciseTranslateTab({
    super.key,
    required this.items,
    required this.lessonIndex,
  });

  @override
  ConsumerState<ExerciseTranslateTab> createState() =>
      _ExerciseTranslateTabState();
}

class _ExerciseTranslateTabState extends ConsumerState<ExerciseTranslateTab> {
  late final ExerciseFields _fields;

  @override
  void initState() {
    super.initState();
    _fields = ExerciseFields(
      lesson: widget.lessonIndex,
      exerciseKey: 'translate',
      revealValues: [
        for (final it in widget.items) it.solvo.split(' | ').first,
      ],
      store: ref.read(exerciseAnswerStoreProvider),
      lang: ref.read(courseLangProvider),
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
    final answerIndex = ref.watch(semanticAnswerIndexProvider).value;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Translate each word. You may type cx, gx, hx, jx, sx, ux.',
            style: TextStyle(fontStyle: FontStyle.italic),
          ),
        ),
        ...widget.items.asMap().entries.map(
          (e) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    '${e.value.prompt}:',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Expanded(
                  child: AnswerField(
                    controller: _fields.controllers[e.key],
                    solvo: e.value.solvo,
                    context: AnswerCheckContext.englishAnswer(
                      answerIndex: answerIndex,
                      promptHeadword: e.value.prompt,
                    ),
                    width: 240,
                    fillWidth: true,
                  ),
                ),
              ],
            ),
          ),
        ),
        SolvuForiguBar(
          onSolvu: () => setState(_fields.solveAll),
          onForigu: () => setState(_fields.clearAll),
        ),
      ],
    );
  }
}
