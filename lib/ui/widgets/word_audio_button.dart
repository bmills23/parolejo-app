import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../state/providers.dart';

/// Speaker button for a single Esperanto word. Renders nothing when no
/// bundled clip exists for the word. Never auto-plays. Pauses the lesson, so
/// the two are not heard at once.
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
      onPressed: () async {
        // Read first: this button may be gone once the lesson has paused.
        final player = ref.read(wordClipPlayerProvider);
        await ref.read(audioHandlerProvider).pause();
        await player.play(path);
      },
    );
  }
}
