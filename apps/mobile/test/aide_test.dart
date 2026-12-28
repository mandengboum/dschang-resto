import 'dart:io';

import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
import 'package:dschang_saveurs/ecrans/aide.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/etat/preferences.dart';
import 'package:dschang_saveurs/etat/stockage_session.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:dschang_saveurs/ui/carte.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'tuiles_vides.dart';

void main() {
  setUpAll(initializeDateFormatting);

  Future<void> lancer(WidgetTester t, Size taille) async {
    t.view.physicalSize = taille;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          apiProvider.overrideWithValue(ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1))),
          stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
          preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
          fournisseurTuilesProvider.overrideWithValue(TuilesVides.new),
        ],
        child: const AppDschang(),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> toucher(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test('la version affichée suit pubspec.yaml', () {
    final version = RegExp(r'^version: ([^+\s]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(versionApp, version!.group(1));
  });

  test('aucun texte ne parle de démo', () {
    for (final langue in ['fr', 'en']) {
      final textes = File('lib/l10n/app_$langue.arb').readAsStringSync();
      expect(RegExp(r'\bd[ée]mo\b|simul', caseSensitive: false).hasMatch(textes), isFalse, reason: langue);
    }
  });

  testWidgets('aide et à propos sont ouverts depuis la connexion, sans compte', (t) async {
    await lancer(t, const Size(390, 844));
    await toucher(t, find.text('Aide'));
    expect(find.text('Comment commander ?'), findsOneWidget);
    await toucher(t, find.byIcon(Icons.arrow_back_ios_new_rounded));
    await toucher(t, find.text("À propos de l'application"));
    expect(find.text('Version $versionApp'), findsOneWidget);
  });

  for (final (nom, taille) in [('téléphone', const Size(390, 844)), ('grand écran', const Size(1280, 900))]) {
    testWidgets('client : aide depuis le profil ($nom)', (t) async {
      await lancer(t, taille);
      await toucher(t, find.text('Client'));
      await toucher(t, taille.width > 900 ? find.byTooltip('Profil') : find.text('Profil').last);
      if (taille.width > 900) await toucher(t, find.text('Profil').last);
      await toucher(t, find.text('Aide'));
      await toucher(t, find.text('À quoi sert le code de remise ?'));
      expect(find.textContaining('code à 4 chiffres'), findsOneWidget);
      expect(find.text('Nous contacter'), findsNothing);
      await toucher(t, find.byIcon(Icons.arrow_back_ios_new_rounded).last);
      await toucher(t, find.text("À propos de l'application"));
      await toucher(t, find.text('Licences des logiciels utilisés'));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('chaque rôle a ses questions, et le contact s’affiche s’il est renseigné', (t) async {
    t.view.physicalSize = const Size(390, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const contact = ContactAssistance(email: 'aide@exemple.cm', whatsapp: '+237 600 00 00 00');
    expect(contact.lienWhatsapp.toString(), 'https://wa.me/237600000000');
    for (final langue in AppLocalizations.supportedLocales) {
      for (final r in Role.values) {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey((langue, r)),
            locale: langue,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EcranAide(espace: r, contact: contact),
          ),
        );
        await t.pumpAndSettle();
        final l = AppLocalizations.of(t.element(find.byType(EcranAide)));
        for (final (q, _) in [...questionsEspace(l, r), ...questionsCompte(l)]) {
          expect(find.text(q), findsOneWidget);
        }
        expect(find.text('aide@exemple.cm'), findsOneWidget);
      }
    }
  });
}
