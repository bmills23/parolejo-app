import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logic/search_index.dart';
import '../state/providers.dart';
import 'lesson_screen.dart';
import 'widgets/word_audio_button.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

enum SearchScope { course, all }

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String _q = '';
  SearchDirection _direction = SearchDirection.all;
  SearchScope _scope = SearchScope.course;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      setState(() => _q = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final indexAsync = ref.watch(searchIndexProvider);
    final dictionaryAsync = ref.watch(dictionaryProvider);
    final langName = ref.watch(courseLanguageNameProvider);
    final isEnglishCourse = ref.watch(courseLangProvider) == 'en';
    final dictionaryStillLoading =
        dictionaryAsync.isLoading && dictionaryAsync.value == null;
    return Scaffold(
      appBar: AppBar(title: const Text('Dictionary')),
      body: SafeArea(
        top: false,
        // One scroll view for the controls and the results: on a phone held
        // sideways the keyboard leaves no room for results under the controls.
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Search Esperanto or $langName',
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: _onQueryChanged,
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegmentedButton<SearchDirection>(
                        segments: [
                          const ButtonSegment(
                            value: SearchDirection.all,
                            label: Text('Both'),
                          ),
                          ButtonSegment(
                            value: SearchDirection.eoToEn,
                            label: Text('EO → $langName'),
                          ),
                          ButtonSegment(
                            value: SearchDirection.enToEo,
                            label: Text('$langName → EO'),
                          ),
                        ],
                        selected: {_direction},
                        onSelectionChanged: (selection) {
                          setState(() => _direction = selection.single);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SegmentedButton<SearchScope>(
                        segments: const [
                          ButtonSegment(
                            value: SearchScope.course,
                            label: Text('Course'),
                          ),
                          ButtonSegment(
                            value: SearchScope.all,
                            label: Text('All'),
                          ),
                        ],
                        selected: {_scope},
                        onSelectionChanged: (s) {
                          setState(() => _scope = s.single);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (dictionaryStillLoading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Dictionary still loading...',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            indexAsync.when(
              loading: () => const _Message(CircularProgressIndicator()),
              error: (e, _) => _Message(Text('Error: $e')),
              data: (index) {
                final scoped = _scope == SearchScope.all
                    ? index
                    : [
                        for (final e in index)
                          if (e.source == SearchEntry.courseSource) e,
                      ];
                if (_q.isEmpty) {
                  if (_scope == SearchScope.course) {
                    final list = [...scoped]
                      ..sort((a, b) => a.eoLower.compareTo(b.eoLower));
                    return SliverList.builder(
                      itemCount: list.length,
                      itemBuilder: (c, i) => _ResultTile(
                        list[i],
                        isEnglishCourse: isEnglishCourse,
                      ),
                    );
                  }
                  return const _Message(
                    Text('Type to search course words and ESPDIC.'),
                  );
                }
                final results = searchEntries(
                  scoped,
                  _q,
                  direction: _direction,
                );
                if (results.isEmpty) {
                  if (_scope == SearchScope.course) {
                    return _Message(
                      TextButton.icon(
                        icon: const Icon(Icons.travel_explore),
                        label: const Text(
                          'No course matches - Search all of ESPDIC',
                        ),
                        onPressed: () {
                          setState(() => _scope = SearchScope.all);
                        },
                      ),
                    );
                  }
                  return const _Message(Text('No matches.'));
                }
                return SliverList.builder(
                  itemCount: results.length,
                  itemBuilder: (c, i) =>
                      _ResultTile(results[i], isEnglishCourse: isEnglishCourse),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown in place of the results, centred in the space under the controls.
class _Message extends StatelessWidget {
  final Widget child;
  const _Message(this.child);

  @override
  Widget build(BuildContext context) =>
      SliverFillRemaining(hasScrollBody: false, child: Center(child: child));
}

class _ResultTile extends StatelessWidget {
  final SearchEntry entry;
  final bool isEnglishCourse;
  const _ResultTile(this.entry, {this.isEnglishCourse = true});

  @override
  Widget build(BuildContext context) {
    final inLessons = entry.lessons.isNotEmpty;
    final isDict = entry.source == SearchEntry.dictSource;
    return ListTile(
      dense: true,
      title: Text(entry.eo),
      subtitle: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(entry.translations.join(', ')),
          if (inLessons) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final lesson in entry.lessons)
                  ActionChip(
                    label: Text('L$lesson'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onPressed: () => _openLesson(context, lesson),
                  ),
              ],
            ),
          ],
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WordAudioButton(word: entry.eo),
          if (isDict) _DictionaryBadge(isEnglishCourse: isEnglishCourse),
        ],
      ),
      onTap: isDict
          ? () => _showDictionarySheet(context, isEnglishCourse)
          : inLessons
          ? () => _openLesson(context, entry.lessons.first)
          : null,
    );
  }

  void _openLesson(BuildContext context, int lesson) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LessonScreen(index: lesson, highlightWord: entry.eo),
      ),
    );
  }

  void _showDictionarySheet(BuildContext context, bool isEnglishCourse) {
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.eo, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(entry.translations.join(', ')),
              const SizedBox(height: 4),
              Text(
                isEnglishCourse
                    ? 'From ESPDIC dictionary · CC BY 3.0'
                    : 'From ESPDIC dictionary (English) · CC BY 3.0',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DictionaryBadge extends StatelessWidget {
  final bool isEnglishCourse;
  const _DictionaryBadge({this.isEnglishCourse = true});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final badge = DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          'ESPDIC',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ),
    );
    if (isEnglishCourse) return badge;
    return Tooltip(message: 'English (ESPDIC)', child: badge);
  }
}
