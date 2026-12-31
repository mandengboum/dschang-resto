import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/admin/moderation.dart';
import 'package:dschang_saveurs/ecrans/livreur/gain_course.dart' show adresseItineraire;
import 'package:dschang_saveurs/etat/fichiers.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/photos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'inscription_test.dart' show SelecteurPhotoFactice;
import 'tuiles_vides.dart';

/// Polices réelles : les largeurs de texte sont celles d'un téléphone (la police de test par défaut est bien plus large).
Future<void> chargerPolice(String famille, String fichier) async {
  final l = FontLoader(famille)..addFont(Future.value(ByteData.sublistView(File(fichier).readAsBytesSync())));
  await l.load();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;
  late EnregistreurMemoire fichiers;

  Future<void> lancer(WidgetTester t, String role) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
    fichiers = EnregistreurMemoire();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
          fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
          enregistreurFichiersProvider.overrideWithValue(fichiers),
          selecteurPhotoProvider.overrideWithValue(SelecteurPhotoFactice()),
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
    await t.pump(const Duration(seconds: 5));
  }

  /// Appel direct à l'API simulée depuis un testWidgets (ses délais ont besoin du vrai temps).
  Future<T> appel<T>(WidgetTester t, Future<T> Function() f) async => (await t.runAsync(f)) as T;

  /// Fait défiler la liste visible jusqu'à [cible].
  Future<void> voir(WidgetTester t, Finder cible) async {
    await t.dragUntilVisible(cible, find.byType(ListView).hitTestable().first, const Offset(0, -200));
    await t.pumpAndSettle();
    await t.ensureVisible(cible);
    await t.pumpAndSettle();
  }

  Future<void> onglet(WidgetTester t, String libelle) async {
    await t.tap(find.descendant(of: find.byType(InkWell), matching: find.text(libelle)).last);
    await t.pumpAndSettle();
  }

  group('restaurateur', () {
    testWidgets('accepte une commande, en refuse une autre avec un motif', (t) async {
      await lancer(t, 'Restaurateur');
      expect(find.text('Espace restaurateur'), findsOneWidget);
      expect(find.text('Chez Mama Ngo'), findsOneWidget);
      expect(find.text('Nouvelles · 2'), findsOneWidget);

      await t.tap(find.text('Accepter').first);
      await t.pumpAndSettle();
      await t.tap(find.text('30 min'));
      await t.pumpAndSettle();
      expect(find.text('Nouvelles · 1'), findsOneWidget);
      expect(find.text('En cours · 3'), findsOneWidget);

      await t.tap(find.text('Refuser').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Plat en rupture'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirmer'));
      await t.pumpAndSettle();
      expect(find.text('Nouvelles · 0'), findsOneWidget);
      expect(find.text('Aucune commande ici pour le moment.'), findsOneWidget);

      await t.tap(find.text('En cours · 3'));
      await t.pumpAndSettle();
      expect(find.text('Lancer la préparation'), findsNWidgets(2));
      expect(find.text('Marquer prête'), findsOneWidget);
      await fermer(t);
    });

    testWidgets('attribue un livreur à une commande prête en livraison', (t) async {
      await lancer(t, 'Restaurateur');
      await t.tap(find.text('Prêtes · 1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Attribuer un livreur'));
      await t.pumpAndSettle();
      await t.tap(find.text('Paul T.'));
      await t.pumpAndSettle();
      expect(find.text('Paul T. · en attente de réponse'), findsOneWidget);
      await fermer(t);
    });

    testWidgets('carte : rend un plat indisponible et en ajoute un', (t) async {
      await lancer(t, 'Restaurateur');
      await onglet(t, 'Carte');
      expect(find.text('Ma carte'), findsOneWidget);
      expect(find.text('Ndolé crevettes'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Disponibilité de Ndolé crevettes'));
      await t.pumpAndSettle();
      final r = await appel(t, () => api.lireRestaurant(ApiSimulee.restaurantDemo));
      expect(r.carte.firstWhere((p) => p.nom == 'Ndolé crevettes').disponible, isFalse);

      await t.tap(find.text('Ajouter'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Nom du plat'), 'Taro sauce jaune');
      await t.enterText(find.widgetWithText(TextField, 'Prix'), '1800');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('Taro sauce jaune'), findsOneWidget);
      await fermer(t);
    });

    testWidgets('carte : ajoute un plat avec sa photo', (t) async {
      await lancer(t, 'Restaurateur');
      await onglet(t, 'Carte');
      await t.tap(find.text('Ajouter'));
      await t.pumpAndSettle();
      final casePhoto = find.ancestor(of: find.text('Photo du plat'), matching: find.byType(CasePhoto));
      await t.tap(find.descendant(of: casePhoto, matching: find.byType(InkWell)).first);
      await t.pumpAndSettle();
      await t.tap(find.text('Choisir dans la galerie'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Nom du plat'), 'Koki');
      await t.enterText(find.widgetWithText(TextField, 'Prix'), '1500');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Enregistrer'));
      await t.pumpAndSettle();
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      final r = await appel(t, () => api.lireRestaurant(ApiSimulee.restaurantDemo));
      expect(r.carte.firstWhere((p) => p.nom == 'Koki').photoUrl, startsWith('data:image/png'));
      await fermer(t);
    });

    testWidgets('réservations : confirme une demande ; ventes et profil', (t) async {
      await lancer(t, 'Restaurateur');
      await onglet(t, 'Réservations');
      expect(find.text('Rodrigue T.'), findsOneWidget);
      expect(find.textContaining('à confirmer'), findsOneWidget);
      expect(find.textContaining('Appeler +237'), findsWidgets);
      final confirmer = find.text('Confirmer').first;
      await t.ensureVisible(confirmer);
      await t.pumpAndSettle();
      await t.tap(confirmer);
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Table (facultatif)'), 'Terrasse 2');
      await t.enterText(find.widgetWithText(TextField, 'Message au client (facultatif)'), 'À ce soir !');
      await t.tap(find.widgetWithText(ElevatedButton, 'Confirmer la réservation'));
      await t.pumpAndSettle();
      final resa = await appel(t, () => api.listerReservationsRestaurant(ApiSimulee.restaurantDemo));
      final rodrigue = resa.firstWhere((r) => r.clientNom == 'Rodrigue T.');
      expect(rodrigue.statut, StatutReservation.confirmee);
      expect(rodrigue.table, 'Terrasse 2');
      expect(rodrigue.messageRestaurant, 'À ce soir !');
      expect(find.text('Table : Terrasse 2'), findsOneWidget);
      expect(find.textContaining('dont 300'), findsWidgets);

      // Refuser rembourse le client en entier, la part de la plateforme reste due : c'est dit avant.
      await voir(t, find.text('Refuser').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Refuser').first);
      await t.pumpAndSettle();
      expect(find.textContaining('remboursé en entier (2'), findsOneWidget);
      await t.tap(find.widgetWithText(ElevatedButton, 'Refuser la réservation'));
      await t.pumpAndSettle();
      final tchinda = (await appel(
        t,
        () => api.listerReservationsRestaurant(ApiSimulee.restaurantDemo),
      )).firstWhere((r) => r.clientNom == 'Famille Tchinda');
      expect((tchinda.statut, tchinda.remboursee), (StatutReservation.refusee, true));

      await onglet(t, 'Stats');
      expect(find.text('Ventes'), findsOneWidget);
      expect(find.text("Chiffre d'affaires"), findsOneWidget);
      expect(find.text('Net pour le restaurant'), findsOneWidget);
      final page = find.byType(Scrollable).first;
      await t.scrollUntilVisible(find.text('Plats les plus vendus'), 200, scrollable: page);
      await t.scrollUntilVisible(find.text('Télécharger le rapport PDF'), 200, scrollable: page);
      await t.pumpAndSettle();
      await t.tap(find.text('Télécharger le rapport PDF'));
      await t.pumpAndSettle();
      expect(find.textContaining('Rapport enregistré : rapport-chez-mama-ngo-'), findsOneWidget);
      expect(fichiers.fichiers.keys.single, endsWith('.pdf'));
      await t.tap(find.text('Partager'));
      await t.pumpAndSettle();
      expect(fichiers.partages.single, startsWith('/memoire/rapport-chez-mama-ngo-'));
      await fermer(t);
    });

    testWidgets('se déconnecte depuis son profil', (t) async {
      await lancer(t, 'Restaurateur');
      await t.tap(find.bySemanticsLabel('Profil'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Se déconnecter'), 300, scrollable: find.byType(Scrollable).last);
      await t.tap(find.text('Se déconnecter'));
      await t.pumpAndSettle();
      expect(find.text('Connexion'), findsOneWidget);
      await fermer(t);
    });
  });

  group('livreur', () {
    testWidgets('accepte une course, la récupère, puis la livre avec le code', (t) async {
      await lancer(t, 'Livreur');
      expect(find.text('Espace livreur'), findsOneWidget);
      expect(find.text('Bonjour Paul'), findsOneWidget);
      expect(find.text('Courses proposées'), findsOneWidget);

      await voir(t, find.text('Accepter'));
      await t.tap(find.text('Accepter'));
      await t.pumpAndSettle();
      await voir(t, find.text("J'ai récupéré le plat"));
      await t.tap(find.text("J'ai récupéré le plat"));
      await t.pumpAndSettle();
      expect(find.text('Code de remise donné par le client'), findsOneWidget);

      final course = (await appel(t, () => api.listerMesCourses(enCours: true))).single;
      final faux = course.codeRemise == '0000' ? '1111' : '0000';
      await t.enterText(find.byKey(const Key('saisie-code-remise')), faux);
      await t.pump();
      await t.tap(find.text('Confirmer la livraison'));
      await t.pumpAndSettle();
      expect(find.text('Code incorrect, 4 essais restants.'), findsOneWidget);

      await t.enterText(find.byKey(const Key('saisie-code-remise')), course.codeRemise!);
      await t.pump();
      await t.tap(find.text('Confirmer la livraison'));
      await t.pumpAndSettle();
      expect(find.textContaining('Course terminée'), findsOneWidget);
      expect((await appel(t, () => api.lireCommande(course.commandeId))).statut, StatutCommande.livree);
      await fermer(t);
    });

    testWidgets("voit le montant, la commande et le trajet avant d'accepter", (t) async {
      await lancer(t, 'Livreur');
      final proposee = (await appel(t, () => api.listerMesCourses(enCours: true))).single;
      expect(proposee.telephoneClient, isNull, reason: "caché tant que la course n'est pas acceptée");
      expect(find.text('Vous gagnez'), findsOneWidget);
      expect(find.textContaining(RegExp(r'Vous gardez \d+\sFCFA et remettez')), findsOneWidget);
      await voir(t, find.text('La commande'));
      expect(find.textContaining('3 × '), findsOneWidget);
      await voir(t, find.text("Voir l'itinéraire"));
      expect(find.byType(CarteOsm), findsOneWidget);
      expect(find.textContaining("à vol d'oiseau"), findsOneWidget);
      final acceptee = await appel(t, () => api.changerStatutCourse(proposee.id, StatutCourse.acceptee));
      expect(acceptee.telephoneClient, isNotNull);
      await fermer(t);
    });

    test("l'itinéraire part du restaurant avant d'accepter, puis de la position du livreur", () {
      Course k(StatutCourse s) =>
          Course(id: 'k', commandeId: 'c', restaurantId: 'r', statut: s, position: const Position(5.43, 10.05));
      const resto = Position(5.44, 10.06);
      Map<String, String>? q(StatutCourse s) => adresseItineraire(k(s), resto)?.queryParameters;
      expect(q(StatutCourse.proposee), {'api': '1', 'origin': '5.44,10.06', 'destination': '5.43,10.05'});
      expect(q(StatutCourse.acceptee), {'api': '1', 'destination': '5.44,10.06'});
      expect(q(StatutCourse.recuperee), {'api': '1', 'destination': '5.43,10.05'});
      expect(q(StatutCourse.livree), isNull);
    });

    testWidgets('change le compte Mobile Money qui reçoit ses gains', (t) async {
      await lancer(t, 'Livreur');
      await onglet(t, 'Profil');
      await voir(t, find.text('Compte où recevoir vos gains'));
      await t.tap(find.text('Modifier').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Orange Money'));
      await t.enterText(find.widgetWithText(TextField, 'Numéro Mobile Money'), '699');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('Compte où recevoir vos gains'), findsNWidgets(2), reason: 'numéro refusé, la feuille reste');
      await t.enterText(find.widgetWithText(TextField, 'Numéro Mobile Money'), '699 00 11 22');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      final m = (await appel(t, () => api.lireMonProfilLivreur())).dossier.mobileMoney!;
      expect((m.operateur, m.numero), (OperateurMobileMoney.orange, '+237699001122'));
      expect(find.textContaining('+237699001122'), findsOneWidget);
      await fermer(t);
    });

    testWidgets('passe hors ligne ; consulte ses gains', (t) async {
      await lancer(t, 'Livreur');
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(find.textContaining('Vous êtes hors ligne'), findsOneWidget);

      await onglet(t, 'Historique');
      expect(find.text('Gains'), findsOneWidget);
      expect(find.text('Reçu par Mobile Money'), findsOneWidget);
      expect(find.text('Espèces à remettre aux restaurants'), findsOneWidget);
      expect(find.text('Courses terminées'), findsOneWidget);
      await voir(t, find.text('Livrée').first);
      expect(find.text('Livrée'), findsWidgets);
      await fermer(t);
    });
  });

  group('livreur : travailler avec un restaurant', () {
    testWidgets('demande à travailler avec un restaurant depuis son profil', (t) async {
      await lancer(t, 'Livreur');
      await onglet(t, 'Profil');
      await voir(t, find.text('Demander à travailler avec un restaurant'));
      await t.pumpAndSettle();
      await t.tap(find.text('Demander à travailler avec un restaurant'));
      await t.pumpAndSettle();
      expect(find.textContaining('le restaurateur reçoit votre demande'), findsOneWidget);
      final avant = await appel(t, () => api.listerMesCollaborations());

      await t.tap(find.text('Demander').first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Disponible le soir.');
      await t.tap(find.text('Envoyer la demande'));
      await t.pumpAndSettle();
      expect(find.text('Demande envoyée au restaurant.'), findsOneWidget);
      expect(find.text('Demande envoyée'), findsOneWidget);
      final apres = await appel(t, () => api.listerMesCollaborations());
      expect(apres, hasLength(avant.length + 1));
      expect(apres.where((c) => c.statut == StatutCollaboration.demandee).last.message, 'Disponible le soir.');
      await fermer(t);
    });
  });

  group('admin', () {
    testWidgets('tableau de bord, puis valide un restaurant en attente', (t) async {
      await lancer(t, 'Administrateur');
      expect(find.text('Tableau de bord'), findsOneWidget);
      expect(find.text('Commissions'), findsOneWidget);
      expect(find.text('2 restaurants à valider'), findsOneWidget);

      await onglet(t, 'Restaurants');
      expect(find.text('Le Bon Coin de Ngui'), findsOneWidget);
      await t.tap(find.text('Valider').first);
      await t.pumpAndSettle();
      expect(find.text('Le Bon Coin de Ngui'), findsNothing);
      expect(
        (await appel(t, () => api.listerRestaurantsAdmin(statut: StatutRestaurant.valide))).map((r) => r.nom),
        contains('Le Bon Coin de Ngui'),
      );
      await fermer(t);
    });

    testWidgets('valide un livreur, masque un avis, publie une annonce', (t) async {
      await lancer(t, 'Administrateur');
      await onglet(t, 'Comptes');
      await t.tap(find.text('Livreurs'));
      await t.pumpAndSettle();
      expect(find.text('Sandrine N.'), findsOneWidget);
      await t.tap(find.text('Valider').first);
      await t.pumpAndSettle();
      expect(find.text('Sandrine N.'), findsNothing);

      await t.tap(find.text('Avis'));
      await t.pumpAndSettle();
      await t.tap(find.text('Notes'));
      await t.pumpAndSettle();
      final carte = find.widgetWithText(CarteModeration, 'Poisson trop salé, livreur injoignable !!!');
      await t.tap(find.descendant(of: carte, matching: find.text('Supprimer')));
      await t.pumpAndSettle();
      await t.tap(find.text('Propos injurieux'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirmer'));
      await t.pumpAndSettle();
      expect(find.descendant(of: carte, matching: find.text('Supprimé')), findsOneWidget);

      await onglet(t, 'Rapports');
      await voir(t, find.widgetWithText(TextField, 'Titre (français)'));
      await t.enterText(find.widgetWithText(TextField, 'Titre (français)'), 'Fête de la Menoua');
      await voir(t, find.widgetWithText(TextField, 'Titre (anglais)'));
      await t.enterText(find.widgetWithText(TextField, 'Titre (anglais)'), 'Menoua festival');
      await voir(t, find.widgetWithText(TextField, 'Texte (français)'));
      await t.enterText(find.widgetWithText(TextField, 'Texte (français)'), 'Livraison offerte samedi.');
      await voir(t, find.widgetWithText(TextField, 'Texte (anglais)'));
      await t.enterText(find.widgetWithText(TextField, 'Texte (anglais)'), 'Free delivery on Saturday.');
      await voir(t, find.text("Publier l'annonce"));
      await t.tap(find.text("Publier l'annonce"));
      await t.pumpAndSettle();
      expect(find.text('Annonce publiée.'), findsOneWidget);
      await fermer(t);
    });
  });

  group('admin : comptes et commandes', () {
    testWidgets('cherche un client et suspend son compte avec un motif', (t) async {
      await lancer(t, 'Administrateur');
      await onglet(t, 'Comptes');
      expect(find.text('Utilisateurs'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^\d+ comptes$')), findsOneWidget);

      await t.enterText(find.widgetWithText(TextField, 'Rechercher un compte'), 'brice k');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('Brice K.'), findsOneWidget);
      expect(find.text('1 compte'), findsOneWidget);

      await t.tap(find.text('Suspendre'));
      await t.pumpAndSettle();
      await t.tap(find.text('Commandes non payées'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirmer'));
      await t.pumpAndSettle();
      expect(find.text('Suspendu'), findsOneWidget);
      final p = await appel(t, () => api.listerUtilisateursAdmin(q: 'Brice K'));
      expect(p.elements.single.statut, StatutCompte.suspendu);

      await t.tap(find.text('Réactiver'));
      await t.pumpAndSettle();
      expect(find.text('Suspendu'), findsNothing);
      await fermer(t);
    });

    testWidgets('crée, modifie puis supprime un compte', (t) async {
      await lancer(t, 'Administrateur');
      await onglet(t, 'Comptes');
      Future<void> saisir(String champ, String valeur) => t.enterText(find.widgetWithText(TextField, champ), valeur);
      Finder bouton(String nom) =>
          find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, nom));

      await t.tap(find.text('Créer un compte'));
      await t.pumpAndSettle();
      await saisir('Nom complet', 'Zoé Essai');
      await t.tap(bouton('Créer un compte'));
      await t.pumpAndSettle();
      expect(find.textContaining('Indiquez un téléphone ou un e-mail'), findsOneWidget);
      await saisir('Téléphone', '650 98 87 76');
      await t.tap(bouton('Créer un compte'));
      await t.pumpAndSettle();
      expect(find.text('Compte de Zoé Essai créé.'), findsOneWidget);

      await t.enterText(find.widgetWithText(TextField, 'Rechercher un compte'), 'zoé');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Modifier le compte'));
      await t.pumpAndSettle();
      await saisir('E-mail', 'zoe@exemple.cm');
      await t.tap(bouton('Enregistrer'));
      await t.pumpAndSettle();
      expect(find.text('zoe@exemple.cm'), findsOneWidget);

      await t.tap(find.byTooltip('Supprimer le compte'));
      await t.pumpAndSettle();
      expect(find.text('Supprimer le compte de Zoé Essai ?'), findsOneWidget);
      await t.tap(bouton('Supprimer définitivement'));
      await t.pumpAndSettle();
      final p = await appel(t, () => api.listerUtilisateursAdmin(q: 'zoé'));
      expect(p.total, 0);
      await fermer(t);
    });

    testWidgets('ouvre toutes les commandes depuis le tableau, filtre et lit le détail', (t) async {
      await lancer(t, 'Administrateur');
      await t.ensureVisible(find.text('Voir tout'));
      await t.pumpAndSettle();
      await t.tap(find.text('Voir tout'));
      await t.pumpAndSettle();
      expect(find.text('Toutes les commandes'), findsOneWidget);
      expect(find.textContaining('DR-'), findsWidgets);

      await t.tap(find.text('Refusées ou annulées'));
      await t.pumpAndSettle();
      final echouees = await appel(
        t,
        () => api.listerCommandesAdmin(statuts: [StatutCommande.refusee, StatutCommande.annulee]),
      );
      if (echouees.total == 0) {
        expect(find.text('Aucune commande sur cette période'), findsOneWidget);
      }

      await t.tap(find.text('Toutes'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('DR-').first);
      await t.pumpAndSettle();
      expect(find.text('Sous-total'), findsOneWidget);
      expect(find.text('Historique'), findsOneWidget);
      await fermer(t);
    });

    test('liste admin : filtres, pagination et suspension sans motif refusée', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.admin);
      final tous = await api.listerUtilisateursAdmin(taillePage: 5);
      expect(tous.elements, hasLength(5));
      expect(tous.total, greaterThan(5));
      expect(tous.aSuite, isTrue);
      final livreurs = await api.listerUtilisateursAdmin(role: Role.livreur, taillePage: 100);
      expect(livreurs.elements.every((u) => u.utilisateur.roles.contains(Role.livreur)), isTrue);
      final suspendus = await api.listerUtilisateursAdmin(statut: StatutCompte.suspendu);
      expect(suspendus.elements, isNotEmpty);
      await expectLater(
        api.changerStatutUtilisateur(tous.elements.first.id, StatutCompte.suspendu),
        throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'MOTIF_REQUIS')),
      );
      await expectLater(
        api.changerStatutUtilisateur('inconnu', StatutCompte.actif),
        throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'UTILISATEUR_INTROUVABLE')),
      );
      // La session de l'admin reste ouverte après la création des comptes de démo.
      expect((await api.lireProfil()).roles, [Role.client, Role.admin]);

      final auj = DateTime.now().toIso8601String().substring(0, 10);
      final cmd = await api.listerCommandesAdmin(du: auj, au: auj, taillePage: 100);
      expect(cmd.elements.every((c) => ApiSimulee.jourDe(c.creeLe) == auj), isTrue);
      final dates = cmd.elements.map((c) => c.creeLe).toList();
      expect(dates, [...dates]..sort((a, b) => b.compareTo(a)));
    });
  });

  group('livreur : toutes ses courses', () {
    testWidgets('voit la course proposée et les courses livrées, filtre par statut', (t) async {
      await lancer(t, 'Livreur');
      await t.tap(find.text('Toutes mes courses'));
      await t.pumpAndSettle();
      expect(find.text('Toutes mes courses'), findsOneWidget);
      expect(find.text('Proposée'), findsWidgets);
      expect(find.text('Livrée'), findsWidgets);

      await t.tap(find.text('Livrées'));
      await t.pumpAndSettle();
      expect(find.text('Proposée'), findsNothing);
      expect(find.text('Livrée'), findsWidgets);
      await fermer(t);
    });
  });

  group('données simulées des pros', () {
    test('les statistiques suivent la période et refusent une période inversée', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.admin);
      final auj = DateTime.now().toIso8601String().substring(0, 10);
      final il7 = DateTime.now().subtract(const Duration(days: 6)).toIso8601String().substring(0, 10);
      final jour = await api.lireStatistiquesGlobales(du: auj, au: auj);
      final semaine = await api.lireStatistiquesGlobales(du: il7, au: auj);
      expect(semaine.commandes, greaterThan(jour.commandes));
      expect(semaine.parJour, hasLength(7));
      expect(semaine.commissions, inInclusiveRange(1, semaine.chiffreAffaires * 75 ~/ 1000));
      expect(semaine.net, semaine.chiffreAffaires - semaine.commissions);
      await expectLater(
        api.lireStatistiquesGlobales(du: auj, au: il7),
        throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'PERIODE_INVALIDE')),
      );
    });

    test('refuser une commande payée rembourse le client et garde la commission', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.admin);
      final auj = DateTime.now().toIso8601String().substring(0, 10);
      final payee = (await api.listerCommandesAdmin(taillePage: 100)).elements.firstWhere(
        (c) =>
            !c.statut.estFinal &&
            c.modePaiement == ModePaiement.mobileMoney &&
            c.statutPaiement == StatutPaiementCommande.reussi &&
            c.creeLe.toLocal().toIso8601String().startsWith(auj),
      );
      final avant = await api.lireStatistiquesGlobales(du: auj, au: auj);
      final c = await api.changerStatutCommande(payee.id, StatutCommande.refusee, motif: 'Rupture');
      expect(c.statutPaiement, StatutPaiementCommande.rembourse);
      final apres = await api.lireStatistiquesGlobales(du: auj, au: auj);
      expect(apres.remboursements - avant.remboursements, payee.total);
      expect(apres.commissions, avant.commissions);
      expect(apres.chiffreAffaires, avant.chiffreAffaires - payee.total);
    });

    test('un refus ou une suspension sans motif est rejeté', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.admin);
      await expectLater(
        api.deciderRestaurant('a1b2c3d4-0000-4000-8000-000000000005', StatutRestaurant.refuse),
        throwsA(isA<ErreurApi>().having((e) => e.code, 'code', 'MOTIF_REQUIS')),
      );
      final r = await api.deciderRestaurant(
        'a1b2c3d4-0000-4000-8000-000000000005',
        StatutRestaurant.refuse,
        motif: 'Adresse introuvable',
      );
      expect(r.statut, StatutRestaurant.refuse);
    });

    test('créer, modifier puis supprimer un plat', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.restaurateur);
      const id = ApiSimulee.restaurantDemo;
      final p = await api.creerPlat(id, {'nom': 'Koki', 'prix': 700, 'categorie': 'entree'});
      expect(p.disponible, isTrue);
      final m = await api.modifierPlat(id, p.id, {'prix': 800});
      expect((m.nom, m.prix), ('Koki', 800));
      await api.supprimerPlat(id, p.id);
      expect((await api.lireRestaurant(id)).carte.any((x) => x.id == p.id), isFalse);
      await expectLater(api.creerPlat(id, {'nom': '', 'prix': 100}), throwsA(isA<ErreurApi>()));
    });

    test('une course refusée par le livreur redevient à attribuer', () async {
      final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.livreur);
      final k = (await api.listerMesCourses(enCours: true)).single;
      expect(k.statut, StatutCourse.proposee);
      final n = await api.changerStatutCourse(k.id, StatutCourse.aAttribuer);
      expect(n.livreurId, isNull);
      expect(await api.listerMesCourses(enCours: true), isEmpty);
    });
  });

  testWidgets('admin : changer son mot de passe depuis le profil', (t) async {
    await lancer(t, 'Administrateur');
    final routeur = ProviderScope.containerOf(t.element(find.byType(AppDschang))).read(routeurProvider);
    routeur.go('/admin/profil');
    await t.pumpAndSettle();
    await t.tap(find.text('Changer mon mot de passe'));
    await t.pumpAndSettle();

    final champs = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    Future<void> saisir(String actuel, String nouveau, String confirmation) async {
      for (final (i, v) in [actuel, nouveau, confirmation].indexed) {
        await t.enterText(champs.at(i), v);
      }
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
    }

    await saisir('ancien-mot', 'court', 'court');
    expect(find.textContaining('au moins 12 caractères'), findsOneWidget);
    await saisir('ancien-mot', 'un-nouveau-mot-long', 'un-autre-mot-long');
    expect(find.textContaining('sont différents'), findsOneWidget);
    await saisir('non', 'un-nouveau-mot-long', 'un-nouveau-mot-long');
    expect(find.textContaining('actuel est incorrect'), findsOneWidget);
    if (Platform.environment['CAPTURE'] != null) {
      await expectLater(find.byType(AppDschang), matchesGoldenFile('/tmp/mdp.png'));
    }
    await saisir('ancien-mot', 'un-nouveau-mot-long', 'un-nouveau-mot-long');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Mot de passe changé'), findsOneWidget);
    expect(routeur.state.uri.path, '/admin/profil', reason: 'reste connecté, sur la même page');
    await fermer(t);
  });
}
