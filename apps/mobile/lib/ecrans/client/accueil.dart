import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/fournisseurs.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../connexion.dart';
import 'commun_client.dart';

/// 01 · Accueil client.
class EcranAccueil extends ConsumerWidget {
  const EcranAccueil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final populaires = ref.watch(restaurantsPopulairesProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(restaurantsPopulairesProvider);
        ref.invalidate(categoriesProvider);
        await ref.read(restaurantsPopulairesProvider.future);
      },
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _EnTete(),
          const SizedBox(height: Espace.e20),
          const _Categories(),
          const SizedBox(height: 22),
          const _PlatDuJour(),
          const SizedBox(height: 22),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
            child: Row(
              children: [
                Expanded(child: Text(l.accueilPopulaires, style: titre(20, espacement: -0.5))),
                BoutonIcone(
                  icone: Icons.map_outlined,
                  libelle: l.carteVoirCarte,
                  fond: Couleurs.indigoClair,
                  couleur: Couleurs.indigo,
                  taille: 40,
                  onPressed: () => context.push('/client/carte'),
                ),
                TextButton(
                  onPressed: () => context.go('/client/recherche'),
                  child: Text(l.actionToutVoir, style: texte(14, graisse: 700, couleur: Couleurs.indigo)),
                ),
              ],
            ),
          ),
          const SizedBox(height: Espace.e8),
          SizedBox(
            height: 212,
            child: populaires.when(
              data: (liste) => ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
                itemCount: liste.length,
                separatorBuilder: (_, _) => const SizedBox(width: Espace.e12),
                itemBuilder: (_, i) => CarteRestaurant(restaurant: liste[i]),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => BlocErreur(
                message: messageErreur(l, e),
                onReessayer: () => ref.invalidate(restaurantsPopulairesProvider),
              ),
            ),
          ),
          const SizedBox(height: Espace.e16),
        ],
      ),
    );
  }
}

class _EnTete extends ConsumerWidget {
  const _EnTete();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final prenom = (ref.watch(sessionProvider).utilisateur?.nom ?? '').split(' ').first;
    final quartier = ref.watch(quartierLivraisonProvider);
    final categories = ref.watch(categoriesProvider).value;
    final libelleQuartier = libelleDe(categories?.quartiers, quartier, l.localeName);
    final haut = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: 236 + haut + 26,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 236 + haut,
            child: Container(color: Couleurs.indigo, child: const MotifNdop(opacite: 0.13)),
          ),
          Positioned(
            left: Espace.e16,
            right: Espace.e16,
            top: haut + Espace.e12,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => choisirQuartier(context, ref),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.accueilLivrerA, style: texte(12, graisse: 500, couleur: texteSurIndigo)),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                l.accueilQuartierDschang(libelleQuartier),
                                overflow: TextOverflow.ellipsis,
                                style: texte(16, graisse: 700, couleur: Couleurs.blanc),
                              ),
                            ),
                            const SizedBox(width: Espace.e4),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: Couleurs.blanc),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                // Sur grand écran la langue est déjà dans la barre du haut.
                if (!estLarge(context)) ...[const BasculeLangue(), const SizedBox(width: 10)],
                BoutonIcone(icone: Icons.notifications_none_rounded, libelle: l.notifications, taille: 40),
              ],
            ),
          ),
          Positioned(
            left: Espace.e16,
            top: haut + 68,
            width: 300,
            child: Text(
              prenom.isEmpty ? l.accueilTitreAnonyme : l.accueilTitre(prenom),
              style: titre(Typo.display, couleur: Couleurs.blanc, espacement: -1).copyWith(height: 32 / 28),
            ),
          ),
          Positioned(
            left: Espace.e16,
            right: Espace.e16,
            bottom: 0,
            height: 52,
            child: Semantics(
              button: true,
              label: l.rechercheIndication,
              child: GestureDetector(
                onTap: () => context.go('/client/recherche'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
                  decoration: BoxDecoration(
                    color: Couleurs.blanc,
                    borderRadius: BorderRadius.circular(Rayons.bouton),
                    boxShadow: ombreCarteFlottante,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.search_rounded, size: 20, color: Couleurs.gris),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(l.rechercheIndication, style: texte(15, couleur: Couleurs.gris)),
                      ),
                      const Icon(Icons.tune_rounded, size: 20, color: Couleurs.indigo),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Categories extends ConsumerWidget {
  const _Categories();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cuisines = ref.watch(categoriesProvider).value?.cuisines ?? const <Categorie>[];
    return SizedBox(
      height: 84,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
        itemCount: cuisines.length,
        separatorBuilder: (_, _) => const SizedBox(width: Espace.e14),
        itemBuilder: (_, i) {
          final c = cuisines[i];
          return InkWell(
            borderRadius: BorderRadius.circular(Rayons.carte),
            onTap: () => context.go('/client/recherche?cuisine=${c.code}'),
            child: Column(
              children: [
                Visuel(largeur: 62, hauteur: 62, rayon: 999, graine: c.code),
                const SizedBox(height: 6),
                Text(c.libelle(l.localeName), style: texte(12, graisse: 600)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlatDuJour extends ConsumerWidget {
  const _PlatDuJour();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final v = ref.watch(platDuJourProvider).value;
    if (v == null) return const SizedBox.shrink();
    final (plat, resto) = v;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
      child: Material(
        color: Couleurs.safran,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/client/restaurants/${resto.id}'),
          child: SizedBox(
            height: 112,
            child: Stack(
              children: [
                const Positioned.fill(child: MotifNdop(couleur: Couleurs.indigo, opacite: 0.22)),
                Positioned(
                  right: -16,
                  top: -8,
                  child: Visuel(url: plat.photoUrl, largeur: 128, hauteur: 128, rayon: 999, graine: plat.nom),
                ),
                Positioned(
                  left: 18,
                  top: 18,
                  right: 130,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.accueilPlatDuJour, style: texte(12, graisse: 700, couleur: Couleurs.indigoNuit)),
                      const SizedBox(height: Espace.e4),
                      Text(plat.nom, maxLines: 1, overflow: TextOverflow.ellipsis, style: titre(22, espacement: -0.5)),
                      const SizedBox(height: Espace.e4),
                      Text(
                        '${formaterXaf(context, plat.prix)} · ${resto.nom}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: texte(14, graisse: 700),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
