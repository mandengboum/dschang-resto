import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/adaptatif.dart';
import 'package:dschang_saveurs/ui/barre_espaces.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/composants.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'parcours_pros_test.dart' show chargerPolice;
import 'tuiles_vides.dart';

/// Tout compte est client : chaque rôle ouvre l'espace client en plus du sien.
void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
  });

  late ApiSimulee api;

  Future<void> lancer(WidgetTester t, String role, {Size taille = const Size(390, 844)}) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1), achatsAvantEspeces: 0);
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
    await t.pump(const Duration(seconds: 5));
  }

  Finder segment(String libelle) => find.descendant(of: find.byType(BarreEspaces), matching: find.text(libelle));

  for (final (role, ongletPropre) in const [
    ('Restaurateur', 'Livreurs'),
    ('Livreur', 'Historique'),
    ('Administrateur', 'Rapports'),
  ]) {
    testWidgets('$role : commande comme client puis revient à ses écrans, sans se reconnecter', (t) async {
      await lancer(t, role);
      expect(find.text(ongletPropre), findsWidgets);

      await t.tap(segment('Client'));
      await t.pumpAndSettle();
      expect(find.text('Populaires à Dschang'), findsOneWidget);
      await t.ensureVisible(find.text('Le Menoua Grill').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Le Menoua Grill').first);
      await t.pumpAndSettle();
      // Les pages ouvertes depuis un onglet gardent tout l'écran.
      expect(find.byType(BarreEspaces), findsNothing);
      final ajouter = find.byWidgetPredicate((w) => w is BoutonAjouter);
      await t.ensureVisible(ajouter.first);
      await t.pumpAndSettle();
      await t.tap(ajouter.first);
      await t.pumpAndSettle();
      await t.tap(find.text('Voir le panier'));
      await t.pumpAndSettle();
      await t.tap(find.text('Espèces à la livraison'));
      await t.pumpAndSettle();
      await t.tap(find.text('Commander'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Repère (ex. près de la pharmacie)'), 'près de la pharmacie');
      await t.tap(find.text('Enregistrer'));
      await t.pumpAndSettle();
      final miennes = (await t.runAsync(api.listerMesCommandes))!;
      expect(miennes.elements.where((c) => !c.statut.estFinal), isNotEmpty);

      retourOuAccueil(t.element(find.byType(Scaffold).last));
      await t.pumpAndSettle();
      while (find.byType(BarreEspaces).evaluate().isEmpty) {
        retourOuAccueil(t.element(find.byType(Scaffold).last));
        await t.pumpAndSettle();
      }
      await t.tap(segment(role));
      await t.pumpAndSettle();
      expect(find.text(ongletPropre), findsWidgets);
      await fermer(t);
    });
  }

  testWidgets('un simple client ne voit pas le choix d\'espace', (t) async {
    await lancer(t, 'Client');
    expect(find.text('Populaires à Dschang'), findsOneWidget);
    expect(find.byType(BarreEspaces), findsNothing);
    await fermer(t);
  });

  testWidgets('grand écran : le menu du haut mène à l\'espace client', (t) async {
    await lancer(t, 'Administrateur', taille: const Size(1280, 900));
    expect(find.byType(BarreEspaces), findsNothing);
    await t.tap(find.byType(SelecteurEspace));
    await t.pumpAndSettle();
    await t.tap(find.text('Client').last);
    await t.pumpAndSettle();
    expect(find.text('Populaires à Dschang'), findsOneWidget);
    await fermer(t);
  });

  testWidgets('la barre tient sur 320 px, même avec les quatre espaces', (t) async {
    await lancer(t, 'Livreur', taille: const Size(320, 640));
    final conteneur = ProviderScope.containerOf(t.element(find.byType(BarreEspaces)));
    final u = conteneur.read(sessionProvider).utilisateur!;
    await conteneur.read(sessionProvider.notifier).majUtilisateur(u.avec(roles: Role.values));
    await t.pumpAndSettle();
    for (final r in ['Client', 'Restaurateur', 'Livreur', 'Administrateur']) {
      expect(segment(r), findsOneWidget);
    }
    await fermer(t);
  });

  testWidgets('admin : le rôle client d\'un compte ne se décoche pas', (t) async {
    await lancer(t, 'Administrateur');
    await t.tap(find.text('Comptes'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rôles').first);
    await t.pumpAndSettle();
    final cases = t.widgetList<CheckboxListTile>(find.byType(CheckboxListTile)).toList();
    expect((cases.first.value, cases.first.onChanged), (true, null));
    expect(cases[1].onChanged, isNotNull);
    await fermer(t);
  });

  test('admin : un compte créé ou modifié sans le rôle client le garde', () async {
    final api = ApiSimulee(latence: Duration.zero)..sessionDemo(Role.admin);
    final c = await api.creerUtilisateurAdmin(
      nom: 'Paul Kamga',
      roles: [Role.livreur],
      langue: Langue.fr,
      telephone: '+237690120199',
    );
    expect(c.utilisateur.roles, [Role.client, Role.livreur]);
    final n = await api.changerRolesUtilisateur(c.id, [Role.restaurateur]);
    expect(n.utilisateur.roles, [Role.client, Role.restaurateur]);
  });
}
