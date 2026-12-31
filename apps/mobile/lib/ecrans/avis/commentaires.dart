import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../pro/commun_pro.dart' show Avatar, ilYA;
import 'feuilles.dart';

/// Fil de commentaires d'un plat, de la livraison ou de tout le restaurant, avec réponses et « J'aime ».
/// À placer dans une page qui défile. Donner une clé différente à chaque filtre.
class FilCommentaires extends ConsumerStatefulWidget {
  const FilCommentaires({
    super.key,
    required this.restaurantId,
    this.cible,
    this.platId,
    this.sujet,
    this.lectureSeule = false,
  });
  final String restaurantId;
  final CibleCommentaire? cible;
  final String? platId;

  /// Ce que l'on commente, dans le titre de la feuille d'écriture (nom du plat).
  final String? sujet;

  /// Côté restaurant : pas de nouveau commentaire sur soi-même, seulement des réponses.
  final bool lectureSeule;

  @override
  ConsumerState<FilCommentaires> createState() => _EtatFil();
}

class _EtatFil extends ConsumerState<FilCommentaires> {
  List<Commentaire>? _elements;
  int _page = 0;
  bool _suite = false;
  bool _enCours = false;
  bool _peutCommenter = false;
  Object? _erreur;

  @override
  void initState() {
    super.initState();
    _charger();
  }

  Future<void> _charger() async {
    if (_enCours) return;
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final r = await ref
          .read(apiProvider)
          .listerCommentaires(widget.restaurantId, cible: widget.cible, platId: widget.platId, page: _page + 1);
      if (!mounted) return;
      setState(() {
        final deja = {for (final c in _elements ?? const <Commentaire>[]) c.id};
        // Un commentaire publié entre deux pages décale la suite : on ne le montre pas deux fois.
        _elements = [...?_elements, ...r.page.elements.where((c) => !deja.contains(c.id))];
        _page++;
        _suite = r.page.aSuite;
        _peutCommenter = r.peutCommenter;
      });
    } catch (e) {
      if (mounted) setState(() => _erreur = e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Remplace un commentaire ou une réponse ; [f] renvoie `null` pour l'enlever.
  void _changer(String id, Commentaire? Function(Commentaire) f) {
    if (!mounted) return;
    setState(() {
      _elements = [
        for (final c in _elements!)
          if (c.id == id) ?f(c) else c.avec(reponses: [for (final r in c.reponses) ?(r.id == id ? f(r) : r)]),
      ];
    });
  }

  Future<void> _agir(Future<void> Function() action) async {
    setState(() => _erreur = null);
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _erreur = e);
    }
  }

  Future<void> _ecrire() async {
    final l = AppLocalizations.of(context);
    final c = await ouvrirFeuilleTexte<Commentaire>(
      context,
      intitule: l.commentaireSur(widget.sujet ?? l.avisLaLivraison),
      onEnvoyer: (t) => ref
          .read(apiProvider)
          .publierCommentaire(widget.restaurantId, texte: t, cible: widget.cible, platId: widget.platId),
    );
    if (c != null && mounted) setState(() => _elements = [c, ..._elements!]);
  }

  Future<void> _repondre(Commentaire racine, Commentaire a) async {
    final l = AppLocalizations.of(context);
    final r = await ouvrirFeuilleTexte<Commentaire>(
      context,
      intitule: l.commentaireRepondreA(a.auteurNom ?? l.commentaireAnonyme),
      onEnvoyer: (t) => ref.read(apiProvider).publierCommentaire(widget.restaurantId, texte: t, parentId: a.id),
    );
    if (r != null) _changer(racine.id, (c) => c.avec(reponses: [...c.reponses, r]));
  }

  Future<void> _corriger(Commentaire c) async {
    final r = await ouvrirFeuilleTexte<Commentaire>(
      context,
      intitule: AppLocalizations.of(context).commentaireModifier,
      texteInitial: c.texte,
      onEnvoyer: (t) => ref.read(apiProvider).corrigerCommentaire(c.id, t),
    );
    if (r != null) _changer(c.id, (x) => x.avec(texte: r.texte, modifie: true));
  }

  Future<void> _supprimer(Commentaire c) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(l.commentaireSupprimerTitre),
        content: c.reponses.isEmpty ? null : Text(l.commentaireSupprimerAide),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: Text(l.actionAnnuler)),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
            onPressed: () => Navigator.of(d).pop(true),
            child: Text(l.commentaireSupprimer),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _agir(() async {
      await ref.read(apiProvider).supprimerCommentaire(c.id);
      _changer(c.id, (_) => null);
    });
  }

  /// Le cœur change tout de suite ; il revient en arrière si le serveur refuse.
  Future<void> _aimer(Commentaire c) async {
    final aime = !c.jaime;
    void poser(bool v) => _changer(c.id, (x) => x.avec(jaime: v, nombreJaime: x.nombreJaime + (v ? 1 : -1)));
    poser(aime);
    await _agir(() async {
      try {
        final api = ref.read(apiProvider);
        await (aime ? api.aimerCommentaire(c.id) : api.nePlusAimerCommentaire(c.id));
      } catch (_) {
        poser(!aime);
        rethrow;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final elements = _elements;
    final moi = ref.watch(sessionProvider.select((s) => s.utilisateur?.id));
    final invite = widget.lectureSeule || _peutCommenter
        ? null
        : widget.platId != null
        ? l.commentaireCommanderPlat
        : widget.cible == CibleCommentaire.livraison
        ? l.commentaireRecevoirLivraison
        : l.commentaireOuvrirPlat;

    _BulleCommentaire bulle(Commentaire racine, Commentaire c) => _BulleCommentaire(
      key: ValueKey(c.id),
      commentaire: c,
      montrerSujet: widget.platId == null && c.parentId == null,
      aMoi: c.auteurId == moi,
      onAimer: () => _aimer(c),
      onRepondre: () => _repondre(racine, c),
      onModifier: () => _corriger(c),
      onSupprimer: () => _supprimer(c),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_erreur != null) BlocErreur(message: messageErreur(l, _erreur!), onReessayer: _charger),
        if (elements == null && _erreur == null)
          const Padding(
            padding: EdgeInsets.all(Espace.e24),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (elements != null) ...[
          if (_peutCommenter && !widget.lectureSeule)
            Padding(
              padding: const EdgeInsets.only(bottom: Espace.e12),
              child: Material(
                color: Couleurs.brume,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: _ecrire,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Espace.e16, vertical: Espace.e14),
                    child: Row(
                      children: [
                        const Icon(Icons.edit_outlined, size: 18, color: Couleurs.indigo),
                        const SizedBox(width: Espace.e8),
                        Expanded(
                          child: Text(l.commentaireEcrire, style: texte(15, couleur: Couleurs.gris)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else if (invite != null)
            Padding(
              padding: const EdgeInsets.only(bottom: Espace.e12),
              child: Text(invite, style: texte(13, couleur: Couleurs.gris)),
            ),
          if (elements.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Espace.e12),
              child: Text(l.commentaireVide, style: texte(15)),
            ),
          for (final c in elements) ...[
            bulle(c, c),
            _Reponses(key: ValueKey('reponses-${c.id}'), enfants: [for (final r in c.reponses) bulle(c, r)]),
            const SizedBox(height: Espace.e12),
          ],
          if (_suite)
            Align(
              child: TextButton(onPressed: _enCours ? null : _charger, child: Text(l.adminVoirPlus)),
            ),
        ],
      ],
    );
  }
}

/// Réponses en retrait ; au-delà de deux, les plus anciennes se déplient.
class _Reponses extends StatefulWidget {
  const _Reponses({super.key, required this.enfants});
  final List<Widget> enfants;

  @override
  State<_Reponses> createState() => _EtatReponses();
}

class _EtatReponses extends State<_Reponses> {
  static const _visibles = 2;
  bool _tout = false;

  @override
  Widget build(BuildContext context) {
    final caches = _tout ? 0 : (widget.enfants.length - _visibles).clamp(0, widget.enfants.length);
    return Padding(
      padding: const EdgeInsets.only(left: 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (caches > 0)
            TextButton(
              onPressed: () => setState(() => _tout = true),
              child: Text(AppLocalizations.of(context).commentaireVoirReponses(caches)),
            ),
          ...widget.enfants.skip(caches),
        ],
      ),
    );
  }
}

enum _Option { modifier, supprimer, signaler }

class _BulleCommentaire extends StatelessWidget {
  const _BulleCommentaire({
    super.key,
    required this.commentaire,
    required this.montrerSujet,
    required this.aMoi,
    required this.onAimer,
    required this.onRepondre,
    required this.onModifier,
    required this.onSupprimer,
  });
  final Commentaire commentaire;
  final bool montrerSujet;
  final bool aMoi;
  final VoidCallback onAimer;
  final VoidCallback onRepondre;
  final VoidCallback onModifier;
  final VoidCallback onSupprimer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = commentaire;
    final nom = c.auteurNom ?? l.commentaireAnonyme;
    final style = TextButton.styleFrom(
      minimumSize: const Size(44, 40),
      padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
      foregroundColor: Couleurs.gris,
      textStyle: texte(13, graisse: 700),
    );
    return Padding(
      padding: const EdgeInsets.only(top: Espace.e8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Avatar(nom: nom, taille: 36),
          const SizedBox(width: Espace.e8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(Espace.e12, Espace.e8, Espace.e4, Espace.e12),
                  decoration: BoxDecoration(
                    color: c.parRestaurant ? Couleurs.indigoClair : Couleurs.brume,
                    borderRadius: BorderRadius.circular(Rayons.carte),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: Espace.e8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(nom, style: texte(14, graisse: 700)),
                                if (c.parRestaurant)
                                  Text(
                                    l.commentaireRestaurant,
                                    style: texte(12, graisse: 700, couleur: Couleurs.indigo),
                                  ),
                              ],
                            ),
                            if (montrerSujet)
                              Text(
                                c.cible == CibleCommentaire.plat ? c.platNom ?? l.commentairePlats : l.avisLaLivraison,
                                style: texte(12, graisse: 600, couleur: Couleurs.gris),
                              ),
                            const SizedBox(height: 2),
                            Text(c.texte, style: texte(15)),
                          ],
                        ),
                      ),
                      PopupMenuButton<_Option>(
                        tooltip: l.commentaireOptions,
                        icon: const Icon(Icons.more_horiz_rounded, size: 20, color: Couleurs.gris),
                        onSelected: (o) => switch (o) {
                          _Option.modifier => onModifier(),
                          _Option.supprimer => onSupprimer(),
                          _Option.signaler => ouvrirSignalement(context, TypeContenuAvis.commentaire, c.id),
                        },
                        itemBuilder: (_) => [
                          if (aMoi) ...[
                            PopupMenuItem(value: _Option.modifier, child: Text(l.actionModifier)),
                            PopupMenuItem(value: _Option.supprimer, child: Text(l.commentaireSupprimer)),
                          ] else
                            PopupMenuItem(value: _Option.signaler, child: Text(l.signalerAction)),
                        ],
                      ),
                    ],
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
                      child: Text(
                        [ilYA(l, c.creeLe), if (c.modifie) l.commentaireModifie].join(' · '),
                        style: texte(12, couleur: Couleurs.gris),
                      ),
                    ),
                    Semantics(
                      selected: c.jaime,
                      child: TextButton(
                        style: c.jaime
                            ? style.copyWith(foregroundColor: const WidgetStatePropertyAll(Couleurs.indigo))
                            : style,
                        onPressed: onAimer,
                        child: Text(l.commentaireJaime),
                      ),
                    ),
                    TextButton(style: style, onPressed: onRepondre, child: Text(l.commentaireRepondre)),
                    if (c.nombreJaime > 0)
                      Semantics(
                        label: l.commentaireNombreJaime(c.nombreJaime),
                        child: ExcludeSemantics(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.thumb_up_alt_rounded, size: 14, color: Couleurs.indigo),
                              const SizedBox(width: Espace.e4),
                              Text('${c.nombreJaime}', style: texte(13, couleur: Couleurs.gris)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
