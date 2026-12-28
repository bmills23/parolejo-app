import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_version.dart';
import '../state/providers.dart';
import '../state/refresh_providers.dart';
import 'about_screen.dart';
import 'whats_new.dart';

Future<void> resetAllData() async {
  final preferences = await SharedPreferences.getInstance();
  await preferences.clear();
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = ref.watch(darkModeProvider);
    final textScale = ref.watch(textScaleProvider);
    final donation = ref.watch(donationUrlProvider);
    final lang = ref.watch(courseLangProvider);
    final langs = ref.watch(languagesProvider).value ?? const [];
    final currentNative =
        langs.cast<Map<String, String>?>().firstWhere(
          (l) => l?['code'] == lang,
          orElse: () => null,
        )?['native'] ??
        lang;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            SwitchListTile(
              title: const Text('Dark mode'),
              value: dark,
              onChanged: (v) {
                ref.read(darkModeProvider.notifier).state = v;
                ref.read(settingsStoreProvider).setDark(v);
              },
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('Course language'),
              subtitle: Text(currentNative),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _pickLanguage(context, ref, langs, lang),
            ),
            ListTile(
              leading: const Icon(Icons.format_size),
              title: const Text('Text size'),
              subtitle: Text(
                '${(textScale * 100).round()}% (lesson and reading text)',
              ),
              trailing: Text('Aa', style: TextStyle(fontSize: 16 * textScale)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Slider(
                value: textScale,
                min: 0.8,
                max: 1.5,
                divisions: 7,
                label: '${(textScale * 100).round()}%',
                onChanged: (v) =>
                    ref.read(textScaleProvider.notifier).state = v,
                onChangeEnd: (v) =>
                    ref.read(settingsStoreProvider).setTextScale(v),
              ),
            ),
            Consumer(
              builder: (context, ref, _) {
                final reminder = ref.watch(reminderStateProvider).value;
                final enabled = reminder?.enabled ?? false;
                final blocked =
                    enabled &&
                    ref.watch(notificationsAllowedProvider).value == false;
                final minutes = reminder?.minutesOfDay ?? 19 * 60;
                final time =
                    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
                    '${(minutes % 60).toString().padLeft(2, '0')}';
                final controller = ref.read(refreshControllerProvider);
                return Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.notifications_outlined),
                      title: const Text('Refresh reminders'),
                      subtitle: Text(
                        blocked
                            ? remindersBlockedMessage
                            : 'A reminder on the day a finished lesson is due',
                      ),
                      value: enabled,
                      onChanged: (on) async {
                        final ok = await controller.setRemindersEnabled(on);
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(remindersBlockedMessage),
                            ),
                          );
                        }
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.schedule),
                      title: const Text('Reminder time'),
                      trailing: Text(time),
                      enabled: enabled,
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay(
                            hour: minutes ~/ 60,
                            minute: minutes % 60,
                          ),
                        );
                        if (picked != null) {
                          await controller.setReminderTime(
                            picked.hour * 60 + picked.minute,
                          );
                        }
                      },
                    ),
                    if (ref.watch(showDevToolsProvider))
                      ListTile(
                        leading: const Icon(Icons.bug_report_outlined),
                        title: const Text('Send a test reminder in one minute'),
                        subtitle: const Text('Development builds only'),
                        onTap: () async {
                          final sent = await controller.sendTestReminder();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                sent
                                    ? 'Test reminder in one minute. Leave the '
                                          'app to see it.'
                                    : 'Mark a lesson done first: the reminder '
                                          'opens its refresh.',
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Help & FAQ'),
              subtitle: const Text('parolejo.app/support'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openUrl('https://parolejo.app/support/'),
            ),
            ListTile(
              leading: const Icon(Icons.mail_outline),
              title: const Text('Contact support'),
              subtitle: const Text('support@parolejo.app'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openUrl(
                'mailto:support@parolejo.app'
                '?subject=Parolejo%20support',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('Report an issue'),
              subtitle: const Text('github.com/bryan-parolejo/parolejo-issues'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => _openUrl(
                'https://github.com/bryan-parolejo/parolejo-issues/issues',
              ),
            ),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('Parolejo on Mia Vivo'),
              subtitle: const Text('miavivo.net/profilo/parolejo'),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () =>
                  _openUrl('https://www.miavivo.net/profilo/parolejo/'),
            ),
            // Hidden until a donation URL is configured (donationUrlProvider),
            // so the app never ships a dead "Support" link.
            if (donation.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.volunteer_activism_outlined),
                title: const Text('Support Parolejo'),
                subtitle: const Text('Help fund new stories and art'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _openUrl(donation),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: const Text("What's new"),
              subtitle: const Text('Version $appVersion'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ChangelogScreen()),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('About & credits'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.delete_forever, color: Colors.red),
              title: const Text(
                'Reset all data',
                style: TextStyle(color: Colors.red),
              ),
              subtitle: const Text(
                'Erase all progress, saved answers, and settings',
              ),
              onTap: () => _confirmReset(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  void _pickLanguage(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, String>> langs,
    String current,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Course language',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            for (final l in langs)
              ListTile(
                title: Text(l['native'] ?? l['code'] ?? ''),
                subtitle: Text(languageSubtitle(l)),
                trailing: l['code'] == current
                    ? const Icon(Icons.check, color: Colors.green)
                    : null,
                onTap: () {
                  final code = l['code'] ?? 'en';
                  ref.read(courseLangProvider.notifier).state = code;
                  ref.read(settingsStoreProvider).setCourseLang(code);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset all data?'),
        content: const Text(
          'This permanently erases your lesson progress, saved exercise answers, and app settings. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final scheduler = ref.read(reminderSchedulerProvider);
    // Or a playing lesson would save its position again after the reset.
    ref.read(audioHandlerProvider).forgetLesson();
    await resetAllData();
    unawaited(scheduler.cancel());

    if (!context.mounted) return;

    ref.read(darkModeProvider.notifier).state = false;
    ref.read(courseLangProvider.notifier).state = 'en';
    ref.read(textScaleProvider.notifier).state = 1.0;
    ref.read(playbackSpeedProvider.notifier).state = 1.0;
    ref.invalidate(progressStoreProvider);
    ref.invalidate(exerciseAnswerStoreProvider);
    ref.invalidate(lessonDoneProvider);
    ref.invalidate(lessonDoneMapProvider);
    ref.invalidate(lastLessonProvider);
    ref.invalidate(nextLessonProvider);
    ref.invalidate(lessonTitlesProvider);
    ref.invalidate(reviewStatesProvider);
    ref.invalidate(dueLessonsProvider);
    ref.invalidate(reminderStateProvider);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('All data has been reset.')));
  }
}
