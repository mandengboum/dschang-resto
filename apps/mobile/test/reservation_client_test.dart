import 'package:dschang_saveurs/api/api_simulee.dart';
import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/app.dart';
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

  testWidgets('réserver : coordonnées préremplies, contrôlées et envoyées avec la demande', (t) async {
    t.view.physicalSize = const Size(390, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = ApiSimulee(latence: Duration.zero, pasSuivi: const Duration(hours: 1));
    final conteneur = ProviderContainer(
      overrides: [
        apiProvider.overrideWithValue(api),
        stockageSessionProvider.overrideWithValue(StockageSessionMemoire()),
        preferencesProvider.overrideWithValue(PreferencesMemoire({ClesPreferences.bienvenueVue: 'oui'})),
      ],
    );
    addTearDown(conteneur.dispose);
    await t.pumpWidget(UncontrolledProviderScope(container: conteneur, child: const AppDschang()));
    await t.pumpAndSettle();
    await conteneur.read(sessionProvider.notifier).connecterDemo(Role.client);
    await t.pumpAndSettle();
    conteneur.read(routeurProvider).go('/client/restaurants/a1b2c3d4-0000-4000-8000-000000000002/reserver');
    await t.pumpAndSettle();

    final nom = find.widgetWithText(TextField, 'Réservation au nom de');
    final tel = find.widgetWithText(TextField, 'Téléphone');
    final u = conteneur.read(sessionProvider).utilisateur!;
    expect(t.widget<TextField>(nom).controller!.text, u.nom);
    expect('+237${t.widget<TextField>(tel).controller!.text}', u.telephone);

    await t.tap(find.text('20:00'));
    await t.tap(find.text('Anniversaire'));
    await t.enterText(tel, '12');
    await t.pumpAndSettle();
    final reserver = find.byType(ElevatedButton).last;
    await t.tap(reserver);
    await t.pump();
    expect(find.text('Indiquez un nom et un numéro de téléphone valide.'), findsOneWidget);

    await t.enterText(nom, 'Famille Kenfack');
    await t.enterText(tel, '677 00 11 22');
    await t.pumpAndSettle(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(reserver);
    await t.pumpAndSettle();
    expect(find.textContaining('Au nom de Famille Kenfack'), findsOneWidget);

    final r = (await t.runAsync(api.listerMesReservations))!.single;
    expect(r.clientNom, 'Famille Kenfack');
    expect(r.clientTelephone, '+237677001122');
    expect(r.note, 'Anniversaire');
    expect(r.personnes, 2);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });
}
