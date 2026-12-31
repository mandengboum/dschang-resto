import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/client/fiche_plat.dart';
import 'package:dschang_saveurs/ecrans/client/fiche_restaurant.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/panier.dart';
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

const mama = 'a1b2c3d4-0000-4000-8000-000000000001';
const menoua = 'a1b2c3d4-0000-4000-8000-000000000002';

/// API de démo qui note les commandes reçues et refuse celles des restaurants de [refuses].
class ApiEspion extends ApiSimulee {
  ApiEspion() : super(latence: Duration.zero, pasSuivi: const Duration(hours: 1), achatsAvantEspeces: 0);
  final recues = <(CommandeSaisie, String)>[];
  final refuses = <String>{};

  @override
  Future<Commande> passerCommande(CommandeSaisie saisie, {required String cleIdempotence}) {
    recues.add((saisie, cleIdempotence));
    if (refuses.contains(saisie.restaurantId)) {
      return Future.error(const ErreurApi('RESTAURANT_FERME', statutHttp: 422));
    }
    return super.passerCommande(saisie, cleIdempotence: cleIdempotence);
  }
}

void main() {
  setUpAll(initializeDateFormatting);

  late ApiEspion api;
  late ProviderContainer conteneur;

  Future<void> lancer(WidgetTester t, {Size taille = const Size(390, 844)}) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiEspion();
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
    await t.ensureVisible(find.text('Client'));
    await t.pumpAndSettle();
    await t.tap(find.text('Client'));
    await t.pumpAndSettle();
    conteneur = ProviderScope.containerOf(t.element(find.byType(AppDschang)));
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  Future<void> toucher(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  /// Un plat de chacun des deux restaurants, à emporter, payés en espèces : panier ouvert.
  Future<void> remplirDeuxRestaurants(WidgetTester t) async {
    final panier = conteneur.read(panierProvider.notifier);
    for (final id in [mama, menoua]) {
      final r = (await t.runAsync(() => api.lireRestaurant(id)))!;
      panier
        ..choisirMode(r, ModeCommande.emporter)
        ..ajouter(r, r.carte.firstWhere((p) => p.disponible));
    }
    await t.pumpAndSettle();
    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    expect(find.text('2 restaurants, une commande pour chacun'), findsOneWidget);
    expect(find.byType(SelecteurMode), findsNWidgets(2));
    await t.dragUntilVisible(find.text('Espèces au retrait'), find.byType(ListView), const Offset(0, -200));
    await toucher(t, find.text('Espèces au retrait'));
  }

  testWidgets('un plat de la carte s\'ouvre avec sa description et s\'ajoute au panier', (t) async {
    await lancer(t);
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await toucher(t, find.text('Ndolé crevettes'));
    final fiche = find.byType(FichePlat);
    final description = (await t.runAsync(() => api.lireRestaurant(mama)))!.carte
        .firstWhere((p) => p.nom == 'Ndolé crevettes')
        .description!;
    expect(find.descendant(of: fiche, matching: find.text(description)), findsOneWidget);
    expect(find.descendant(of: fiche, matching: texte('2 500 FCFA')), findsOneWidget);
    await t.tap(find.text('Ajouter au panier'));
    await t.pumpAndSettle();
    expect(conteneur.read(panierProvider).nombre, 1);
    await t.tap(find.descendant(of: fiche, matching: find.text('Voir le panier')));
    await t.pumpAndSettle();
    expect(find.text('Votre commande'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('grand écran : la fiche du plat s\'ouvre dans une fenêtre', (t) async {
    await lancer(t, taille: const Size(1440, 900));
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await toucher(t, find.text('Ndolé crevettes'));
    expect(find.descendant(of: find.byType(Dialog), matching: find.byType(FichePlat)), findsOneWidget);
    await fermer(t);
  });

  for (final taille in const [Size(390, 844), Size(1440, 900)]) {
    testWidgets('${taille.width.toInt()} px : cliquer sur l\'image du plat, puis sur la grande photo', (t) async {
      await lancer(t, taille: taille);
      await t.tap(find.text('Chez Mama Ngo').first);
      await t.pumpAndSettle();
      final nom = find.text('Ndolé crevettes');
      await t.ensureVisible(nom);
      await t.pumpAndSettle();
      final ligne = find.ancestor(of: nom, matching: find.byType(InkWell)).first;
      await t.tapAt(t.getTopRight(find.descendant(of: ligne, matching: find.byType(Visuel))) + const Offset(-40, 20));
      await t.pumpAndSettle();
      expect(find.byType(FichePlat), findsOneWidget);
      await t.tap(find.descendant(of: find.byType(FichePlat), matching: find.byType(Visuel)));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await t.tap(find.byTooltip('Fermer'));
      await t.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(find.byType(FichePlat), findsOneWidget);
      await fermer(t);
    });
  }

  testWidgets('deux restaurants : chacun reçoit seulement sa commande', (t) async {
    await lancer(t);
    await remplirDeuxRestaurants(t);
    // Retrait au restaurant : ni frais ni adresse.
    expect(conteneur.read(panierProvider).fraisLivraison, 0);
    expect(find.text('Ajoutez votre adresse'), findsNothing);

    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();
    expect(api.recues.map((r) => r.$1.restaurantId), [mama, menoua]);
    expect(api.recues.every((r) => r.$1.lignes.length == 1 && r.$1.mode == ModeCommande.emporter), isTrue);
    expect(api.recues[0].$2, isNot(api.recues[1].$2));
    expect(conteneur.read(panierProvider).vide, isTrue);
    // Onglet Commandes : une carte par restaurant.
    expect(find.text('En cours'), findsOneWidget);
    expect(find.text('Chez Mama Ngo'), findsOneWidget);
    expect(find.text('Le Menoua Grill'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('un restaurant refuse : l\'autre commande part, la sienne reste au panier et se renvoie', (t) async {
    await lancer(t);
    await remplirDeuxRestaurants(t);
    api.refuses.add(menoua);
    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();
    expect(find.text('Ce restaurant est fermé pour le moment.'), findsOneWidget);
    expect(conteneur.read(panierProvider).groupes.single.restaurant.id, menoua);

    // Le bandeau d'erreur couvre le bouton quelques secondes.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    api.refuses.clear();
    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();
    expect(api.recues.map((r) => r.$1.restaurantId), [mama, menoua, menoua]);
    // Le serveur garde le refus sous l'ancienne clé : le nouvel essai en prend une autre.
    expect(api.recues[2].$2, isNot(api.recues[1].$2));
    expect(find.text('Commande envoyée'), findsOneWidget);
    await fermer(t);
  });

  test('à emporter : le restaurant termine par « servie », jamais « livrée »', () async {
    final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.restaurateur);
    final c = (await api.listerCommandesRestaurant(mama))
        .firstWhere((c) => c.mode == ModeCommande.emporter && c.statut == StatutCommande.recue);
    await expectLater(api.changerStatutCommande(c.id, StatutCommande.livree), throwsA(isA<ErreurApi>()));
    final fin = await api.changerStatutCommande(c.id, StatutCommande.servie);
    expect((fin.statut, fin.statutPaiement), (StatutCommande.servie, StatutPaiementCommande.reussi));
  });
}
