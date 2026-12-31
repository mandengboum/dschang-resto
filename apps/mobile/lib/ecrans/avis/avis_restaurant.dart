import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/avis.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/etoiles.dart';
import '../pro/commun_pro.dart';
import '../restaurateur/etat_restaurateur.dart';
import 'commentaires.dart';
import 'feuilles.dart';

/// Ouvre la feuille de note d'un restaurant, avec la note déjà donnée s'il y en a une.
Future<void> noterRestaurant(
  BuildContext context,
  WidgetRef ref, {
  required String restaurantId,
  required String nom,
  int note = 0,
  Avis? monAvis,
}) async {
  final l = AppLocalizations.of(context);
  final messager = ScaffoldMessenger.of(context);
  final fait = await ouvrirFeuilleNote(
    context,
    intitule: l.avisNoterTitre(nom),
    aide: l.avisNoterAide,
    libelleTexte: l.avisCommentaireFacultatif,
    action: l.avisEnvoyer,
    note: note == 0 ? monAvis?.note ?? 0 : note,
    texteInitial: monAvis?.commentaire,
    onEnvoyer: (n, t) async {
      await ref.read(apiProvider).publierAvis(restaurantId, note: n, commentaire: t);
    },
  );
  if (!fait) return;
  messager
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l.avisMerci)));
  if (!context.mounted) return;
  ref.invalidate(avisRestaurantProvider(restaurantId));
  ref.invalidate(restaurantProvider(restaurantId));
}

/// Avis de son propre restaurant, pour y répondre.
class EcranAvisMonRestaurant extends ConsumerWidget {
  const EcranAvisMonRestaurant({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(monRestaurantProvider);
    return r.value == null
        ? Scaffold(
            backgroundColor: Couleurs.blanc,
            body: Column(
              children: [
                EnTeteSimple(intitule: AppLocalizations.of(context).avisTitre),
                Expanded(
                  child: asynchrone(
                    context,
                    r,
                    () => ref.invalidate(monRestaurantProvider),
                    (_) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          )
        : EcranAvisRestaurant(restaurantId: r.value!.id, gerant: true);
  }
}

/// Notes et commentaires d'un restaurant.
class EcranAvisRestaurant extends ConsumerStatefulWidget {
  const EcranAvisRestaurant({super.key, required this.restaurantId, this.gerant = false});
  final String restaurantId;

  /// Vue du restaurateur : il répond, il ne note pas.
  final bool gerant;

  @override
  ConsumerState<EcranAvisRestaurant> createState() => _EtatAvisRestaurant();
}

class _EtatAvisRestaurant extends ConsumerState<EcranAvisRestaurant> {
  bool _commentaires = false;
  CibleCommentaire? _cible;

  /// Pages suivantes, ajoutées à la première.
  List<Avis> _suite = const [];
  int _page = 1;
  bool _enCours = false;
  int _relectures = 0;

  Future<void> _voirPlus() async {
    setState(() => _enCours = true);
    await executer(context, () async {
      final r = await ref.read(apiProvider).listerAvis(widget.restaurantId, page: _page + 1);
      if (!mounted) return;
      setState(() {
        _page++;
        _suite = [..._suite, ...r.page.elements];
      });
    });
    if (mounted) setState(() => _enCours = false);
  }

  void _relire() {
    setState(() {
      _suite = const [];
      _page = 1;
    });
    ref.invalidate(avisRestaurantProvider(widget.restaurantId));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final avis = ref.watch(avisRestaurantProvider(widget.restaurantId));
    final nom = ref.watch(restaurantProvider(widget.restaurantId)).value?.nom;
    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: Column(
        children: [
          EnTeteSimple(intitule: l.avisTitre, sousTitre: nom),
          Expanded(
            child: asynchrone(context, avis, _relire, (p) {
              return RefreshIndicator(
                onRefresh: () async {
                  _relire();
                  setState(() => _relectures++);
                  await ref.read(avisRestaurantProvider(widget.restaurantId).future);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e32),
                  children: [
                    if (p.noteMoyenne != null) ...[_Resume(page: p), const SizedBox(height: Espace.e16)],
                    if (!widget.gerant) _maNote(l, p, nom ?? ''),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: false, label: Text(l.avisNotes)),
                        ButtonSegment(value: true, label: Text(l.avisCommentaires)),
                      ],
                      selected: {_commentaires},
                      onSelectionChanged: (s) => setState(() => _commentaires = s.first),
                    ),
                    const SizedBox(height: Espace.e16),
                    if (_commentaires) ..._listeCommentaires(l) else ..._listeNotes(l, p),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _maNote(AppLocalizations l, PageAvis p, String nom) {
    final a = p.monAvis;
    if (a?.statut == StatutAvis.masque) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Espace.e16),
        child: Text(l.avisRetire, style: texte(14, couleur: Couleurs.pimentTexte)),
      );
    }
    if (a == null && !p.peutNoter) {
      return Padding(
        padding: const EdgeInsets.only(bottom: Espace.e16),
        child: Text(l.erreurCommandeRequise, style: texte(13, couleur: Couleurs.gris)),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: Espace.e16),
      child: OutlinedButton.icon(
        onPressed: () async {
          await noterRestaurant(context, ref, restaurantId: widget.restaurantId, nom: nom, monAvis: a);
          if (mounted) _relire();
        },
        icon: const Icon(Icons.star_outline_rounded),
        label: Text(a == null ? l.avisNoter : l.avisModifierNote),
      ),
    );
  }

  List<Widget> _listeNotes(AppLocalizations l, PageAvis p) {
    final vus = <String>{};
    final tous = [...p.page.elements, ..._suite].where((a) => vus.add(a.id)).toList();
    if (tous.isEmpty) {
      return [VidePro(icone: Icons.star_outline_rounded, titreVide: l.avisVide, aide: l.avisVideAide)];
    }
    return [
      for (final a in tous) _LigneAvis(avis: a, gerant: widget.gerant, onChange: _relire),
      if (_page * p.page.taillePage < p.page.total)
        Align(
          child: TextButton(onPressed: _enCours ? null : _voirPlus, child: Text(l.adminVoirPlus)),
        ),
    ];
  }

  List<Widget> _listeCommentaires(AppLocalizations l) => [
    Wrap(
      spacing: Espace.e8,
      children: [
        for (final (c, libelle) in [
          (null, l.commentaireTous),
          (CibleCommentaire.plat, l.commentairePlats),
          (CibleCommentaire.livraison, l.commentaireLivraison),
        ])
          Puce(libelle: libelle, active: c == _cible, onTap: () => setState(() => _cible = c)),
      ],
    ),
    const SizedBox(height: Espace.e16),
    FilCommentaires(
      key: ValueKey((_cible, _relectures)),
      restaurantId: widget.restaurantId,
      cible: _cible,
      lectureSeule: widget.gerant,
    ),
  ];
}

/// Moyenne en grand et barres de répartition.
class _Resume extends StatelessWidget {
  const _Resume({required this.page});
  final PageAvis page;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final total = page.repartition.values.fold(0, (s, n) => s + n);
    return Row(
      children: [
        Column(
          children: [
            Text(NumberFormat('0.0', l.localeName).format(page.noteMoyenne), style: titre(40, graisse: 800)),
            Etoiles(note: page.noteMoyenne!.round()),
            const SizedBox(height: Espace.e4),
            Text(l.nombreAvis(total), style: texte(13, couleur: Couleurs.gris)),
          ],
        ),
        const SizedBox(width: Espace.e24),
        Expanded(
          child: Column(
            children: [
              for (var n = 5; n >= 1; n--)
                Semantics(
                  label: '${l.avisEtoiles(n)} : ${page.repartition[n] ?? 0}',
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          SizedBox(width: 12, child: Text('$n', style: texte(13, graisse: 600))),
                          const SizedBox(width: Espace.e8),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(Rayons.pilule),
                              child: LinearProgressIndicator(
                                value: total == 0 ? 0 : (page.repartition[n] ?? 0) / total,
                                minHeight: 8,
                                backgroundColor: Couleurs.brume,
                                color: couleurEtoile,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _LigneAvis extends ConsumerWidget {
  const _LigneAvis({required this.avis, required this.gerant, required this.onChange});
  final Avis avis;
  final bool gerant;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final a = avis;
    final nom = a.clientNom ?? l.roleClient;
    final moi = ref.watch(sessionProvider.select((s) => s.utilisateur?.id));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: Espace.e12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Couleurs.ligne)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(nom: nom, taille: 36),
              const SizedBox(width: Espace.e12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(nom, style: texte(15, graisse: 700)),
                    Row(
                      children: [
                        Etoiles(note: a.note, taille: 16),
                        const SizedBox(width: Espace.e8),
                        Flexible(
                          child: Text(ilYA(l, a.creeLe), style: texte(12, couleur: Couleurs.gris)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (a.clientId != moi)
                IconButton(
                  tooltip: l.signalerAction,
                  icon: const Icon(Icons.flag_outlined, size: 20, color: Couleurs.gris),
                  onPressed: () => ouvrirSignalement(context, TypeContenuAvis.avis, a.id),
                ),
            ],
          ),
          if (a.commentaire != null) ...[const SizedBox(height: Espace.e8), Text(a.commentaire!, style: texte(15))],
          if (a.reponse != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: Espace.e8),
              padding: const EdgeInsets.all(Espace.e12),
              decoration: BoxDecoration(color: Couleurs.indigoClair, borderRadius: BorderRadius.circular(Rayons.champ)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.avisReponseDe, style: texte(12, graisse: 700, couleur: Couleurs.indigo)),
                  Text(a.reponse!.texte, style: texte(14)),
                ],
              ),
            ),
          if (gerant)
            TextButton(
              onPressed: () async {
                final r = await ouvrirFeuilleTexte<Avis>(
                  context,
                  intitule: l.commentaireRepondreA(nom),
                  texteInitial: a.reponse?.texte,
                  onEnvoyer: (t) => ref.read(apiProvider).repondreAvis(a.id, t),
                );
                if (r != null && context.mounted) onChange();
              },
              child: Text(a.reponse == null ? l.commentaireRepondre : l.actionModifier),
            ),
        ],
      ),
    );
  }
}

/// Après une commande livrée ou servie : noter le restaurant, commenter un plat ou la livraison.
class BlocAvisCommande extends ConsumerWidget {
  const BlocAvisCommande({super.key, required this.commande});
  final Commande commande;

  Future<void> _commenter(BuildContext context, WidgetRef ref, String sujet, {String? platId}) async {
    final l = AppLocalizations.of(context);
    final messager = ScaffoldMessenger.of(context);
    final c = await ouvrirFeuilleTexte<Commentaire>(
      context,
      intitule: l.commentaireSur(sujet),
      onEnvoyer: (t) => ref
          .read(apiProvider)
          .publierCommentaire(
            commande.restaurantId,
            texte: t,
            cible: platId == null ? CibleCommentaire.livraison : CibleCommentaire.plat,
            platId: platId,
          ),
    );
    if (c == null) return;
    messager
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.commentairePublie)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = commande;
    final p = ref.watch(avisRestaurantProvider(c.restaurantId)).value;
    // Tant qu'on ne sait pas s'il y a déjà une note, on ne propose pas d'en écraser une.
    if (p == null) return const SizedBox.shrink();
    final a = p.monAvis;
    final nom = c.restaurantNom ?? '';
    return Container(
      margin: const EdgeInsets.only(top: Espace.e16),
      padding: const EdgeInsets.all(Espace.e14),
      decoration: BoxDecoration(
        border: Border.all(color: Couleurs.ligne),
        borderRadius: BorderRadius.circular(Rayons.carte),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.avisSuiviTitre, textAlign: TextAlign.center, style: texte(16, graisse: 700)),
          if (a?.statut == StatutAvis.masque)
            Text(
              l.avisRetire,
              textAlign: TextAlign.center,
              style: texte(13, couleur: Couleurs.pimentTexte),
            )
          else ...[
            Text(
              a == null ? l.avisSuiviAide(nom) : l.avisVotreNote,
              textAlign: TextAlign.center,
              style: texte(13, couleur: Couleurs.gris),
            ),
            ChoixEtoiles(
              note: a?.note ?? 0,
              onChoisir: (n) =>
                  noterRestaurant(context, ref, restaurantId: c.restaurantId, nom: nom, note: n, monAvis: a),
            ),
          ],
          const SizedBox(height: Espace.e8),
          Text(l.avisSuiviCommenter, style: texte(13, couleur: Couleurs.gris)),
          const SizedBox(height: Espace.e8),
          Wrap(
            spacing: Espace.e8,
            runSpacing: Espace.e8,
            children: [
              for (final MapEntry(key: id, value: plat) in {for (final x in c.lignes) x.platId: x.nom}.entries)
                Puce(
                  libelle: plat,
                  onTap: () => _commenter(context, ref, plat, platId: id),
                ),
              if (c.statut == StatutCommande.livree)
                Puce(libelle: l.avisLaLivraison, onTap: () => _commenter(context, ref, l.avisLaLivraison)),
            ],
          ),
        ],
      ),
    );
  }
}
