import 'dart:async';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/notifications.dart';
import 'package:dschang_saveurs/etat/alertes.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/notifications.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:dschang_saveurs/ui/notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

class _Alertes implements Alertes {
  @override
  EtatAlertes etat = EtatAlertes.aDemander;
  @override
  bool horsChamp = false;
  final affichees = <String>[];
  void Function()? clic;

  @override
  Future<EtatAlertes> demander() async => etat = EtatAlertes.accordees;
  @override
  void afficher({required String id, required String titre, required String texte, required void Function() onClic}) {
    affichees.add(titre);
    clic = onClic;
  }

  @override
  Stream<Map<String, String>> get ouvertures => const Stream.empty();
}

void main() {
  setUpAll(initializeDateFormatting);

  group('destinationNotification', () {
    test('mène à l\'écran du rôle visé', () {
      String? d(String type, String? lien, List<Role> r) => destinationNotification(type, lien, r);
      expect(d('commande_statut', '/commandes/42', [Role.client]), '/client/commandes/42/suivi');
      expect(d('livraison_probleme', '/commandes/42', [Role.client]), '/client/commandes/42/suivi');
      expect(d('code_bloque', '/commandes/42', [Role.restaurateur]), '/restaurateur/commandes');
      expect(d('reclamation_a_trancher', '/commandes/42', [Role.admin]), '/admin/reclamations');
      expect(d('commande_nouvelle', '/commandes/42', [Role.client, Role.restaurateur]), '/restaurateur/commandes');
      expect(d('course_proposee', '/commandes/42/course', [Role.livreur]), '/livreur/courses');
      expect(d('gain_verse', '/commandes/42/course', [Role.livreur]), '/livreur/historique');
      expect(d('gain_bloque', '/commandes/42/course', [Role.livreur]), '/livreur/profil');
      expect(d('prime_bloquee', '/livreurs/moi/ponctualite', [Role.livreur]), '/livreur/profil');
      expect(d('avertissement', '/livreurs/moi/ponctualite', [Role.livreur]), '/livreur/ponctualite');
      expect(d('bon_offert', '/commandes/42', [Role.client]), '/client/commandes/42/suivi');
      expect(d('raison_a_examiner', '/avertissements', [Role.admin]), '/admin/avertissements');
      expect(d('avis_reponse', '/restaurants/7/avis', [Role.client]), '/client/restaurants/7/avis');
      expect(d('commentaire_reponse', '/restaurants/7/avis', [Role.client]), '/client/restaurants/7/avis');
      expect(d('avis_publie', '/restaurants/7/avis', [Role.client, Role.restaurateur]), '/restaurateur/avis');
      expect(d('livreur_note', '/livreurs/3', [Role.livreur]), '/livreur/notes');
      expect(d('contenu_signale', '/admin/avis', [Role.admin]), '/admin/avis');
      expect(d('paiement_rembourse', '/commandes/42', [Role.client]), '/client/commandes/42/suivi');
      expect(d('commande_remboursee', '/commandes/42', [Role.restaurateur]), '/restaurateur/commandes');
      expect(d('annonce', '/notifications', [Role.client]), isNull);
      expect(d('type_inconnu', null, [Role.client]), isNull);
    });

    test('rôle perdu depuis l\'envoi : aucune destination', () {
      expect(destinationNotification('course_proposee', '/commandes/42/course', [Role.client]), isNull);
    });
  });

  late ApiSimulee api;
  late _Alertes alertes;
  late ProviderContainer conteneur;

  Future<void> lancer(WidgetTester t, String role, {Size taille = const Size(390, 844)}) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1), achatsAvantEspeces: 0);
    alertes = _Alertes();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          alertesProvider.overrideWithValue(alertes),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.roleDemo: role})),
        ],
        child: const AppDschang(),
      ),
    );
    await t.pumpAndSettle();
    conteneur = ProviderScope.containerOf(t.element(find.byType(AppDschang)));
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 7));
  }

  /// Appel direct à l'API simulée : son délai passe par l'horloge du test, qu'il faut faire avancer.
  Future<T> appel<T>(WidgetTester t, Future<T> resultat) async {
    await t.pump(const Duration(milliseconds: 1));
    return resultat;
  }

  Future<Commande> commander(WidgetTester t) async {
    final r = await appel(t, api.lireRestaurant(ApiSimulee.restaurantDemo));
    final commande = api.passerCommande(
      CommandeSaisie(
        restaurantId: r.id,
        mode: ModeCommande.emporter,
        modePaiement: ModePaiement.especes,
        lignes: [LigneSaisie(platId: r.carte.first.id, quantite: 1)],
      ),
      cleIdempotence: 'cle',
    );
    return appel(t, commande);
  }

  testWidgets('la cloche compte les non lues et ouvre la boîte ; tout marquer comme lu la vide', (t) async {
    await lancer(t, 'restaurateur');
    expect(find.descendant(of: find.byType(BoutonNotifications), matching: find.text('2')), findsOneWidget);

    await t.tap(find.byType(BoutonNotifications));
    await t.pumpAndSettle();
    expect(find.byType(EcranNotifications), findsOneWidget);
    expect(find.text('Demande de collaboration'), findsOneWidget);

    await t.tap(find.text('Tout marquer comme lu'));
    await t.pumpAndSettle();
    expect((await appel(t, api.listerMesNotifications())).nonLues, 0);
    expect(find.text('Tout marquer comme lu'), findsNothing);

    await t.tap(find.text('Demande de collaboration'));
    await t.pumpAndSettle();
    expect(conteneur.read(routeurProvider).state.uri.path, '/restaurateur/livreurs');
    await fermer(t);
  });

  testWidgets('une notification reçue montre une bannière, qui ouvre le suivi de la commande', (t) async {
    await lancer(t, 'client');
    final c = await commander(t);
    await appel(t, api.changerStatutCommande(c.id, StatutCommande.acceptee));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Suivi de commande'), findsOneWidget);
    expect(alertes.affichees, isEmpty, reason: 'onglet regardé : la bannière suffit');

    await t.tap(find.text('Suivi de commande'));
    await t.pumpAndSettle();
    expect(conteneur.read(routeurProvider).state.uri.path, '/client/commandes/${c.id}/suivi');
    expect(conteneur.read(notificationsProvider).elements.first.lue, isTrue);

    // Sur l'écran concerné, le statut suivant n'a pas besoin de bannière.
    await appel(t, api.changerStatutCommande(c.id, StatutCommande.prete));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Suivi de commande'), findsNothing);
    await fermer(t);
  });

  testWidgets('la bannière se ferme seule et la notification reste non lue', (t) async {
    await lancer(t, 'client');
    final annonce = api.publierAnnonce(
      CibleAnnonce.tous,
      titre: const TexteBilingue(fr: 'Fête de la ville', en: 'Town festival'),
      texte: const TexteBilingue(fr: 'Menus spéciaux.', en: 'Special menus.'),
    );
    await appel(t, annonce);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('Fête de la ville'), findsOneWidget);
    await t.pump(const Duration(seconds: 7));
    await t.pumpAndSettle();
    expect(find.text('Fête de la ville'), findsNothing);
    expect(conteneur.read(notificationsProvider).nonLues, 2);
    await fermer(t);
  });

  testWidgets('onglet en arrière-plan : alerte du navigateur, dont le clic ouvre le bon écran', (t) async {
    await lancer(t, 'client');
    alertes.horsChamp = true;
    final c = await commander(t);
    await appel(t, api.changerStatutCommande(c.id, StatutCommande.prete));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(alertes.affichees, ['Suivi de commande']);
    alertes.clic!();
    await t.pumpAndSettle();
    expect(conteneur.read(routeurProvider).state.uri.path, '/client/commandes/${c.id}/suivi');
    await fermer(t);
  });

  testWidgets('la question des alertes n\'est posée qu\'après un clic', (t) async {
    await lancer(t, 'client');
    expect(alertes.etat, EtatAlertes.aDemander);
    await t.tap(find.byType(BoutonNotifications));
    await t.pumpAndSettle();
    await t.tap(find.text('Activer les alertes'));
    await t.pumpAndSettle();
    expect(alertes.etat, EtatAlertes.accordees);
    expect(find.text('Activer les alertes'), findsNothing);
    await fermer(t);
  });

  testWidgets('grand écran : une seule cloche, dans la barre du haut', (t) async {
    await lancer(t, 'client', taille: const Size(1280, 800));
    expect(find.byType(BoutonNotifications), findsOneWidget);
    await t.tap(find.byType(BoutonNotifications));
    await t.pumpAndSettle();
    expect(find.byType(EcranNotifications), findsOneWidget);
    expect(find.byType(BoutonNotifications), findsOneWidget, reason: 'la barre du site reste visible');
    await fermer(t);
  });

  testWidgets('déconnexion : la boîte est vidée', (t) async {
    await lancer(t, 'livreur');
    expect(conteneur.read(notificationsProvider).nonLues, 1);
    unawaited(conteneur.read(sessionProvider.notifier).deconnecter());
    await t.pumpAndSettle();
    expect(conteneur.read(notificationsProvider).elements, isEmpty);
    expect(conteneur.read(notificationsProvider).nonLues, 0);
    await fermer(t);
  });
}
