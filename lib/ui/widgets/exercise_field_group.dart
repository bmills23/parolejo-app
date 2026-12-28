import 'package:flutter/material.dart';
import '../../data/exercise_answer_store.dart';

/// Manages the text controllers for one exercise: loads saved answers, saves on
/// change, and supports reveal-all (Solvu) / clear-all (Forigu).
class ExerciseFields {
  final int lesson;
  final String exerciseKey;
  final List<String> revealValues; // the value to fill on Solvu, per blank
  final ExerciseAnswerStore store;

  /// The course language, for an exercise answered in that language.
  final String? lang;
  late final List<TextEditingController> controllers;

  ExerciseFields({
    required this.lesson,
    required this.exerciseKey,
    required this.revealValues,
    required this.store,
    this.lang,
  }) {
    controllers = List.generate(
      revealValues.length,
      (_) => TextEditingController(),
    );
  }

  /// Loads any saved answers into the controllers and starts persisting changes.
  /// An answer saved before keys had a language, and not moved at the start of
  /// the app (ExerciseAnswerStore.migrateTranslateAnswers), moves to the
  /// current one.
  Future<void> load() async {
    final moves = <Future<void>>[];
    for (var i = 0; i < controllers.length; i++) {
      final key = store.answerKey(lesson, exerciseKey, i, lang: lang);
      final oldKey = store.answerKey(lesson, exerciseKey, i);
      var saved = await store.answer(key);
      if (saved.isEmpty && key != oldKey) {
        saved = await store.answer(oldKey);
        if (saved.isNotEmpty) moves.add(store.moveAnswer(oldKey, key));
      }
      if (saved.isNotEmpty) controllers[i].text = saved;
      controllers[i].addListener(
        () => store.setAnswer(key, controllers[i].text),
      );
    }
    // Waited for last, so slow storage does not hold up the fields.
    await Future.wait(moves);
  }

  void solveAll() {
    for (var i = 0; i < controllers.length; i++) {
      controllers[i].text = revealValues[i];
    }
  }

  void clearAll() {
    for (final c in controllers) {
      c.text = '';
    }
  }

  void dispose() {
    for (final c in controllers) {
      c.dispose();
    }
  }
}

/// The Solvu (reveal all) + Forigu (clear all) button row, matching the website.
class SolvuForiguBar extends StatelessWidget {
  final VoidCallback onSolvu;
  final VoidCallback onForigu;
  const SolvuForiguBar({
    super.key,
    required this.onSolvu,
    required this.onForigu,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        children: [
          FilledButton.icon(
            onPressed: onSolvu,
            icon: const Icon(Icons.visibility),
            label: const Text('Solvu'),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: onForigu,
            icon: const Icon(Icons.clear),
            label: const Text('Forigu'),
          ),
        ],
      ),
    );
  }
}
