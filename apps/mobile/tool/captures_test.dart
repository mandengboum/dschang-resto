// Captures PNG des écrans client (390×844, polices réelles), pour comparer avec Figma.
// Usage : flutter test tool/captures_test.dart   → build/captures/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/chargement.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/ui/adaptatif.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:dschang_saveurs/ui/composants.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../test/tuiles_vides.dart';

Future<void> chargerPolice(String famille, String fichier) async {
  final l = FontLoader(famille)..addFont(Future.value(ByteData.sublistView(File(fichier).readAsBytesSync())));
  await l.load();
}

Future<void> chargerIcones() async {
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '';
  final f = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (f.existsSync()) await chargerPolice('MaterialIcons', f.path);
}

final _cle = GlobalKey();

Future<void> capturer(WidgetTester t, String nom) async {
  await t.runAsync(() async {
    final ro = _cle.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await ro.toImage(pixelRatio: 2);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/captures/$nom.png')..createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> demarrer(WidgetTester t, {PreferencesMemoire? preferences}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 44, bottom: 20);
  await t.pumpWidget(
    RepaintBoundary(
      key: _cle,
      child: ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1))),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(
            preferences ?? PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'}),
          ),
          fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
        ],
        child: const AppDschang(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await chargerPolice('Outfit', 'assets/fonts/Outfit.ttf');
    await chargerPolice('DM Sans', 'assets/fonts/DMSans.ttf');
    await chargerIcones();
  });

  testWidgets('captures', (t) async {
    await demarrer(t);
    await t.pumpAndSettle();
    await capturer(t, '00-connexion');
    await t.tap(find.text('Client'));
    await t.pumpAndSettle();
    await capturer(t, '01-accueil');

    await t.tap(find.text('Recherche'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'ndolé');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await capturer(t, '02-recherche');

    await t.tap(find.text('Ndolé crevettes'));
    await t.pumpAndSettle();
    await t.tap(find.byWidgetPredicate((w) => w is BoutonAjouter && w.libelle.contains('Ndolé crevettes')));
    await t.pumpAndSettle();
    await t.tap(find.descendant(of: find.byType(Compteur), matching: find.byIcon(Icons.add_rounded)).first);
    await t.pumpAndSettle();
    await capturer(t, '03-fiche-restaurant');

    await t.tap(find.text('Voir le panier'));
    await t.pumpAndSettle();
    await capturer(t, '04-panier');

    await t.dragUntilVisible(find.text('Espèces à la livraison'), find.byType(ListView), const Offset(0, -200));
    await t.pumpAndSettle();
    await t.tap(find.text('Espèces à la livraison'));
    await t.pumpAndSettle();
    await t.tap(find.text('Commander'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Repère (ex. près de la pharmacie)'), 'près de la pharmacie');
    await t.enterText(find.widgetWithText(TextField, 'Indications (ex. portail bleu)'), 'Portail bleu');
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    await capturer(t, '05-suivi');

    await t.pumpWidget(const SizedBox());
  });

  testWidgets('capture réservation', (t) async {
    await demarrer(t);
    await t.tap(find.text('Client'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Le Menoua Grill').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Le Menoua Grill').first);
    await t.pumpAndSettle();
    await t.tap(find.text('Réserver'));
    await t.pumpAndSettle();
    await t.tap(find.text('20:00'));
    await t.pump();
    await t.tap(find.byIcon(Icons.add_rounded).last);
    await t.pump();
    await t.tap(find.byIcon(Icons.add_rounded).last);
    await t.pumpAndSettle();
    await capturer(t, '06-reservation');

    await t.pumpWidget(const SizedBox());
  });

  testWidgets('captures bienvenue', (t) async {
    await demarrer(t, preferences: PreferencesMemoire());
    // Le décodage des images a besoin du vrai temps, pas de celui du test.
    await t.runAsync(() async {
      for (final i in ['plats', 'livraison', 'table', 'paiement']) {
        await precacheImage(AssetImage('assets/bienvenue/$i.webp'), t.element(find.byType(Scaffold)));
      }
    });
    for (var i = 1; i <= 4; i++) {
      await t.pumpAndSettle();
      await capturer(t, '00-bienvenue-$i');
      if (i < 4) await t.tap(find.text('Suivant'));
    }
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('capture démarrage', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    await t.pumpWidget(
      RepaintBoundary(
        key: _cle,
        child: const MaterialApp(debugShowCheckedModeBanner: false, home: EcranChargement()),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await capturer(t, '00-demarrage');
    await t.pumpWidget(const SizedBox());
  });

  Future<void> onglet(WidgetTester t, String libelle) async {
    await t.tap(find.descendant(of: find.byType(InkWell), matching: find.text(libelle)).last);
    await t.pumpAndSettle();
  }

  testWidgets('captures restaurateur', (t) async {
    await demarrer(t);
    await t.tap(find.text('Restaurateur'));
    await t.pumpAndSettle();
    await capturer(t, '10-restaurateur-commandes');
    await onglet(t, 'Carte');
    await capturer(t, '11-restaurateur-carte');
    await onglet(t, 'Livreurs');
    await capturer(t, '12-restaurateur-livreurs');
    await onglet(t, 'Stats');
    await capturer(t, '13-restaurateur-ventes');
    await onglet(t, 'Réservations');
    await capturer(t, '14-restaurateur-reservations');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('captures livreur', (t) async {
    await demarrer(t);
    await t.tap(find.text('Livreur'));
    await t.pumpAndSettle();
    await capturer(t, '20-livreur-courses');
    await t.ensureVisible(find.text('Accepter'));
    await t.pumpAndSettle();
    await capturer(t, '20-livreur-courses-bas');
    await t.tap(find.text('Accepter'));
    await t.pumpAndSettle();
    await t.tap(find.text("J'ai récupéré la commande"));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('saisie-code-remise')), '47');
    await t.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await t.pumpAndSettle();
    await capturer(t, '21-livreur-course-en-cours');
    await t.tap(find.bySemanticsLabel('Retour'));
    await t.pumpAndSettle();
    await onglet(t, 'Historique');
    await capturer(t, '22-livreur-historique');
    await onglet(t, 'Courses');
    await t.tap(find.text('Toutes mes courses'));
    await t.pumpAndSettle();
    await capturer(t, '23-livreur-toutes-courses');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('captures espaces : chaque rôle est aussi client', (t) async {
    for (final (role, nom) in const [
      ('Restaurateur', 'restaurateur'),
      ('Livreur', 'livreur'),
      ('Administrateur', 'admin'),
    ]) {
      await demarrer(t);
      await t.ensureVisible(find.text(role));
      await t.pumpAndSettle();
      await t.tap(find.text(role));
      await t.pumpAndSettle();
      await capturer(t, '40-$nom-ses-ecrans');
      await onglet(t, 'Client');
      await capturer(t, '41-$nom-espace-client');
      t.view.physicalSize = const Size(1280, 800);
      await t.pumpAndSettle();
      await t.tap(find.byType(SelecteurEspace));
      await t.pumpAndSettle();
      await capturer(t, '42-$nom-grand-ecran');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('captures admin', (t) async {
    await demarrer(t);
    await t.tap(find.text('Administrateur'));
    await t.pumpAndSettle();
    await capturer(t, '30-admin-tableau');
    await onglet(t, 'Restaurants');
    await capturer(t, '31-admin-restaurants');
    await onglet(t, 'Comptes');
    await capturer(t, '32-admin-comptes');
    await t.tap(find.text('Livreurs'));
    await t.pumpAndSettle();
    await capturer(t, '32b-admin-livreurs');
    await onglet(t, 'Rapports');
    await capturer(t, '33-admin-rapports');
    await onglet(t, 'Tableau');
    await t.tap(find.text('Voir tout'));
    await t.pumpAndSettle();
    await capturer(t, '34-admin-commandes');
    await t.pumpWidget(const SizedBox());
  });
}
