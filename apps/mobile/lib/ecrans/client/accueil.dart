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
import '../../ui/mouvement.dart';
import '../../ui/notifications.dart';
import '../../ui/squelettes.dart';
import '../connexion.dart';
import 'commun_client.dart';
import 'fiche_plat.dart';

/// 01 · Accueil client.
class EcranAccueil extends ConsumerWidget {
  const EcranAccueil({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final populaires = ref.watch(restaurantsPopulairesProvider);
    if (estLarge(context)) return const _AccueilLarge();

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
              loading: () => Squelette(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
                  itemCount: 3,
                  separatorBuilder: (_, _) => const SizedBox(width: Espace.e12),
                  itemBuilder: (_, _) => const BlocCarteRestaurant(largeur: 250),
                ),
              ),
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
            child: Container(color: Couleurs.indigo, child: const MotifNdop(tisse: true)),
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
                if (!estLarge(context)) const BoutonNotifications(espace: Role.client),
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
          return CarteTactile(
            onTap: () => context.go('/client/recherche?cuisine=${c.code}'),
            construire: (_, _) => Column(
              children: [
                Visuel(largeur: 62, hauteur: 62, rayon: 999, graine: c.code, icone: iconeCuisine(c.code)),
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
    final platDuJour = ref.watch(platDuJourProvider);
    final v = platDuJour.value;
    if (v == null) {
      // La place est gardée pendant l'attente : le reste de la page ne saute pas à l'arrivée du plat.
      if (!platDuJour.isLoading) return const SizedBox.shrink();
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: Espace.e16),
        child: Squelette(child: Bloc(hauteur: 112, rayon: 20)),
      );
    }
    final (plat, resto) = v;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Espace.e16),
      child: Material(
        color: Couleurs.safran,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => ouvrirPlat(context, resto, plat, lienRestaurant: true),
          child: SizedBox(
            height: 112,
            child: Stack(
              children: [
                const Positioned.fill(child: MotifNdop(couleur: Couleurs.indigo, opacite: 0.22)),
                Positioned(
                  right: -16,
                  top: -8,
                  child: Visuel(
                    url: plat.photoUrl,
                    largeur: 128,
                    hauteur: 128,
                    rayon: 999,
                    graine: plat.nom,
                    icone: iconePlat(plat.categorie),
                  ),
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

/// Accueil sur grand écran : bandeau pleine largeur avec la recherche et le plat du jour,
/// puis les cuisines et une grille de restaurants.
class _AccueilLarge extends ConsumerWidget {
  const _AccueilLarge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final populaires = ref.watch(restaurantsPopulairesProvider);
    final cuisines = ref.watch(categoriesProvider).value?.cuisines ?? const <Categorie>[];

    Widget centre(Widget enfant) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: largeurContenuMax),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Espace.e24),
          child: enfant,
        ),
      ),
    );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ColoredBox(
          color: Couleurs.indigo,
          child: Stack(
            children: [
              const Positioned.fill(child: MotifNdop(tisse: true)),
              centre(
                const SizedBox(
                  height: 360,
                  child: Row(
                    children: [
                      Expanded(child: _AccrocheLarge()),
                      SizedBox(width: 56),
                      SizedBox(width: 380, child: _PlatDuJourLarge()),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Espace.e32),
        centre(
          SizedBox(
            height: 52,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: cuisines.length,
              separatorBuilder: (_, _) => const SizedBox(width: Espace.e12),
              itemBuilder: (_, i) => _PastilleCuisine(cuisine: cuisines[i]),
            ),
          ),
        ),
        const SizedBox(height: Espace.e32),
        centre(
          Row(
            children: [
              Expanded(child: Text(l.accueilPopulaires, style: titre(26, espacement: -0.8))),
              TextButton.icon(
                onPressed: () => context.push('/client/carte'),
                icon: const Icon(Icons.map_outlined, size: 20, color: Couleurs.indigo),
                label: Text(l.carteVoirCarte, style: texte(15, graisse: 700, couleur: Couleurs.indigo)),
              ),
              const SizedBox(width: Espace.e8),
              TextButton(
                onPressed: () => context.go('/client/recherche'),
                child: Text(l.actionToutVoir, style: texte(15, graisse: 700, couleur: Couleurs.indigo)),
              ),
            ],
          ),
        ),
        const SizedBox(height: Espace.e16),
        centre(
          populaires.when(
            data: (liste) => GrilleAdaptative(
              nombre: liste.length,
              largeurMin: 260,
              espacement: Espace.e24,
              construire: (i, largeur) =>
                  CarteRestaurant(restaurant: liste[i], largeur: largeur, hauteurPhoto: largeur * 0.66),
            ),
            loading: () => Squelette(
              child: GrilleAdaptative(
                nombre: 4,
                largeurMin: 260,
                espacement: Espace.e24,
                construire: (_, largeur) => BlocCarteRestaurant(largeur: largeur, hauteurPhoto: largeur * 0.66),
              ),
            ),
            error: (e, _) => BlocErreur(
              message: messageErreur(l, e),
              onReessayer: () => ref.invalidate(restaurantsPopulairesProvider),
            ),
          ),
        ),
        const SizedBox(height: 48),
      ],
    );
  }
}

/// Quartier, question du soir et recherche directe.
class _AccrocheLarge extends ConsumerStatefulWidget {
  const _AccrocheLarge();

  @override
  ConsumerState<_AccrocheLarge> createState() => _EtatAccroche();
}

class _EtatAccroche extends ConsumerState<_AccrocheLarge> {
  final _champ = TextEditingController();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  void _chercher() {
    final q = _champ.text.trim();
    context.go(q.isEmpty ? '/client/recherche' : '/client/recherche?q=${Uri.encodeQueryComponent(q)}');
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final prenom = (ref.watch(sessionProvider).utilisateur?.nom ?? '').split(' ').first;
    final quartiers = ref.watch(categoriesProvider).value?.quartiers;
    final quartier = libelleDe(quartiers, ref.watch(quartierLivraisonProvider), l.localeName);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          prenom.isEmpty ? l.accueilTitreAnonyme : l.accueilTitre(prenom),
          style: titre(48, couleur: Couleurs.blanc, espacement: -1.8).copyWith(height: 1.08),
        ),
        const SizedBox(height: Espace.e24),
        Container(
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Couleurs.blanc,
            borderRadius: BorderRadius.circular(Rayons.carte),
            boxShadow: ombreCarteFlottante,
          ),
          child: Row(
            children: [
              const SizedBox(width: Espace.e12),
              const Icon(Icons.search_rounded, size: 22, color: Couleurs.indigo),
              Expanded(
                child: TextField(
                  controller: _champ,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _chercher(),
                  style: texte(16, graisse: 600),
                  decoration: InputDecoration(
                    hintText: l.rechercheIndication,
                    hintStyle: texte(16, couleur: Couleurs.gris),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: Espace.e12),
                  ),
                ),
              ),
              FilledButton(onPressed: _chercher, child: Text(l.actionRechercher)),
            ],
          ),
        ),
        const SizedBox(height: Espace.e12),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Couleurs.blanc,
            padding: const EdgeInsets.symmetric(horizontal: Espace.e8),
          ),
          onPressed: () => choisirQuartier(context, ref),
          icon: const Icon(Icons.place_outlined, size: 20, color: Couleurs.safran),
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${l.accueilLivrerA} ', style: texte(15, couleur: texteSurIndigo)),
              Flexible(
                child: Text(
                  l.accueilQuartierDschang(quartier),
                  overflow: TextOverflow.ellipsis,
                  style: texte(15, graisse: 700, couleur: Couleurs.blanc),
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Couleurs.blanc),
            ],
          ),
        ),
      ],
    );
  }
}

/// Plat du jour en grand, à droite du bandeau.
class _PlatDuJourLarge extends ConsumerWidget {
  const _PlatDuJourLarge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final v = ref.watch(platDuJourProvider).value;
    return AnimatedSwitcher(
      duration: duree(context, Mouvement.moyen),
      child: v == null
          ? const SizedBox.shrink()
          : SizedBox(
              height: 264,
              child: CarteTactile(
                rayon: Rayons.feuille,
                onTap: () => ouvrirPlat(context, v.$2, v.$1, lienRestaurant: true),
                construire: (context, actif) => ClipRRect(
                  borderRadius: BorderRadius.circular(Rayons.feuille),
                  child: ColoredBox(
                    color: Couleurs.safran,
                    child: Stack(
                      children: [
                        Positioned(
                          right: -36,
                          top: -36,
                          child: ZoomDoux(
                            actif: actif,
                            rayon: 999,
                            child: Visuel(
                              url: v.$1.photoUrl,
                              largeur: 210,
                              hauteur: 210,
                              graine: v.$1.nom,
                              icone: iconePlat(v.$1.categorie),
                            ),
                          ),
                        ),
                        Positioned(
                          left: Espace.e24,
                          right: Espace.e24,
                          bottom: Espace.e20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l.accueilPlatDuJour, style: texte(14, graisse: 700, couleur: Couleurs.indigoNuit)),
                              const SizedBox(height: Espace.e4),
                              Text(
                                v.$1.nom,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: titre(28, espacement: -0.8),
                              ),
                              const SizedBox(height: Espace.e4),
                              Text(
                                '${formaterXaf(context, v.$1.prix)}, ${v.$2.nom}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: texte(15, graisse: 600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Cuisine : dessin et nom dans une pilule, qui s'allume au survol.
class _PastilleCuisine extends StatelessWidget {
  const _PastilleCuisine({required this.cuisine});
  final Categorie cuisine;

  @override
  Widget build(BuildContext context) => CarteTactile(
    rayon: Rayons.pilule,
    onTap: () => context.go('/client/recherche?cuisine=${cuisine.code}'),
    construire: (context, actif) => AnimatedContainer(
      duration: duree(context, Mouvement.court),
      padding: const EdgeInsets.symmetric(horizontal: Espace.e20),
      decoration: BoxDecoration(
        color: actif ? Couleurs.safranClair : Couleurs.brume,
        borderRadius: BorderRadius.circular(Rayons.pilule),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(iconeCuisine(cuisine.code), size: 22, color: Couleurs.indigo),
          const SizedBox(width: Espace.e8),
          Text(cuisine.libelle(AppLocalizations.of(context).localeName), style: texte(15, graisse: 600)),
        ],
      ),
    ),
  );
}
