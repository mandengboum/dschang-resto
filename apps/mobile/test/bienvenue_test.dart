import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/auth/inscription.dart';
import 'package:dschang_saveurs/ecrans/bienvenue.dart';
import 'package:dschang_saveurs/ecrans/client/accueil.dart';
import 'package:dschang_saveurs/ecrans/connexion.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/routeur.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(initializeDateFormatting);

  Future<void> lancer(
    WidgetTester t,
    PreferencesMemoire prefs, {
    Size taille = const Size(390, 844),
    double texte = 1,
  }) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = texte;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      ProviderScope(
        // Clé neuve : chaque appel est un nouveau lancement de l'app.
        key: UniqueKey(),
        overrides: [
          apiProvider.overrideWithValue(ApiSimulee(latence: Duration.zero)),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(prefs),
        ],
        child: const AppDschang(),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> fermer(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  }

  testWidgets('première ouverture : « Suivant » jusqu\'à la création de compte, puis plus jamais', (t) async {
    final prefs = PreferencesMemoire();
    await lancer(t, prefs);
    expect(find.text('Une petite faim ?'), findsOneWidget);
    for (final titre in ['Suivez votre livreur', 'Réservez votre table', 'Payez comme vous voulez']) {
      await t.tap(find.text('Suivant'));
      await t.pumpAndSettle();
      expect(find.text(titre), findsOneWidget);
    }
    expect(find.text('Suivant'), findsNothing);
    expect(find.text('Passer'), findsNothing);
    await t.tap(find.text('Créer un compte'));
    await t.pumpAndSettle();
    expect(find.byType(EcranInscription), findsOneWidget);

    await lancer(t, prefs);
    expect(find.byType(EcranBienvenue), findsNothing);
    expect(find.byType(EcranConnexion), findsOneWidget);
    await fermer(t);
  });

  testWidgets('« Passer » mène à la connexion et est retenu', (t) async {
    final prefs = PreferencesMemoire();
    await lancer(t, prefs);
    await t.tap(find.text('Passer'));
    await t.pumpAndSettle();
    expect(find.byType(EcranConnexion), findsOneWidget);
    expect(prefs.valeurs[ClesPreferences.bienvenueVue], isNotNull);
    await fermer(t);
  });

  testWidgets('on défile au doigt, et le bouton retour revient à l\'écran précédent', (t) async {
    await lancer(t, PreferencesMemoire());
    await t.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await t.pumpAndSettle();
    expect(find.text('Suivez votre livreur'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Une petite faim ?'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('la langue se change dès le premier écran', (t) async {
    await lancer(t, PreferencesMemoire());
    await t.tap(find.text('FR'));
    await t.pumpAndSettle();
    expect(find.text('Feeling hungry?'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('session déjà ouverte : pas d\'écrans de bienvenue', (t) async {
    await lancer(t, PreferencesMemoire({ClesPreferences.roleDemo: 'client'}));
    expect(find.byType(EcranBienvenue), findsNothing);
    expect(find.byType(EcranAccueil), findsOneWidget);
    await fermer(t);
  });

  testWidgets('grand écran : la connexion s\'ouvre directement', (t) async {
    await lancer(t, PreferencesMemoire(), taille: const Size(1440, 900));
    expect(find.byType(EcranConnexion), findsOneWidget);
    await fermer(t);
  });

  for (final (taille, texte) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(390, 844), 1.5),
    (Size(740, 360), 1.0),
    (Size(800, 1280), 1.0),
  ]) {
    testWidgets('tient sans débordement en ${taille.width.toInt()}×${taille.height.toInt()}, texte ×$texte', (t) async {
      await lancer(t, PreferencesMemoire(), taille: taille, texte: texte);
      for (var i = 0; i < 3; i++) {
        await t.tap(find.text('Suivant'));
        await t.pumpAndSettle();
      }
      expect(find.text('Créer un compte').hitTestable(), findsOneWidget);
      expect(find.text("J'ai déjà un compte").hitTestable(), findsOneWidget);
      await fermer(t);
    });
  }

  test('redirection : bienvenue avant la connexion seulement', () {
    const horsSession = EtatSession(chargee: true);
    expect(redirection(horsSession, '/chargement', bienvenueVue: null), isNull);
    expect(redirection(horsSession, '/connexion', bienvenueVue: null), '/chargement');
    expect(redirection(horsSession, '/connexion', bienvenueVue: false), pageBienvenue);
    expect(redirection(horsSession, pageBienvenue, bienvenueVue: false), isNull);
    expect(redirection(horsSession, '/inscription', bienvenueVue: false), isNull);
    expect(redirection(horsSession, '/confidentialite', bienvenueVue: false), isNull);
    expect(redirection(horsSession, pageBienvenue), '/connexion');
    final client = EtatSession(session: ApiSimulee().sessionDemo(Role.client), chargee: true);
    expect(redirection(client, pageBienvenue, bienvenueVue: false), '/client/accueil');
  });
}
