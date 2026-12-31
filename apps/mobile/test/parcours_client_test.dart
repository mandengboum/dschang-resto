import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/composants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'tuiles_vides.dart';

/// Texte exact, en traitant les espaces insécables comme des espaces.
Finder texte(String attendu) => find.byWidgetPredicate((w) {
  final d = w is Text ? (w.data ?? w.textSpan?.toPlainText()) : null;
  return d != null && d.replaceAll(RegExp('[\u00A0\u202F]'), ' ') == attendu;
});

Finder ajouter(String plat) =>
    find.byWidgetPredicate((w) => w is BoutonAjouter && w.libelle == 'Ajouter $plat au panier');

void main() {
  setUpAll(initializeDateFormatting);

  late ApiSimulee api;

  Future<void> lancer(WidgetTester t, {int achatsAvantEspeces = 0}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(
      latence: Duration.zero,
      pasSuivi: const Duration(seconds: 2),
      achatsAvantEspeces: achatsAvantEspeces,
    );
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
    // Les comptes de démo sont sous le formulaire de connexion.
    await t.ensureVisible(find.text('Client'));
    await t.pumpAndSettle();
    await t.tap(find.text('Client'));
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('commande en livraison payée en espèces, puis suivi en temps réel', (t) async {
    await lancer(t);
    expect(find.text('On mange quoi ce soir, Ange ?'), findsOneWidget);
    expect(find.text('Populaires à Dschang'), findsOneWidget);

    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    expect(find.text('Ouvert'), findsOneWidget);
    expect(find.text('Livraison'), findsWidgets);

    await t.tap(ajouter('Ndolé crevettes'));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byType(Compteur), matching: find.byIcon(Icons.add_rounded)).first);
    await t.pumpAndSettle();
    expect(find.text('Voir le panier'), findsOneWidget);
    expect(texte('5 000 FCFA'), findsWidgets);

    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    expect(find.text('Votre commande'), findsOneWidget);
    // Bon de retard de la démo, déduit seulement en Mobile Money.
    expect(texte('Payer 5 300 FCFA'), findsOneWidget);

    await t.dragUntilVisible(find.text('Espèces à la livraison'), find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('Espèces à la livraison'));
    await t.pumpAndSettle();
    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();

    // Pas encore d'adresse : la feuille s'ouvre.
    expect(find.text('Adresse de livraison'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Repère (ex. près de la pharmacie)'), 'Près de la pharmacie');
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();

    expect(find.text('Commande envoyée'), findsOneWidget);
    expect(texte('À payer en espèces : 5 500 FCFA'), findsOneWidget);

    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.text('Commande acceptée'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.text('En préparation'), findsOneWidget);

    await fermer(t);
  });

  testWidgets('espèces proposées une fois tous les 2 achats en ligne', (t) async {
    await lancer(t, achatsAvantEspeces: 2);
    final r = (await t.runAsync(() => api.listerRestaurants()))!.elements.firstWhere((r) => r.nom == 'Chez Mama Ngo');
    final plat = (await t.runAsync(() => api.lireRestaurant(r.id)))!.carte.firstWhere((p) => p.disponible);
    Future<Commande> commander(ModePaiement m) => api.passerCommande(
      CommandeSaisie(
        restaurantId: r.id,
        mode: ModeCommande.emporter,
        modePaiement: m,
        lignes: [LigneSaisie(platId: plat.id, quantite: 1)],
      ),
      cleIdempotence: UniqueKey().toString(),
    );
    Future<void> ouvrirPanier() async {
      await t.tap(find.text('Voir le panier'));
      await t.pumpAndSettle();
      await t.dragUntilVisible(find.text('Espèces à la livraison'), find.byType(ListView), const Offset(0, -200));
      await t.pumpAndSettle();
      await t.tap(find.text('Espèces à la livraison'));
      await t.pumpAndSettle();
    }

    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await t.tap(ajouter('Ndolé crevettes'));
    await t.pumpAndSettle();
    await ouvrirPanier();
    expect(find.text('Encore 2 achats payés en ligne et reçus pour pouvoir payer en espèces.'), findsOneWidget);
    expect(find.text('Commander'), findsNothing, reason: 'le choix reste sur Mobile Money');
    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pumpAndSettle();

    // Deux achats en ligne, payés puis retirés.
    await t.runAsync(() async {
      final achats = [for (var i = 0; i < 2; i++) await commander(ModePaiement.mobileMoney)];
      for (final a in achats) {
        await api.initierPaiement(
          commandeId: a.id,
          operateur: Operateur.mtn,
          telephone: '+237690123441',
          cleIdempotence: UniqueKey().toString(),
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 3200));
      for (final a in achats) {
        await api.changerStatutCommande(a.id, StatutCommande.servie);
      }
    });
    await t.pumpAndSettle();
    await ouvrirPanier();
    expect(find.text('Possible une fois tous les 2 achats en ligne.'), findsOneWidget);
    expect(find.text('Commander'), findsOneWidget);

    await t.runAsync(() async {
      await commander(ModePaiement.especes);
      await expectLater(
        commander(ModePaiement.especes),
        throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'ESPECES_APRES_ACHATS')),
      );
    });
    await t.pump(const Duration(seconds: 4));
    await fermer(t);
  });

  testWidgets('Mobile Money : le paiement est lancé et confirmé dans le suivi', (t) async {
    await lancer(t);
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await t.tap(find.text('À emporter'));
    await t.pumpAndSettle();
    await t.ensureVisible(ajouter('Achu sauce jaune'));
    await t.pumpAndSettle();
    await t.tap(ajouter('Achu sauce jaune'));
    await t.pumpAndSettle();
    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    expect(texte('Débit sur +237 6•• •• •• 41 · Modifier'), findsOneWidget);
    await t.tap(texte('Payer 1 800 FCFA'));
    await t.pumpAndSettle();
    expect(find.text('Paiement en attente : validez la demande sur votre téléphone.'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.pump();
    expect(find.text('Paiement Mobile Money reçu.'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('annule sa commande tant que le restaurant ne l\'a pas acceptée', (t) async {
    await lancer(t);
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await t.tap(find.text('À emporter'));
    await t.pumpAndSettle();
    await t.ensureVisible(ajouter('Achu sauce jaune'));
    await t.pumpAndSettle();
    await t.tap(ajouter('Achu sauce jaune'));
    await t.pumpAndSettle();
    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    await t.tap(texte('Payer 1 800 FCFA'));
    await t.pumpAndSettle();
    final annuler = find.text('Annuler la commande');
    await t.ensureVisible(annuler);
    await t.pumpAndSettle();
    await t.tap(annuler);
    await t.pumpAndSettle();
    expect(find.text('Annuler cette commande ?'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Annuler la commande'));
    await t.pumpAndSettle();
    expect(find.textContaining('Annulée par le client'), findsOneWidget);
    expect(annuler, findsNothing);
    await t.pump(const Duration(seconds: 4));
    await fermer(t);
  });

  testWidgets('recherche par plat insensible aux accents', (t) async {
    await lancer(t);
    await t.tap(find.text('Recherche'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'ndole');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('Ndolé crevettes'), findsOneWidget);
    expect(find.text('servi dans 3 restaurants'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('réservation : créneau complet grisé, type de table choisi, puis paiement demandé', (t) async {
    await lancer(t);
    await t.tap(find.text('Le Menoua Grill').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Réserver'));
    await t.pumpAndSettle();
    expect(find.text('Réserver une table'), findsOneWidget);
    expect(find.textContaining('19:00 complet'), findsOneWidget);
    await t.tap(find.text('19:00'));
    await t.pumpAndSettle();
    expect(find.text('Choisissez une heure'), findsOneWidget);
    await t.tap(find.text('20:00'));
    await t.pumpAndSettle();
    expect(find.text('Choisissez un type de table'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Terrasse'), 150, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(find.text('Terrasse'));
    await t.pumpAndSettle();
    await t.tap(find.text('Terrasse'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Réserver et payer 1'));
    await t.pumpAndSettle();
    expect(find.text('Payer la réservation'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('onglets Commandes et Réservations vides : un bouton renvoie vers les restaurants', (t) async {
    await lancer(t);
    await t.tap(find.text('Commandes'));
    for (var k = 0; k < 3; k++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Aucune commande pour l\'instant.'), findsOneWidget);
    await t.tap(find.text('Réservations'));
    for (var k = 0; k < 3; k++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Aucune réservation pour l\'instant.'), findsOneWidget);
    await fermer(t);
  });

  test('réservation simulée : payée, confirmée par le restaurant, puis annulée sans remboursement', () async {
    final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.client);
    final demain = DateTime.now().add(const Duration(days: 1));
    final r = await api.reserver(
      ReservationSaisie(
        restaurantId: 'a1b2c3d4-0000-4000-8000-000000000002',
        date: demain.toIso8601String().substring(0, 10),
        heure: '20:00',
        personnes: 4,
        clientNom: 'Ange K.',
        clientTelephone: '+237690123441',
      ),
      cleIdempotence: 'test-reservation',
    );
    expect(r.statut, StatutReservation.demandee);
    expect((r.aPayer, r.typeTable, r.prix, r.commission), (true, 'Standard', 1000, 200));
    // Tant qu'elle n'est pas payée, le restaurant ne la voit pas.
    expect(await api.listerReservationsRestaurant(r.restaurantId), isEmpty);
    final p = await api.initierPaiement(
      reservationId: r.id,
      operateur: Operateur.mtn,
      telephone: '+237690123441',
      cleIdempotence: 'test-paiement',
    );
    expect((p.reservationId, p.montant), (r.id, 1000));
    await Future<void>.delayed(const Duration(seconds: 4));
    expect(await api.listerReservationsRestaurant(r.restaurantId), hasLength(1));
    await Future<void>.delayed(const Duration(seconds: 5));
    final confirmee = (await api.listerMesReservations()).single;
    expect(confirmee.statut, StatutReservation.confirmee);
    expect(confirmee.clientTelephone, '+237690123441');
    expect(confirmee.table, 'Table 4');
    await api.changerStatutReservation(r.id, StatutReservation.annulee);
    final annulee = (await api.listerMesReservations()).single;
    expect(annulee.statut, StatutReservation.annulee);
    expect(annulee.payee, isTrue);
  });

  testWidgets('la pilule FR/EN bascule toute l\'interface', (t) async {
    await lancer(t);
    await t.tap(find.text('FR'));
    await t.pumpAndSettle();
    expect(find.text('What\'s for dinner tonight, Ange?'), findsOneWidget);
    expect(find.text('Popular in Dschang'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    await fermer(t);
  });
}
