import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logic/flashcard_deck.dart';
import '../models/flashcard.dart';
import '../state/flashcard_session.dart';
import '../state/providers.dart';
import 'widgets/flip_card.dart';
import 'widgets/word_audio_button.dart';

/// Flashcards over either one lesson's words ([lessonIndex] set) or the whole
/// dictionary ([lessonIndex] null).
class FlashcardsScreen extends ConsumerStatefulWidget {
  final int? lessonIndex;
  const FlashcardsScreen({super.key, this.lessonIndex});

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  CardDirection _dir = CardDirection.mixed;
  late int _seed;
  FlashcardSession? _session;
  List<Flashcard> _deck = const [];

  @override
  void initState() {
    super.initState();
    // Time-based seed: a fresh, perfectly-random order on every open.
    _seed = DateTime.now().millisecondsSinceEpoch & 0x7fffffff;
  }

  void _rebuild() {
    _session = FlashcardSession(
      shuffled(_deck, seed: _seed),
      _dir,
      seed: _seed,
    );
  }

  bool _sameDeck(List<Flashcard> deck) {
    if (deck.length != _deck.length) return false;
    for (var i = 0; i < deck.length; i++) {
      final incoming = deck[i];
      final current = _deck[i];
      if (incoming.eo != current.eo || incoming.pos != current.pos) {
        return false;
      }
      if (incoming.en.length != current.en.length) return false;
      for (var j = 0; j < incoming.en.length; j++) {
        if (incoming.en[j] != current.en[j]) return false;
      }
    }
    return true;
  }

  void _ensure(List<Flashcard> deck) {
    if (_session == null || !_sameDeck(deck)) {
      _deck = deck;
      _rebuild();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.lessonIndex == null
        ? 'Flashcards'
        : 'Flashcards · Lesson ${widget.lessonIndex}';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Shuffle',
            icon: const Icon(Icons.shuffle),
            onPressed: _session == null
                ? null
                : () => setState(() {
                    _seed++;
                    _rebuild();
                  }),
          ),
        ],
      ),
      body: SafeArea(top: false, child: _deckBuilder()),
    );
  }

  Widget _deckBuilder() {
    if (widget.lessonIndex == null) {
      final lessons = ref.watch(allLessonsProvider);
      final vocab = ref.watch(vocabProvider);
      if (lessons.isLoading || vocab.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (lessons.hasError) {
        return Center(child: Text('Error: ${lessons.error}'));
      }
      final v = vocab.value ?? const <String, List<String>>{};
      List<String>? lookup(String k) => v[k];
      _ensure(deckFromLessons(lessons.value!, lookup));
      return _body();
    } else {
      final lesson = ref.watch(lessonProvider(widget.lessonIndex!));
      final vocab = ref.watch(vocabProvider);
      if (lesson.isLoading || vocab.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (lesson.hasError) return Center(child: Text('Error: ${lesson.error}'));
      final v = vocab.value ?? const <String, List<String>>{};
      List<String>? lookup(String k) => v[k];
      _ensure(deckFromLesson(lesson.value!, lookup));
      return _body();
    }
  }

  Widget _body() {
    final s = _session!;
    if (_deck.isEmpty) {
      return const Center(child: Text('No cards for this deck.'));
    }
    // Fills the screen when it is tall enough. On a phone held sideways the
    // card keeps its minimum height and the screen scrolls.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: IntrinsicHeight(child: _content(s)),
        ),
      ),
    );
  }

  Widget _content(FlashcardSession s) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          SegmentedButton<CardDirection>(
            segments: const [
              ButtonSegment(value: CardDirection.eoToEn, label: Text('eo→en')),
              ButtonSegment(value: CardDirection.enToEo, label: Text('en→eo')),
              ButtonSegment(value: CardDirection.mixed, label: Text('mixed')),
            ],
            selected: {_dir},
            onSelectionChanged: (sel) => setState(() {
              _dir = sel.first;
              _session!.setDirection(_dir); // re-face in place; keep progress
            }),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: s.total == 0 ? 0 : s.goodCount / s.total,
          ),
          const SizedBox(height: 4),
          Text(
            '${s.goodCount}/${s.total} learned · ${s.remaining} left · '
            'again ${s.againCount}',
          ),
          const SizedBox(height: 16),
          Expanded(child: s.isDone ? _summary() : _card(s)),
        ],
      ),
    );
  }

  Widget _card(FlashcardSession s) {
    final f = s.current!.face;
    final big = Theme.of(context).textTheme.headlineMedium;
    Widget face(String text) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, style: big, textAlign: TextAlign.center),
        WordAudioButton(word: s.current!.card.eo),
      ],
    );

    return Column(
      children: [
        Expanded(
          child: Center(
            child: FlipCard(
              showFront: s.showingFront,
              onTap: () => setState(s.flip),
              front: face(f.prompt),
              back: face(f.answer),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          s.showingFront ? 'Tap the card to reveal' : 'How did you do?',
          style: const TextStyle(fontStyle: FontStyle.italic),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.refresh),
                label: const Text('Again'),
                onPressed: () => setState(() => s.rate(CardRating.again)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('Good'),
                onPressed: () => setState(() => s.rate(CardRating.good)),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _summary() {
    final s = _session!;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.celebration, size: 48),
          const SizedBox(height: 12),
          Text(
            'Reviewed ${s.total} cards',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text('Good ${s.goodCount} · Again ${s.againCount}'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => setState(() {
              _seed++;
              _rebuild();
            }),
            child: const Text('Shuffle & restart'),
          ),
        ],
      ),
    );
  }
}
