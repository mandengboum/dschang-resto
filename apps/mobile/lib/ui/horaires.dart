import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';
import 'composants.dart';

/// Nom du [jour] (1 = lundi) avec une majuscule : « Lundi ».
String libelleJour(AppLocalizations l, int jour) {
  // Le 1er janvier 2024 est un lundi.
  final nom = DateFormat.EEEE(l.localeName).format(DateTime(2024, 1, jour));
  return nom[0].toUpperCase() + nom.substring(1);
}

/// Plages d'ouverture du [jour], dans l'ordre. Vide : fermé ce jour-là.
List<Horaire> plagesDuJour(List<Horaire> horaires, int jour) =>
    horaires.where((h) => h.jour == jour).toList()..sort((a, b) => a.ouverture.compareTo(b.ouverture));

/// « 08:00–15:00, 18:00–22:00 » ou « Fermé ».
String formaterPlages(AppLocalizations l, List<Horaire> plages) =>
    plages.isEmpty ? l.restaurantFerme : plages.map((h) => '${h.ouverture}–${h.fermeture}').join(', ');

/// Horaires de la semaine d'un restaurant, pour le client.
Future<void> montrerHoraires(BuildContext context, List<Horaire> horaires) {
  final l = AppLocalizations.of(context);
  final aujourdhui = DateTime.now().weekday;
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.horairesTitre, style: titre(Typo.section)),
            const SizedBox(height: Espace.e8),
            for (var j = 1; j <= 7; j++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(libelleJour(l, j), style: texte(15, graisse: j == aujourdhui ? 700 : 400)),
                    ),
                    Text(
                      formaterPlages(l, plagesDuJour(horaires, j)),
                      style: texte(15, graisse: j == aujourdhui ? 700 : 400),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
