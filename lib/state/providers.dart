import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart'; // StateProvider (Riverpod 3.x)
import '../audio/lesson_audio_controller.dart';
import '../audio/word_clip_player.dart';
import '../data/content_repository.dart';
import '../data/settings_store.dart';
import '../data/progress_store.dart';
import '../data/exercise_answer_store.dart';
import '../app_version.dart';
import '../models/changelog.dart';
import '../models/word_timings.dart';
import '../models/lesson.dart';
import '../models/reading_text.dart';
import '../models/translator_credit.dart';
import '../logic/course_progress.dart';
import '../logic/dictionary.dart';
import '../logic/search_index.dart';
import '../logic/semantic_answer_index.dart';
import '../logic/synonym_index.dart';

/// Selected course-content language code (eo -> this language). Persisted via
/// SettingsStore; overridden in main() with the saved value.
final courseLangProvider = StateProvider<String>((ref) => 'en');

/// Whether the user has explicitly chosen a course language yet. Defaults to
/// true; overridden in main() with the persisted value so only a fresh
/// install (no saved course_lang) triggers the first-run prompt.
final langChosenProvider = StateProvider<bool>((ref) => true);

/// The language's Esperanto name, marked when upstream's translation was made
/// by an AI model (Bryan's call for 1.0, 2026-12-16).
String languageSubtitle(Map<String, String> language) {
  final name = language['esperante'] ?? '';
  return language['aiTranslated'] == 'true' ? '$name · AI-translated' : name;
}

/// The available course languages (from assets/content/languages.json):
/// each entry has code, native, esperante, and aiTranslated ("true") when the
/// translation was machine-made.
final languagesProvider = FutureProvider<List<Map<String, String>>>((
  ref,
) async {
  final raw = await rootBundle.loadString('assets/content/languages.json');
  return (jsonDecode(raw) as List)
      .map(
        (e) => (e as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
      )
      .toList();
});

/// Who upstream names for each course language, for the Translators page.
final translatorsProvider = FutureProvider<List<TranslatorCredit>>((ref) async {
  final raw = await rootBundle.loadString('assets/content/translators.json');
  return [
    for (final e in jsonDecode(raw) as List)
      TranslatorCredit.fromJson(e as Map),
  ];
});

/// Display name of the current course language: the native name from
/// languages.json (for example "Ελληνικά"), "English" for the en course, or the
/// raw code as a fallback when the languages list has not resolved yet or has no
/// matching entry.
final courseLanguageNameProvider = Provider<String>((ref) {
  final code = ref.watch(courseLangProvider);
  if (code == 'en') return 'English';
  final langs = ref.watch(languagesProvider).value;
  if (langs == null) return code;
  for (final l in langs) {
    if (l['code'] == code) {
      final native = l['native'];
      return (native == null || native.isEmpty) ? code : native;
    }
  }
  return code;
});

final contentRepoProvider = Provider(
  (ref) => ContentRepository(lang: ref.watch(courseLangProvider)),
);

/// Loads a curated CI reading text by id (CI library; lazy per id).
final readingTextProvider = FutureProvider.family<ReadingText, String>((
  ref,
  id,
) async {
  return ref.read(contentRepoProvider).readingText(id);
});

/// The app-wide audio handler. Overridden in main() with the AudioService-init'd
/// instance (audio_service requires a single handler).
final audioHandlerProvider = Provider<LessonAudioController>(
  (ref) => throw UnimplementedError('audioHandlerProvider must be overridden'),
);
final settingsStoreProvider = Provider((ref) => SettingsStore());

/// Remembered lesson-audio playback speed (1.0 = normal). Seeded in main() from
/// SettingsStore and updated when the user picks a speed in the player.
final playbackSpeedProvider = StateProvider<double>((ref) => 1.0);

/// Text scale for lesson and reading text (1.0 = default). Seeded in main().
final textScaleProvider = StateProvider<double>((ref) => 1.0);

/// The version whose "What's new" the user last saw, seeded in main() from
/// SettingsStore. Defaults to this build, so nothing pops up unless main()
/// says the user has not seen it yet.
final lastSeenVersionProvider = StateProvider<String?>((ref) => appVersion);

/// The bundled CHANGELOG.md, newest release first.
final changelogProvider = FutureProvider<List<ChangelogEntry>>((ref) async {
  return parseChangelog(await rootBundle.loadString('CHANGELOG.md'));
});

/// Donation / "Support Parolejo" link. GROUNDWORK: keep [donationUrl] empty
/// until the donation account (e.g. Ko-fi or Open Collective) is live. While it
/// is empty, the Settings "Support Parolejo" row stays hidden so the app never
/// ships a dead link. To turn it on, set [donationUrl] to the donation page URL
/// (it opens in the external browser) - that single edit lights up the row.
/// Donations must never unlock app features (App Store / Play policy).
const String donationUrl = '';

final donationUrlProvider = Provider<String>((ref) => donationUrl);

final lessonProvider = FutureProvider.family<Lesson, int>(
  (ref, index) => ref.watch(contentRepoProvider).lesson(index),
);

final vocabProvider = FutureProvider<Map<String, List<String>>>(
  (ref) => ref.watch(contentRepoProvider).vocab(),
);

final vocabPosProvider = FutureProvider<Map<String, String>>(
  (ref) => ref.watch(contentRepoProvider).vocabPos(),
);

final appendicesProvider = FutureProvider<Map<String, dynamic>>(
  (ref) => ref.watch(contentRepoProvider).appendices(),
);

/// Original Parolejo enrichment (affix worked-examples, color derivation).
/// Authored content, English, language-independent.
final enrichmentProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final raw = await rootBundle.loadString('assets/content/enrichment.json');
  return jsonDecode(raw) as Map<String, dynamic>;
});

/// Parses the dictionary, prebuilds search entries, and builds the semantic
/// answer index in one background isolate pass.
({
  Dictionary dictionary,
  List<SearchEntry> searchEntries,
  SemanticAnswerIndex? answerIndex,
})
_parseDictionaryBundle((String dictRaw, String equivRaw) input) {
  try {
    final dictionary = Dictionary.fromJson(jsonDecode(input.$1) as Map);
    final curated = parseAnswerEquivalences(input.$2);
    return (
      dictionary: dictionary,
      searchEntries: buildDictionaryEntries(dictionary),
      answerIndex: SemanticAnswerIndex.fromRows(
        dictionary.rows,
        curatedEnglishVariants: curated,
      ),
    );
  } catch (_) {
    // Corrupt or unparseable dictionary: degrade to deterministic-only grading
    // rather than throwing into the isolate (which would never resolve).
    final dictionary = Dictionary.fromJson({'v': 1, 'e': const []});
    return (
      dictionary: dictionary,
      searchEntries: const <SearchEntry>[],
      answerIndex: null,
    );
  }
}

final _dictionaryBundleProvider =
    FutureProvider<
      ({
        Dictionary dictionary,
        List<SearchEntry> searchEntries,
        SemanticAnswerIndex? answerIndex,
      })
    >((ref) async {
      try {
        final dictRaw = await rootBundle.loadString(
          'assets/content/dictionary.json',
        );
        final equivRaw = await rootBundle
            .loadString('assets/content/answer_equivalences.json')
            .catchError((_) => '{}');
        return await compute(_parseDictionaryBundle, (dictRaw, equivRaw));
      } catch (_) {
        final dictionary = Dictionary.fromJson({'v': 1, 'e': const []});
        return (
          dictionary: dictionary,
          searchEntries: const <SearchEntry>[],
          answerIndex: null,
        );
      }
    });

final dictionaryProvider = FutureProvider<Dictionary>(
  (ref) async => (await ref.watch(_dictionaryBundleProvider.future)).dictionary,
);

final semanticAnswerIndexProvider = FutureProvider<SemanticAnswerIndex?>(
  (ref) async =>
      (await ref.watch(_dictionaryBundleProvider.future)).answerIndex,
);

/// Curated Esperanto-answer synonym groups (word -> its group-mates).
/// Empty if the asset is missing or unparseable.
final synonymGroupsProvider = FutureProvider<Map<String, Set<String>>>((
  ref,
) async {
  final raw = await rootBundle
      .loadString('assets/content/answer_synonyms.json')
      .catchError((_) => '[]');
  return parseSynonymGroups(raw);
});

/// All 12 lessons loaded (for the all-vocab flashcard deck + search).
final allLessonsProvider = FutureProvider<List<Lesson>>((ref) async {
  final repo = ref.watch(contentRepoProvider);
  return Future.wait([for (var i = 1; i <= 12; i++) repo.lesson(i)]);
});

/// Titles of all 12 lessons (for the home list).
final lessonTitlesProvider = FutureProvider<List<String>>((ref) async {
  final repo = ref.watch(contentRepoProvider);
  final lessons = await Future.wait([
    for (var i = 1; i <= 12; i++) repo.lesson(i),
  ]);
  return [for (final l in lessons) l.titleText];
});

final progressStoreProvider = Provider((ref) => ProgressStore());
final exerciseAnswerStoreProvider = Provider((ref) => ExerciseAnswerStore());

/// Whether a lesson is marked done (refreshable so the badge updates on toggle).
final lessonDoneProvider = FutureProvider.family<bool, int>(
  (ref, index) => ref.read(progressStoreProvider).isLessonDone(index),
);

/// The last lesson the user opened, for "continue where you left off".
final lastLessonProvider = FutureProvider<int?>(
  (ref) => ref.read(progressStoreProvider).lastLesson(),
);

/// All 12 done flags at once (drives the Continue card + progress bar).
final lessonDoneMapProvider = FutureProvider<Map<int, bool>>((ref) async {
  final store = ref.read(progressStoreProvider);
  final entries = await Future.wait([
    for (var i = 1; i <= 12; i++)
      store.isLessonDone(i).then((d) => MapEntry(i, d)),
  ]);
  return Map.fromEntries(entries);
});

/// First unfinished lesson (1 on a fresh install); null when all 12 are done.
final nextLessonProvider = FutureProvider<int?>((ref) async {
  final done = await ref.watch(lessonDoneMapProvider.future);
  return nextUnfinishedLesson(done, 12);
});

final _courseSearchIndexProvider = FutureProvider<List<SearchEntry>>((
  ref,
) async {
  final lessons = await ref.watch(allLessonsProvider.future);
  final vocab = await ref.watch(vocabProvider.future);
  return buildSearchIndex(lessons, vocab);
});

/// Cross-lesson + ESPDIC search index.
///
/// Course entries are returned as soon as they are ready. Dictionary entries are
/// appended after [dictionaryProvider] resolves, without blocking course search.
final searchIndexProvider = FutureProvider<List<SearchEntry>>((ref) async {
  final bundleAsync = ref.watch(_dictionaryBundleProvider);
  final courseEntries = await ref.watch(_courseSearchIndexProvider.future);
  final bundle = bundleAsync.value;
  if (bundle == null) return courseEntries;
  return [...courseEntries, ...bundle.searchEntries];
});

/// Word (lowercased) -> per-word audio clip asset path ("words/<hash>.mp3").
/// Empty if the bank is missing.
final wordAudioProvider = FutureProvider<Map<String, String>>((ref) async {
  try {
    final raw = await rootBundle.loadString('assets/content/word_audio.json');
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k.toString(), v.toString()),
    );
  } catch (_) {
    return {};
  }
});

/// Word timings for a lesson's recording; [WordTimings.none] if missing.
final wordTimingsProvider = FutureProvider.family<WordTimings, int>((
  ref,
  lesson,
) async {
  final nn = lesson.toString().padLeft(2, '0');
  try {
    final raw = await rootBundle.loadString('assets/content/align/$nn.json');
    return WordTimings.fromJson(jsonDecode(raw) as Map);
  } catch (_) {
    return WordTimings.none;
  }
});

/// Plays the per-word clips (separate from the lesson player).
final wordClipPlayerProvider = Provider<WordClipPlayer>((ref) {
  final p = WordClipPlayer();
  ref.onDispose(p.dispose);
  return p;
});

/// Dark mode flag. Overridden at startup in main() with the persisted value.
final darkModeProvider = StateProvider<bool>((ref) => false);
