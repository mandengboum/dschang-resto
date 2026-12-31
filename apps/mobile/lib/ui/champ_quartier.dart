import 'package:material_ui/material_ui.dart';

import '../api/modeles.dart';
import '../l10n/gen/app_localizations.dart';
import '../theme/tokens.g.dart';

final _quartierLibre = RegExp(r"^[\p{L}\p{N}][\p{L}\p{N} .'’()-]{1,39}$", unicode: true);

/// Vrai pour un code de la liste ou un nom écrit à la main que le serveur accepte.
bool quartierValide(String? q) => q != null && _quartierLibre.hasMatch(q);

String _simplifier(String s) {
  const de = 'àâäáãéèêëíìîïóòôöõúùûüçñ’', vers = 'aaaaaeeeeiiiiooooouuuucn\'';
  return s.toLowerCase().split('').map((c) => de.contains(c) ? vers[de.indexOf(c)] : c).join();
}

/// Code du quartier écrit s'il est déjà dans la liste (sans tenir compte des accents ni des
/// majuscules), sinon le nom tel quel.
String resoudreQuartier(List<Categorie> liste, String saisi) {
  final nom = saisi.trim().replaceAll(RegExp(r'\s+'), ' ');
  final n = _simplifier(nom);
  for (final q in liste) {
    if ([q.code, q.libelleFr, q.libelleEn].any((x) => _simplifier(x) == n)) return q.code;
  }
  return nom.isEmpty ? nom : nom[0].toUpperCase() + nom.substring(1);
}

/// Choix d'un quartier dans la liste, avec « Autre » qui ouvre un champ à remplir.
/// [onChanged] reçoit un code, le nom écrit, ou une chaîne vide si « Autre » n'est pas rempli.
class ChampQuartier extends StatefulWidget {
  const ChampQuartier({
    super.key,
    required this.quartiers,
    required this.valeur,
    required this.libelle,
    required this.onChanged,
    this.tente = false,
    this.obligatoire = true,
    this.actif = true,
  });

  final List<Categorie> quartiers;
  final String? valeur;
  final String libelle;
  final ValueChanged<String> onChanged;

  /// Vrai après une tentative d'envoi : les erreurs s'affichent.
  final bool tente;
  final bool obligatoire;
  final bool actif;

  @override
  State<ChampQuartier> createState() => _EtatChampQuartier();
}

class _EtatChampQuartier extends State<ChampQuartier> {
  static const _codeAutre = '__autre__';
  late bool _autre = widget.valeur != null && !widget.quartiers.any((q) => q.code == widget.valeur);
  late final _nom = TextEditingController(text: _autre ? widget.valeur : null);

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _autre ? _codeAutre : widget.valeur,
          decoration: InputDecoration(
            labelText: widget.libelle,
            errorText: widget.tente && widget.obligatoire && widget.valeur == null ? l.champRequis : null,
          ),
          items: [
            for (final q in widget.quartiers) DropdownMenuItem(value: q.code, child: Text(q.libelle(l.localeName))),
            DropdownMenuItem(value: _codeAutre, child: Text(l.quartierAutre)),
          ],
          onChanged: !widget.actif
              ? null
              : (v) {
                  if (v == null) return;
                  setState(() => _autre = v == _codeAutre);
                  widget.onChanged(_autre ? resoudreQuartier(widget.quartiers, _nom.text) : v);
                },
        ),
        if (_autre) ...[
          const SizedBox(height: Espace.e12),
          TextField(
            controller: _nom,
            enabled: widget.actif,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            onChanged: (t) => widget.onChanged(resoudreQuartier(widget.quartiers, t)),
            decoration: InputDecoration(
              labelText: l.quartierAutreNom,
              counterText: '',
              errorText: widget.tente && !quartierValide(widget.valeur) ? l.quartierAutreErreur : null,
              errorMaxLines: 2,
            ),
          ),
        ],
      ],
    );
  }
}

/// Demande le nom d'un quartier absent de la liste. Rend un code ou le nom écrit.
Future<String?> demanderAutreQuartier(BuildContext context, List<Categorie> quartiers) =>
    showDialog<String>(context: context, builder: (_) => _DialogueQuartier(quartiers));

class _DialogueQuartier extends StatefulWidget {
  const _DialogueQuartier(this.quartiers);
  final List<Categorie> quartiers;

  @override
  State<_DialogueQuartier> createState() => _EtatDialogueQuartier();
}

class _EtatDialogueQuartier extends State<_DialogueQuartier> {
  final _nom = TextEditingController();
  bool _tente = false;

  @override
  void dispose() {
    _nom.dispose();
    super.dispose();
  }

  void _valider() {
    final q = resoudreQuartier(widget.quartiers, _nom.text);
    if (quartierValide(q)) {
      Navigator.of(context).pop(q);
    } else {
      setState(() => _tente = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l.quartierAutreNom),
      content: TextField(
        controller: _nom,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => _tente ? setState(() {}) : null,
        onSubmitted: (_) => _valider(),
        decoration: InputDecoration(
          labelText: l.filtreQuartier,
          errorText: _tente && !quartierValide(resoudreQuartier(widget.quartiers, _nom.text))
              ? l.quartierAutreErreur
              : null,
          errorMaxLines: 2,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.actionAnnuler)),
        TextButton(onPressed: _valider, child: Text(l.actionEnregistrer)),
      ],
    );
  }
}
