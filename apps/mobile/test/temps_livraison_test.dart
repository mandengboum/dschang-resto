import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/api/trajet.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/estimation.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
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

final maintenant = DateTime.utc(2026, 1, 1, 12);
DateTime dans(int minutes) => maintenant.add(Duration(minutes: minutes));

Commande commande(
  StatutCommande statut, {
  ModeCommande mode = ModeCommande.livraison,
  int? trajet = 12,
  DateTime? arriveeVers,
  DateTime? promiseLe,
  DateTime? annulableLe,
}) => Commande(
  id: 'c',
  numero: 'DR-1',
  restaurantId: ApiSimulee.restaurantDemo,
  clientId: 'u',
  mode: mode,
  modePaiement: ModePaiement.especes,
  statut: statut,
  lignes: const [],
  sousTotal: 0,
  fraisLivraison: 0,
  total: 0,
  creeLe: maintenant,
  trajetMinutes: trajet,
  arriveeVers: arriveeVers,
  promiseLe: promiseLe,
  annulableLe: annulableLe,
);

/// API de démonstration dont une commande est imposée, pour les écrans du client.
class _ApiCommande extends ApiSimulee {
  _ApiCommande(this.forcee) : super(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
  final Commande forcee;
  StatutCommande? demande;

  @override
  Future<Commande> lireCommande(String commandeId) async => forcee;
  @override
  Stream<Commande> suivreCommande(String commandeId) => const Stream.empty();
  @override
  Future<Commande> changerStatutCommande(
    String commandeId,
    StatutCommande statut, {
    String? motif,
    int? preparationMinutes,
  }) async {
    demande = statut;
    return forcee;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  group('estimation', () {
    Fourchette? attente(Commande c, {Course? course}) => estimer(
      c,
      delaiPreparation: 20,
      maintenant: maintenant,
      course: course,
      restaurant: const Position(5.44, 10.05),
    );

    test('trajet : même calcul que le serveur, valeur par défaut sans position', () {
      expect(minutesTrajet(null, const Position(5.44, 10.05)), trajetParDefautMinutes);
      expect(minutesTrajet(const Position(5.44, 10.05), const Position(5.44, 10.05)), 3);
      // 2 km à vol d'oiseau : 2,8 km de route à 20 km/h, plus 3 minutes.
      expect(minutesTrajet(const Position(5.44, 10.05), const Position(5.458, 10.05)), 12);
    });

    test('avant l\'acceptation : délai habituel et trajet, au pas de 5 minutes', () {
      expect(attente(commande(StatutCommande.recue)), (min: 35, max: 45));
      expect(attente(commande(StatutCommande.recue, mode: ModeCommande.emporter)), (min: 20, max: 30));
    });

    test('ensuite : l\'heure du serveur, jamais moins de 5 à 10 minutes', () {
      expect(attente(commande(StatutCommande.enPreparation, arriveeVers: dans(38))), (min: 30, max: 40));
      expect(attente(commande(StatutCommande.enRoute, arriveeVers: dans(-7))), (min: 5, max: 10));
    });

    test('en route : le livreur partage sa position, le trajet qui reste compte', () {
      final course = Course(
        id: 'k',
        commandeId: 'c',
        restaurantId: 'r',
        statut: StatutCourse.recuperee,
        position: const Position(5.458, 10.05),
        positionLivreur: PositionLivreur(5.44, 10.05, maintenant),
      );
      expect(attente(commande(StatutCommande.enRoute, arriveeVers: dans(60)), course: course), (min: 15, max: 25));
    });

    test('plus rien à attendre : commande finie, ou plat prêt à emporter', () {
      expect(attente(commande(StatutCommande.livree)), isNull);
      expect(attente(commande(StatutCommande.prete, mode: ModeCommande.emporter)), isNull);
    });
  });

  Future<void> lancer(WidgetTester t, ApiSimulee api, String role) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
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
    await t.pumpAndSettle();
    await t.tap(find.text(role));
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  Future<T> appel<T>(WidgetTester t, Future<T> Function() f) async => (await t.runAsync(f)) as T;

  Future<void> toucher(WidgetTester t, String libelle) async {
    await t.ensureVisible(find.text(libelle).first);
    await t.pumpAndSettle();
    await t.tap(find.text(libelle).first);
    await t.pumpAndSettle();
  }

  group('restaurant', () {
    testWidgets('choisit le temps, en ajoute, propose la course avant la fin et confirme la remise', (t) async {
      final api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
      await lancer(t, api, 'Restaurateur');
      Future<List<Commande>> liste() => appel(t, () => api.listerCommandesRestaurant(ApiSimulee.restaurantDemo));
      final id = (await liste())
          .firstWhere((c) => c.statut == StatutCommande.recue && c.mode == ModeCommande.livraison)
          .id;
      Future<Commande> lue() => appel(t, () => api.lireCommande(id));

      await toucher(t, 'Accepter');
      for (final m in ['10 min', '20 min', '30 min', '45 min']) {
        expect(find.text(m), findsOneWidget);
      }
      await toucher(t, '10 min');
      final acceptee = await lue();
      expect((acceptee.statut, acceptee.preparationMinutes), (StatutCommande.acceptee, 10));
      expect(acceptee.arriveeVers!.difference(acceptee.preteVers!).inMinutes, acceptee.trajetMinutes! + 10);

      await appel(t, () => api.changerStatutCommande(id, StatutCommande.enPreparation));
      await toucher(t, 'En cours · 3');
      expect(find.textContaining('Prêt pour'), findsNWidgets(3));
      expect(find.textContaining('moment de proposer la course'), findsOneWidget);

      // La commande acceptée la plus récente est en bas de la file.
      final ajouter = find.text('Ajouter du temps').last;
      await t.ensureVisible(ajouter);
      await t.pumpAndSettle();
      await t.tap(ajouter);
      await t.pumpAndSettle();
      await toucher(t, '+ 15 min');
      expect((await lue()).preteVers!.difference(acceptee.preteVers!).inMinutes, 15);

      // Course proposée pendant la préparation ; le livreur accepte.
      await toucher(t, 'Attribuer un livreur');
      await toucher(t, 'Paul T.');
      final k = await appel(t, () => api.lireCourseCommande(id));
      expect((k.statut, k.platPret), (StatutCourse.proposee, false));
      await appel(t, () => api.changerStatutCourse(k.id, StatutCourse.acceptee));
      Future<Object?> recuperer() async {
        try {
          return await api.changerStatutCourse(k.id, StatutCourse.recuperee);
        } on ErreurApi catch (e) {
          return e.code;
        }
      }

      expect(await appel(t, recuperer), 'TRANSITION_INTERDITE');
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(find.text('Plat remis au livreur'), findsNothing, reason: 'le plat n\'est pas prêt');

      await t.ensureVisible(find.text('Marquer prête').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Marquer prête').last);
      await t.pumpAndSettle();
      await toucher(t, 'Prêtes · 2');
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      await toucher(t, 'Plat remis au livreur');
      expect(find.textContaining('Le livreur doit confirmer'), findsOneWidget);
      expect((await lue()).statut, StatutCommande.prete, reason: 'le livreur n\'a pas encore confirmé');

      await appel(t, () => api.changerStatutCourse(k.id, StatutCourse.recuperee));
      await t.pump(const Duration(seconds: 21));
      await t.pumpAndSettle();
      expect(find.text('Remise confirmée des deux côtés.'), findsOneWidget);
      expect((await lue()).statut, StatutCommande.enRoute);
      await fermer(t);
    });
  });

  testWidgets('livreur : voit que le restaurant a remis le plat, puis confirme', (t) async {
    final api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
    await lancer(t, api, 'Livreur');
    await toucher(t, 'Accepter');
    expect(find.text('Le plat est prêt'), findsOneWidget);
    final k = (await appel(t, () => api.listerMesCourses(enCours: true))).single;
    await appel(t, () => api.confirmerRemiseLivreur(k.id));
    await t.pump(const Duration(seconds: 30));
    await t.pumpAndSettle();
    expect(find.textContaining('Le restaurant indique vous avoir remis le plat'), findsOneWidget);
    await toucher(t, "J'ai récupéré le plat");
    expect(find.text('Code de remise donné par le client'), findsOneWidget);
    await fermer(t);
  });

  group('client', () {
    DateTime reel(int minutes) => DateTime.now().toUtc().add(Duration(minutes: minutes));

    Future<_ApiCommande> suivre(WidgetTester t, Commande c) async {
      final api = _ApiCommande(c);
      await lancer(t, api, 'Client');
      ProviderScope.containerOf(t.element(find.byType(Navigator).first))
          .read(routeurProvider)
          .go('/client/commandes/c/suivi');
      await t.pumpAndSettle();
      return api;
    }

    testWidgets('voit une fourchette, sans alerte quand tout va bien', (t) async {
      await suivre(t, commande(StatutCommande.enPreparation, arriveeVers: reel(39), promiseLe: reel(39)));
      expect(find.text('30 à 40'), findsOneWidget);
      expect(find.textContaining('Arrivée entre'), findsOneWidget);
      expect(find.byKey(const Key('suivi-retard')), findsNothing);
      expect(find.text('Annuler la commande'), findsNothing);
      await fermer(t);
    });

    testWidgets('est prévenu du retard ; annule si le restaurant n\'a pas commencé', (t) async {
      final api = await suivre(
        t,
        commande(StatutCommande.acceptee, arriveeVers: reel(24), promiseLe: reel(-5), annulableLe: reel(-1)),
      );
      expect(find.byKey(const Key('suivi-retard')), findsOneWidget);
      await toucher(t, 'Annuler la commande');
      expect(find.textContaining('trop de retard'), findsOneWidget);
      await t.tap(find.text('Annuler la commande').last);
      await t.pumpAndSettle();
      expect(api.demande, StatutCommande.annulee);
      await fermer(t);
    });
  });
}
