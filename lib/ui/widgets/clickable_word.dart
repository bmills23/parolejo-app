import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../logic/dictionary.dart';
import '../../models/word.dart';
import '../../logic/word_extraction.dart' show VocabLookup, lookupCI;
import '../../state/providers.dart';

/// A tappable word in a lesson text. Tapping shows the whole-word translation
/// plus a per-morpheme (root) breakdown, mirroring the site's popover.
class ClickableWord extends ConsumerStatefulWidget {
  final WordToken word;
  final VocabLookup lookup;
  final bool emphasized;

  /// Says this word. Null when there is no audio for it, in which case the
  /// button is hidden.
  final VoidCallback? onSpeak;

  /// Starts the lesson recording at this word. Null when the text has no
  /// word timings.
  final VoidCallback? onPlayFrom;

  /// Position of this word in the text, and the position of the word the
  /// narrator is saying; the word is highlighted while the two are equal.
  final int? index;
  final ValueListenable<int?>? spokenIndex;

  /// Called with this word's context when it becomes the spoken word, so the
  /// text can scroll to keep it in view.
  final void Function(BuildContext wordContext)? onSpoken;
  const ClickableWord({
    super.key,
    required this.word,
    required this.lookup,
    this.onSpeak,
    this.onPlayFrom,
    this.index,
    this.spokenIndex,
    this.onSpoken,
    this.emphasized = false,
  });

  @override
  ConsumerState<ClickableWord> createState() => _ClickableWordState();
}

class _ClickableWordState extends ConsumerState<ClickableWord> {
  bool _active = false;
  bool _spoken = false;

  @override
  void initState() {
    super.initState();
    widget.spokenIndex?.addListener(_onSpokenIndex);
    _spoken = _isSpoken;
  }

  @override
  void didUpdateWidget(ClickableWord oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spokenIndex != widget.spokenIndex) {
      oldWidget.spokenIndex?.removeListener(_onSpokenIndex);
      widget.spokenIndex?.addListener(_onSpokenIndex);
    }
    _spoken = _isSpoken;
  }

  @override
  void dispose() {
    widget.spokenIndex?.removeListener(_onSpokenIndex);
    super.dispose();
  }

  bool get _isSpoken =>
      widget.index != null && widget.spokenIndex?.value == widget.index;

  // Every word listens, but only the two that change are rebuilt.
  void _onSpokenIndex() {
    if (_isSpoken == _spoken) return;
    setState(() => _spoken = _isSpoken);
    if (_spoken) widget.onSpoken?.call(context);
  }

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    if (word.isPunct) return Text(word.text);
    final dictionary = ref.watch(dictionaryProvider).value;
    final scheme = Theme.of(context).colorScheme;
    // The persistent jump-to-word emphasis enlarges and bolds the word so it
    // stands out in the running text; the transient tap highlight only tints
    // the background so it never reflows the paragraph while the sheet is open.
    final child = Text(
      word.text,
      style: TextStyle(
        decoration: TextDecoration.underline,
        fontWeight: widget.emphasized ? FontWeight.bold : null,
        fontSize: widget.emphasized ? 22 : null,
        color: widget.emphasized ? scheme.onPrimaryContainer : null,
      ),
    );
    final highlighted = _active || _spoken || widget.emphasized;
    return InkWell(
      onTap: () => _handleTap(context, dictionary),
      onLongPress: widget.onSpeak, // long-press speaks directly
      child: highlighted
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: _spoken
                    ? scheme.tertiaryContainer
                    : scheme.primaryContainer,
                borderRadius: BorderRadius.circular(4),
              ),
              child: widget.emphasized
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      child: child,
                    )
                  : child,
            )
          : child,
    );
  }

  Future<void> _handleTap(BuildContext context, Dictionary? dictionary) async {
    setState(() => _active = true);
    try {
      await _show(context, dictionary);
    } finally {
      if (mounted) setState(() => _active = false);
    }
  }

  Future<void> _show(BuildContext context, Dictionary? dictionary) {
    final word = widget.word;
    final whole = lookupCI(widget.lookup, word.text);
    // When the whole word has no course gloss, fall back to ESPDIC. Do NOT gate
    // this on morpheme matches: grammatical-ending morphemes like "o" or "j" are
    // themselves course-vocab entries (the finajxo category), which previously
    // suppressed the dictionary and left B1 reading words showing no translation.
    final dictionaryEntry = whole != null
        ? null
        : dictionary?.lookup(word.text);

    return showModalBottomSheet<void>(
      context: context,
      // A long word has more parts than fit in the default half-height sheet.
      isScrollControlled: true,
      builder: (sheetContext) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(word.text, style: Theme.of(context).textTheme.titleLarge),
                if (whole != null) ...[
                  const SizedBox(height: 4),
                  Text(whole.join(', ')),
                ] else if (dictionaryEntry != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    dictionaryEntry.headword,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(dictionaryEntry.gloss),
                  const SizedBox(height: 4),
                  Text(
                    'From ESPDIC dictionary',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (widget.onSpeak != null || widget.onPlayFrom != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.onSpeak != null)
                        FilledButton.tonalIcon(
                          icon: const Icon(Icons.volume_up),
                          label: const Text('Hear the word'),
                          onPressed: widget.onSpeak,
                        ),
                      if (widget.onPlayFrom != null)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Play from here'),
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.onPlayFrom!();
                          },
                        ),
                    ],
                  ),
                ],
                if (word.morphemes.length > 1) ...[
                  const Divider(),
                  ...word.morphemes.map((m) {
                    final t = lookupCI(widget.lookup, m);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        m,
                        style: const TextStyle(fontStyle: FontStyle.italic),
                      ),
                      subtitle: Text(t?.join(', ') ?? '—'),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
