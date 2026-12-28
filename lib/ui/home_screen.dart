import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logic/course_progress.dart';
import '../state/providers.dart';
import 'lesson_screen.dart';
import 'settings_screen.dart';
import 'reading_screen.dart';
import 'widgets/refresh_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titlesAsync = ref.watch(lessonTitlesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Parolejo'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: titlesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (titles) => SafeArea(
          top: false,
          child: ListView(
            children: [
              Consumer(
                builder: (context, ref, _) {
                  final doneMap =
                      ref.watch(lessonDoneMapProvider).value ?? const {};
                  final next = nextUnfinishedLesson(doneMap, titles.length);
                  final count = doneCount(doneMap);
                  final theme = Theme.of(context);
                  final String label;
                  final int target;
                  if (next == null) {
                    label = 'Course complete - review any lesson';
                    target = titles.length;
                  } else if (count == 0 && next == 1) {
                    label = 'Start · 1. ${titles[0]}';
                    target = 1;
                  } else {
                    label = 'Continue · $next. ${titles[next - 1]}';
                    target = next;
                  }
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Card(
                      color: theme.colorScheme.primary,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => LessonScreen(index: target),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: theme.colorScheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: titles.isEmpty
                                            ? 0
                                            : count / titles.length,
                                        backgroundColor: theme
                                            .colorScheme
                                            .onPrimary
                                            .withValues(alpha: .25),
                                        color: theme.colorScheme.onPrimary,
                                        minHeight: 6,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$count/${titles.length}',
                                    style: theme.textTheme.labelMedium
                                        ?.copyWith(
                                          color: theme.colorScheme.onPrimary,
                                        ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const RefreshCard(),
              const Divider(),
              const _SectionHeader('Esperanto in 12 Lessons'),
              for (var i = 0; i < titles.length; i++)
                ListTile(
                  leading: CircleAvatar(child: Text('${i + 1}')),
                  title: Text(titles[i]),
                  trailing: Consumer(
                    builder: (context, ref, _) {
                      final done =
                          ref.watch(lessonDoneProvider(i + 1)).value ?? false;
                      return done
                          ? const Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              semanticLabel: 'Lesson done',
                            )
                          : const Icon(Icons.chevron_right);
                    },
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => LessonScreen(index: i + 1),
                    ),
                  ),
                ),
              const Divider(),
              const _SectionHeader('Reading library (beta)'),
              _NavTile(
                icon: Icons.auto_stories,
                label: 'La novaj vestoj de la imperiestro',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Consumer(
                      builder: (context, ref, _) {
                        final readingAsync = ref.watch(
                          readingTextProvider(
                            'ci-b1-andersen-imperiestro-vestoj',
                          ),
                        );
                        final vocab =
                            ref.watch(vocabProvider).value ?? const {};
                        return readingAsync.when(
                          loading: () => const Scaffold(
                            body: Center(child: CircularProgressIndicator()),
                          ),
                          error: (e, _) =>
                              Scaffold(body: Center(child: Text('Error: $e'))),
                          data: (reading) => ReadingScreen(
                            reading: reading,
                            lookup: (k) => vocab[k],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.bold,
        color: Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _NavTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _NavTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
