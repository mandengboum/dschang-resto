import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/etoiles.dart';

/// En dessous de cette note, le restaurant explique sa note au livreur (même règle côté serveur).
const noteSansExplication = 3;

Future<T?> _feuille<T>(BuildContext context, Widget contenu) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
        child: contenu,
      ),
    ),
  ),
);

/// Feuille « étoiles + texte ». [onEnvoyer] parle au serveur ; une erreur reste affichée dans la feuille.
/// Renvoie vrai si la note est enregistrée.
Future<bool> ouvrirFeuilleNote(
  BuildContext context, {
  required String intitule,
  required String aide,
  required String libelleTexte,
  required String action,
  required Future<void> Function(int note, String? texte) onEnvoyer,
  int note = 0,
  String? texteInitial,
  String? explicationRequise,
  List<String> Function(int note)? rapides,
}) async =>
    await _feuille<bool>(
      context,
      _FeuilleNote(
        intitule: intitule,
        aide: aide,
        libelleTexte: libelleTexte,
        action: action,
        onEnvoyer: onEnvoyer,
        note: note,
        texteInitial: texteInitial,
        explicationRequise: explicationRequise,
        rapides: rapides,
      ),
    ) ??
    false;

class _FeuilleNote extends StatefulWidget {
  const _FeuilleNote({
    required this.intitule,
    required this.aide,
    required this.libelleTexte,
    required this.action,
    required this.onEnvoyer,
    required this.note,
    this.texteInitial,
    this.explicationRequise,
    this.rapides,
  });
  final String intitule;
  final String aide;
  final String libelleTexte;
  final String action;
  final Future<void> Function(int note, String? texte) onEnvoyer;
  final int note;
  final String? texteInitial;

  /// Message affiché si la note est basse sans texte ; `null` : le texte est toujours facultatif.
  final String? explicationRequise;
  final List<String> Function(int note)? rapides;

  @override
  State<_FeuilleNote> createState() => _EtatFeuilleNote();
}

class _EtatFeuilleNote extends State<_FeuilleNote> {
  late int _note = widget.note;
  late final _texte = TextEditingController(text: widget.texteInitial);
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final l = AppLocalizations.of(context);
    final saisi = _texte.text.trim();
    if (widget.explicationRequise != null && _note < noteSansExplication && saisi.isEmpty) {
      return setState(() => _erreur = widget.explicationRequise);
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await widget.onEnvoyer(_note, saisi.isEmpty ? null : saisi);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rapides = _note == 0 ? const <String>[] : widget.rapides?.call(_note) ?? const <String>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.intitule, style: titre(Typo.section)),
        const SizedBox(height: Espace.e4),
        Text(widget.aide, style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        ChoixEtoiles(note: _note, onChoisir: (n) => setState(() => _note = n)),
        SizedBox(
          height: 22,
          child: Text(motEtoiles(l, _note), textAlign: TextAlign.center, style: texte(14, graisse: 700)),
        ),
        if (rapides.isNotEmpty) ...[
          const SizedBox(height: Espace.e8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Espace.e8,
            runSpacing: Espace.e8,
            children: [
              for (final m in rapides)
                Puce(libelle: m, active: _texte.text == m, onTap: () => setState(() => _texte.text = m)),
            ],
          ),
        ],
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _texte,
          maxLength: 500,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: widget.libelleTexte, alignLabelWithHint: true),
        ),
        _Erreur(_erreur),
        const SizedBox(height: Espace.e8),
        ElevatedButton(onPressed: _note == 0 || _enCours ? null : _envoyer, child: Text(widget.action)),
      ],
    );
  }
}

/// Feuille d'écriture d'un commentaire ou d'une réponse. Renvoie ce que [onEnvoyer] a renvoyé.
Future<T?> ouvrirFeuilleTexte<T extends Object>(
  BuildContext context, {
  required String intitule,
  required Future<T> Function(String texte) onEnvoyer,
  String? texteInitial,
}) => _feuille<T>(context, _FeuilleTexte<T>(intitule: intitule, onEnvoyer: onEnvoyer, texteInitial: texteInitial));

class _FeuilleTexte<T extends Object> extends StatefulWidget {
  const _FeuilleTexte({required this.intitule, required this.onEnvoyer, this.texteInitial});
  final String intitule;
  final Future<T> Function(String texte) onEnvoyer;
  final String? texteInitial;

  @override
  State<_FeuilleTexte<T>> createState() => _EtatFeuilleTexte<T>();
}

class _EtatFeuilleTexte<T extends Object> extends State<_FeuilleTexte<T>> {
  late final _texte = TextEditingController(text: widget.texteInitial);
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  Future<void> _envoyer() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final r = await widget.onEnvoyer(_texte.text.trim());
      if (mounted) Navigator.of(context).pop(r);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.intitule, style: titre(Typo.section)),
        const SizedBox(height: Espace.e4),
        Text(l.commentaireAide, style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e12),
        TextField(
          controller: _texte,
          autofocus: true,
          maxLength: 1000,
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: l.commentaireTexte, alignLabelWithHint: true),
        ),
        _Erreur(_erreur),
        const SizedBox(height: Espace.e8),
        ElevatedButton(onPressed: _texte.text.trim().isEmpty || _enCours ? null : _envoyer, child: Text(l.avisEnvoyer)),
      ],
    );
  }
}

String libelleSignalement(AppLocalizations l, MotifSignalement m) => switch (m) {
  MotifSignalement.insulte => l.signalerInsulte,
  MotifSignalement.mensonge => l.signalerMensonge,
  MotifSignalement.publicite => l.signalerPublicite,
  MotifSignalement.donneePersonnelle => l.signalerDonnee,
  MotifSignalement.autre => l.signalerAutre,
};

/// Signaler un contenu à l'admin ; pour un livreur, contester sa note.
Future<void> ouvrirSignalement(BuildContext context, TypeContenuAvis type, String contenuId) =>
    _feuille<void>(context, _FeuilleSignalement(type: type, contenuId: contenuId));

class _FeuilleSignalement extends ConsumerStatefulWidget {
  const _FeuilleSignalement({required this.type, required this.contenuId});
  final TypeContenuAvis type;
  final String contenuId;

  @override
  ConsumerState<_FeuilleSignalement> createState() => _EtatFeuilleSignalement();
}

class _EtatFeuilleSignalement extends ConsumerState<_FeuilleSignalement> {
  bool _enCours = false;
  bool _envoye = false;
  String? _erreur;

  Future<void> _envoyer(MotifSignalement m) async {
    final l = AppLocalizations.of(context);
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      await ref.read(apiProvider).signalerContenu(widget.type, widget.contenuId, m);
      if (mounted) setState(() => _envoye = true);
    } catch (e) {
      if (mounted) setState(() => _erreur = messageErreur(l, e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final conteste = widget.type == TypeContenuAvis.noteLivreur;
    if (_envoye) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.check_circle_outline_rounded, size: 40, color: Couleurs.feuilleTexte),
          const SizedBox(height: Espace.e12),
          Text(l.signalerMerci, textAlign: TextAlign.center, style: texte(16, graisse: 600)),
          const SizedBox(height: Espace.e16),
          ElevatedButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.actionCompris)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(conteste ? l.mesNotesContesterTitre : l.signalerTitre, style: titre(Typo.section)),
        const SizedBox(height: Espace.e4),
        Text(conteste ? l.mesNotesContesterAide : l.signalerAide, style: texte(13, couleur: Couleurs.gris)),
        const SizedBox(height: Espace.e8),
        for (final m in MotifSignalement.values)
          if (!conteste || !const {MotifSignalement.publicite, MotifSignalement.donneePersonnelle}.contains(m))
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(libelleSignalement(l, m), style: texte(15)),
              trailing: const Icon(Icons.chevron_right_rounded, color: Couleurs.gris),
              enabled: !_enCours,
              onTap: () => _envoyer(m),
            ),
        _Erreur(_erreur),
      ],
    );
  }
}

class _Erreur extends StatelessWidget {
  const _Erreur(this.message);
  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const SizedBox.shrink()
      : Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(top: Espace.e8),
            child: Text(message!, style: texte(14, graisse: 600, couleur: Couleurs.pimentTexte)),
          ),
        );
}
