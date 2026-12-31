import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/admin/moderation.dart';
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

const mama = ApiSimulee.restaurantDemo;
const ndole = 'b0000000-0000-4000-8000-000000000101';

/// Commande de ndolé livrée au client connecté.
Future<Commande> commandeLivree(ApiSimulee api) async {
  final c = await api.passerCommande(
    const CommandeSaisie(
      restaurantId: mama,
      mode: ModeCommande.livraison,
      modePaiement: ModePaiement.especes,
      lignes: [LigneSaisie(platId: ndole, quantite: 1)],
      livraison: AdresseLivraison(quartier: 'foreke', adresse: 'Pharmacie', telephone: '+237690000001'),
    ),
    cleIdempotence: 'avis-1',
  );
  for (final s in const [
    StatutCommande.acceptee,
    StatutCommande.enPreparation,
    StatutCommande.prete,
    StatutCommande.enRoute,
    StatutCommande.livree,
  ]) {
    await api.changerStatutCommande(c.id, s);
  }
  return c;
}

Matcher erreur(String code) => throwsA(isA<ErreurApi>().having((e) => e.code, 'code', code));

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;

  Future<void> lancer(WidgetTester t, String role) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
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
    await t.pumpAndSettle();
    await t.tap(find.text(role));
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  Future<T> appel<T>(WidgetTester t, Future<T> Function() f) async => (await t.runAsync(f)) as T;

  Future<void> toucher(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> ouvrir(WidgetTester t, String chemin) async {
    ProviderScope.containerOf(t.element(find.byType(Navigator).first)).read(routeurProvider).go(chemin);
    await t.pumpAndSettle();
  }

  Finder etoile(int n) => find.byTooltip(RegExp('^$n étoiles? sur 5,'));

  group('règles de la démo (mêmes que le serveur)', () {
    test('il faut avoir commandé pour noter ou commenter ; répondre est ouvert à tous', () async {
      final api = ApiSimulee(achatsAvantEspeces: 0, latence: Duration.zero)..sessionDemo(Role.client);
      await expectLater(api.publierAvis(mama, note: 5), erreur('COMMANDE_REQUISE'));
      await expectLater(
        api.publierCommentaire(mama, texte: 'Bon', cible: CibleCommentaire.plat, platId: ndole),
        erreur('COMMANDE_REQUISE'),
      );
      final avant = await api.listerCommentaires(mama, cible: CibleCommentaire.plat, platId: ndole);
      expect(avant.peutCommenter, isFalse);
      final racine = avant.page.elements.single;
      await api.publierCommentaire(mama, texte: 'Merci !', parentId: racine.reponses.last.id);
      final apres = (await api.listerCommentaires(mama, platId: ndole)).page.elements.single;
      expect(apres.reponses.last.texte, 'Merci !', reason: 'une réponse à une réponse rejoint la conversation');

      await commandeLivree(api);
      expect((await api.listerCommentaires(mama, cible: CibleCommentaire.livraison)).peutCommenter, isTrue);
      expect((await api.listerAvis(mama)).peutNoter, isTrue);
    });

    test('un restaurant ne se commente pas, et note seulement ses courses terminées', () async {
      final api = ApiSimulee(achatsAvantEspeces: 0, latence: Duration.zero)..sessionDemo(Role.restaurateur);
      await expectLater(
        api.publierCommentaire(mama, texte: 'Parfait', cible: CibleCommentaire.livraison),
        erreur('PROPRE_RESTAURANT'),
      );
      final autre = (await (api..sessionDemo(Role.livreur)).listerMesCourses(enCours: false))
          .firstWhere((k) => k.restaurantId != mama);
      api.sessionDemo(Role.restaurateur);
      await expectLater(api.noterLivreur(autre.id, note: 5), erreur('NON_PROPRIETAIRE'));
    });
  });

  testWidgets('client : note après livraison, commente le plat, aime, modifie et supprime', (t) async {
    await lancer(t, 'Client');
    final c = await appel(t, () => commandeLivree(api));
    await ouvrir(t, '/client/commandes/${c.id}/suivi');
    await toucher(t, etoile(4));
    expect(find.text('Bien'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Très bon');
    await toucher(t, find.widgetWithText(ElevatedButton, 'Publier'));
    expect(find.text('Merci, votre note est publiée.'), findsOneWidget);
    expect((await appel(t, () => api.listerAvis(mama))).monAvis!.note, 4);

    await toucher(t, find.text('Ndolé crevettes').first);
    await t.enterText(find.byType(TextField), 'Je recommande');
    await t.pump();
    await toucher(t, find.widgetWithText(ElevatedButton, 'Publier'));
    expect(find.text('Commentaire publié.'), findsOneWidget);

    await ouvrir(t, '/client/restaurants/$mama/avis');
    expect(find.text('Modifier ma note'), findsOneWidget);
    await toucher(t, find.text('Commentaires'));
    expect(find.text('Je recommande'), findsOneWidget);
    await toucher(t, find.text("J'aime").first);
    expect(find.text('1'), findsWidgets);

    await toucher(t, find.byTooltip('Options du commentaire').first);
    await toucher(t, find.text('Modifier').last);
    await t.enterText(find.byType(TextField), 'Je recommande vraiment');
    await t.pump();
    await toucher(t, find.widgetWithText(ElevatedButton, 'Publier'));
    expect(find.text('Je recommande vraiment'), findsOneWidget);
    expect(find.textContaining('modifié'), findsOneWidget);

    await toucher(t, find.byTooltip('Options du commentaire').first);
    await toucher(t, find.text('Supprimer').last);
    await toucher(t, find.widgetWithText(TextButton, 'Supprimer'));
    expect(find.text('Je recommande vraiment'), findsNothing);
    await fermer(t);
  });

  testWidgets('client : signale un commentaire, sans pouvoir modifier celui des autres', (t) async {
    await lancer(t, 'Client');
    await ouvrir(t, '/client/restaurants/$mama/avis');
    await toucher(t, find.text('Commentaires'));
    await toucher(t, find.byTooltip('Options du commentaire').first);
    expect(find.text('Modifier'), findsNothing);
    await toucher(t, find.text('Signaler'));
    await toucher(t, find.text('Insulte ou menace'));
    expect(find.textContaining('Un administrateur va'), findsOneWidget);
    expect((await appel(t, () => api.listerCommentairesAdmin(signales: true))).length, 2);
    await fermer(t);
  });

  testWidgets('restaurant : note un livreur, une note basse demande une explication', (t) async {
    await lancer(t, 'Restaurateur');
    await ouvrir(t, '/restaurateur/livreurs');
    expect(find.text('Livraisons à noter'), findsOneWidget);
    final avant = (await appel(t, () => api.listerNotesLivreursRestaurant(mama))).length;
    await toucher(t, find.text('Noter').first);
    await toucher(t, etoile(1));
    await toucher(t, find.widgetWithText(ElevatedButton, 'Enregistrer'));
    expect(find.text('Expliquez pourquoi vous donnez moins de 3 étoiles.'), findsOneWidget);
    await toucher(t, find.text('En retard'));
    await toucher(t, find.widgetWithText(ElevatedButton, 'Enregistrer'));
    final notes = await appel(t, () => api.listerNotesLivreursRestaurant(mama));
    expect(notes.length, avant + 1);
    expect(notes.any((n) => n.note == 1 && n.commentaire == 'En retard'), isTrue);
    await fermer(t);
  });

  testWidgets('restaurant : répond à un avis', (t) async {
    await lancer(t, 'Restaurateur');
    await ouvrir(t, '/restaurateur/avis');
    expect(find.text('Noter ce restaurant'), findsNothing);
    await toucher(t, find.text('Répondre').first);
    await t.enterText(find.byType(TextField), 'Merci à vous');
    await t.pump();
    await toucher(t, find.widgetWithText(ElevatedButton, 'Publier'));
    expect(find.text('Merci à vous'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('livreur : voit ses notes et conteste une note basse', (t) async {
    await lancer(t, 'Livreur');
    await ouvrir(t, '/livreur/notes');
    await toucher(t, find.text('Contester').first);
    await toucher(t, find.text("C'est faux"));
    expect(find.textContaining('Un administrateur va'), findsOneWidget);
    expect((await appel(t, () => api.listerNotesLivreursAdmin(signales: true))).single.signalements, [
      MotifSignalement.mensonge,
    ]);
    await fermer(t);
  });

  testWidgets('admin : supprime un commentaire signalé, puis le remet en ligne', (t) async {
    await lancer(t, 'Administrateur');
    await toucher(t, find.text('1 contenu signalé'));
    expect(find.textContaining('Signalé 2 fois'), findsOneWidget);
    await toucher(t, find.widgetWithText(OutlinedButton, 'Supprimer'));
    await toucher(t, find.text('Publicité ou arnaque'));
    await toucher(t, find.text('Confirmer'));
    expect(find.text('Rien à examiner'), findsOneWidget);
    const menoua = 'a1b2c3d4-0000-4000-8000-000000000002';
    expect((await appel(t, () => api.listerCommentaires(menoua))).page.elements, isEmpty);

    await toucher(t, find.text('Commentaires'));
    final carte = find.ancestor(of: find.text('Supprimé'), matching: find.byType(CarteModeration));
    await toucher(t, find.descendant(of: carte, matching: find.text('Remettre en ligne')));
    expect(find.text('Supprimé'), findsNothing);
    expect((await appel(t, () => api.listerCommentaires(menoua))).page.elements, hasLength(1));
    await fermer(t);
  });
}
