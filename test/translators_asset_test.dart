import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:esperanto12/state/providers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'every course language credits someone, and says so when it is AI',
    () async {
      final languages =
          jsonDecode(
                await rootBundle.loadString('assets/content/languages.json'),
              )
              as List;
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final credits = await container.read(translatorsProvider.future);

      expect(credits.map((c) => c.native), languages.map((l) => l['native']));
      for (final (i, credit) in credits.indexed) {
        expect(credit.label, isNotEmpty, reason: credit.native);
        expect(
          credit.ai.isNotEmpty,
          languages[i]['aiTranslated'] == 'true',
          reason: credit.native,
        );
      }
      expect(credits.where((c) => c.people.isEmpty).map((c) => c.native), [
        'Euskara',
        'Íslenska',
      ]);
    },
  );
}
