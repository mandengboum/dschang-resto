import 'dart:convert';
import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/api/rapport_demo.dart';
import 'package:flutter_test/flutter_test.dart';

const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

void main() {
  const stats = Statistiques(du: '2026-12-21', au: '2026-12-27', commandes: 3, chiffreAffaires: 7500);
  Restaurant resto(String nom, {String? logoUrl}) => Restaurant(
    id: 'r',
    nom: nom,
    quartier: 'ngui',
    cuisines: const ['local'],
    services: const Services(),
    ouvertMaintenant: true,
    logoUrl: logoUrl,
  );

  String lu(List<int> pdf) => latin1.decode(pdf);

  test('chaque restaurant a son propre rapport de démo, non vide', () async {
    final api = ApiSimulee(latence: Duration.zero);
    api.sessionDemo(Role.restaurateur);
    final pdf = await api.telechargerRapportRestaurant(ApiSimulee.restaurantDemo, du: '2026-12-21', au: '2026-12-27');
    expect(lu(pdf), startsWith('%PDF'));
    expect(pdf.length, greaterThan(2000));
    expect(lu(await api.telechargerRapportGlobal(du: '2026-12-21', au: '2026-12-27')), startsWith('%PDF'));
    final sortie = Platform.environment['RAPPORT_DEMO'];
    if (sortie != null) File(sortie).writeAsBytesSync(pdf);
  });

  test('logo envoyé dessiné ; logo illisible ou nom hors Latin-1 : le rapport sort quand même', () async {
    final avec = await genererRapportDemo(
      stats,
      restaurant: resto('Le Foléré', logoUrl: 'data:image/png;base64,$_png'),
    );
    expect(lu(avec), contains('/Subtype/Image'));
    final sans = await genererRapportDemo(
      stats,
      restaurant: resto('Bœuf & Cœur – Ŋgɔ', logoUrl: 'data:image/png;base64,AAAA'),
    );
    expect(lu(sans), startsWith('%PDF'));
    expect(lu(sans), isNot(contains('/Subtype/Image')));
  });
}
