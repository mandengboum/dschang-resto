import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';

const _typesMax = 10;
const _tranchesMax = 30;
const _tousLesJours = {1, 2, 3, 4, 5, 6, 7};

/// Un type de table en cours de saisie.
class SaisieTypeTable {
  SaisieTypeTable({this.id, String nom = '', int? prix, int? places})
    : nom = TextEditingController(text: nom),
      prix = TextEditingController(text: prix?.toString()),
      places = TextEditingController(text: places?.toString());

  final String? id;
  final TextEditingController nom;
  final TextEditingController prix;
  final TextEditingController places;

  int? get montant => int.tryParse(prix.text.trim());
  int? get nombre => int.tryParse(places.text.trim());

  void liberer() {
    nom.dispose();
    prix.dispose();
    places.dispose();
  }
}

/// Une tranche horaire en cours de saisie.
class SaisieTranche {
  SaisieTranche({required Set<int> jours, required this.debut, required this.fin}) : jours = {...jours};
  final Set<int> jours;
  String debut;
  String fin;
}

/// Réglages des réservations d'un restaurant : types de table avec leur prix, et tranches horaires.
class ReglagesReservation {
  ReglagesReservation(Restaurant? r) {
    final s = r?.services;
    final dejaOuvert = s?.reservation ?? false;
    final places = s?.placesParCreneau ?? 0;
    types = [
      if (s != null && s.typesTable.isNotEmpty)
        for (final t in s.typesTable) SaisieTypeTable(id: t.id, nom: t.nom, prix: t.prix, places: t.places)
      else
        // La table « Standard » que le serveur utilise par défaut : même id que le restaurant, pour que
        // les réservations déjà prises restent comptées.
        SaisieTypeTable(id: r?.id, nom: 'Standard', prix: prixReservationMin, places: places > 0 ? places : 20),
    ];
    tranches = [
      if (s != null && s.tranchesReservation.isNotEmpty)
        for (final t in s.tranchesReservation) SaisieTranche(jours: t.jours.toSet(), debut: t.debut, fin: t.fin)
      // Déjà ouvert sans tranche : ses créneaux suivent ses horaires, on ne les change pas à son insu.
      else if (!dejaOuvert) ...[
        SaisieTranche(jours: _tousLesJours, debut: '12:00', fin: '14:00'),
        SaisieTranche(jours: _tousLesJours, debut: '19:00', fin: '21:00'),
      ],
    ];
  }

  late final List<SaisieTypeTable> types;
  late final List<SaisieTranche> tranches;

  /// Premier problème de saisie, ou `null`.
  String? erreur(AppLocalizations l) {
    final noms = <String>{};
    for (final t in types) {
      final nom = t.nom.text.trim().toLowerCase();
      if (nom.isEmpty) return l.typeTableNomRequis;
      if (!noms.add(nom)) return l.typeTableDoublon;
      if ((t.montant ?? 0) < prixReservationMin) return l.typeTablePrixMin(prixReservationMin);
      if ((t.nombre ?? 0) < 1) return l.restoPlacesErreur;
    }
    final debuts = <String>{};
    for (final t in tranches) {
      if (t.jours.isEmpty) return l.trancheJourRequis;
      if (t.debut == t.fin) return l.trancheHeures;
      for (final j in t.jours) {
        if (!debuts.add('$j ${t.debut}')) return l.trancheDoublon(t.debut);
      }
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'typesTable': [
      for (final t in types) TypeTable(id: t.id, nom: t.nom.text.trim(), prix: t.montant!, places: t.nombre!).toJson(),
    ],
    'tranchesReservation': [
      for (final t in tranches)
        TrancheReservation(jours: t.jours.toList()..sort(), debut: t.debut, fin: t.fin).toJson(),
    ],
  };

  void liberer() {
    for (final t in types) {
      t.liberer();
    }
  }
}

class EditeurReservation extends StatefulWidget {
  const EditeurReservation({super.key, required this.reglages, this.montrerErreurs = false});
  final ReglagesReservation reglages;
  final bool montrerErreurs;

  @override
  State<EditeurReservation> createState() => _EtatEditeurReservation();
}

class _EtatEditeurReservation extends State<EditeurReservation> {
  List<SaisieTypeTable> get _types => widget.reglages.types;
  List<SaisieTranche> get _tranches => widget.reglages.tranches;

  Widget _cadre({required List<Widget> enfants}) => Container(
    margin: const EdgeInsets.only(bottom: Espace.e12),
    padding: const EdgeInsets.all(Espace.e12),
    decoration: BoxDecoration(
      border: Border.all(color: Couleurs.ligne),
      borderRadius: BorderRadius.circular(Rayons.bouton),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: enfants),
  );

  Widget _retirer(String libelle, VoidCallback onPressed) => IconButton(
    tooltip: libelle,
    onPressed: onPressed,
    icon: const Icon(Icons.delete_outline_rounded, color: Couleurs.gris),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.typesTableTitre, style: texte(15, graisse: 700)),
        const SizedBox(height: 2),
        Text(l.typesTableAide(commissionReservation), style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        for (final t in _types) _type(l, t),
        if (_types.length < _typesMax)
          OutlinedButton.icon(
            onPressed: () => setState(() => _types.add(SaisieTypeTable(prix: prixReservationMin))),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(l.typeTableAjouter),
          ),
        const SizedBox(height: Espace.e20),
        Text(l.tranchesTitre, style: texte(15, graisse: 700)),
        const SizedBox(height: 2),
        Text(_tranches.isEmpty ? l.tranchesVide : l.tranchesAide, style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        for (final t in _tranches) _tranche(l, t),
        if (_tranches.length < _tranchesMax)
          OutlinedButton.icon(
            onPressed: () =>
                setState(() => _tranches.add(SaisieTranche(jours: _tousLesJours, debut: '12:00', fin: '14:00'))),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(l.trancheAjouter),
          ),
        const SizedBox(height: Espace.e8),
      ],
    );
  }

  Widget _type(AppLocalizations l, SaisieTypeTable t) {
    final e = widget.montrerErreurs;
    final prix = t.montant ?? 0;
    final chiffres = [FilteringTextInputFormatter.digitsOnly];
    void maj(String _) => setState(() {});
    return _cadre(
      enfants: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: t.nom,
                maxLength: 40,
                textCapitalization: TextCapitalization.sentences,
                onChanged: maj,
                decoration: InputDecoration(
                  labelText: l.typeTableNom,
                  hintText: l.typeTableNomExemple,
                  counterText: '',
                  errorText: e && t.nom.text.trim().isEmpty ? l.champRequis : null,
                ),
              ),
            ),
            if (_types.length > 1)
              _retirer(l.typeTableRetirer, () {
                setState(() => _types.remove(t));
                // Les champs sont encore à l'écran jusqu'à la fin de l'image en cours.
                WidgetsBinding.instance.addPostFrameCallback((_) => t.liberer());
              }),
          ],
        ),
        const SizedBox(height: Espace.e12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: t.prix,
                keyboardType: TextInputType.number,
                inputFormatters: chiffres,
                onChanged: maj,
                decoration: InputDecoration(
                  labelText: l.typeTablePrix,
                  suffixText: 'FCFA',
                  errorText: prix < prixReservationMin && (e || t.prix.text.isNotEmpty)
                      ? l.typeTablePrixMinCourt(prixReservationMin)
                      : null,
                ),
              ),
            ),
            const SizedBox(width: Espace.e12),
            Expanded(
              child: TextField(
                controller: t.places,
                keyboardType: TextInputType.number,
                inputFormatters: chiffres,
                onChanged: maj,
                decoration: InputDecoration(
                  labelText: l.typeTablePlaces,
                  errorText: e && (t.nombre ?? 0) < 1 ? l.champRequis : null,
                ),
              ),
            ),
          ],
        ),
        if (prix >= prixReservationMin) ...[
          const SizedBox(height: Espace.e8),
          Text(
            l.typeTableRecevez(
              formaterXaf(context, prix - commissionReservation),
              formaterXaf(context, commissionReservation),
            ),
            style: texte(13, graisse: 600, couleur: Couleurs.feuilleTexte),
          ),
        ],
      ],
    );
  }

  Widget _tranche(AppLocalizations l, SaisieTranche t) => _cadre(
    enfants: [
      Row(
        children: [
          Expanded(child: _heure(l.trancheDebut, t.debut, (h) => t.debut = h)),
          const SizedBox(width: Espace.e8),
          Expanded(child: _heure(l.trancheFin, t.fin, (h) => t.fin = h)),
          _retirer(l.trancheRetirer, () => setState(() => _tranches.remove(t))),
        ],
      ),
      const SizedBox(height: Espace.e8),
      Row(
        children: [
          for (var j = 1; j <= 7; j++) ...[
            if (j > 1) const SizedBox(width: Espace.e4),
            Expanded(child: _jour(l, t, j)),
          ],
        ],
      ),
      if (widget.montrerErreurs && t.jours.isEmpty) ...[
        const SizedBox(height: Espace.e4),
        Text(l.trancheJourRequis, style: texte(12, couleur: Couleurs.pimentTexte)),
      ],
    ],
  );

  Widget _jour(AppLocalizations l, SaisieTranche t, int j) {
    final actif = t.jours.contains(j);
    // Le 1er janvier 2024 est un lundi.
    final nom = DateFormat.E(l.localeName).format(DateTime(2024, 1, j)).replaceAll('.', '');
    return Semantics(
      button: true,
      selected: actif,
      child: Material(
        color: actif ? Couleurs.indigo : Couleurs.brume,
        borderRadius: BorderRadius.circular(Rayons.champ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.champ),
          onTap: () => setState(() => actif ? t.jours.remove(j) : t.jours.add(j)),
          child: SizedBox(
            height: 44,
            child: Center(
              child: FittedBox(
                child: Text(nom, style: texte(13, graisse: 600, couleur: actif ? Couleurs.blanc : Couleurs.gris)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heure(String libelle, String valeur, ValueChanged<String> onChange) => OutlinedButton(
    onPressed: () async {
      final [h, m] = valeur.split(':').map(int.parse).toList();
      final choix = await showTimePicker(
        context: context,
        helpText: libelle,
        initialTime: TimeOfDay(hour: h, minute: m),
        builder: (c, enfant) =>
            MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: enfant!),
      );
      if (choix == null || !mounted) return;
      String deux(int n) => n.toString().padLeft(2, '0');
      setState(() => onChange('${deux(choix.hour)}:${deux(choix.minute)}'));
    },
    child: Text('$libelle $valeur'),
  );
}
