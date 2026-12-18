import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/lesson.dart';
import '../models/reading_text.dart';

class ContentRepository {
  final AssetBundle bundle;

  /// Course content language (eo -> this language). Picks the per-language
  /// content under assets/content/lang/<lang>/. The dictionary, reading texts,
  /// audio, and images are language-independent and stay at assets/content/.
  final String lang;

  ContentRepository({AssetBundle? bundle, this.lang = 'en'})
    : bundle = bundle ?? rootBundle;

  String get _base => 'assets/content/lang/$lang';

  final Map<int, Lesson> _lessonCache = {};
  final Map<String, ReadingText> _readingCache = {};
  Map<String, List<String>>? _vocab;

  /// Loads + caches a curated CI reading text from assets/content/texts/<id>.json.
  Future<ReadingText> readingText(String id) async {
    final cached = _readingCache[id];
    if (cached != null) return cached;
    final raw = await bundle.loadString('assets/content/texts/$id.json');
    return _readingCache[id] = ReadingText.fromJson(jsonDecode(raw) as Map);
  }

  Future<Lesson> lesson(int index) async {
    final cached = _lessonCache[index];
    if (cached != null) return cached;
    final nn = index.toString().padLeft(2, '0');
    final raw = await bundle.loadString('$_base/lessons/$nn.json');
    return _lessonCache[index] = Lesson.fromJson(jsonDecode(raw));
  }

  Future<Map<String, dynamic>> appendices() async {
    final raw = await bundle.loadString('$_base/appendices.json');
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Map<String, String>? _vocabPos;

  Future<Map<String, dynamic>> _vocabRaw() async {
    final raw = await bundle.loadString('$_base/vocab.json');
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// eo -> list of English translations (POS stripped; back-compat shape).
  Future<Map<String, List<String>>> vocab() async {
    final cached = _vocab;
    if (cached != null) return cached;
    final decoded = await _vocabRaw();
    return _vocab = decoded.map(
      (k, v) => MapEntry(
        k,
        ((v as Map)['t'] as List).map((e) => e.toString()).toList(),
      ),
    );
  }

  /// eo -> part-of-speech category (the source vortaro filename).
  Future<Map<String, String>> vocabPos() async {
    final cached = _vocabPos;
    if (cached != null) return cached;
    final decoded = await _vocabRaw();
    return _vocabPos = decoded.map(
      (k, v) => MapEntry(k, ((v as Map)['pos'] ?? '').toString()),
    );
  }

  Future<Map<String, String>> ui() async {
    final raw = await bundle.loadString('$_base/ui.json');
    return (jsonDecode(raw) as Map).map(
      (k, v) => MapEntry(k.toString(), v.toString()),
    );
  }
}
