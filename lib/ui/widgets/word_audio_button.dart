import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/providers.dart';

/// Speaker button for a single Esperanto word. Renders nothing when no
/// bundled clip exists for the word. Never auto-plays.
class WordAudioButton extends ConsumerWidget {
  final String word;
  const WordAudioButton({super.key, required this.word});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clips = ref.watch(wordAudioProvider).value ?? const {};
    final path = clips[word.toLowerCase()];
    if (path == null) return const SizedBox.shrink();
    return IconButton(
      icon: const Icon(Icons.volume_up_outlined),
      visualDensity: VisualDensity.compact,
      tooltip: 'Play pronunciation',
      onPressed: () => ref.read(wordClipPlayerProvider).play(path),
    );
  }
}
