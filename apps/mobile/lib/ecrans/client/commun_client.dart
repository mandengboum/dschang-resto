import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../etat/donnees_client.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/composants.dart';
import '../../ui/mouvement.dart';

/// Libellé d'un quartier ou d'une cuisine à partir de son code.
String libelleDe(List<Categorie>? liste, String code, String langue) {
  for (final c in liste ?? const <Categorie>[]) {
    if (c.code == code) return c.libelle(langue);
  }
  return code;
}

/// Dessin d'une cuisine, pour la reconnaître d'un coup d'œil sans photo.
/// Une cuisine ajoutée par un restaurateur prend les couverts.
IconData iconeCuisine(String? code) => switch (code) {
  'local' => Icons.rice_bowl_rounded,
  'grillades' => Icons.kebab_dining_rounded,
  'poisson' => Icons.set_meal_rounded,
  'poulet' => Icons.outdoor_grill_rounded,
  'sauces' => Icons.soup_kitchen_rounded,
  _ => Icons.restaurant_rounded,
};

/// Dessin d'un plat sans photo, selon sa catégorie.
IconData iconePlat(String? categorie) => switch (categorie) {
  'boisson' => Icons.local_drink_rounded,
  'dessert' => Icons.icecream_rounded,
  'grillades' => Icons.kebab_dining_rounded,
  'entree' => Icons.tapas_rounded,
  'plat' => Icons.rice_bowl_rounded,
  _ => Icons.restaurant_rounded,
};

/// Méta d'un restaurant : cuisine · quartier · frais de livraison (ou « Sur place »).
List<String> metaRestaurant(BuildContext context, WidgetRef ref, RestaurantResume r) {
  final l = AppLocalizations.of(context);
  final cat = ref.watch(categoriesProvider).value;
  return [
    if (r.cuisines.isNotEmpty) libelleDe(cat?.cuisines, r.cuisines.first, l.localeName),
    libelleDe(cat?.quartiers, r.quartier, l.localeName),
    if (r.services.livraison) formaterXaf(context, r.services.fraisLivraison) else l.modeSurPlace,
  ];
}

Future<void> choisirQuartier(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final quartiers = await ref.read(categoriesProvider.future);
  if (!context.mounted) return;
  final actuel = ref.read(quartierLivraisonProvider);
  final choix = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Espace.e16, 0, Espace.e16, Espace.e8),
            child: Text(l.accueilLivrerA, style: titre(Typo.section)),
          ),
          for (final q in quartiers.quartiers)
            ListTile(
              title: Text(q.libelle(l.localeName), style: texte(15, graisse: 600)),
              trailing: q.code == actuel ? const Icon(Icons.check_rounded, color: Couleurs.indigo) : null,
              onTap: () => Navigator.of(c).pop(q.code),
            ),
        ],
      ),
    ),
  );
  if (choix != null) ref.read(quartierLivraisonProvider.notifier).choisir(choix);
}

/// Carte restaurant horizontale (250 px) de l'accueil.
class CarteRestaurant extends ConsumerWidget {
  const CarteRestaurant({super.key, required this.restaurant, this.largeur = 250, this.hauteurPhoto = 140});
  final RestaurantResume restaurant;
  final double largeur;
  final double hauteurPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = restaurant;
    return SizedBox(
      width: largeur,
      child: CarteTactile(
        onTap: () => context.push('/client/restaurants/${r.id}'),
        construire: (context, actif) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ZoomDoux(
                  actif: actif,
                  rayon: Rayons.carte,
                  child: Visuel(
                    url: r.photoUrl,
                    largeur: largeur,
                    hauteur: hauteurPhoto,
                    graine: r.nom,
                    icone: iconeCuisine(r.cuisines.firstOrNull),
                  ),
                ),
                if (!r.ouvertMaintenant)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Etiquette(libelle: l.restaurantFerme, fond: Couleurs.encre, couleur: Couleurs.blanc),
                  ),
              ],
            ),
            const SizedBox(height: Espace.e8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.nom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: texte(16, graisse: 700, couleur: actif ? Couleurs.indigo : Couleurs.encre),
                  ),
                ),
                if (r.noteMoyenne != null) Note(valeur: r.noteMoyenne!),
              ],
            ),
            const SizedBox(height: Espace.e4),
            Meta(metaRestaurant(context, ref, r)),
          ],
        ),
      ),
    );
  }
}

/// Ajoute un plat au panier ; demande confirmation s'il faut vider le panier d'un autre restaurant.
Future<void> ajouterAuPanier(BuildContext context, WidgetRef ref, RestaurantResume r, Plat p) async {
  final panier = ref.read(panierProvider.notifier);
  if (panier.changeraitDeRestaurant(r)) {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.panierNouveauTitre),
        content: Text(l.panierNouveauTexte(ref.read(panierProvider).restaurant?.nom ?? '', r.nom)),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: Text(l.actionAnnuler)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(l.panierNouveauConfirmer)),
        ],
      ),
    );
    if (ok != true) return;
  }
  panier.ajouter(r, p);
}

/// Bouton « + » qui devient un compteur dès que le plat est au panier.
class AjoutPanier extends ConsumerWidget {
  const AjoutPanier({super.key, required this.restaurant, required this.plat, required this.quantite});
  final RestaurantResume restaurant;
  final Plat plat;
  final int quantite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final commandable = plat.disponible && restaurant.ouvertMaintenant;
    return AnimatedSwitcher(
      duration: duree(context, Mouvement.moyen),
      switchInCurve: Mouvement.courbe,
      transitionBuilder: (enfant, a) => FadeTransition(
        opacity: a,
        child: SizeTransition(sizeFactor: a, axis: Axis.horizontal, alignment: Alignment.centerRight, child: enfant),
      ),
      layoutBuilder: (actuel, anciens) => Stack(
        alignment: Alignment.centerRight,
        children: [
          ...anciens.map((w) => IgnorePointer(child: w)),
          ?actuel,
        ],
      ),
      child: quantite > 0
          ? Compteur(
              valeur: quantite,
              onMoins: () => ref.read(panierProvider.notifier).retirer(plat.id),
              onPlus: quantite < quantiteMax ? () => ref.read(panierProvider.notifier).ajouter(restaurant, plat) : null,
            )
          : BoutonAjouter(
              libelle: AppLocalizations.of(context).actionAjouterPlat(plat.nom),
              onPressed: commandable ? () => ajouterAuPanier(context, ref, restaurant, plat) : null,
            ),
    );
  }
}
