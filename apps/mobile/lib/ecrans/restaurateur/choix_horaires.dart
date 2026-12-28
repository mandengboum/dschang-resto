import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/horaires.dart';

/// Une fermeture avant l'ouverture finit le lendemain ; égale à l'ouverture, la plage dure 24 h.
bool _finitLeLendemain(Horaire h) => h.fermeture.compareTo(h.ouverture) <= 0;

/// Vrai si deux plages du [jour] se recouvrent (une seule plage peut finir le lendemain : la dernière).
bool plagesEnConflit(List<Horaire> horaires, int jour) {
  final p = plagesDuJour(horaires, jour);
  for (var i = 1; i < p.length; i++) {
    if (_finitLeLendemain(p[i - 1]) || p[i].ouverture.compareTo(p[i - 1].fermeture) < 0) return true;
  }
  return false;
}

/// Jours d'ouverture et horaires de chaque jour. Un jour décoché est un jour de fermeture.
class ChoixHoraires extends StatelessWidget {
  const ChoixHoraires({super.key, required this.horaires, required this.onChange, this.erreur});
  final List<Horaire> horaires;
  final ValueChanged<List<Horaire>> onChange;
  final String? erreur;

  static const _debutPause = '15:00';
  static const _finPause = '18:00';

  List<Horaire> _plages(int jour) => plagesDuJour(horaires, jour);

  void _remplacer(int jour, List<Horaire> plages) =>
      onChange([for (var j = 1; j <= 7; j++) ...j == jour ? plages : _plages(j)]);

  static List<Horaire> _copier(List<Horaire> plages, int jour) => [
    for (final h in plages) Horaire(jour: jour, ouverture: h.ouverture, fermeture: h.fermeture),
  ];

  /// Un jour qu'on ouvre reprend les horaires du jour ouvert qui le précède, sinon du premier ouvert.
  void _ouvrir(int jour) {
    final ouverts = [
      for (var j = 1; j <= 7; j++)
        if (_plages(j).isNotEmpty) j,
    ];
    final modele = ouverts.where((j) => j < jour).lastOrNull ?? ouverts.firstOrNull;
    _remplacer(
      jour,
      modele == null ? [Horaire(jour: jour, ouverture: '08:00', fermeture: '22:00')] : _copier(_plages(modele), jour),
    );
  }

  void _toutPareil(int modele) => onChange([for (var j = 1; j <= 7; j++) ..._copier(_plages(modele), j)]);

  static bool _pausePossible(Horaire h) =>
      h.ouverture.compareTo(_debutPause) < 0 && (_finitLeLendemain(h) || h.fermeture.compareTo(_finPause) > 0);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final premier = [
      for (var j = 1; j <= 7; j++)
        if (_plages(j).isNotEmpty) j,
    ].firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.restoChampHoraires, style: texte(14, graisse: 600)),
        Text(l.horairesAide, style: texte(12, couleur: Couleurs.gris)),
        if (erreur != null) Text(erreur!, style: texte(12, couleur: Couleurs.pimentTexte)),
        const SizedBox(height: Espace.e8),
        for (var j = 1; j <= 7; j++) _jour(l, j),
        if (premier != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _toutPareil(premier),
              icon: const Icon(Icons.copy_all_rounded, size: 18),
              label: Text(l.horairesToutPareil(libelleJour(l, premier).toLowerCase())),
            ),
          ),
      ],
    );
  }

  Widget _jour(AppLocalizations l, int jour) {
    final plages = _plages(jour);
    final ouvert = plages.isNotEmpty;
    return Container(
      key: ValueKey('jour-$jour'),
      margin: const EdgeInsets.only(bottom: Espace.e8),
      padding: const EdgeInsets.symmetric(horizontal: Espace.e12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rayons.champ),
        border: Border.all(color: Couleurs.ligne),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fond transparent pour l'effet de toucher de la ligne.
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(libelleJour(l, jour), style: texte(15, graisse: 600)),
              subtitle: ouvert ? null : Text(l.restaurantFerme, style: texte(12, couleur: Couleurs.gris)),
              value: ouvert,
              onChanged: (v) => v ? _ouvrir(jour) : _remplacer(jour, const []),
            ),
          ),
          for (var i = 0; i < plages.length; i++) _plage(l, jour, plages, i),
          if (plagesEnConflit(horaires, jour))
            Padding(
              padding: const EdgeInsets.only(bottom: Espace.e8),
              child: Text(l.horairesConflit, style: texte(12, couleur: Couleurs.pimentTexte)),
            ),
        ],
      ),
    );
  }

  Widget _plage(AppLocalizations l, int jour, List<Horaire> plages, int i) {
    final h = plages[i];
    void changer({String? ouverture, String? fermeture}) => _remplacer(jour, [
      for (var k = 0; k < plages.length; k++)
        k == i
            ? Horaire(jour: jour, ouverture: ouverture ?? h.ouverture, fermeture: fermeture ?? h.fermeture)
            : plages[k],
    ]);

    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _heure(l.restoOuverture, h.ouverture, (v) => changer(ouverture: v))),
          const SizedBox(width: Espace.e8),
          Expanded(
            child: _heure(
              l.restoFermeture,
              h.fermeture,
              (v) => changer(fermeture: v),
              aide: h.fermeture == h.ouverture
                  ? l.horaires24h
                  : _finitLeLendemain(h)
                  ? l.horairesLendemain
                  : null,
            ),
          ),
          SizedBox(
            width: Tailles.zoneTactileMin,
            child: i > 0
                // Retirer la pause : la plage précédente va jusqu'à la fermeture de celle-ci.
                ? IconButton(
                    tooltip: l.horairesRetirerPause,
                    onPressed: () => _remplacer(jour, [
                      ...plages.take(i - 1),
                      Horaire(jour: jour, ouverture: plages[i - 1].ouverture, fermeture: h.fermeture),
                      ...plages.skip(i + 1),
                    ]),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : plages.length == 1 && _pausePossible(h)
                ? IconButton(
                    tooltip: l.horairesAjouterPause,
                    onPressed: () => _remplacer(jour, [
                      Horaire(jour: jour, ouverture: h.ouverture, fermeture: _debutPause),
                      Horaire(jour: jour, ouverture: _finPause, fermeture: h.fermeture),
                    ]),
                    icon: const Icon(Icons.free_breakfast_outlined, size: 20),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _heure(String libelle, String valeur, ValueChanged<String> onChanged, {String? aide}) {
    // Toutes les demi-heures, plus la valeur déjà enregistrée si elle tombe ailleurs.
    final heures = {
      for (var m = 0; m < 24 * 60; m += 30)
        '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}',
      valeur,
    }.toList()..sort();
    return DropdownButtonFormField<String>(
      // Le champ garde sa propre valeur : la clé le recrée quand elle change de l'extérieur.
      key: ValueKey('$libelle-$valeur'),
      initialValue: valeur,
      isExpanded: true,
      menuMaxHeight: 320,
      decoration: InputDecoration(labelText: libelle, helperText: aide),
      items: [for (final h in heures) DropdownMenuItem(value: h, child: Text(h))],
      onChanged: (v) => v == null ? null : onChanged(v),
    );
  }
}
