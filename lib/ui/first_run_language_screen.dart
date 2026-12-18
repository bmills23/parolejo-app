import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/providers.dart';

class FirstRunLanguageScreen extends ConsumerWidget {
  const FirstRunLanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final langs = ref.watch(languagesProvider).value ?? const [];

    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Choose your language'),
          automaticallyImplyLeading: false,
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Translations and explanations will be shown in this language. You can change it anytime in Settings.',
                ),
              ),
              Expanded(
                child: langs.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        children: [
                          for (final l in langs)
                            ListTile(
                              title: Text(l['native'] ?? l['code'] ?? ''),
                              subtitle: Text(languageSubtitle(l)),
                              onTap: () {
                                final code = l['code'] ?? 'en';
                                ref.read(courseLangProvider.notifier).state =
                                    code;
                                ref
                                    .read(settingsStoreProvider)
                                    .setCourseLang(code);
                                ref.read(langChosenProvider.notifier).state =
                                    true;
                                Navigator.of(context).pop();
                              },
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
