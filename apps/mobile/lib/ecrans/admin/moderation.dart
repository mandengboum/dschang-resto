import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_dschang.dart';
import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/etoiles.dart';
import '../avis/feuilles.dart' show libelleSignalement;
import '../pro/commun_pro.dart';
import 'tableau.dart' show restaurantsAdminProvider;

enum VueModeration { signales, avis, commentaires, livreurs }

/// Avis, commentaire ou note de livreur, ramenés à une même carte.
class ContenuModere {
  ContenuModere.avis(Avis a)
    : type = TypeContenuAvis.avis,
      id = a.id,
      restaurantId = a.restaurantId,
      auteur = a.clientNom,
      sujet = null,
      note = a.note,
      texte = a.commentaire,
      statut = a.statut,
      signalements = a.signalements,
      creeLe = a.creeLe;

  ContenuModere.commentaire(Commentaire c)
    : type = TypeContenuAvis.commentaire,
      id = c.id,
      restaurantId = c.restaurantId,
      auteur = c.auteurNom,
      sujet = c.platNom,
      note = null,
      texte = c.texte,
      statut = c.statut,
      signalements = c.signalements,
      creeLe = c.creeLe;

  ContenuModere.noteLivreur(NoteLivreur n)
    : type = TypeContenuAvis.noteLivreur,
      id = n.id,
      restaurantId = n.restaurantId,
      auteur = n.restaurantNom,
      sujet = n.livreurNom,
      note = n.note,
      texte = n.commentaire,
      statut = n.statut,
      signalements = n.signalements,
      creeLe = n.creeLe;

  final TypeContenuAvis type;
  final String id;
  final String restaurantId;
  final String? auteur;
  final String? sujet;
  final int? note;
  final String? texte;
  final StatutAvis statut;
  final List<MotifSignalement> signalements;
  final DateTime creeLe;

  Future<void> moderer(ApiDschang api, StatutAvis s, {String? motif}) => switch (type) {
    TypeContenuAvis.avis => api.modererAvis(id, s, motif: motif),
    TypeContenuAvis.commentaire => api.modererCommentaire(id, s, motif: motif),
    TypeContenuAvis.noteLivreur => api.modererNoteLivreur(id, s, motif: motif),
  };
}

final contenusAModererProvider = FutureProvider.autoDispose.family<List<ContenuModere>, VueModeration>((ref, v) async {
  final api = ref.watch(apiProvider);
  final signales = v == VueModeration.signales;
  final (avis, commentaires, notes) = await (
    signales || v == VueModeration.avis ? api.listerAvisAdmin(signales: signales) : Future.value(const <Avis>[]),
    signales || v == VueModeration.commentaires
        ? api.listerCommentairesAdmin(signales: signales)
        : Future.value(const <Commentaire>[]),
    signales || v == VueModeration.livreurs
        ? api.listerNotesLivreursAdmin(signales: signales)
        : Future.value(const <NoteLivreur>[]),
  ).wait;
  final tous = [
    ...avis.map(ContenuModere.avis),
    ...commentaires.map(ContenuModere.commentaire),
    ...notes.map(ContenuModere.noteLivreur),
  ];
  // Les plus signalés d'abord ; ailleurs, les plus récents.
  return tous..sort((a, b) {
    final s = b.signalements.length - a.signalements.length;
    return s != 0 ? s : b.creeLe.compareTo(a.creeLe);
  });
});

/// Page ouverte depuis une notification ou le tableau de bord.
class EcranModeration extends StatelessWidget {
  const EcranModeration({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Couleurs.blanc,
    body: Column(
      children: [
        EnTeteSimple(intitule: AppLocalizations.of(context).avisTitre),
        const Expanded(child: ListeModeration()),
      ],
    ),
  );
}

/// Contenus signalés, puis tous les avis, commentaires et notes : l'admin peut supprimer à tout moment.
class ListeModeration extends ConsumerStatefulWidget {
  const ListeModeration({super.key});

  @override
  ConsumerState<ListeModeration> createState() => _EtatListeModeration();
}

class _EtatListeModeration extends ConsumerState<ListeModeration> {
  VueModeration _vue = VueModeration.signales;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final liste = ref.watch(contenusAModererProvider(_vue));
    final signales = ref.watch(contenusAModererProvider(VueModeration.signales)).value?.length ?? 0;
    final restos = ref.watch(restaurantsAdminProvider(null)).value ?? const <Restaurant>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
          child: Row(
            children: [
              for (final (v, libelle) in [
                (VueModeration.signales, signales == 0 ? l.moderationSignales : '${l.moderationSignales} · $signales'),
                (VueModeration.avis, l.avisNotes),
                (VueModeration.commentaires, l.avisCommentaires),
                (VueModeration.livreurs, l.moderationLivreurs),
              ]) ...[
                Puce(libelle: libelle, active: v == _vue, onTap: () => setState(() => _vue = v)),
                const SizedBox(width: Espace.e8),
              ],
            ],
          ),
        ),
        Expanded(
          child: asynchrone(context, liste, () => ref.invalidate(contenusAModererProvider(_vue)), (cs) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(contenusAModererProvider(_vue).future),
              child: ListView(
                padding: const EdgeInsets.all(Espace.e16),
                children: [
                  if (cs.isEmpty)
                    VidePro(
                      icone: Icons.verified_outlined,
                      titreVide: _vue == VueModeration.signales ? l.moderationVide : l.moderationListeVide,
                      aide: l.moderationVideAide,
                    ),
                  for (final c in cs)
                    CarteModeration(
                      key: ValueKey(c.id),
                      contenu: c,
                      restaurantNom: restos.where((r) => r.id == c.restaurantId).firstOrNull?.nom,
                    ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }
}

class CarteModeration extends ConsumerWidget {
  const CarteModeration({super.key, required this.contenu, this.restaurantNom, this.onDecide});
  final ContenuModere contenu;
  final String? restaurantNom;
  final VoidCallback? onDecide;

  Future<void> _decider(BuildContext context, WidgetRef ref, StatutAvis s) async {
    final l = AppLocalizations.of(context);
    String? motif;
    if (s == StatutAvis.masque) {
      motif = await demanderMotif(
        context,
        intitule: l.moderationSupprimerTitre,
        avertissement: l.moderationSupprimerAide,
        rapides: [
          l.adminMotifInjurieux,
          l.signalerMensonge,
          l.signalerPublicite,
          l.signalerDonnee,
          l.adminMotifHorsSujet,
        ],
      );
      if (motif == null || !context.mounted) return;
    }
    final fait = await executer(context, () async {
      await contenu.moderer(ref.read(apiProvider), s, motif: motif);
      ref.invalidate(contenusAModererProvider);
    }, succes: l.adminDecisionEnregistree);
    if (fait) onDecide?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = contenu;
    final supprime = c.statut == StatutAvis.masque;
    final auteur = c.auteur ?? l.commentaireAnonyme;
    return CartePro(
      fond: supprime ? Couleurs.brume : Couleurs.blanc,
      miseEnAvant: c.signalements.isNotEmpty,
      enfant: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.type == TypeContenuAvis.noteLivreur ? l.moderationNoteDe(auteur, c.sujet ?? '') : auteur,
                      style: texte(15, graisse: 700),
                    ),
                    Meta([
                      if (c.type == TypeContenuAvis.commentaire) c.sujet ?? l.avisLaLivraison,
                      if (c.type != TypeContenuAvis.noteLivreur) ?restaurantNom,
                      ilYA(l, c.creeLe),
                    ]),
                  ],
                ),
              ),
              if (supprime)
                Etiquette(libelle: l.moderationSupprime, fond: Couleurs.pimentClair, couleur: Couleurs.pimentTexte),
            ],
          ),
          if (c.note != null) ...[const SizedBox(height: Espace.e4), Etoiles(note: c.note!)],
          if (c.texte != null) ...[const SizedBox(height: Espace.e8), Text(c.texte!, style: texte(15))],
          if (c.signalements.isNotEmpty) ...[
            const SizedBox(height: Espace.e8),
            Text(
              l.moderationSignalePar(
                c.signalements.length,
                c.signalements.toSet().map((m) => libelleSignalement(l, m)).join(', '),
              ),
              style: texte(13, graisse: 600, couleur: Couleurs.pimentTexte),
            ),
          ],
          const SizedBox(height: Espace.e12),
          if (supprime)
            PaireBoutons(principal: l.moderationRemettre, onPrincipal: () => _decider(context, ref, StatutAvis.publie))
          else if (c.signalements.isEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: Couleurs.pimentTexte),
                onPressed: () => _decider(context, ref, StatutAvis.masque),
                child: Text(l.moderationSupprimer),
              ),
            )
          else
            PaireBoutons(
              secondaire: l.moderationSupprimer,
              secondaireDanger: true,
              onSecondaire: () => _decider(context, ref, StatutAvis.masque),
              principal: l.moderationGarder,
              onPrincipal: () => _decider(context, ref, StatutAvis.publie),
            ),
        ],
      ),
    );
  }
}
