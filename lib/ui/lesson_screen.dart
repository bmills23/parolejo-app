import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/providers.dart';
import '../state/refresh_providers.dart';
import 'widgets/reminder_prompt.dart';
import 'tabs/text_tab.dart';
import 'tabs/grammar_tab.dart';
import 'tabs/new_words_tab.dart';
import 'tabs/exercise_translate_tab.dart';
import 'tabs/exercise_complete_tab.dart';
import 'tabs/exercise_translate_answer_tab.dart';
import 'flashcards_screen.dart';

class LessonScreen extends ConsumerStatefulWidget {
  final int index;
  final String? highlightWord;
  const LessonScreen({super.key, required this.index, this.highlightWord});

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tab;

  @override
  void initState() {
    super.initState();
    final store = ref.read(progressStoreProvider);
    // Record the most-recently-opened lesson and refresh the Home "Continue"
    // tile, which reads the cached lastLessonProvider (otherwise stale until
    // the app restarts).
    store.setLastLesson(widget.index).then((_) {
      if (mounted) ref.invalidate(lastLessonProvider);
    });
    // Restore the tab the user last viewed in this lesson.
    store.lessonTab(widget.index).then((initial) {
      if (!mounted) return;
      final initialIndex = widget.highlightWord == null
          ? initial.clamp(0, 5).toInt()
          : 0;
      final c = TabController(
        length: 6,
        vsync: this,
        initialIndex: initialIndex,
      );
      c.addListener(() {
        if (!c.indexIsChanging) store.setLessonTab(widget.index, c.index);
      });
      setState(() => _tab = c);
    });
  }

  @override
  void dispose() {
    _tab?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lessonAsync = ref.watch(lessonProvider(widget.index));
    final vocabAsync = ref.watch(vocabProvider);
    final tab = _tab;
    if (tab == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return lessonAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error loading lesson ${widget.index}:\n$e')),
      ),
      data: (lesson) {
        final vocab = vocabAsync.value ?? const <String, List<String>>{};
        List<String>? lookup(String key) => vocab[key];
        final done = ref.watch(lessonDoneProvider(widget.index)).value ?? false;
        return Scaffold(
          appBar: AppBar(
            title: Text('${widget.index}. ${lesson.titleText}'),
            actions: [
              IconButton(
                tooltip: done ? 'Mark not done' : 'Mark lesson done',
                icon: Icon(
                  done ? Icons.check_circle : Icons.check_circle_outline,
                ),
                onPressed: () => ref
                    .read(refreshControllerProvider)
                    .setLessonDone(
                      widget.index,
                      !done,
                      askReminders: () => askForReminders(context),
                    ),
              ),
              IconButton(
                tooltip: 'Flashcards for this lesson',
                icon: const Icon(Icons.style),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => FlashcardsScreen(lessonIndex: widget.index),
                  ),
                ),
              ),
            ],
            bottom: TabBar(
              controller: tab,
              isScrollable: true,
              tabs: const [
                Tab(text: 'Text'),
                Tab(text: 'Grammar'),
                Tab(text: 'New words'),
                Tab(text: 'Translate'),
                Tab(text: 'Complete'),
                Tab(text: 'Answer'),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: TabBarView(
              controller: tab,
              children: [
                TextTab(
                  lesson: lesson,
                  lookup: lookup,
                  highlightWord: widget.highlightWord,
                ),
                GrammarTab(markdown: lesson.grammar),
                NewWordsTab(lesson: lesson, lookup: lookup),
                ExerciseTranslateTab(
                  items: lesson.translate,
                  lessonIndex: widget.index,
                ),
                ExerciseCompleteTab(
                  rows: lesson.complete,
                  lessonIndex: widget.index,
                ),
                ExerciseTranslateAnswerTab(
                  rows: lesson.translateAnswer,
                  lessonIndex: widget.index,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
