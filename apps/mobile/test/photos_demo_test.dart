import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/api/photos_demo.dart';
import 'package:dschang_saveurs/ecrans/aide.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('chaque photo embarquée est créditée, et chaque crédit a sa photo', () {
    final fichiers = {for (final f in Directory('assets/demo').listSync()) f.path.replaceAll(r'\', '/')};
    expect({for (final p in PhotosDemo.toutes) p.chemin}, fichiers);
  });

  test('les restaurants et les plats de la démo ont une photo, sauf les boissons', () async {
    final api = ApiSimulee(latence: Duration.zero);
    for (final resume in (await api.listerRestaurants()).elements) {
      final r = await api.lireRestaurant(resume.id);
      expect(r.photoUrl, isNotNull, reason: r.nom);
      expect(r.photos, [r.photoUrl], reason: r.nom);
      for (final Plat p in r.carte) {
        expect(p.photoUrl, p.categorie == 'boisson' ? isNull : isNotNull, reason: p.nom);
      }
    }
  });

  test('l’adresse de la page d’origine garde les accents et la ponctuation', () {
    expect(PhotosDemo.ndole.page.toString(), 'https://commons.wikimedia.org/wiki/File:Ndol%C3%A8_%C3%A0_la_morue.jpg');
    expect(PhotosDemo.poissonBraise.titre, 'Tilapia Escabeche (Philippines)');
  });

  testWidgets('« À propos » mène aux crédits des photos', (t) async {
    t.view.physicalSize = const Size(400, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MaterialApp(
        locale: Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: EcranAPropos(),
      ),
    );
    await t.tap(find.text('Photos d\'exemple : crédits'));
    await t.pumpAndSettle();
    expect(find.text('Achu meal'), findsOneWidget);
    expect(find.text('CC BY-SA 4.0'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
