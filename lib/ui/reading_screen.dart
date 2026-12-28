import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logic/word_extraction.dart' show VocabLookup;
import '../models/reading_text.dart';
import '../state/providers.dart';
import 'widgets/clickable_word.dart';
import 'widgets/combined_text_scaler.dart';
import 'widgets/punctuated_units.dart';

/// A slim, text-only reader for a curated CI [ReadingText]. Reuses the existing
/// [ClickableWord] interaction (tap sheet + ESPDIC dictionary fallback) and the
/// same Wrap layout as the lesson Text tab. Owner-voice audio and the lesson
/// image are intentionally out of this first slice.
class ReadingScreen extends ConsumerWidget {
  final ReadingText reading;
  final VocabLookup lookup;
  const ReadingScreen({super.key, required this.reading, required this.lookup});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textScale = ref.watch(textScaleProvider);
    final paragraphs = <Widget>[
      for (final p in reading.paragraphs)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(
            spacing: 4,
            runSpacing: 6,
            children: punctuatedUnits(
              p,
              (w) => ClickableWord(word: w, lookup: lookup),
            ),
          ),
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(reading.title)),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            16 + MediaQuery.of(context).viewPadding.bottom,
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: CombinedTextScaler(
                MediaQuery.textScalerOf(context),
                textScale,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${reading.level} reading. Tap any word to see its translation.',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 12),
                ...paragraphs,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
