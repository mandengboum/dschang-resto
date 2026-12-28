import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/ecrans/restaurateur/reglages_reservation.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Restaurant resto(Services s) => Restaurant(
  id: 'a1b2c3d4-0000-4000-8000-000000000009',
  nom: 'Test',
  quartier: 'centre',
  cuisines: const [],
  services: s,
  ouvertMaintenant: true,
);

void main() {
  setUpAll(initializeDateFormatting);

  test('restaurant déjà ouvert aux réservations : sa table par défaut est reprise, ses horaires gardés', () {
    final r = ReglagesReservation(resto(const Services(reservation: true, placesParCreneau: 12)));
    expect(r.toJson(), {
      'typesTable': [
        {'id': 'a1b2c3d4-0000-4000-8000-000000000009', 'nom': 'Standard', 'prix': 500, 'places': 12},
      ],
      'tranchesReservation': <Object>[],
    });
  });

  testWidgets('crée un type de table et une tranche ; prix minimum de 500 F', (t) async {
    t.view.physicalSize = const Size(390, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final r = ReglagesReservation(null);
    late AppLocalizations l;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Builder(
              builder: (c) {
                l = AppLocalizations.of(c);
                return EditeurReservation(reglages: r);
              },
            ),
          ),
        ),
      ),
    );
    expect(r.erreur(l), isNull);
    await t.tap(find.text('Ajouter un type de table'));
    await t.pumpAndSettle();
    expect(r.erreur(l), 'Donnez un nom à chaque type de table.');
    await t.enterText(find.widgetWithText(TextField, 'Nom').last, 'VIP');
    await t.enterText(find.widgetWithText(TextField, 'Prix').last, '400');
    await t.enterText(find.widgetWithText(TextField, 'Places').last, '6');
    await t.pumpAndSettle();
    expect(find.text('Au moins 500'), findsOneWidget);
    expect(r.erreur(l), "Le prix d'une réservation est d'au moins 500 FCFA.");
    await t.enterText(find.widgetWithText(TextField, 'Prix').last, '2500');
    await t.pumpAndSettle();
    expect(find.textContaining('Vous recevez 2\u00A0300'), findsOneWidget);
    expect(r.erreur(l), isNull);

    await t.tap(find.text('Ajouter une tranche'));
    await t.pumpAndSettle();
    expect(r.erreur(l), 'Deux tranches du même jour commencent à 12:00.');
    await t.tap(find.byTooltip('Retirer cette tranche').last);
    await t.pumpAndSettle();
    // Fermé le lundi soir.
    await t.tap(find.text('lun').last);
    await t.pumpAndSettle();
    expect(r.erreur(l), isNull);
    expect(r.toJson(), {
      'typesTable': [
        {'nom': 'Standard', 'prix': 500, 'places': 20},
        {'nom': 'VIP', 'prix': 2500, 'places': 6},
      ],
      'tranchesReservation': [
        {
          'jours': [1, 2, 3, 4, 5, 6, 7],
          'debut': '12:00',
          'fin': '14:00',
        },
        {
          'jours': [2, 3, 4, 5, 6, 7],
          'debut': '19:00',
          'fin': '21:00',
        },
      ],
    });
    await t.tap(find.byTooltip('Retirer ce type de table').last);
    await t.pumpAndSettle();
    expect(r.types, hasLength(1));
    r.liberer();
  });
}
