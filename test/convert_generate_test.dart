import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// The converter lives in tool/, outside the app package.
// ignore: avoid_relative_lib_imports
import '../tool/convert.dart' as convert;

/// Runs the converter over a small made-up course.
void main() {
  late Directory tmp;
  late String src;

  void write(String path, String text) => File('$src/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  Map json(String path) =>
      jsonDecode(File('${tmp.path}/$path').readAsStringSync()) as Map;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('convert_generate');
    addTearDown(() => tmp.deleteSync(recursive: true));
    src = '${tmp.path}/src';
    for (final lang in ['en', 'de']) {
      final base = 'enhavo/tradukenda/$lang';
      for (final category in [
        'cifero',
        'monato',
        'sezono',
        'tago_en_la_semajno',
        'prepozicio',
        'konjunkcio',
        'prefikso',
        'sufikso',
        'koloro',
        'grava_esprimo',
        'tabelvorto',
        'tabelvorto-klarigo',
        'adverbo',
        'pronomo',
        'participo',
        'partikulo',
        'interjekcio',
        'mallongigo',
        'finajxo',
      ]) {
        write('$base/vortaro/$category.yml', 'vorto$category: word');
      }
      write('$base/fasado/ui.yml', 'a: b');
      write('$base/enkonduko.md', 'intro');
      write('$base/post.md', 'post');
    }
    for (var i = 1; i <= 12; i++) {
      final nn = i.toString().padLeft(2, '0');
      write(
        'enhavo/netradukenda/tekstoj/$nn.yml',
        'titolo: [[Tit, ol, o]]\nparagrafoj: [[[Mark, o]]]',
      );
      write(
        'enhavo/netradukenda/ekzercoj/kompletigu-la-frazojn/$nn.yml',
        '- [{solvo: a}]',
      );
      for (final lang in ['en', 'de']) {
        final base = 'enhavo/tradukenda/$lang';
        write('$base/gramatiko/$nn.md', 'grammar');
        write('$base/ekzercoj/traduku/$nn.yml', '- {amiko: friend}');
        write(
          '$base/ekzercoj/traduku-kaj-respondu/$nn.yml',
          '- {demando: Kio?, rektatraduko: [{kio: what}]}',
        );
      }
    }
    // Upstream quotes every key but 08 and 09, which YAML reads as integers.
    write(
      'enhavo/netradukenda/lecionaj_bildoj.yml',
      "'07':\n  alt: sep\n08:\n  alt: ok\n09:\n  alt: naŭ\n'10':\n  alt: dek\n",
    );
    Directory('${tmp.path}/out').createSync();
    File('${tmp.path}/out/vocab_overrides.json').writeAsStringSync(
      '{"fix": {}, "add": {"Montokalva": "Bald Mountain"}, "suppress": []}',
    );
    File(
      '${tmp.path}/exercise_overrides.json',
    ).writeAsStringSync('{"de": {"12": {"amiko": "Freund"}}}');
  });

  void generate(String lang, {required bool isRoot}) => convert.generateLang(
    src,
    isRoot ? '${tmp.path}/out' : '${tmp.path}/out/lang/$lang',
    lang,
    isRoot: isRoot,
    overridesPath: '${tmp.path}/out/vocab_overrides.json',
    exerciseOverridesPath: '${tmp.path}/exercise_overrides.json',
  );

  test('lessons 8 and 9 keep their picture description', () {
    generate('en', isRoot: true);
    expect(
      [
        for (final nn in ['07', '08', '09', '10'])
          json('out/lessons/$nn.json')['imageAlt'],
      ],
      ['sep', 'ok', 'naŭ', 'dek'],
    );
  });

  test('the vocabulary corrections reach English in both places, only', () {
    generate('en', isRoot: true);
    generate('en', isRoot: false);
    generate('de', isRoot: false);
    final corrected = {
      't': ['Bald Mountain'],
      'pos': 'override',
    };
    expect(json('out/vocab.json')['Montokalva'], corrected);
    expect(json('out/lang/en/vocab.json')['Montokalva'], corrected);
    expect(json('out/lang/de/vocab.json')['Montokalva'], isNull);
  });

  test('an exercise correction reaches its own language and lesson only', () {
    generate('en', isRoot: true);
    generate('de', isRoot: false);
    List translate(String path) => json(path)['exercises']['translate'] as List;
    expect(translate('out/lang/de/lessons/12.json'), [
      {'prompt': 'amiko', 'solvo': 'Freund'},
    ]);
    expect(translate('out/lang/de/lessons/11.json'), [
      {'prompt': 'amiko', 'solvo': 'friend'},
    ]);
    expect(translate('out/lessons/12.json'), [
      {'prompt': 'amiko', 'solvo': 'friend'},
    ]);
  });

  test('the English vocabulary the app loads has the correction', () {
    final vocab =
        jsonDecode(File('assets/content/lang/en/vocab.json').readAsStringSync())
            as Map;
    expect((vocab['Montokalva'] as Map?)?['t'], ['Bald Mountain (place name)']);
  });
}
