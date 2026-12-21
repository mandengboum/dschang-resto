import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/client/coquille_client.dart';
import 'package:dschang_saveurs/etat/fichiers.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/adaptatif.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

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
        preferencesProvider.overrideWithValue(PreferencesMemoire()),
        enregistreurFichiersProvider.overrideWithValue(EnregistreurMemoire()),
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
    await saisir(t, 'Mot de passe', 'motdepasse-1');
    if (telephone != null) {
      await saisir(t, 'Téléphone', telephone);
    }
  }

  Utilisateur? moi() => conteneur.read(sessionProvider).utilisateur;

  testWidgets('créer un compte client mène à l’accueil client', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    // Champs vides : les erreurs s'affichent sous les champs, rien n'est envoyé.
    await toucher(t, find.text('Créer mon compte'));
    expect(find.text('Le mot de passe doit faire au moins 8 caractères.'), findsOneWidget);
    expect(moi(), isNull);

    await remplirCompte(t);
    await toucher(t, find.text('Créer mon compte'));
    expect(moi()?.roles, [Role.client]);
    expect(find.byType(BarreOngletsClient), findsOneWidget);
    await fermer(t);
  });

  testWidgets('créer un compte livreur : profil en attente, espace livreur avec bandeau', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    await toucher(t, find.text('Livreur'));
    await remplirCompte(t);
    await toucher(t, find.text('Créer mon compte'));
    expect(find.text('Le téléphone est requis pour les livreurs.'), findsOneWidget);

    await saisir(t, 'Téléphone', '6 90 11 22 33');
    await toucher(t, find.text('Vélo'));
    await toucher(t, find.text('Créer mon compte'));
    expect(moi()?.roles, containsAll([Role.client, Role.livreur]));
    expect(find.textContaining('en attente de validation'), findsOneWidget);
    final profil = await t.runAsync(() => api.lireMonProfilLivreur());
    expect(profil!.statut, StatutLivreur.enAttente);
    expect(profil.telephone, '+237690112233');
    expect(profil.moyen, 'velo');
    await fermer(t);
  });

  testWidgets('créer un compte restaurateur puis inscrire son restaurant', (t) async {
    await lancer(t);
    await ouvrirInscription(t);
    await toucher(t, find.text('Restaurateur'));
    await remplirCompte(t);
    await toucher(t, find.text('Créer mon compte'));
    expect(moi()?.roles, [Role.client, Role.restaurateur]);
    expect(find.text('Inscrire mon restaurant'), findsOneWidget);

    await saisir(t, 'Nom du restaurant', 'Chez Awa');
    await saisir(t, 'Adresse', 'Marché A');
    await toucher(t, find.text('Quartier'));
    await t.tap(find.text('Foréké').last);
    await t.pumpAndSettle();
    await toucher(t, find.text('Grillades'));
    await saisir(t, 'Téléphone', '677001122');
    await toucher(t, find.text('Envoyer pour validation'));

    expect(find.textContaining('Chez Awa est en attente de validation'), findsOneWidget);
    final mes = await t.runAsync(() => api.listerMesRestaurants());
    expect(mes!.single.nom, 'Chez Awa');
    expect(mes.single.statut, StatutRestaurant.enAttente);
    expect(mes.single.horaires, hasLength(7));
    await fermer(t);
  });

  testWidgets('connexion par SMS (démo : code 123456)', (t) async {
    await lancer(t);
    await toucher(t, find.text('Par SMS'));
    await saisir(t, 'Téléphone', '690123441');
    await toucher(t, find.text('Recevoir le code par SMS'));
    expect(find.text('Mode démo : le code est 123456.'), findsOneWidget);
    await saisir(t, 'Code reçu par SMS (6 chiffres)', '000000');
    await toucher(t, find.text('Se connecter'));
    expect(find.text('Code incorrect ou expiré.'), findsOneWidget);
    await saisir(t, 'Code reçu par SMS (6 chiffres)', '123456');
    await toucher(t, find.text('Se connecter'));
    expect(moi(), isNotNull);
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
