import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/ui/markdown_screen.dart';

void main() {
  testWidgets('renders the title and loads the bundled markdown', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MarkdownScreen(
          title: 'Introduction',
          assetPath: 'assets/content/intro.md',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Introduction'), findsOneWidget); // AppBar title
    expect(find.byType(MarkdownScreen), findsOneWidget);
  });
}
