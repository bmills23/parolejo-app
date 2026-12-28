import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../state/providers.dart';

/// The people upstream names for each course language. Opened from About.
class TranslatorsScreen extends ConsumerWidget {
  const TranslatorsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final credits = ref.watch(translatorsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Translators')),
      body: SafeArea(
        top: false,
        child: credits.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text("Couldn't load the names.")),
          data: (list) => ListView(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Translations and digitization, by language. Names as the '
                  'course project lists them.',
                ),
              ),
              for (final credit in list)
                ListTile(
                  title: Text(credit.native),
                  subtitle: Text(credit.label),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
