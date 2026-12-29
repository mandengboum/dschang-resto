import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/ecrans/client/commun_client.dart';
import 'package:dschang_saveurs/etat/donnees_client.dart';
import 'package:dschang_saveurs/etat/fournisseurs.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:dschang_saveurs/ui/champ_quartier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget enfant) => MaterialApp(
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: enfant),
);

void main() {
  test('un quartier déjà connu reprend son code, sinon le nom est gardé', () {
    const liste = ApiSimulee.quartiers;
    expect(resoudreQuartier(liste, ' FOREKE '), 'foreke');
    expect(resoudreQuartier(liste, 'university'), 'universite');
    expect(resoudreQuartier(liste, 'nkong   bas'), 'Nkong bas');
    expect(quartierValide('Nkong bas'), isTrue);
    expect(quartierValide(null), isFalse);
    expect(quartierValide(''), isFalse);
    expect(quartierValide('!!'), isFalse);
  });

  testWidgets('« Autre » ouvre un champ, un choix de la liste le referme', (t) async {
    String? valeur;
    await t.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (_, maj) => ChampQuartier(
            quartiers: ApiSimulee.quartiers,
            valeur: valeur,
            libelle: 'Quartier',
            onChanged: (v) => maj(() => valeur = v),
          ),
        ),
      ),
    );
    Future<void> choisir(String nom) async {
      await t.tap(find.byType(DropdownButtonFormField<String>));
      await t.pumpAndSettle();
      await t.tap(find.text(nom).last);
      await t.pumpAndSettle();
    }

    expect(find.byType(TextField), findsNothing);
    await choisir('Autre');
    expect(valeur, '');
    await t.enterText(find.byType(TextField), 'Nkong');
    expect(valeur, 'Nkong');
    await choisir('Ngui');
    expect(valeur, 'ngui');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('un quartier écrit à la main est repris à la modification', (t) async {
    await t.pumpWidget(
      _app(ChampQuartier(quartiers: ApiSimulee.quartiers, valeur: 'Nkong', libelle: 'Quartier', onChanged: (_) {})),
    );
    expect(find.text('Autre'), findsOneWidget);
    expect(find.text('Nkong'), findsOneWidget);
  });

  testWidgets('le client écrit son quartier de livraison', (t) async {
    final conteneur = ProviderContainer(overrides: [apiProvider.overrideWithValue(ApiSimulee(latence: Duration.zero))]);
    addTearDown(conteneur.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: conteneur,
        child: _app(
          Consumer(
            builder: (c, ref, _) => TextButton(onPressed: () => choisirQuartier(c, ref), child: const Text('Ouvrir')),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Autre'), 80, scrollable: find.byType(Scrollable).last);
    await t.tap(find.text('Autre'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'nkong');
    await t.tap(find.text('Enregistrer'));
    await t.pumpAndSettle();
    expect(conteneur.read(quartierLivraisonProvider), 'Nkong');
    await t.pump(const Duration(seconds: 5));
  });
}
