import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/client/commun_client.dart';
import 'package:dschang_saveurs/ecrans/client/fiche_restaurant.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:dschang_saveurs/ui/composants.dart';
import 'package:dschang_saveurs/ui/squelettes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Finder ajouter(String plat) =>
    find.byWidgetPredicate((w) => w is BoutonAjouter && w.libelle == 'Ajouter $plat au panier');

void main() {
  setUpAll(initializeDateFormatting);

  Future<void> ouvrir(WidgetTester t, Size taille, {Duration latence = Duration.zero}) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(ApiSimulee(latence: latence)),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
        ],
        child: const AppDschang(),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Client'));
    await t.pumpAndSettle();
    await t.tap(find.text('Client'));
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  for (final taille in const [Size(320, 640), Size(900, 700), Size(1440, 900)]) {
    testWidgets("l'accueil et la fiche tiennent sans débordement en ${taille.width.toInt()} px", (t) async {
      await ouvrir(t, taille);
      await t.pumpAndSettle();
      expect(find.text('Populaires à Dschang'), findsOneWidget);
      if (taille.height < 800) {
        await t.dragFrom(Offset(taille.width / 2, taille.height * 0.6), const Offset(0, -300));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('Chez Mama Ngo').first);
      await t.pumpAndSettle();
      expect(find.byType(EcranFicheRestaurant), findsOneWidget);
      await fermer(t);
    });
  }

  testWidgets('grand écran : la recherche du bandeau ouvre les plats trouvés', (t) async {
    await ouvrir(t, const Size(1440, 900));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'ndole');
    await t.tap(find.text('Rechercher'));
    await t.pumpAndSettle();
    expect(find.text('servi dans 3 restaurants'), findsOneWidget);

    // Une deuxième recherche depuis l'accueil remplace la première.
    await t.tap(find.text('Accueil'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'introuvable');
    await t.tap(find.text('Rechercher'));
    await t.pumpAndSettle();
    expect(find.text('Retirer les filtres'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('grand écran : le panier à côté de la carte suit les ajouts', (t) async {
    await ouvrir(t, const Size(1440, 900));
    await t.pumpAndSettle();
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(PanneauPanier), matching: find.text('Votre panier est vide.')),
      findsOneWidget,
    );
    await t.ensureVisible(ajouter('Ndolé crevettes'));
    await t.tap(ajouter('Ndolé crevettes'));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(PanneauPanier), matching: find.text('Ndolé crevettes')), findsOneWidget);
    expect(find.byType(BarrePanier), findsNothing);
    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    expect(find.text('Espèces à la livraison'), findsOneWidget);
    await fermer(t);
  });

  testWidgets("l'attente montre des squelettes, puis les restaurants", (t) async {
    await ouvrir(t, const Size(1440, 900), latence: const Duration(seconds: 1));
    for (var i = 0; i < 20 && find.byType(Squelette).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(BlocCarteRestaurant), findsWidgets);
    expect(find.byType(CarteRestaurant), findsNothing);
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.byType(Squelette), findsNothing);
    expect(find.byType(CarteRestaurant), findsWidgets);
    await fermer(t);
  });

  testWidgets("moins d'animations : les squelettes et les losanges restent fixes", (t) async {
    await t.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          locale: Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Column(
            children: [
              LosangesAttente(),
              Squelette(child: Bloc(hauteur: 20)),
            ],
          ),
        ),
      ),
    );
    // Se termine seulement si aucune animation ne tourne en boucle.
    await t.pumpAndSettle();
    expect(find.byType(LosangesAttente), findsOneWidget);
  });
}
