import 'dart:io';

import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/ecrans/regles_textes.dart';
import 'package:flutter_test/flutter_test.dart';

String tout(List<SectionRegle> s) => s.expand((x) => [x.$1, ...x.$2]).join('\n');

void main() {
  test('la version des conditions est la même que côté serveur', () {
    final commun = File('../../packages/contracts/src/common.ts').readAsStringSync();
    expect(commun, contains("VERSION_CONDITIONS = '$versionConditions'"));
  });

  test('les deux langues ont les mêmes sections et le même nombre de paragraphes', () {
    const e = Exploitant(nom: 'Société X', adresse: 'Dschang', email: 'aide@exemple.cm', whatsapp: '+237600000000');
    for (final f in [conditionsUtilisation, politiqueConfidentialite]) {
      expect(f('fr', e).map((s) => s.$2.length), f('en', e).map((s) => s.$2.length));
    }
  });

  test('exploitant et contact apparaissent seulement quand ils sont renseignés', () {
    const plein = Exploitant(nom: 'Société X', adresse: 'Dschang', email: 'aide@exemple.cm', whatsapp: '');
    const vide = Exploitant(nom: '', adresse: '', email: '', whatsapp: '');
    for (final f in [conditionsUtilisation, politiqueConfidentialite]) {
      expect(tout(f('fr', plein)), allOf(contains('Société X, Dschang'), contains('aide@exemple.cm')));
      expect(tout(f('fr', vide)), isNot(contains('null')));
      expect(f('fr', vide).first.$2.length, f('fr', plein).first.$2.length - 2);
    }
  });
}
