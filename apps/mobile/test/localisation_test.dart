import 'dart:async';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/localisation.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations_en.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations_fr.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'parcours_pros_test.dart' show chargerPolice;
import 'tuiles_vides.dart';

/// GPS factice : position fixe, ou [probleme].
class GpsFactice implements ServiceLocalisation {
  GpsFactice({this.position = const Position(5.4392, 10.0668), this.autorise = false, this.probleme});
  Position position;
  bool autorise;
  ProblemeLocalisation? probleme;
  final flux = StreamController<Position>.broadcast();

  @override
  Future<bool> prete() async => autorise;
  @override
  Future<Position> positionActuelle() async {
    if (probleme != null) throw ErreurLocalisation(probleme!);
    autorise = true;
    return position;
  }

  @override
  Stream<Position> suivre() => flux.stream;
  @override
  Future<void> ouvrirReglages(ProblemeLocalisation probleme) async {}
}

/// Bouton ou repère sans texte visible, retrouvé par son libellé d'accessibilité.
Finder parLibelle(String l) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == l);

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    // Largeurs réelles : la ligne du livreur doit rester visible sans faire défiler.
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;
  late GpsFactice gps;

  Future<void> lancer(WidgetTester t, String role, {GpsFactice? avec}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(seconds: 2), achatsAvantEspeces: 0);
    gps = avec ?? GpsFactice();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
          serviceLocalisationProvider.overrideWithValue(gps),
          fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
        ],
        child: const AppDschang(),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text(role));
    await t.pumpAndSettle();
    await t.tap(find.text(role));
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 15));
  }

  group('calculs', () {
    test('distance, limite de la ville et format', () {
      final d = distanceMetres(const Position(5.44, 10.05), const Position(5.45, 10.05));
      expect(d, closeTo(1106, 5));
      expect(dansLaVille(const Position(5.45, 10.06)), isTrue);
      expect(dansLaVille(const Position(4.05, 9.70)), isFalse, reason: 'Douala');
      expect(formaterDistance(AppLocalizationsFr(), 347), '350 m');
      expect(formaterDistance(AppLocalizationsFr(), 1240), '1,2 km');
      expect(formaterDistance(AppLocalizationsEn(), 1240), '1.2 km');
    });

    test('tri du plus proche au plus loin', () async {
      final a = ApiSimulee(latence: Duration.zero);
      final liste = (await a.listerRestaurants()).elements;
      final tries = trierParDistance(liste, const Position(5.4392, 10.0668));
      expect(tries.first.$1.nom, 'Saveurs de la Menoua');
      expect(tries.first.$2, closeTo(0, 1));
      expect([for (final x in tries) x.$2!], orderedEquals([for (final x in tries) x.$2!]..sort()));
      expect(trierParDistance(liste, null).first.$2, isNull);
    });

    test('les positions passent par le JSON', () {
      final c = Course.fromJson({
        'id': 'k',
        'commandeId': 'c',
        'restaurantId': 'r',
        'statut': 'recuperee',
        'position': {'lat': 5, 'lng': 10.1},
        'positionLivreur': {'lat': 5.4, 'lng': 10, 'le': '2026-12-27T14:00:00.000Z'},
      });
      expect(c.position, const Position(5, 10.1));
      expect(c.positionLivreur!.le, DateTime.utc(2026, 12, 27, 14));
    });
  });

  testWidgets('restaurants proches : distances après « Ma position »', (t) async {
    await lancer(t, 'Client');
    await t.tap(parLibelle('Voir sur la carte'));
    await t.pumpAndSettle();
    expect(find.text('Restaurants proches'), findsOneWidget);
    expect(find.textContaining('OpenStreetMap', findRichText: true), findsOneWidget);
    expect(find.textContaining(' km'), findsNothing);

    await t.tap(find.text('Ma position'));
    await t.pumpAndSettle();
    expect(find.text('0 m'), findsOneWidget);
    final haut = t.getTopLeft(find.text('Saveurs de la Menoua')).dy;
    expect(haut, lessThan(t.getTopLeft(find.text('Le Menoua Grill')).dy));
    await fermer(t);
  });

  testWidgets('autorisation refusée ou utilisateur loin : message, pas de distance', (t) async {
    await lancer(t, 'Client', avec: GpsFactice(probleme: ProblemeLocalisation.refusee));
    await t.tap(parLibelle('Voir sur la carte'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ma position'));
    await t.pumpAndSettle();
    expect(find.text("Sans votre autorisation, l'app ne peut pas vous situer."), findsOneWidget);

    gps
      ..probleme = null
      ..position = const Position(48.85, 2.35);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.text('Ma position'));
    await t.pumpAndSettle();
    expect(find.text('Vous êtes loin de Dschang : la carte reste centrée sur la ville.'), findsOneWidget);
    expect(find.textContaining(' km'), findsNothing);
    await fermer(t);
  });

  testWidgets('adresse avec position, puis livreur suivi sur la carte', (t) async {
    await lancer(t, 'Client');
    await t.tap(find.text('Chez Mama Ngo').first);
    await t.pumpAndSettle();
    await t.tap(parLibelle('Ajouter Ndolé crevettes au panier'));
    await t.pumpAndSettle();
    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    await t.dragUntilVisible(find.text('Espèces à la livraison'), find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('Espèces à la livraison'));
    await t.pumpAndSettle();
    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(EditableText).first, 'Près de la pharmacie');
    await t.tap(find.text('Placer'));
    await t.pumpAndSettle();
    expect(find.text('Placer le repère'), findsOneWidget);
    await t.tap(find.text('Ma position'));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmer cette position'));
    await t.pumpAndSettle();
    expect(find.text('Position enregistrée'), findsOneWidget);
    await t.ensureVisible(find.text('Enregistrer'));
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(find.text('Commande envoyée'), findsOneWidget);

    final c = (await t.runAsync(api.listerMesCommandes))!.elements.first;
    expect(c.livraison!.position!.lat, closeTo(gps.position.lat, 1e-5));
    expect(c.livraison!.position!.lng, closeTo(gps.position.lng, 1e-5));

    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(seconds: 2));
      await t.pump();
    }
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(find.textContaining('Position du livreur à'), findsOneWidget);
    expect(parLibelle('Livreur'), findsOneWidget);

    // Le client lit le code que le livreur devra saisir ; il disparaît une fois la commande livrée.
    final code = find.byKey(const Key('code-remise-client'));
    final k = (await t.runAsync(() => api.lireCourseCommande(c.id)))!;
    expect(t.widget<Text>(code).data, k.codeRemise);
    for (var i = 0; i < 10 && code.evaluate().isNotEmpty; i++) {
      await t.pump(const Duration(seconds: 2));
      await t.pump();
    }
    expect(code, findsNothing);
    expect(find.text('Commande livrée'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('livreur : partage pendant la course, arrêté à la livraison', (t) async {
    await lancer(t, 'Livreur');
    await t.ensureVisible(find.text('Accepter'));
    await t.pumpAndSettle();
    await t.tap(find.text('Accepter'));
    await t.pumpAndSettle();
    expect(find.text("Votre position n'est pas partagée avec le client."), findsOneWidget);
    await t.tap(find.text('Partager'));
    await t.pumpAndSettle();
    expect(find.textContaining('Le client voit votre position'), findsOneWidget);

    Future<Course> course() async => (await t.runAsync(() => api.listerMesCourses(enCours: true)))!.single;
    expect((await course()).positionLivreur, gps.position);

    // Les positions suivantes partent au plus toutes les 10 s.
    gps.flux.add(const Position(5.44, 10.06));
    await t.pump(const Duration(seconds: 1));
    expect((await course()).positionLivreur, gps.position);
    await t.pump(PartagePosition.rythme);
    await t.pump();
    expect((await course()).positionLivreur!.lat, 5.44);

    await t.tap(find.text("J'ai récupéré le plat"));
    await t.pumpAndSettle();
    final k = await course();
    expect(k.positionLivreur!.lat, 5.44, reason: 'gardée en route');
    await t.ensureVisible(find.byKey(const Key('saisie-code-remise')));
    await t.enterText(find.byKey(const Key('saisie-code-remise')), k.codeRemise!);
    await t.pump();
    await t.ensureVisible(find.text('Confirmer la livraison'));
    await t.tap(find.text('Confirmer la livraison'));
    await t.pumpAndSettle();
    expect(gps.flux.hasListener, isFalse);
    expect((await t.runAsync(() => api.lireCourseCommande(k.commandeId)))!.positionLivreur, isNull);
    await expectLater(
      t.runAsync(
        () => api
            .envoyerPositionCourse(k.id, gps.position)
            .then((_) => 'ok', onError: (Object e) => (e as ErreurApi).code),
      ),
      completion('TRANSITION_INTERDITE'),
    );
    await fermer(t);
  });
}
