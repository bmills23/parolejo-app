import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A tap-to-flip card. Shows [front] or [back]; tapping calls [onTap] (the
/// parent toggles [showFront]). Uses a brief horizontal flip animation.
class FlipCard extends StatelessWidget {
  final Widget front;
  final Widget back;
  final bool showFront;
  final VoidCallback onTap;
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.showFront,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        transitionBuilder: (child, anim) => AnimatedBuilder(
          animation: anim,
          child: child,
          builder: (context, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.rotationY((1 - anim.value) * math.pi / 2),
            child: child,
          ),
        ),
        child: Container(
          key: ValueKey(showFront),
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 220),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: showFront ? front : back,
        ),
      ),
    );
  }
}
