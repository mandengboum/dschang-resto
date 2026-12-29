import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../../ui/horaires.dart';
import '../../ui/mouvement.dart';
import '../../ui/squelettes.dart';
import 'commun_client.dart';
import 'fiche_plat.dart';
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

/// Ce que le mode choisi change pour le client : prix unique de livraison, ou retrait gratuit.
String aideMode(BuildContext context, RestaurantResume r, ModeCommande m) {
  final l = AppLocalizations.of(context);
  return switch (m) {
    ModeCommande.livraison => l.modeLivraisonAide(formaterXaf(context, r.services.fraisLivraison)),
    ModeCommande.emporter => l.modeEmporterAide,
    ModeCommande.surPlace => l.modeSurPlaceAide,
  };
}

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
        loading: () => const SqueletteFiche(),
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
    final mode = panier.modePour(r);
    final haut = MediaQuery.paddingOf(context).top;

    final large = estLarge(context);

    final entete = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(r.nom, style: titre(26, espacement: -1))),
            r.ouvertMaintenant
                ? Etiquette(libelle: l.restaurantOuvert, fond: Couleurs.feuilleClair, couleur: Couleurs.feuilleTexte)
                : Etiquette(libelle: l.restaurantFerme, fond: Couleurs.pimentClair, couleur: Couleurs.pimentTexte),
          ],
        ),
        Wrap(
          spacing: Espace.e12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // La note mène aux avis et aux commentaires.
            InkWell(
              onTap: () => context.push('/client/restaurants/${r.id}/avis'),
              borderRadius: BorderRadius.circular(Rayons.champ),
              child: Semantics(
                button: true,
                hint: l.avisTitre,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (r.noteMoyenne != null)
                        Note(valeur: r.noteMoyenne!, avis: r.nombreAvis == null ? null : l.nombreAvis(r.nombreAvis!))
                      else
                        Text(l.avisTitre, style: texte(13, graisse: 700, couleur: Couleurs.indigo)),
                      const Icon(Icons.chevron_right_rounded, size: 18, color: Couleurs.gris),
                    ],
                  ),
                ),
              ),
            ),
            Meta([
              for (final c in r.cuisines) libelleDe(cat?.cuisines, c, l.localeName),
              libelleDe(cat?.quartiers, r.quartier, l.localeName),
            ]),
          ],
        ),
        const SizedBox(height: 6),
        _BandeauInfos(restaurant: r),
        const SizedBox(height: Espace.e14),
        PresentationRestaurant(restaurant: r),
        if (modes.length > 1) ...[
          SelecteurMode(
            modes: modes,
            actif: mode,
            onChoisir: (m) => ref.read(panierProvider.notifier).choisirMode(r, m),
          ),
          const SizedBox(height: Espace.e8),
          Text(aideMode(context, r, mode), style: texte(13, couleur: Couleurs.gris)),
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
                        AnimatedContainer(
                          duration: duree(context, Mouvement.moyen),
                          curve: Mouvement.courbe,
                          width: c == active ? 28 : 0,
                          height: 3,
                          decoration: BoxDecoration(color: Couleurs.safran, borderRadius: BorderRadius.circular(2)),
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
    );

    // Une colonne sur téléphone, deux à côté du panier sur grand écran.
    final carte = FonduChangement(
      cle: active ?? '',
      child: GrilleAdaptative(
        nombre: plats.length,
        largeurMin: 340,
        construire: (i, _) => _LignePlat(restaurant: r, plat: plats[i]),
      ),
    );

    final retour = BoutonIcone(
      icone: Icons.arrow_back_ios_new_rounded,
      libelle: l.actionRetour,
      onPressed: () => context.canPop() ? context.pop() : context.go('/client/accueil'),
    );

    Widget photo(double hauteur, {double rayon = 0}) => Visuel(
      url: r.photoUrl,
      largeur: double.infinity,
      hauteur: hauteur,
      rayon: rayon,
      graine: r.nom,
      icone: iconeCuisine(r.cuisines.firstOrNull),
    );

    if (large) {
      const largeurPanier = 340.0;
      return LayoutBuilder(
        builder: (context, c) {
          final bord = ((c.maxWidth - largeurContenuMax) / 2).clamp(0.0, double.infinity) + Espace.e24;
          return Stack(
            children: [
              ListView(
                padding: EdgeInsets.fromLTRB(bord, Espace.e24, bord + largeurPanier + Espace.e32, 48),
                children: [
                  Stack(
                    children: [
                      photo(300, rayon: Rayons.feuille),
                      Positioned(left: Espace.e16, top: Espace.e16, child: retour),
                    ],
                  ),
                  const SizedBox(height: Espace.e24),
                  entete,
                  carte,
                ],
              ),
              // Le panier reste visible pendant qu'on parcourt la carte.
              Positioned(
                right: bord,
                top: Espace.e24,
                width: largeurPanier,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: c.maxHeight - 2 * Espace.e24),
                  child: const PanneauPanier(),
                ),
              ),
            ],
          );
        },
      );
    }

    return Stack(
      children: [
        CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Stack(
                children: [
                  photo(280 + haut),
                  Container(
                    margin: EdgeInsets.only(top: 244 + haut),
                    decoration: const BoxDecoration(
                      color: Couleurs.blanc,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille)),
                    ),
                    padding: const EdgeInsets.fromLTRB(Espace.e16, 22, Espace.e16, 0),
                    child: entete,
                  ),
                ],
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, panier.vide ? Espace.e24 : 100),
              sliver: SliverToBoxAdapter(child: carte),
            ),
          ],
        ),
        Positioned(left: Espace.e16, top: haut + Espace.e8, child: retour),
        Positioned(
          left: Espace.e16,
          right: Espace.e16,
          bottom: Espace.e20 + MediaQuery.paddingOf(context).bottom,
          child: AnimatedSwitcher(
            duration: duree(context, Mouvement.moyen),
            switchInCurve: Mouvement.courbe,
            transitionBuilder: (enfant, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(a),
                child: enfant,
              ),
            ),
            child: panier.vide ? const SizedBox.shrink() : BarrePanier(panier: panier),
          ),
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
    final aujourdhui = plagesDuJour(r.horaires, DateTime.now().weekday);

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
            formaterPlages(l, aujourdhui),
            l.infoAujourdhui,
            onTap: r.horaires.isEmpty ? null : () => montrerHoraires(context, r.horaires),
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

/// Livraison, à emporter ou sur place : les modes proposés par un restaurant.
class SelecteurMode extends StatelessWidget {
  const SelecteurMode({super.key, required this.modes, required this.actif, required this.onChoisir});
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
    final q = ref.watch(panierProvider.select((pa) => pa.quantite(p.id)));

    return Semantics(
      button: true,
      child: InkWell(
        onTap: () => ouvrirPlat(context, restaurant, p),
        borderRadius: BorderRadius.circular(Rayons.champ),
        child: Opacity(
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
                      Text(
                        p.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: texte(13, couleur: Couleurs.gris),
                      ),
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
                    Visuel(
                      url: p.photoUrl,
                      largeur: 96,
                      hauteur: 84,
                      rayon: Rayons.champ,
                      graine: p.nom,
                      icone: iconePlat(p.categorie),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: AjoutPanier(restaurant: restaurant, plat: p, quantite: q),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
                    child: Rebond(
                      valeur: panier.nombre,
                      child: Text('${panier.nombre}', style: texte(13, graisse: 700, couleur: Couleurs.blanc)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.actionVoirPanier,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: texte(16, graisse: 700),
                        ),
                        if (panier.groupes.length > 1)
                          Text(
                            l.panierRestaurants(panier.groupes.length),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: texte(12, graisse: 500),
                          ),
                      ],
                    ),
                  ),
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

/// Panier affiché à côté de la carte sur grand écran, mis à jour à chaque ajout.
class PanneauPanier extends ConsumerWidget {
  const PanneauPanier({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final panier = ref.watch(panierProvider);

    Widget montant(String libelle, int valeur, {bool gras = false}) => Padding(
      padding: const EdgeInsets.only(top: Espace.e8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              libelle,
              style: texte(gras ? 16 : 14, graisse: gras ? 700 : 400, couleur: gras ? Couleurs.encre : Couleurs.gris),
            ),
          ),
          Text(formaterXaf(context, valeur), style: texte(gras ? 16 : 14, graisse: gras ? 700 : 500)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(Espace.e20),
      decoration: BoxDecoration(color: Couleurs.brume, borderRadius: BorderRadius.circular(Rayons.feuille)),
      child: AnimatedSize(
        duration: duree(context, Mouvement.moyen),
        curve: Mouvement.courbe,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.panierTitre, style: titre(20)),
            const SizedBox(height: Espace.e12),
            if (panier.vide) ...[
              const SizedBox(height: Espace.e20),
              const Icon(Icons.shopping_basket_outlined, size: 36, color: Couleurs.gris),
              const SizedBox(height: Espace.e12),
              Text(
                l.panierVide,
                textAlign: TextAlign.center,
                style: texte(14, couleur: Couleurs.gris),
              ),
              const SizedBox(height: Espace.e20),
            ] else ...[
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final g in panier.groupes) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: Espace.e8),
                        child: Text(g.restaurant.nom, style: texte(13, graisse: 700, couleur: Couleurs.indigo)),
                      ),
                      for (final li in g.lignes)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(li.plat.nom, style: texte(14, graisse: 600)),
                                    const SizedBox(height: 2),
                                    Text(formaterXaf(context, li.total), style: texte(13, couleur: Couleurs.gris)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: Espace.e8),
                              AjoutPanier(restaurant: g.restaurant, plat: li.plat, quantite: li.quantite),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: Espace.e8),
              const Divider(),
              montant(l.panierSousTotal, panier.sousTotal),
              if (panier.avecLivraison) montant(l.panierLivraison, panier.fraisLivraison),
              montant(l.panierTotal, panier.total, gras: true),
              const SizedBox(height: Espace.e16),
              FilledButton(onPressed: () => context.push('/client/panier'), child: Text(l.actionVoirPanier)),
            ],
          ],
        ),
      ),
    );
  }
}
