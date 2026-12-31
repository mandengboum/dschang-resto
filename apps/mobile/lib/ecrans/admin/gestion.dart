import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/donnees_client.dart' show categoriesProvider;
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../client/commun_client.dart' show libelleDe;
import '../pro/commun_pro.dart';
import '../restaurateur/livreurs.dart' show LigneLivreur;
import 'tableau.dart';
import 'utilisateurs.dart';

String libelleStatutRestaurant(AppLocalizations l, StatutRestaurant s) => switch (s) {
  StatutRestaurant.enAttente => l.adminEnAttente,
  StatutRestaurant.valide => l.adminValides,
  StatutRestaurant.suspendu => l.adminSuspendus,
  StatutRestaurant.refuse => l.adminRefuses,
};

/// 31 · Restaurants à valider, validés, suspendus ou refusés.
class EcranRestaurantsAdmin extends ConsumerStatefulWidget {
  const EcranRestaurantsAdmin({super.key});

  @override
  ConsumerState<EcranRestaurantsAdmin> createState() => _EtatRestaurantsAdmin();
}

class _EtatRestaurantsAdmin extends ConsumerState<EcranRestaurantsAdmin> {
  StatutRestaurant _statut = StatutRestaurant.enAttente;

  Future<void> _decider(Restaurant r, StatutRestaurant d) async {
    final l = AppLocalizations.of(context);
    String? motif;
    if (d != StatutRestaurant.valide) {
      motif = await demanderMotif(
        context,
        intitule: d == StatutRestaurant.refuse ? l.adminRefuserTitre(r.nom) : l.adminSuspendreTitre(r.nom),
        rapides: [l.adminMotifPieces, l.adminMotifAdresse, l.adminMotifPlaintes],
      );
      if (motif == null || !mounted) return;
    }
    await executer(context, () async {
      await ref.read(apiProvider).deciderRestaurant(r.id, d, motif: motif);
      ref.invalidate(restaurantsAdminProvider);
    }, succes: l.adminDecisionEnregistree);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final liste = ref.watch(restaurantsAdminProvider(_statut));
    final enAttente = ref.watch(restaurantsAdminProvider(StatutRestaurant.enAttente)).value?.length;
    final cat = ref.watch(categoriesProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitreEcranPro(intitule: l.adminRestaurantsTitre),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            children: [
              for (final s in StatutRestaurant.values) ...[
                Puce(
                  libelle: s == StatutRestaurant.enAttente && enAttente != null
                      ? '${libelleStatutRestaurant(l, s)} · $enAttente'
                      : libelleStatutRestaurant(l, s),
                  active: s == _statut,
                  onTap: () => setState(() => _statut = s),
                ),
                const SizedBox(width: Espace.e8),
              ],
            ],
          ),
        ),
        Expanded(
          child: asynchrone(context, liste, () => ref.invalidate(restaurantsAdminProvider(_statut)), (rs) {
            if (rs.isEmpty) {
              return ListView(
                children: [
                  VidePro(
                    icone: Icons.storefront_outlined,
                    titreVide: l.adminRestaurantsVide,
                    aide: l.adminRestaurantsVideAide,
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                for (final r in rs)
                  CartePro(
                    miseEnAvant: r.statut == StatutRestaurant.enAttente,
                    enfant: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Visuel(url: r.photoUrl, largeur: 56, hauteur: 56, rayon: 12, graine: r.nom),
                            const SizedBox(width: Espace.e12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.nom, style: texte(16, graisse: 700)),
                                  Meta([
                                    libelleDe(cat?.quartiers, r.quartier, l.localeName),
                                    for (final c in r.cuisines.take(2)) libelleDe(cat?.cuisines, c, l.localeName),
                                  ]),
                                  if (r.adresse != null) Text(r.adresse!, style: texte(13, couleur: Couleurs.gris)),
                                  if (r.telephone != null) Text(r.telephone!, style: texte(13, couleur: Couleurs.gris)),
                                  Text(l.adminNiu(r.niu ?? 'NA'), style: texte(13, couleur: Couleurs.gris)),
                                  // Information sensible : l'admin voit si elle est fournie, pas le numéro.
                                  Text(switch (r.responsable.numeroCni) {
                                    null || 'NA' => l.adminCniNa,
                                    _ => l.adminCniFournie,
                                  }, style: texte(13, couleur: Couleurs.gris)),
                                  Text(
                                    switch (r.rccm) {
                                      null => l.adminRccmVide,
                                      'NA' => l.adminRccmNa,
                                      final v => l.adminRccm(v),
                                    },
                                    style: texte(
                                      13,
                                      graisse: r.rccm == 'NA' ? 600 : 400,
                                      couleur: r.rccm == 'NA' ? Couleurs.pimentTexte : Couleurs.gris,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Espace.e12),
                        switch (r.statut) {
                          StatutRestaurant.enAttente => PaireBoutons(
                            secondaire: l.actionRefuser,
                            onSecondaire: () => _decider(r, StatutRestaurant.refuse),
                            principal: l.adminValider,
                            onPrincipal: () => _decider(r, StatutRestaurant.valide),
                          ),
                          StatutRestaurant.valide => PaireBoutons(
                            secondaire: l.adminSuspendre,
                            secondaireDanger: true,
                            onSecondaire: () => _decider(r, StatutRestaurant.suspendu),
                            principal: l.adminVoirAvis,
                            onPrincipal: () => _voirAvis(r),
                          ),
                          _ => PaireBoutons(
                            principal: l.adminReactiver,
                            onPrincipal: () => _decider(r, StatutRestaurant.valide),
                          ),
                        },
                      ],
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Future<void> _voirAvis(Restaurant r) async {
    final avis = await ref.read(apiProvider).listerAvisAdmin(restaurantId: r.id);
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
            children: [
              Text(r.nom, style: titre(Typo.section)),
              const SizedBox(height: Espace.e8),
              if (avis.isEmpty) Text(l.adminAvisVide, style: texte(14, couleur: Couleurs.gris)),
              for (final a in avis) _CarteAvis(avis: a, restaurantNom: r.nom),
            ],
          ),
        ),
      ),
    );
  }
}

/// 32 · Comptes : utilisateurs (recherche, suspension), livreurs à valider et avis à modérer.
enum SegmentComptes { utilisateurs, livreurs, avis }

/// Segment ouvert dans Comptes ; le tableau de bord l'oriente vers les livreurs à valider.
class ControleurSegmentComptes extends Notifier<SegmentComptes> {
  @override
  SegmentComptes build() => SegmentComptes.utilisateurs;
  void choisir(SegmentComptes s) => state = s;
}

final segmentComptesProvider = NotifierProvider<ControleurSegmentComptes, SegmentComptes>(ControleurSegmentComptes.new);

class EcranComptesAdmin extends ConsumerStatefulWidget {
  const EcranComptesAdmin({super.key});

  @override
  ConsumerState<EcranComptesAdmin> createState() => _EtatComptesAdmin();
}

class _EtatComptesAdmin extends ConsumerState<EcranComptesAdmin> {
  StatutLivreur _statut = StatutLivreur.enAttente;

  Future<void> _decider(Livreur lv, StatutLivreur d) async {
    final l = AppLocalizations.of(context);
    String? motif;
    if (d != StatutLivreur.valide) {
      motif = await demanderMotif(
        context,
        intitule: l.adminRefuserTitre(lv.nom),
        rapides: [l.adminMotifPieceIllisible, l.adminMotifPlaintes],
      );
      if (motif == null || !mounted) return;
    }
    await executer(context, () async {
      await ref.read(apiProvider).deciderLivreur(lv.id, d, motif: motif);
      ref.invalidate(livreursAdminProvider);
    }, succes: l.adminDecisionEnregistree);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final segment = ref.watch(segmentComptesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TitreEcranPro(intitule: l.adminComptesTitre),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
          child: SegmentedButton<SegmentComptes>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: SegmentComptes.utilisateurs, label: Text(l.adminUtilisateurs)),
              ButtonSegment(value: SegmentComptes.livreurs, label: Text(l.adminLivreurs)),
              ButtonSegment(value: SegmentComptes.avis, label: Text(l.adminAvis)),
            ],
            selected: {segment},
            onSelectionChanged: (s) => ref.read(segmentComptesProvider.notifier).choisir(s.first),
          ),
        ),
        const SizedBox(height: Espace.e12),
        Expanded(
          child: switch (segment) {
            SegmentComptes.utilisateurs => const ListeUtilisateursAdmin(),
            SegmentComptes.livreurs => _listeLivreurs(l),
            SegmentComptes.avis => _listeAvis(l),
          },
        ),
      ],
    );
  }

  Widget _listeLivreurs(AppLocalizations l) {
    final liste = ref.watch(livreursAdminProvider(_statut));
    final statuts = [StatutLivreur.enAttente, StatutLivreur.valide, StatutLivreur.suspendu];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
          child: Wrap(
            spacing: Espace.e8,
            children: [
              for (final s in statuts)
                Puce(
                  libelle: switch (s) {
                    StatutLivreur.enAttente => l.adminEnAttente,
                    StatutLivreur.valide => l.adminValides,
                    _ => l.adminSuspendus,
                  },
                  active: s == _statut,
                  onTap: () => setState(() => _statut = s),
                ),
            ],
          ),
        ),
        Expanded(
          child: asynchrone(context, liste, () => ref.invalidate(livreursAdminProvider(_statut)), (ls) {
            if (ls.isEmpty) {
              return ListView(
                children: [
                  VidePro(
                    icone: Icons.two_wheeler_outlined,
                    titreVide: l.adminLivreursVide,
                    aide: l.adminLivreursVideAide,
                  ),
                ],
              );
            }
            return ListView(
              padding: const EdgeInsets.all(Espace.e16),
              children: [
                for (final lv in ls)
                  CartePro(
                    miseEnAvant: lv.statut == StatutLivreur.enAttente,
                    enfant: Column(
                      children: [
                        LigneLivreur(livreur: lv, fin: const SizedBox.shrink()),
                        const SizedBox(height: Espace.e12),
                        if (lv.statut == StatutLivreur.enAttente)
                          PaireBoutons(
                            secondaire: l.actionRefuser,
                            onSecondaire: () => _decider(lv, StatutLivreur.refuse),
                            principal: l.adminValider,
                            onPrincipal: () => _decider(lv, StatutLivreur.valide),
                          )
                        else if (lv.statut == StatutLivreur.valide)
                          PaireBoutons(
                            secondaire: l.adminSuspendre,
                            secondaireDanger: true,
                            onSecondaire: () => _decider(lv, StatutLivreur.suspendu),
                            principal: l.adminValide,
                            onPrincipal: null,
                          )
                        else
                          PaireBoutons(
                            principal: l.adminReactiver,
                            onPrincipal: () => _decider(lv, StatutLivreur.valide),
                          ),
                      ],
                    ),
                  ),
              ],
            );
          }),
        ),
      ],
    );
  }

  Widget _listeAvis(AppLocalizations l) {
    final liste = ref.watch(avisAdminProvider(null));
    final restos = ref.watch(restaurantsAdminProvider(null)).value ?? const <Restaurant>[];
    return asynchrone(context, liste, () => ref.invalidate(avisAdminProvider(null)), (as) {
      if (as.isEmpty) {
        return ListView(
          children: [VidePro(icone: Icons.star_outline_rounded, titreVide: l.adminAvisVide, aide: l.adminAvisVideAide)],
        );
      }
      final tries = [...as]..sort((a, b) => a.note.compareTo(b.note));
      return ListView(
        padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e16),
        children: [
          for (final a in tries)
            _CarteAvis(avis: a, restaurantNom: restos.where((r) => r.id == a.restaurantId).firstOrNull?.nom),
        ],
      );
    });
  }
}

class _CarteAvis extends ConsumerWidget {
  const _CarteAvis({required this.avis, this.restaurantNom});
  final Avis avis;
  final String? restaurantNom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final a = avis;
    final masque = a.statut == StatutAvis.masque;
    return CartePro(
      fond: masque ? Couleurs.brume : Couleurs.blanc,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Icon(i <= a.note ? Icons.star_rounded : Icons.star_outline_rounded, size: 18, color: couleurEtoile),
              const SizedBox(width: Espace.e8),
              Expanded(
                child: Text(
                  [a.clientNom ?? l.roleClient, ?restaurantNom].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: texte(13, couleur: Couleurs.gris),
                ),
              ),
              if (masque) Etiquette(libelle: l.adminMasque, fond: Couleurs.pimentClair, couleur: Couleurs.pimentTexte),
            ],
          ),
          if (a.commentaire != null) ...[const SizedBox(height: Espace.e8), Text(a.commentaire!, style: texte(15))],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: masque ? Couleurs.indigo : Couleurs.pimentTexte),
              onPressed: () async {
                String? motif;
                if (!masque) {
                  motif = await demanderMotif(
                    context,
                    intitule: l.adminMasquerAvis,
                    rapides: [l.adminMotifInjurieux, l.adminMotifHorsSujet],
                  );
                  if (motif == null || !context.mounted) return;
                }
                await executer(context, () async {
                  await ref
                      .read(apiProvider)
                      .modererAvis(a.id, masque ? StatutAvis.publie : StatutAvis.masque, motif: motif);
                  ref.invalidate(avisAdminProvider);
                }, succes: l.adminDecisionEnregistree);
                if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).maybePop();
              },
              child: Text(masque ? l.adminRepublier : l.adminMasquer),
            ),
          ),
        ],
      ),
    );
  }
}
