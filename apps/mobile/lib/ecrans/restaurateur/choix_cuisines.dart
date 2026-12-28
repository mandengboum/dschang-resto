import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';

/// Nombre de types de cuisine acceptés par le serveur pour un restaurant.
const maxCuisines = 10;

/// Types de cuisine du restaurant : ceux de la liste, plus ceux que le restaurateur ajoute.
class ChoixCuisines extends ConsumerStatefulWidget {
  const ChoixCuisines({super.key, required this.proposees, required this.choisies, required this.onChange});
  final List<Categorie> proposees;
  final Set<String> choisies;
  final ValueChanged<Set<String>> onChange;

  @override
  ConsumerState<ChoixCuisines> createState() => _EtatChoixCuisines();
}

class _EtatChoixCuisines extends ConsumerState<ChoixCuisines> {
  final _ajoutees = <Categorie>[];

  Future<void> _ajouter() async {
    final c = await showDialog<Categorie>(context: context, builder: (_) => const _DialogueCuisine());
    if (c == null || !mounted) return;
    if (!widget.proposees.any((x) => x.code == c.code) && !_ajoutees.any((x) => x.code == c.code)) {
      setState(() => _ajoutees.add(c));
      // Les autres écrans (fiche, accueil) connaîtront le libellé du nouveau type.
      ref.invalidate(categoriesProvider);
    }
    widget.onChange({...widget.choisies, c.code});
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final toutes = [
      ...widget.proposees,
      for (final a in _ajoutees)
        if (!widget.proposees.any((p) => p.code == a.code)) a,
    ];
    final plein = widget.choisies.length >= maxCuisines;
    return Wrap(
      spacing: Espace.e8,
      runSpacing: Espace.e8,
      children: [
        for (final k in toutes)
          FilterChip(
            label: Text(
              k.libelle(l.localeName),
              style: texte(
                13,
                graisse: 600,
                couleur: widget.choisies.contains(k.code) ? Couleurs.blanc : Couleurs.encre,
              ),
            ),
            checkmarkColor: Couleurs.blanc,
            selected: widget.choisies.contains(k.code),
            onSelected: plein && !widget.choisies.contains(k.code)
                ? null
                : (v) => widget.onChange(
                    v ? {...widget.choisies, k.code} : widget.choisies.where((c) => c != k.code).toSet(),
                  ),
          ),
        TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: Couleurs.indigo, textStyle: texte(14, graisse: 600)),
          onPressed: plein ? null : _ajouter,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(l.cuisineAjouter),
        ),
      ],
    );
  }
}

class _DialogueCuisine extends ConsumerStatefulWidget {
  const _DialogueCuisine();

  @override
  ConsumerState<_DialogueCuisine> createState() => _EtatDialogueCuisine();
}

class _EtatDialogueCuisine extends ConsumerState<_DialogueCuisine> {
  final _nom = TextEditingController();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    if (_enCours) return;
    final l = AppLocalizations.of(context);
    if (_nom.text.trim().length < 2) {
      setState(() => _erreur = l.cuisineErreurNom);
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final c = await ref.read(apiProvider).ajouterCuisine(_nom.text.trim());
      if (mounted) Navigator.of(context).pop(c);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = e is ErreurApi && e.code == 'VALIDATION' ? l.cuisineErreurNom : messageErreur(l, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.cuisineAjouterTitre),
      content: TextField(
        controller: _nom,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onChanged: (_) => _erreur == null ? null : setState(() => _erreur = null),
        onSubmitted: (_) => _enregistrer(),
        decoration: InputDecoration(
          labelText: l.cuisineChampNom,
          hintText: l.cuisineChampExemple,
          errorText: _erreur,
          errorMaxLines: 3,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.actionAnnuler)),
        TextButton(onPressed: _enCours ? null : _enregistrer, child: Text(l.actionAjouter)),
      ],
    );
  }
}
