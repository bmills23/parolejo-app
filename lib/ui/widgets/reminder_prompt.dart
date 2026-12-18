import 'package:flutter/material.dart';

/// Explains refresh reminders before the system permission prompt. True when
/// the learner wants them.
Future<bool> askForReminders(BuildContext context) async {
  if (!context.mounted) return false;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Refresh reminders'),
      content: const Text(
        'Parolejo can remind you to review finished lessons, about two '
        'minutes on the day each one is due.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Turn on'),
        ),
      ],
    ),
  );
  return yes ?? false;
}
