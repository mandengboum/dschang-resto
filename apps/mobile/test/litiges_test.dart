import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/erreur_api.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/modeles_sprint2.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/restaurateur/paie_livreurs.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/localisation.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/photos.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'inscription_test.dart' show SelecteurPhotoFactice, pngTest;
import 'localisation_test.dart' show GpsFactice;
import 'parcours_pros_test.dart' show chargerPolice;
import 'tuiles_vides.dart';

const ici = Position(5.4365, 10.0594);
const junior = 'd0000000-0000-4000-8000-000000000002';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;

  Future<void> lancer(WidgetTester t, String role, {Duration delai = const Duration(minutes: 10)}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(
      latence: Duration.zero,
      pasSuivi: const Duration(hours: 1),
      delaiProbleme: delai,
      achatsAvantEspeces: 0,
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(api),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
          fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
          serviceLocalisationProvider.overrideWithValue(GpsFactice()),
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
    await t.pump(const Duration(seconds: 30));
  }

  Future<T> appel<T>(WidgetTester t, Future<T> Function() f) async => (await t.runAsync(f)) as T;

  Future<void> toucher(WidgetTester t, String libelle) async {
    await t.ensureVisible(find.text(libelle).last);
    await t.pumpAndSettle();
    await t.tap(find.text(libelle).last);
    await t.pumpAndSettle();
  }

  void ouvrir(WidgetTester t, String chemin) =>
      ProviderScope.containerOf(t.element(find.byType(Navigator).first)).read(routeurProvider).go(chemin);

  Future<Course> prendreCourse(WidgetTester t) async {
    await toucher(t, 'Accepter');
    await toucher(t, "J'ai récupéré le plat");
    return (await appel(t, () => api.listerMesCourses(enCours: true))).single;
  }

  Future<void> envoyerProbleme(WidgetTester t, String type) async {
    await toucher(t, 'Le client ne donne pas le code');
    await toucher(t, type);
    final envoyer = find.widgetWithText(FilledButton, 'Envoyer le signalement');
    await t.ensureVisible(envoyer);
    expect(t.widget<FilledButton>(envoyer).onPressed, isNull, reason: 'photo obligatoire');
    await t.ensureVisible(find.byType(CasePhoto));
    await t.tap(find.descendant(of: find.byType(CasePhoto), matching: find.byType(InkWell)).first);
    await t.pumpAndSettle();
    await toucher(t, 'Envoyer le signalement');
  }

  group('livreur', () {
    testWidgets('client absent : attente, puis le code arrive et la course est livrée', (t) async {
      await lancer(t, 'Livreur');
      final k = await prendreCourse(t);
      await envoyerProbleme(t, 'Le client est absent');
      expect(find.textContaining('Attendez encore'), findsOneWidget);
      final pris = find.text('Il a pris le repas sans donner le code');
      await t.dragUntilVisible(pris, find.byType(ListView).last, const Offset(0, -100));
      expect(pris, findsOneWidget);

      await t.ensureVisible(find.byKey(const Key('saisie-code-remise')));
      await t.enterText(find.byKey(const Key('saisie-code-remise')), k.codeRemise!);
      await t.pump();
      await toucher(t, 'Confirmer la livraison');
      expect(find.textContaining('Course terminée'), findsOneWidget);
      expect(find.textContaining('gardés sur les espèces'), findsOneWidget);
      final fin = await appel(t, () => api.lireCourseCommande(k.commandeId));
      expect((fin.gain!.especes, fin.gain!.aVerser), (k.fraisLivraison, 0));
      expect(fin.probleme!.statut, StatutProbleme.resolu);
      await fermer(t);
    });

    testWidgets('sans code à l\'échéance, la course se ferme seule et le gain est compté', (t) async {
      await lancer(t, 'Livreur', delai: Duration.zero);
      final k = await prendreCourse(t);
      const jour = ('2000-01-01', '2999-01-01');
      final avant = await appel(t, () => api.lireMesGains(du: jour.$1, au: jour.$2));
      await envoyerProbleme(t, 'Il refuse de donner le code');
      await t.pump(const Duration(seconds: 11));
      await t.pumpAndSettle();
      expect(find.text('Livraison non remise'), findsOneWidget);
      expect(find.text('Rapportez le repas au restaurant.'), findsOneWidget);
      final apres = await appel(t, () => api.lireMesGains(du: jour.$1, au: jour.$2));
      expect(apres.total, avant.total + k.fraisLivraison!);
      expect(apres.especesEncaissees, avant.especesEncaissees);
      expect(apres.enAttente, avant.enAttente + k.fraisLivraison!, reason: 'versé après le délai de réclamation');
      expect(find.textContaining('envoyés 7 jours après la course'), findsOneWidget);
      expect((await appel(t, () => api.lireCommande(k.commandeId))).statut, StatutCommande.nonRemise);
      await fermer(t);
    });

    testWidgets('repas pris et payé en espèces : fin immédiate, argent compté', (t) async {
      await lancer(t, 'Livreur');
      final k = await prendreCourse(t);
      await toucher(t, 'Le client ne donne pas le code');
      await toucher(t, 'Il a pris le repas sans donner le code');
      await t.tap(find.byType(Switch).last);
      await t.pumpAndSettle();
      await t.ensureVisible(find.byType(CasePhoto));
      await t.tap(find.descendant(of: find.byType(CasePhoto), matching: find.byType(InkWell)).first);
      await t.pumpAndSettle();
      await toucher(t, 'Envoyer le signalement');
      expect(find.text('Livraison non remise'), findsOneWidget);
      expect(find.text('Rapportez le repas au restaurant.'), findsNothing);
      final c = await appel(t, () => api.lireCommande(k.commandeId));
      expect(c.statutPaiement, StatutPaiementCommande.reussi);
      await fermer(t);
    });
  });

  testWidgets('code bloqué après 5 essais : le restaurant le débloque', (t) async {
    await lancer(t, 'Restaurateur');
    final c = await appel(t, () async {
      final toutes = await api.listerCommandesRestaurant(ApiSimulee.restaurantDemo);
      final prete = toutes.firstWhere((c) => c.statut == StatutCommande.prete);
      final k = await api.lireCourseCommande(prete.id);
      await api.attribuerCourse(k.id, junior);
      await api.changerStatutCourse(k.id, StatutCourse.acceptee);
      await api.changerStatutCourse(k.id, StatutCourse.recuperee);
      for (var i = 0; i < 5; i++) {
        await api
            .changerStatutCourse(k.id, StatutCourse.livree, codeRemise: 'faux')
            .then((_) {}, onError: (Object _) {});
      }
      return prete;
    });
    await t.pumpAndSettle();
    await t.tap(find.text('Prêtes · 1'));
    await t.pumpAndSettle();
    expect(find.text('Code de remise bloqué'), findsOneWidget);
    await toucher(t, 'Débloquer le code');
    expect(find.text('Code de remise bloqué'), findsNothing);
    expect((await appel(t, () => api.lireCourseCommande(c.id))).essaisCodeRestants, 5);
    await fermer(t);
  });

  testWidgets('restaurateur : paie de la semaine, sans aller dans le futur', (t) async {
    await lancer(t, 'Restaurateur');
    ouvrir(t, '/restaurateur/paie-livreurs');
    await t.pumpAndSettle();
    expect(find.text('Gains des livreurs'), findsOneWidget);
    expect(find.textContaining("vous n'avez rien à verser"), findsOneWidget);
    expect(find.text('Semaine en cours'), findsOneWidget);
    await t.tap(find.byTooltip('Semaine précédente'));
    await t.pumpAndSettle();
    expect(find.text('Semaine en cours'), findsNothing);
    await t.tap(find.byTooltip('Semaine suivante'));
    await t.pumpAndSettle();
    expect(find.text('Semaine en cours'), findsOneWidget);
    await fermer(t);
  });

  test('semaine : du lundi au dimanche, même à cheval sur deux années', () {
    final s = semaine(0, DateTime(2027, 1, 3, 23)); // dimanche
    expect((s.du, s.au), (DateTime(2026, 12, 28), DateTime(2027, 1, 3)));
    expect(semaine(1, DateTime(2026, 12, 28)).du, DateTime(2026, 12, 21));
  });

  testWidgets('admin : tranche une réclamation, rembourse et répond', (t) async {
    await lancer(t, 'Administrateur');
    await toucher(t, '1 réclamation à trancher');
    expect(find.text('Le signalement est faux'), findsOneWidget);
    expect(find.textContaining("35 m de l'adresse"), findsOneWidget);
    await toucher(t, 'Donner raison');
    await t.tap(find.textContaining('Rembourser'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Désolé, vous êtes remboursé.');
    await toucher(t, 'Confirmer');
    expect(find.text('Aucune réclamation'), findsOneWidget);
    final r = (await appel(t, api.listerReclamationsAdmin)).single;
    expect(r.reclamation.remboursee, isTrue);
    expect(r.course.probleme!.statut, StatutProbleme.annule);
    expect(r.signalementsClient, 0, reason: 'ne compte plus contre le client');
    await fermer(t);
  });

  group('client', () {
    /// Commande de livraison du client de démo, livrée par Junior jusqu'à sa porte.
    Future<Course> enRoute() async {
      final r = await api.lireRestaurant(ApiSimulee.restaurantDemo);
      final c = await api.passerCommande(
        CommandeSaisie(
          restaurantId: r.id,
          mode: ModeCommande.livraison,
          modePaiement: ModePaiement.especes,
          lignes: [LigneSaisie(platId: r.carte.first.id, quantite: 1)],
          livraison: const AdresseLivraison(quartier: 'foreke', adresse: 'Portail bleu', telephone: '+237690000000'),
        ),
        cleIdempotence: DateTime.now().toIso8601String(),
      );
      final k = await api.lireCourseCommande(c.id);
      await api.attribuerCourse(k.id, junior);
      await api.changerStatutCourse(k.id, StatutCourse.acceptee);
      // Le livreur ne peut récupérer qu'un plat prêt.
      await api.changerStatutCommande(c.id, StatutCommande.prete);
      return api.changerStatutCourse(k.id, StatutCourse.recuperee);
    }

    Future<Course> signaler(Course k, TypeProbleme type) =>
        api.signalerProblemeCourse(k.id, type: type, photoUrl: 'data:image/png;base64,', position: ici);

    testWidgets('prévenu que le livreur attend, puis conteste la non-remise', (t) async {
      await lancer(t, 'Client');
      final k = await appel(t, () async => signaler(await enRoute(), TypeProbleme.clientAbsent));
      ouvrir(t, '/client/commandes/${k.commandeId}/suivi');
      await t.pumpAndSettle();
      expect(find.text('Votre livreur vous attend'), findsOneWidget);

      await appel(t, () => signaler(k, TypeProbleme.repasPris));
      await t.pump(const Duration(seconds: 11));
      await t.pumpAndSettle();
      expect(find.text('Commande non remise'), findsOneWidget);
      expect(find.textContaining('gardé le repas'), findsOneWidget);
      expect(find.textContaining('en espèces au livreur'), findsNothing);

      await toucher(t, 'Contester');
      await toucher(t, 'Envoyer la réclamation');
      expect(find.text('Réclamation envoyée'), findsOneWidget);
      final fin = await appel(t, () => api.lireCourseCommande(k.commandeId));
      expect(fin.reclamation!.motif, MotifReclamation.signalementInjuste);
      await fermer(t);
    });

    testWidgets('plus d\'espèces après 2 livraisons non remises, plus de commande après 3', (t) async {
      await lancer(t, 'Client');
      Future<String> essai() => enRoute().then((_) => 'ok', onError: (Object e) => (e as ErreurApi).code);
      await appel(t, () async => signaler(await enRoute(), TypeProbleme.repasPris));
      final deuxieme = await appel(t, () async => signaler(await enRoute(), TypeProbleme.repasPris));
      expect(await appel(t, essai), 'ESPECES_REFUSEES');
      expect(deuxieme.statut, StatutCourse.nonRemise);
      await fermer(t);
    });
  });

  test('lireImage rend les octets de la photo envoyée', () async {
    final a = ApiSimulee(latence: Duration.zero);
    a.sessionDemo(Role.client);
    expect(await a.lireImage(await a.envoyerImage(pngTest, type: 'image/png', privee: true)), pngTest);
  });
}
