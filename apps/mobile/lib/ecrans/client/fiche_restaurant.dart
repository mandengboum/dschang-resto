import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import 'commun_client.dart';
import 'galerie_restaurant.dart';

/// Ordre d'affichage des catégories de la carte.
const ordreCategories = ['plat', 'grillades', 'entree', 'dessert', 'boisson'];

String libelleCategoriePlat(AppLocalizations l, String c) => switch (c) {
  'plat' => l.categoriePlats,
  'grillades' => l.categorieGrillades,
  'entree' => l.categorieEntrees,
  'dessert' => l.categorieDesserts,
  'boisson' => l.categorieBoissons,
  _ => l.categorieAutres,
};

/// Modes de commande proposés par un restaurant (sur place : toujours).
List<ModeCommande> modesProposes(RestaurantResume r) => [
  if (r.services.livraison) ModeCommande.livraison,
  if (r.services.emporter) ModeCommande.emporter,
  ModeCommande.surPlace,
];

String libelleMode(AppLocalizations l, ModeCommande m) => switch (m) {
  ModeCommande.livraison => l.modeLivraison,
  ModeCommande.emporter => l.modeEmporter,
  ModeCommande.surPlace => l.modeSurPlace,
};

/// 03 · Fiche restaurant.
class EcranFicheRestaurant extends ConsumerStatefulWidget {
  const EcranFicheRestaurant({super.key, required this.restaurantId});
  final String restaurantId;

  @override
  ConsumerState<EcranFicheRestaurant> createState() => _EtatFiche();
}

class _EtatFiche extends ConsumerState<EcranFicheRestaurant> {
  String? _categorie;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final fiche = ref.watch(restaurantProvider(widget.restaurantId));

    return Scaffold(
      backgroundColor: Couleurs.blanc,
      body: fiche.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => SafeArea(
          child: BlocErreur(
            message: messageErreur(l, e),
            onReessayer: () => ref.invalidate(restaurantProvider(widget.restaurantId)),
          ),
        ),
        data: _contenu,
      ),
    );
  }

  Widget _contenu(Restaurant r) {
    final l = AppLocalizations.of(context);
    final panier = ref.watch(panierProvider);
    final cat = ref.watch(categoriesProvider).value;
    final categories = [
      for (final c in ordreCategories)
        if (r.carte.any((p) => (p.categorie ?? 'plat') == c)) c,
      if (r.carte.any((p) => !ordreCategories.contains(p.categorie ?? 'plat'))) 'autre',
    ];
    final active = categories.contains(_categorie) ? _categorie! : (categories.isEmpty ? null : categories.first);
    final plats = r.carte.where((p) {
      final c = p.categorie ?? 'plat';
      return active == 'autre' ? !ordreCategories.contains(c) : c == active;
    }).toList();

    final modes = modesProposes(r);
    final mode = modes.contains(panier.mode) ? panier.mode : modes.first;
    if (mode != panier.mode) {
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(panierProvider.notifier).choisirMode(mode));
    }
    final panierIci = !panier.vide && panier.restaurant?.id == r.id;
    final haut = MediaQuery.paddingOf(context).top;

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  Visuel(url: r.photoUrl, largeur: double.infinity, hauteur: 280 + haut, graine: r.nom),
                  Container(
                    margin: EdgeInsets.only(top: 244 + haut),
                    decoration: const BoxDecoration(
                      color: Couleurs.blanc,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille)),
                    ),
                    padding: const EdgeInsets.fromLTRB(Espace.e16, 22, Espace.e16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(r.nom, style: titre(26, espacement: -1))),
                            r.ouvertMaintenant
                                ? Etiquette(
                                    libelle: l.restaurantOuvert,
                                    fond: Couleurs.feuilleClair,
                                    couleur: Couleurs.feuilleTexte,
                                  )
                                : Etiquette(
                                    libelle: l.restaurantFerme,
                                    fond: Couleurs.pimentClair,
                                    couleur: Couleurs.pimentTexte,
                                  ),
                          ],
                        ),
                        const SizedBox(height: Espace.e8),
                        Wrap(
                          spacing: Espace.e12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (r.noteMoyenne != null)
                              Note(
                                valeur: r.noteMoyenne!,
                                avis: r.nombreAvis == null ? null : l.nombreAvis(r.nombreAvis!),
                              ),
                            Meta([
                              for (final c in r.cuisines) libelleDe(cat?.cuisines, c, l.localeName),
                              libelleDe(cat?.quartiers, r.quartier, l.localeName),
                            ]),
                          ],
                        ),
                        const SizedBox(height: Espace.e14),
                        _BandeauInfos(restaurant: r),
                        const SizedBox(height: Espace.e14),
                        PresentationRestaurant(restaurant: r),
                        if (modes.length > 1) ...[
                          _SelecteurMode(
                            modes: modes,
                            actif: mode,
                            onChoisir: (m) => ref.read(panierProvider.notifier).choisirMode(m),
                          ),
                          const SizedBox(height: Espace.e14),
                        ],
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final c in categories)
                                Padding(
                                  padding: const EdgeInsets.only(right: Espace.e20),
                                  child: InkWell(
                                    onTap: () => setState(() => _categorie = c),
                                    child: Column(
                                      children: [
                                        Text(
                                          libelleCategoriePlat(l, c),
                                          style: texte(
                                            15,
                                            graisse: c == active ? 700 : 500,
                                            couleur: c == active ? Couleurs.encre : Couleurs.gris,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Container(
                                          width: 28,
                                          height: 3,
                                          decoration: BoxDecoration(
                                            color: c == active ? Couleurs.safran : Colors.transparent,
                                            borderRadius: BorderRadius.circular(2),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: Espace.e14),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, panierIci ? 100 : Espace.e24),
              sliver: SliverList.separated(
                itemCount: plats.length,
                separatorBuilder: (_, _) => const SizedBox(height: Espace.e14),
                itemBuilder: (_, i) => _LignePlat(restaurant: r, plat: plats[i]),
              ),
            ),
          ],
        ),
        Positioned(
          left: Espace.e16,
          top: haut + Espace.e8,
          child: BoutonIcone(
            icone: Icons.arrow_back_ios_new_rounded,
            libelle: l.actionRetour,
            onPressed: () => context.canPop() ? context.pop() : context.go('/client/accueil'),
          ),
        ),
        if (panierIci)
          Positioned(
            left: Espace.e16,
            right: Espace.e16,
            bottom: Espace.e20 + MediaQuery.paddingOf(context).bottom,
            child: BarrePanier(panier: panier),
          ),
      ],
    );
  }
}

class _BandeauInfos extends StatelessWidget {
  const _BandeauInfos({required this.restaurant});
  final Restaurant restaurant;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = restaurant;
    final aujourdhui = r.horaires.where((h) => h.jour == DateTime.now().weekday).firstOrNull;

    Widget colonne(IconData i, String a, String b, {Color c = Couleurs.encre, VoidCallback? onTap}) => Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Rayons.champ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Espace.e12, horizontal: Espace.e4),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(i, size: 16, color: Couleurs.indigo),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      a,
                      overflow: TextOverflow.ellipsis,
                      style: texte(14, graisse: 700, couleur: c),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(b, style: texte(12, couleur: Couleurs.gris)),
            ],
          ),
        ),
      ),
    );

    return Container(
      decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.bouton)),
      child: Row(
        children: [
          colonne(
            Icons.schedule_rounded,
            aujourdhui == null ? l.restaurantFerme : '${aujourdhui.ouverture}–${aujourdhui.fermeture}',
            l.infoAujourdhui,
          ),
          if (r.services.livraison)
            colonne(
              Icons.delivery_dining_outlined,
              formaterXaf(context, r.services.fraisLivraison),
              l.infoFraisLivraison,
            ),
          if (r.services.reservation)
            colonne(
              Icons.calendar_today_outlined,
              l.actionReserver,
              l.infoUneTable,
              c: Couleurs.indigo,
              onTap: () => context.push('/client/restaurants/${r.id}/reserver'),
            ),
        ],
      ),
    );
  }
}

class _SelecteurMode extends StatelessWidget {
  const _SelecteurMode({required this.modes, required this.actif, required this.onChoisir});
  final List<ModeCommande> modes;
  final ModeCommande actif;
  final ValueChanged<ModeCommande> onChoisir;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(Espace.e4),
      decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.champ)),
      child: Row(
        children: [
          for (final m in modes)
            Expanded(
              child: Semantics(
                selected: m == actif,
                button: true,
                child: GestureDetector(
                  onTap: () => onChoisir(m),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 38,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: m == actif ? Couleurs.blanc : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: m == actif
                          ? const [BoxShadow(color: Color(0x14000000), offset: Offset(0, 2), blurRadius: 6)]
                          : null,
                    ),
                    child: Text(
                      libelleMode(l, m),
                      style: texte(
                        13,
                        graisse: m == actif ? 700 : 500,
                        couleur: m == actif ? Couleurs.indigo : Couleurs.gris,
                      ),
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

class _LignePlat extends ConsumerWidget {
  const _LignePlat({required this.restaurant, required this.plat});
  final Restaurant restaurant;
  final Plat plat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = plat;
    final dispo = p.disponible && restaurant.ouvertMaintenant;
    final q = ref.watch(panierProvider.select((pa) => pa.restaurant?.id == restaurant.id ? pa.quantite(p.id) : 0));

    return Opacity(
      opacity: p.disponible ? 1 : 0.45,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.nom, style: texte(16, graisse: 700)),
                if (p.description != null) ...[
                  const SizedBox(height: 3),
                  Text(p.description!, style: texte(13, couleur: Couleurs.gris)),
                ],
                const SizedBox(height: 3),
                Text(
                  p.disponible ? formaterXaf(context, p.prix) : l.platIndisponible,
                  style: texte(15, graisse: 700, couleur: p.disponible ? Couleurs.indigo : Couleurs.gris),
                ),
              ],
            ),
          ),
          const SizedBox(width: Espace.e12),
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              children: [
                Visuel(url: p.photoUrl, largeur: 96, hauteur: 84, rayon: Rayons.champ, graine: p.nom),
                Positioned(
                  right: 4,
                  bottom: 0,
                  child: q > 0
                      ? Compteur(
                          valeur: q,
                          onMoins: () => ref.read(panierProvider.notifier).retirer(p.id),
                          onPlus: q < quantiteMax
                              ? () => ref.read(panierProvider.notifier).ajouter(restaurant, p)
                              : null,
                        )
                      : BoutonAjouter(
                          libelle: l.actionAjouterPlat(p.nom),
                          onPressed: dispo ? () => ajouterAuPanier(context, ref, restaurant, p) : null,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Barre panier flottante safran (58 px).
class BarrePanier extends StatelessWidget {
  const BarrePanier({super.key, required this.panier});
  final Panier panier;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(Rayons.carte), boxShadow: ombreBarrePanier),
      child: Material(
        color: Couleurs.safran,
        borderRadius: BorderRadius.circular(Rayons.carte),
        child: InkWell(
          borderRadius: BorderRadius.circular(Rayons.carte),
          onTap: () => context.push('/client/panier'),
          child: SizedBox(
            height: 58,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Couleurs.encre, shape: BoxShape.circle),
                    child: Text('${panier.nombre}', style: texte(13, graisse: 700, couleur: Couleurs.blanc)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l.actionVoirPanier, style: texte(16, graisse: 700))),
                  Text(formaterXaf(context, panier.sousTotal), style: texte(16, graisse: 700)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
