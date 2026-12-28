import 'package:dschang_saveurs/api/modeles.dart';
import 'package:dschang_saveurs/ecrans/restaurateur/choix_horaires.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations_en.dart';
import 'package:dschang_saveurs/l10n/gen/app_localizations_fr.dart';
import 'package:dschang_saveurs/ui/horaires.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(initializeDateFormatting);

  Horaire h(String o, String f, [int jour = 1]) => Horaire(jour: jour, ouverture: o, fermeture: f);

  test('noms des jours et plages', () {
    final fr = AppLocalizationsFr();
    expect(
      [for (var j = 1; j <= 7; j++) libelleJour(fr, j)].join(' '),
      'Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche',
    );
    expect(libelleJour(AppLocalizationsEn(), 7), 'Sunday');
    final semaine = [h('18:00', '22:00'), h('08:00', '15:00'), h('10:00', '20:00', 2)];
    expect(formaterPlages(fr, plagesDuJour(semaine, 1)), '08:00–15:00, 18:00–22:00');
    expect(formaterPlages(fr, plagesDuJour(semaine, 3)), 'Fermé');
  });

  test('plages en conflit', () {
    expect(plagesEnConflit([h('08:00', '15:00'), h('18:00', '22:00')], 1), isFalse);
    expect(plagesEnConflit([h('08:00', '19:00'), h('18:00', '22:00')], 1), isTrue);
    // Seule la dernière plage peut finir le lendemain.
    expect(plagesEnConflit([h('08:00', '15:00'), h('18:00', '02:00')], 1), isFalse);
    expect(plagesEnConflit([h('08:00', '02:00'), h('18:00', '22:00')], 1), isTrue);
    expect(plagesEnConflit([h('18:00', '02:00')], 1), isFalse);
  });
}
