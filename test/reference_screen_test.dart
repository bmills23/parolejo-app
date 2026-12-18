import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/ui/reference_screen.dart';

void main() {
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
}
