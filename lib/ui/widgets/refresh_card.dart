import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/refresh_picker.dart';
import '../../logic/refresh_schedule.dart';
import '../../state/providers.dart';
import '../../state/refresh_providers.dart';
import '../refresh_screen.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Next refresh: tomorrow", a weekday within the week, else "in N days".
String nextRefreshLabel(DateTime due, DateTime now) {
  // UTC dates so a DST change never makes a day 23 or 25 hours long.
  final n = DateTime.utc(
    due.year,
    due.month,
    due.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
  if (n <= 0) return 'Next refresh: today';
  if (n == 1) return 'Next refresh: tomorrow';
  if (n <= 6) return 'Next refresh: ${_weekdays[due.weekday - 1]}';
  return 'Next refresh: in $n days';
}

/// Home's card for review: what is due, or when the next refresh is.
class RefreshCard extends ConsumerWidget {
  const RefreshCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final states = ref.watch(reviewStatesProvider).value;
    final due = ref.watch(dueLessonsProvider).value;
    final reminder = ref.watch(reminderStateProvider).value;
    if (states == null || due == null) return const SizedBox.shrink();
    final done = [
      for (final s in states.values)
        if (s.doneAt != null) s,
    ];
    if (done.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final now = ref.read(clockProvider)();

    void open(int lesson) => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => RefreshScreen(lesson: lesson)));

    final children = <Widget>[];
    if (due.isNotEmpty) {
      final n = due.first;
      final lesson = ref.watch(lessonProvider(n)).value;
      children.addAll([
        Text(
          lesson == null ? 'Refresh · $n' : 'Refresh · $n. ${lesson.titleText}',
          style: theme.textTheme.titleMedium,
        ),
        if (lesson != null) ...[
          const SizedBox(height: 4),
          Text(
            reminderLine(lesson),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () => open(n),
            child: const Text('Start'),
          ),
        ),
      ]);
    } else {
      final next = done
          .map(dueDay)
          .whereType<DateTime>()
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final latest = mostRecentlyDone(done, now)!;
      children.add(
        Row(
          children: [
            Expanded(
              child: Text(
                nextRefreshLabel(next, now),
                style: theme.textTheme.titleSmall,
              ),
            ),
            TextButton(
              onPressed: () => open(latest.lesson),
              child: const Text('Refresh anyway'),
            ),
          ],
        ),
      );
    }
    if (reminder != null && reminder.enabled && reminder.ignoredCount >= 2) {
      children.add(
        Row(
          children: [
            const Expanded(
              child: Text('Reminders paused after two were missed.'),
            ),
            TextButton(
              onPressed: () async {
                final ok = await ref
                    .read(refreshControllerProvider)
                    .resumeReminders();
                if (!ok && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(remindersBlockedMessage)),
                  );
                }
              },
              child: const Text('Turn back on'),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ),
    );
  }
}
