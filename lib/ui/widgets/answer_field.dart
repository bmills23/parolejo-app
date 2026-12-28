import 'package:flutter/material.dart';
import '../../logic/answer_check.dart';

const TextStyle _kFieldStyle = TextStyle(fontSize: 16);
// Non-text width inside the field: explicit content padding (8 each side) plus
// the pinned suffix-icon box (30) plus the border and a small safety margin.
// Must be >= the real chrome so the text viewport is never narrower than the
// text, which is what used to scroll the start of the answer out of view.
const double _kChrome = 58.0;

/// A controller-driven text input that live-checks against [solvo] (which may
/// hold several answers separated by " | "), turning green/red. Because it is
/// controller-driven, the parent can reveal (set text) or clear it, and the
/// check re-runs.
class AnswerField extends StatefulWidget {
  final TextEditingController controller;
  final String solvo;
  final String? label;
  final AnswerCheckContext? context;

  /// Minimum width (empty / short-answer size).
  final double width;

  /// Maximum content-sized width before the text starts to scroll.
  final double maxWidth;

  /// When true the field fills the width its parent gives it (use inside an
  /// Expanded / full-width row) instead of sizing to its content.
  final bool fillWidth;
  const AnswerField({
    super.key,
    required this.controller,
    required this.solvo,
    this.label,
    this.context,
    this.width = 120,
    this.maxWidth = 600,
    this.fillWidth = false,
  });

  @override
  State<AnswerField> createState() => _AnswerFieldState();
}

class _AnswerFieldState extends State<AnswerField> {
  bool _correct = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_check);
    _correct = _evaluate();
  }

  @override
  void didUpdateWidget(covariant AnswerField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_check);
      widget.controller.addListener(_check);
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.solvo != widget.solvo ||
        oldWidget.context != widget.context) {
      _check();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_check);
    super.dispose();
  }

  bool _evaluate() {
    return isCorrect(
      widget.controller.text,
      widget.solvo,
      context: widget.context,
    );
  }

  void _check() {
    final c = _evaluate();
    if (mounted) setState(() => _correct = c);
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: widget.controller,
      style: _kFieldStyle,
      decoration: InputDecoration(
        isDense: true,
        // Explicit padding + a pinned suffix-icon box make the non-text width
        // deterministic (and smaller than the 48px default touch target), so
        // _kChrome reliably covers it and the text never scrolls out of view.
        contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        labelText: widget.label,
        border: const OutlineInputBorder(),
        suffixIcon: Icon(
          _correct ? Icons.check : Icons.close,
          color: _correct ? Colors.green : Colors.red,
          size: 18,
          // An empty field shows the cross too, but is not called wrong.
          semanticLabel: widget.controller.text.trim().isEmpty
              ? null
              : _correct
              ? 'right'
              : 'wrong',
        ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 30,
          minHeight: 30,
        ),
      ),
    );

    // Fill the line the field lands on (used inside an Expanded). Long answers
    // then scroll as usual, but the field is as wide as the line allows.
    if (widget.fillWidth) {
      return SizedBox(
        key: const Key('answer-field-box'),
        width: double.infinity,
        child: field,
      );
    }

    // Otherwise size to the typed text so the whole answer stays visible,
    // between the min [width] and [maxWidth]. Measured in the style TextField
    // draws with: the theme's font and letter spacing under _kFieldStyle, at
    // the user's text size.
    final textPainter = TextPainter(
      text: TextSpan(
        text: widget.controller.text,
        style: Theme.of(context).textTheme.bodyLarge?.merge(_kFieldStyle),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final fieldWidth = (textPainter.width + _kChrome)
        .clamp(widget.width, widget.maxWidth)
        .toDouble();

    return SizedBox(
      key: const Key('answer-field-box'),
      width: fieldWidth,
      child: field,
    );
  }
}
