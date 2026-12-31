import 'dart:convert';
import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/client/coquille_client.dart';
import 'package:dschang_saveurs/ecrans/restaurateur/etat_restaurateur.dart';
import 'package:dschang_saveurs/etat/fichiers.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/localisation.dart' show centreDschang;
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/adaptatif.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/photos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'tuiles_vides.dart';

/// Image PNG de 1 × 1 pixel, renvoyée par le faux sélecteur de photos.
final pngTest = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

class SelecteurPhotoFactice implements SelecteurPhoto {
  @override
  Future<PhotoChoisie?> choisir({bool camera = false}) async => PhotoChoisie(pngTest, 'image/png');

  @override
  Future<List<PhotoChoisie>> choisirPlusieurs({required int max}) async => [PhotoChoisie(pngTest, 'image/png')];
}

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
  late ProviderContainer conteneur;

  Future<void> lancer(WidgetTester t, {Size taille = const Size(390, 844)}) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
    conteneur = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
        preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
        enregistreurFichiersProvider.overrideWithValue(EnregistreurMemoire()),
        selecteurPhotoProvider.overrideWithValue(SelecteurPhotoFactice()),
        fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
      ],
    );
    addTearDown(conteneur.dispose);
    await t.pumpWidget(UncontrolledProviderScope(container: conteneur, child: const AppDschang()));
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  Future<void> saisir(WidgetTester t, String champ, String valeur) async {
    final f = find.widgetWithText(TextField, champ);
    await t.ensureVisible(f);
    await t.enterText(f, valeur);
  }

  Future<void> toucher(WidgetTester t, Finder f) async {
    // Le champ qui a le focus ramènerait la page vers lui pendant le défilement.
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> ouvrirInscription(WidgetTester t) async {
    await toucher(t, find.text('Créer un compte'));
    expect(find.text('Choisissez le type de compte.'), findsOneWidget);
  }

  Future<void> remplirCompte(WidgetTester t, {String? telephone}) async {
    await saisir(t, 'Nom complet', 'Awa Tchoumi');
    await saisir(t, 'E-mail', 'awa@exemple.cm');
    if (telephone != null) {
      await saisir(t, 'Téléphone', telephone);
    }
  }

  /// Coche les deux accords : conditions, puis âge.
  Future<void> cocherAccords(WidgetTester t) async {
    for (final c in ["J'accepte les conditions", "J'ai 18 ans"]) {
      await toucher(t, find.textContaining(c));
    }
  }

  /// Demande le code (démo : 123456), le saisit et crée le compte.
  Future<void> validerParCode(WidgetTester t) async {
    await cocherAccords(t);
    await toucher(t, find.text('Recevoir mon code'));
    expect(find.text('Le code a été rempli pour vous. Touchez le bouton pour continuer.'), findsOneWidget);
    await saisir(t, 'Code reçu par e-mail', '123456');
    await toucher(t, find.text('Créer mon compte'));
  }

  /// Touche la case photo [libelle], puis « Choisir dans la galerie » (faux sélecteur).
  Future<void> ajouterPhoto(WidgetTester t, String libelle) async {
    final c = find.ancestor(of: find.text(libelle), matching: find.byType(CasePhoto));
    await toucher(t, find.descendant(of: c, matching: find.byType(InkWell)).first);
    await toucher(t, find.text('Choisir dans la galerie'));
  }

  /// Champs obligatoires du dossier livreur : CNI et au moins un quartier.
  Future<void> remplirDossierLivreur(WidgetTester t) async {
    await saisir(t, "N° de carte d'identité (CNI)", '123456789');
    await toucher(t, find.widgetWithText(FilterChip, 'Foréké'));
  }

  Utilisateur? moi() => conteneur.read(sessionProvider).utilisateur;

  testWidgets('créer un compte client avec un code reçu par e-mail', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    // Champs vides : les erreurs s'affichent sous les champs, aucun code n'est envoyé.
    await toucher(t, find.text('Recevoir mon code'));
    expect(find.text('Complétez les champs obligatoires avant de continuer.'), findsOneWidget);
    expect(find.text('Le code a été rempli pour vous. Touchez le bouton pour continuer.'), findsNothing);

    await remplirCompte(t);
    await saisir(t, 'Adresse ou repère (facultatif)', 'Derrière la poste');
    // Sans les deux accords, aucun code ne part.
    await toucher(t, find.text('Recevoir mon code'));
    expect(find.text('Cochez les deux cases pour créer votre compte.'), findsOneWidget);
    expect(find.text('Code reçu par e-mail'), findsNothing);
    await cocherAccords(t);
    await toucher(t, find.text('Recevoir mon code'));
    await saisir(t, 'Code reçu par e-mail', '000000');
    await toucher(t, find.text('Créer mon compte'));
    expect(find.text('Code incorrect ou expiré.'), findsOneWidget);
    expect(moi(), isNull);

    await saisir(t, 'Code reçu par e-mail', '123456');
    await toucher(t, find.text('Créer mon compte'));
    expect(moi()?.roles, [Role.client]);
    expect(moi()?.email, 'awa@exemple.cm');
    expect(moi()?.adresse, 'Derrière la poste');
    expect(moi()?.conditionsVersion, versionConditions);
    expect(find.byType(BarreOngletsClient), findsOneWidget);
    await fermer(t);
  });

  testWidgets('créer un compte livreur : dossier complet, profil en attente, espace livreur avec bandeau', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    await toucher(t, find.text('Livreur'));
    await remplirCompte(t);
    await toucher(t, find.text('Recevoir mon code'));
    expect(find.text('Complétez les champs obligatoires avant de continuer.'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(TextField, 'Téléphone'));
    await t.pumpAndSettle();
    expect(find.text('Le téléphone est requis pour les livreurs.'), findsOneWidget);
    expect(find.text("Indiquez le numéro de votre carte d'identité."), findsOneWidget);
    expect(find.text('Choisissez au moins un quartier.'), findsOneWidget);

    await saisir(t, 'Téléphone', '6 90 11 22 33');
    await remplirDossierLivreur(t);
    await toucher(t, find.widgetWithText(FilterChip, 'Autre'));
    await saisir(t, 'Nom du quartier', 'Nkong');
    await toucher(t, find.text('Vélo'));
    await ajouterPhoto(t, 'Photo de vous');
    await ajouterPhoto(t, 'Photo de la CNI');
    await toucher(t, find.text('Orange Money'));
    await saisir(t, "Nom d'un proche à prévenir", 'Paul Tchoumi');
    await validerParCode(t);

    expect(moi()?.roles, containsAll([Role.client, Role.livreur]));
    expect(find.textContaining('en attente de validation'), findsOneWidget);
    final profil = await t.runAsync(() => api.lireMonProfilLivreur());
    expect(profil!.statut, StatutLivreur.enAttente);
    expect(profil.telephone, '+237690112233');
    expect(profil.moyen, 'velo');
    expect(profil.zones, ['foreke', 'Nkong']);
    expect(profil.photoUrl, startsWith('data:image/png'));
    expect(profil.pieceIdentiteUrl, startsWith('data:image/png'));
    expect(profil.dossier.numeroCni, '123456789');
    expect(profil.dossier.mobileMoney?.operateur, OperateurMobileMoney.orange);
    expect(profil.dossier.mobileMoney?.numero, '+237690112233');
    expect(profil.dossier.contactUrgenceNom, 'Paul Tchoumi');
    // Un vélo n'a ni permis ni immatriculation.
    expect(profil.dossier.numeroPermis, isNull);
    await fermer(t);
  });

  testWidgets('créer un compte restaurateur puis inscrire son restaurant avec photos et papiers', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    await toucher(t, find.text('Restaurateur'));
    await remplirCompte(t);
    await validerParCode(t);
    expect(moi()?.roles, [Role.client, Role.restaurateur]);
    expect(find.text('Inscrire mon restaurant'), findsOneWidget);

    await saisir(t, 'Nom du restaurant', 'Chez Awa');
    await saisir(t, 'Adresse', 'Marché A');
    await toucher(t, find.text('Quartier'));
    await t.tap(find.text('Autre').last);
    await t.pumpAndSettle();
    await toucher(t, find.text('Envoyer pour validation'));
    expect(find.text('Écrivez le nom du quartier (2 à 40 caractères).'), findsOneWidget);
    await saisir(t, 'Nom du quartier', 'nkong  bas');
    await toucher(t, find.text('Grillades'));
    await saisir(t, 'Téléphone', '677001122');
    await ajouterPhoto(t, 'Logo');
    await ajouterPhoto(t, 'Ajouter une photo');
    await saisir(t, 'WhatsApp (facultatif)', '699887766');
    await saisir(t, 'E-mail du restaurant (facultatif)', 'pas-un-email');
    // Sans repère sur la carte ni jours d'ouverture, rien n'est envoyé.
    await toucher(t, find.text('Envoyer pour validation'));
    expect(find.text("Il manque encore : Position sur la carte, Jours et horaires d'ouverture."), findsOneWidget);

    await toucher(t, find.text('Placer'));
    // La carte n'a pas bougé : le centre-ville n'est pas accepté comme position du restaurant.
    await t.tap(find.text('Confirmer cette position'));
    await t.pumpAndSettle();
    expect(find.text('Placer le repère'), findsOneWidget);
    await t.drag(find.byType(CarteOsm), const Offset(-80, 60));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmer cette position'));
    await t.pumpAndSettle();
    expect(find.text('Position enregistrée'), findsOneWidget);

    // Ouvert du lundi au samedi, avec une pause le lundi que reprennent les jours suivants.
    await toucher(t, find.text('Lundi'));
    await toucher(t, find.byTooltip('Ajouter une pause'));
    for (final jour in ['Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi']) {
      await toucher(t, find.text(jour));
    }
    final samedi = find.byKey(const ValueKey('jour-6'));
    await toucher(t, find.descendant(of: samedi, matching: find.byTooltip('Retirer la pause')));
    await toucher(t, find.descendant(of: samedi, matching: find.text('22:00')));
    await t.tap(find.text('23:30').last);
    await t.pumpAndSettle();

    await toucher(t, find.text('Envoyer pour validation'));
    expect(find.text("Vérifiez le format du WhatsApp, de l'e-mail ou du numéro Mobile Money."), findsOneWidget);

    await saisir(t, 'E-mail du restaurant (facultatif)', 'contact@chezawa.cm');
    await saisir(t, 'Nom du responsable', 'Awa Tchoumi');
    await saisir(t, 'N° de CNI (facultatif)', 'NA');
    await saisir(t, "NIU, numéro d'identifiant unique (facultatif)", 'NA');
    await saisir(t, 'Numéro Mobile Money', '677001122');
    await toucher(t, find.text('Envoyer pour validation'));

    expect(find.textContaining('Chez Awa est en attente de validation'), findsOneWidget);
    final mes = await t.runAsync(() => api.listerMesRestaurants());
    final r = mes!.single;
    expect(r.nom, 'Chez Awa');
    expect(r.quartier, 'Nkong bas');
    expect(r.statut, StatutRestaurant.enAttente);
    expect(r.position, isNotNull);
    expect(r.position, isNot(centreDschang));
    String plages(int j) => r.horaires.where((h) => h.jour == j).map((h) => '${h.ouverture}-${h.fermeture}').join(' ');
    for (var j = 1; j <= 5; j++) {
      expect(plages(j), '08:00-15:00 18:00-22:00');
    }
    expect(plages(6), '08:00-23:30');
    expect(plages(7), isEmpty);
    expect(r.logoUrl, startsWith('data:image/png'));
    expect(r.photos, hasLength(1));
    expect(r.whatsapp, '+237699887766');
    expect(r.email, 'contact@chezawa.cm');
    expect(r.responsable.nom, 'Awa Tchoumi');
    expect(r.niu, 'NA');
    expect(r.responsable.numeroCni, 'NA');
    expect(r.encaissement?.numero, '+237677001122');
    await fermer(t);
  });

  testWidgets('un restaurant déjà inscrit sans position ni horaires est invité à compléter sa fiche', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    await toucher(t, find.text('Restaurateur'));
    await remplirCompte(t);
    await validerParCode(t);
    await t.runAsync(
      () => api.inscrireRestaurant({
        'nom': 'Chez Ancien',
        'adresse': 'Marché A',
        'quartier': 'foreke',
        'telephone': '+237677001122',
        'cuisines': ['grillades'],
        'services': <String, Object?>{'livraison': true, 'emporter': true, 'reservation': false},
      }),
    );
    conteneur.invalidate(mesRestaurantsProvider);
    await t.pumpAndSettle();
    final bandeau = find.textContaining('La fiche de Chez Ancien est incomplète');
    expect(bandeau, findsOneWidget);

    await toucher(t, bandeau);
    await toucher(t, find.text('Enregistrer'));
    expect(find.text("Il manque encore : Position sur la carte, Jours et horaires d'ouverture."), findsOneWidget);
    await toucher(t, find.text('Placer'));
    await t.drag(find.byType(CarteOsm), const Offset(-80, 60));
    await t.pumpAndSettle();
    await t.tap(find.text('Confirmer cette position'));
    await t.pumpAndSettle();
    await toucher(t, find.text('Vendredi'));
    await toucher(t, find.text('Tous les jours comme vendredi'));
    await toucher(t, find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(bandeau, findsNothing);
    final r = (await t.runAsync(() => api.listerMesRestaurants()))!.single;
    expect(r.position, isNotNull);
    expect(r.horaires.map((h) => h.jour), [1, 2, 3, 4, 5, 6, 7]);
    await fermer(t);
  });

  testWidgets('connexion par code e-mail : un nouvel e-mail crée un compte client', (t) async {
    await lancer(t);
    await saisir(t, 'E-mail', 'nouveau@exemple.cm');
    await toucher(t, find.text('Recevoir mon code'));
    expect(find.text('Le code a été rempli pour vous. Touchez le bouton pour continuer.'), findsOneWidget);
    await saisir(t, 'Code reçu par e-mail', '123456');
    await toucher(t, find.text('Se connecter'));
    // Compte inconnu : le nom est demandé avant de le créer.
    expect(find.textContaining('Pas encore de compte avec cet e-mail'), findsOneWidget);
    await saisir(t, 'Nom complet', 'Nouveau Client');
    await toucher(t, find.text('Créer mon compte'));
    expect(moi(), isNull);
    await cocherAccords(t);
    await toucher(t, find.text('Accepter et continuer'));
    expect(moi()?.nom, 'Nouveau Client');
    expect(moi()?.roles, [Role.client]);
    await fermer(t);
  });

  testWidgets('admin@gmail.com : pas de code par e-mail, mot de passe obligatoire', (t) async {
    await lancer(t);
    await saisir(t, 'E-mail', 'admin@gmail.com');
    await toucher(t, find.text('Recevoir mon code'));
    await saisir(t, 'Code reçu par e-mail', '123456');
    await toucher(t, find.text('Se connecter'));
    expect(find.text('Ce compte se connecte uniquement avec son mot de passe.'), findsOneWidget);
    expect(moi(), isNull);
    await fermer(t);
  });

  testWidgets('connexion Google en mode démo', (t) async {
    await lancer(t);
    await toucher(t, find.text('Continuer avec Google'));
    // Fermer la feuille sans accepter : aucun compte.
    await toucher(t, find.text('Annuler'));
    expect(moi(), isNull);
    await toucher(t, find.text('Continuer avec Google'));
    await cocherAccords(t);
    await toucher(t, find.text('Accepter et continuer'));
    expect(moi(), isNotNull);
    expect(moi()?.roles, contains(Role.client));
    await fermer(t);
  });

  testWidgets('connexion par SMS (démo : code 123456)', (t) async {
    await lancer(t);
    await toucher(t, find.text('Par SMS'));
    await saisir(t, 'Téléphone', '690123441');
    await toucher(t, find.text('Recevoir le code par SMS'));
    expect(find.text('Le code a été rempli pour vous. Touchez le bouton pour continuer.'), findsOneWidget);
    await saisir(t, 'Code reçu par SMS (6 chiffres)', '000000');
    await toucher(t, find.text('Se connecter'));
    expect(find.text('Code incorrect ou expiré.'), findsOneWidget);
    await saisir(t, 'Code reçu par SMS (6 chiffres)', '123456');
    await toucher(t, find.text('Se connecter'));
    expect(moi(), isNotNull);
    await fermer(t);
  });

  testWidgets('un compte sans accord est arrêté sur la page des conditions', (t) async {
    await lancer(t);
    await toucher(t, find.text('Client'));
    final session = conteneur.read(sessionProvider.notifier);
    final u = moi()!;
    await session.majUtilisateur(Utilisateur(id: u.id, nom: u.nom, roles: u.roles, langue: u.langue));
    await t.pumpAndSettle();
    expect(find.text("Nos conditions d'utilisation"), findsOneWidget);
    expect(find.byType(BarreOngletsClient), findsNothing);
    // Le bouton reste inactif tant que les deux cases ne sont pas cochées.
    await toucher(t, find.text('Accepter et continuer'));
    expect(moi()?.conditionsVersion, isNull);
    await cocherAccords(t);
    await toucher(t, find.text('Accepter et continuer'));
    expect(moi()?.conditionsVersion, versionConditions);
    expect(find.byType(BarreOngletsClient), findsOneWidget);
    await fermer(t);
  });

  testWidgets('supprimer son compte depuis le profil, après confirmation', (t) async {
    await lancer(t);
    await toucher(t, find.text('Client'));
    await toucher(t, find.text('Profil').last);
    await toucher(t, find.text('Supprimer mon compte'));
    expect(find.text('Ce qui est effacé'), findsOneWidget);
    await toucher(t, find.text('Supprimer définitivement'));
    await toucher(t, find.text('Annuler'));
    expect(moi(), isNotNull);
    await toucher(t, find.text('Supprimer définitivement'));
    await t.tap(find.text('Supprimer définitivement').last);
    await t.pumpAndSettle();
    expect(moi(), isNull);
    expect(find.text('Votre compte est supprimé.'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('un administrateur ne peut pas supprimer son compte', (t) async {
    await lancer(t);
    await toucher(t, find.text('Administrateur'));
    await toucher(t, find.text('Profil').last);
    await toucher(t, find.text('Supprimer mon compte'));
    expect(find.textContaining('Un compte administrateur ne se supprime pas ici'), findsOneWidget);
    expect(find.text('Supprimer définitivement'), findsNothing);
    await fermer(t);
  });

  testWidgets('un client devient livreur depuis son profil puis change d’espace', (t) async {
    await lancer(t);
    await toucher(t, find.text('Client'));
    await toucher(t, find.text('Profil').last);
    await toucher(t, find.text('Devenir livreur'));
    expect(find.text('Envoyer ma demande'), findsOneWidget);
    await saisir(t, 'Téléphone', '690000001');
    await toucher(t, find.text('Envoyer ma demande'));
    // Sans CNI ni quartier, la demande n'est pas envoyée.
    expect(moi()?.roles, [Role.client]);
    await remplirDossierLivreur(t);
    await toucher(t, find.text('Envoyer ma demande'));
    expect(moi()?.roles, containsAll([Role.client, Role.livreur]));
    expect(find.textContaining('en attente de validation'), findsOneWidget);

    // Le profil livreur propose de revenir à l'espace client.
    await toucher(t, find.text('Profil').last);
    await toucher(t, find.text('Aller à l\'espace Client'));
    expect(find.byType(BarreOngletsClient), findsOneWidget);
    await fermer(t);
  });

  testWidgets('l’admin change les rôles d’un compte, sans pouvoir retirer le sien', (t) async {
    await lancer(t);
    await toucher(t, find.text('Administrateur'));
    await toucher(t, find.text('Comptes').last);
    await t.enterText(find.widgetWithText(TextField, 'Rechercher un compte'), 'brice k');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    await toucher(t, find.text('Rôles'));
    expect(find.text('Rôles de Brice K.'), findsOneWidget);
    await t.tap(find.widgetWithText(CheckboxListTile, 'Livreur'));
    await t.pumpAndSettle();
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(find.text('Rôles mis à jour.'), findsOneWidget);
    final p = await t.runAsync(() => api.listerUtilisateursAdmin(q: 'Brice K'));
    expect(p!.elements.single.utilisateur.roles, [Role.client, Role.livreur]);
    await fermer(t);
  });

  testWidgets('grand écran : barre de navigation en haut, pas de barre d’onglets en bas', (t) async {
    await lancer(t, taille: const Size(1280, 800));
    // Connexion en deux colonnes : la présentation à gauche.
    expect(find.text('Les saveurs de Dschang, à portée de main.'), findsOneWidget);
    await toucher(t, find.text('Client'));
    expect(find.byType(BarreSiteWeb), findsOneWidget);
    expect(find.byType(BarreOngletsClient), findsNothing);
    await t.tap(find.descendant(of: find.byType(BarreSiteWeb), matching: find.text('Recherche')));
    await t.pumpAndSettle();
    expect(find.byType(GrilleAdaptative), findsOneWidget);
    await fermer(t);
  });
}
