import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:esperanto12/state/providers.dart';

void main() {
  ProviderContainer makeContainer(
    String code,
    List<Map<String, String>>? langs,
  ) {
    return ProviderContainer(
      overrides: [
        courseLangProvider.overrideWith((ref) => code),
        if (langs != null) languagesProvider.overrideWith((ref) async => langs),
      ],
    );
  }

  const greek = {'code': 'el', 'native': 'Ελληνικά', 'esperante': 'greka'};

  test('returns English for the en course', () {
    final c = makeContainer('en', [greek]);
    addTearDown(c.dispose);
    expect(c.read(courseLanguageNameProvider), 'English');
  });

  test('returns the native name once languages resolve', () async {
    final c = makeContainer('el', [greek]);
    addTearDown(c.dispose);
    await c.read(languagesProvider.future);
    expect(c.read(courseLanguageNameProvider), 'Ελληνικά');
  });

  test('falls back to the code before languages resolve', () {
    final c = makeContainer('el', [greek]);
    addTearDown(c.dispose);
    expect(c.read(courseLanguageNameProvider), 'el');
  });

  test('falls back to the code for an unknown language', () async {
    final c = makeContainer('zz', [greek]);
    addTearDown(c.dispose);
    await c.read(languagesProvider.future);
    expect(c.read(courseLanguageNameProvider), 'zz');
  });

  test('falls back to the code for an empty native name', () async {
    final c = makeContainer('xx', [
      {'code': 'xx', 'native': '', 'esperante': 'x'},
    ]);
    addTearDown(c.dispose);
    await c.read(languagesProvider.future);
    expect(c.read(courseLanguageNameProvider), 'xx');
  });
}
