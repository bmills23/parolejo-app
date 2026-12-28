import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';
import 'package:esperanto12/ui/reference_screen.dart';

void main() {
  setUp(rootBundle.clear);

  testWidgets('shows the reference rows', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: ReferenceScreen())),
    );
    await tester.pumpAndSettle();
    expect(find.text('Appendices'), findsOneWidget);
    expect(find.text('Introduction'), findsOneWidget);
    expect(find.text('After the course'), findsOneWidget);
    expect(find.text('About & credits'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
  });

  // Upstream has no text for this page in 20 of the 35 languages.
  for (final (lang, shown) in [('en', true), ('ru', false)]) {
    testWidgets('$lang ${shown ? 'has' : 'has no'} After the course row', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [courseLangProvider.overrideWith((ref) => lang)],
          child: const MaterialApp(home: ReferenceScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Introduction'), findsOneWidget);
      expect(
        find.text('After the course'),
        shown ? findsOneWidget : findsNothing,
      );
    });
  }
}
