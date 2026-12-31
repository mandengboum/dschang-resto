import 'dart:async';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_retard.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/panier.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'parcours_pros_test.dart' show chargerPolice;
import 'tuiles_vides.dart';

late ApiSimulee api;

Future<void> lancer(WidgetTester t, String role) async {
  t.view
    ..physicalSize = const Size(390, 1500)
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  api = ApiSimulee(achatsAvantEspeces: 0, latence: Duration.zero, pasSuivi: const Duration(hours: 1));
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        apiProvider.overrideWithValue(api),
        stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
        preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
        fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
      ],
      child: const AppDschang(),
    ),
  );
  await t.pumpAndSettle();
  await t.ensureVisible(find.text(role));
  await t.tap(find.text(role));
  await t.pumpAndSettle();
}

Future<void> fermer(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 5));
}

ProviderContainer conteneur(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(AppDschang)));

Future<void> aller(WidgetTester t, String chemin) async {
  unawaited(conteneur(t).read(routeurProvider).push(chemin));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr');
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  test('réduction d’un bon : il reste au moins 100 FCFA à payer', () {
    final b = Bon(
      id: 'b',
      montant: 200,
      statut: StatutBon.disponible,
      commandeId: 'c',
      restaurantNom: 'R',
      expireLe: DateTime(2030),
    );
    expect([b.reductionSur(2000), b.reductionSur(250), b.reductionSur(80)], [200, 150, 0]);
  });

  testWidgets('client : le bon est déduit au paiement Mobile Money, pas en espèces, et sert une seule fois', (t) async {
    await lancer(t, 'Client');
    final r = (await t.runAsync(() => api.lireRestaurant(ApiSimulee.restaurantDemo)))!;
    final plat = r.carte.firstWhere((p) => p.disponible);
    conteneur(t).read(panierProvider.notifier)
      ..ajouter(r, plat)
      ..choisirMode(r, ModeCommande.surPlace);
    await aller(t, '/client/panier');
    expect(find.text('Bon de retard'), findsOneWidget);
    await t.tap(find.text('Espèces sur place'));
    await t.pumpAndSettle();
    expect(find.text('Bon de retard'), findsNothing);
    expect(find.textContaining('pour utiliser votre bon'), findsOneWidget);
    await t.tap(find.text('MTN Mobile Money'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Payer'));
    await t.pumpAndSettle();
    final c = (await t.runAsync(() => api.listerMesCommandes()))!.elements.firstWhere((c) => c.reduction > 0);
    expect((c.reduction, c.total), (200, plat.prix - 200));
    expect((await t.runAsync(api.listerMesBons))!.single.statut, StatutBon.utilise);
    await t.runAsync(() => api.changerStatutCommande(c.id, StatutCommande.annulee, motif: 'Erreur'));
    expect((await t.runAsync(api.listerMesBons))!.single.statut, StatutBon.disponible);
    conteneur(t).read(routeurProvider).go('/client/commandes');
    await t.pumpAndSettle();
    expect(find.textContaining('Bon de 200'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('livreur : prime en cours, avertissement, une seule raison', (t) async {
    await lancer(t, 'Livreur');
    expect(find.text('19 livraisons à l\'heure sur 20'), findsOneWidget);
    await t.tap(find.text('19 livraisons à l\'heure sur 20'));
    await t.pumpAndSettle();
    expect(find.text('34 min de retard'), findsOneWidget);
    await t.tap(find.text('Donner une raison'));
    await t.pumpAndSettle();
    await t.tap(find.text('Autre raison'));
    await t.pumpAndSettle();
    await t.tap(find.text('Envoyer la raison'));
    await t.pumpAndSettle();
    expect(find.text('Expliquez la raison en quelques mots.'), findsOneWidget);
    await t.tap(find.text('Panne'));
    await t.pumpAndSettle();
    await t.tap(find.text('Envoyer la raison'));
    await t.pumpAndSettle();
    expect(find.text('Raison envoyée'), findsOneWidget);
    expect(find.text('Donner une raison'), findsNothing);
    await fermer(t);
  });

  testWidgets('admin : accepte la raison d\'un livreur', (t) async {
    await lancer(t, 'Administrateur');
    await t.tap(find.text('1 retard à examiner'));
    await t.pumpAndSettle();
    expect(find.text('Junior K.'), findsOneWidget);
    expect(find.text('Pluie'), findsOneWidget);
    await t.tap(find.text('Accepter la raison'));
    await t.pumpAndSettle();
    expect(find.text('Rien à examiner'), findsOneWidget);
    await t.tap(find.text('Tous'));
    await t.pumpAndSettle();
    expect(find.text('Annulé'), findsOneWidget);
    await fermer(t);
  });
}
