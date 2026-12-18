import 'package:flutter/material.dart';
import '../../models/lesson.dart';
import '../../logic/word_extraction.dart';
import '../widgets/word_audio_button.dart';

/// Lists the unique whole words that appear in this lesson's text (full forms
/// like "amiko", not bare stems) with their translations.
class NewWordsTab extends StatelessWidget {
  final Lesson lesson;
  final VocabLookup lookup;
  const NewWordsTab({super.key, required this.lesson, required this.lookup});

  @override
  Widget build(BuildContext context) {
    final entries = lessonGlossary(lesson, lookup);
    if (entries.isEmpty) {
      return const Center(child: Text('No glossary entries for this lesson.'));
    }
    return SafeArea(
      top: false,
      child: ListView(
        children: entries
            .map(
              (e) => ListTile(
                dense: true,
                title: Text(e.text),
                subtitle: Text(e.translation.join(', ')),
                trailing: WordAudioButton(word: e.text),
              ),
            )
            .toList(),
      ),
    );
  }
}
