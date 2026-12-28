import 'dart:convert';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/panier.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const resto = RestaurantResume(
  id: 'r1',
  nom: 'Chez Mama Ngo',
  quartier: 'foreke',
  cuisines: ['local'],
  services: Services(livraison: true, fraisLivraison: 500, zoneLivraison: ['foreke']),
  ouvertMaintenant: true,
  noteMoyenne: 4.7,
);
const ndole = Plat(id: 'p1', restaurantId: 'r1', nom: 'Ndolé', prix: 2500, disponible: true, categorie: 'plat');

/// Un « lancement » de l'app : un conteneur neuf sur les mêmes préférences.
ProviderContainer lancement(PreferencesMemoire prefs, {ApiSimulee? api}) => ProviderContainer(
  overrides: [
    preferencesProvider.overrideWithValue(prefs),
    stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
    if (api != null) apiProvider.overrideWithValue(api),
  ],
);

/// Laisse les lectures asynchrones des préférences se terminer.
Future<void> attendre() => Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  test('le panier survit à une relance, avec la même clé d\'idempotence', () async {
    final prefs = PreferencesMemoire();
    final c1 = lancement(prefs);
    c1.read(panierProvider);
    await attendre();
    c1.read(panierProvider.notifier)
      ..ajouter(resto, ndole)
      ..ajouter(resto, ndole)
      ..choisirMode(resto, ModeCommande.emporter);
    final avant = c1.read(panierProvider).groupes.single;
    await attendre();
    c1.dispose();

    final c2 = lancement(prefs);
    c2.read(panierProvider);
    await attendre();
    final apres = c2.read(panierProvider).groupes.single;
    expect(apres.nombre, 2);
    expect(apres.mode, ModeCommande.emporter);
    expect(apres.restaurant.nom, 'Chez Mama Ngo');
    expect(apres.restaurant.services.zoneLivraison, ['foreke']);
    expect(apres.cleIdempotence, avant.cleIdempotence);

    c2.read(panierProvider.notifier).vider();
    await attendre();
    expect(prefs.valeurs.containsKey(ClesPreferences.panier), isFalse);
    c2.dispose();
  });

  test('un panier enregistré avant les paniers multi-restaurants est repris', () async {
    final ancien = jsonEncode({
      'restaurant': resto.toJsonResume(),
      'lignes': [
        {'plat': ndole.toJson(), 'quantite': 2},
      ],
      'mode': 'emporter',
      'cle': 'cle-1',
    });
    final c = lancement(PreferencesMemoire({ClesPreferences.panier: ancien}));
    c.read(panierProvider);
    await attendre();
    final g = c.read(panierProvider).groupes.single;
    expect((g.restaurant.id, g.nombre, g.mode, g.cleIdempotence), ('r1', 2, ModeCommande.emporter, 'cle-1'));
    c.dispose();
  });

  test('un panier enregistré illisible est ignoré', () async {
    final c = lancement(PreferencesMemoire({ClesPreferences.panier: '{pas du json'}));
    c.read(panierProvider);
    await attendre();
    expect(c.read(panierProvider).vide, isTrue);
    c.dispose();
  });

  test('la langue choisie est gardée', () async {
    final prefs = PreferencesMemoire();
    final c1 = lancement(prefs);
    c1.read(langueProvider);
    await attendre();
    c1.read(langueProvider.notifier).basculer();
    await attendre();
    c1.dispose();

    final c2 = lancement(prefs);
    c2.read(langueProvider);
    await attendre();
    expect(c2.read(langueProvider).languageCode, 'en');
    c2.dispose();
  });

  test('mode démo : l\'espace choisi est rouvert au lancement suivant, la déconnexion l\'oublie', () async {
    final prefs = PreferencesMemoire();
    final c1 = lancement(prefs, api: ApiSimulee(latence: Duration.zero));
    c1.read(sessionProvider);
    await attendre();
    await c1.read(sessionProvider.notifier).connecterDemo(Role.livreur);
    c1.dispose();
    expect(prefs.valeurs[ClesPreferences.roleDemo], 'livreur');

    final c2 = lancement(prefs, api: ApiSimulee(latence: Duration.zero));
    c2.read(sessionProvider);
    await attendre();
    expect(c2.read(sessionProvider).utilisateur?.rolePrincipal, Role.livreur);
    await c2.read(sessionProvider.notifier).deconnecter();
    expect(prefs.valeurs.containsKey(ClesPreferences.roleDemo), isFalse);
    c2.dispose();
  });
}
