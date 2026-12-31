import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/panier.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../theme/tokens.g.dart';
import '../../ui/adaptatif.dart';
import '../../ui/composants.dart';
import '../../ui/visionneuse.dart';
import '../avis/commentaires.dart';
import 'commun_client.dart';

/// Ouvre la fiche d'un plat : feuille du bas sur téléphone, fenêtre au centre sur grand écran.
/// [lienRestaurant] ajoute un lien vers la carte du restaurant (depuis la recherche).
Future<void> ouvrirPlat(BuildContext context, RestaurantResume restaurant, Plat plat, {bool lienRestaurant = false}) {
  final fiche = FichePlat(
    restaurant: restaurant,
    plat: plat,
    // Le contexte de l'écran d'origine reste valable une fois la fiche fermée.
    onRestaurant: lienRestaurant ? () => context.push('/client/restaurants/${restaurant.id}') : null,
    onPanier: () => context.push('/client/panier'),
  );
  if (estLarge(context)) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        clipBehavior: Clip.antiAlias,
        backgroundColor: Couleurs.blanc,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Rayons.feuille)),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: fiche),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    backgroundColor: Couleurs.blanc,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Rayons.feuille))),
    builder: (_) => fiche,
  );
}

/// Fiche d'un plat : grande photo, description complète, prix et ajout au panier.
class FichePlat extends ConsumerWidget {
  const FichePlat({super.key, required this.restaurant, required this.plat, required this.onPanier, this.onRestaurant});

  final RestaurantResume restaurant;
  final Plat plat;
  final VoidCallback onPanier;
  final VoidCallback? onRestaurant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final p = plat;
    final quantite = ref.watch(panierProvider.select((pa) => pa.quantite(p.id)));
    final commandable = p.disponible && restaurant.ouvertMaintenant;
    final description = p.description?.trim() ?? '';

    void fermerPuis(VoidCallback suite) {
      Navigator.of(context).pop();
      suite();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    Visuel(
                      url: p.photoUrl,
                      largeur: double.infinity,
                      hauteur: estLarge(context) ? 340 : 280,
                      graine: p.nom,
                      icone: iconePlat(p.categorie),
                    ),
                    if (p.photoUrl case final photo?) ...[
                      Positioned.fill(
                        child: Semantics(
                          button: true,
                          label: l.platAgrandirPhoto,
                          child: Material(
                            type: MaterialType.transparency,
                            child: InkWell(onTap: () => ouvrirVisionneuse(context, [Media.photo(photo)])),
                          ),
                        ),
                      ),
                      // Simple repère : toute la photo est cliquable.
                      const Positioned(
                        right: Espace.e16,
                        bottom: Espace.e16,
                        child: IgnorePointer(
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.zoom_out_map_rounded, size: 18, color: Couleurs.blanc),
                          ),
                        ),
                      ),
                    ],
                    Positioned(
                      right: Espace.e16,
                      top: Espace.e16,
                      child: BoutonIcone(
                        icone: Icons.close_rounded,
                        libelle: MaterialLocalizations.of(context).closeButtonTooltip,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(Espace.e16, Espace.e20, Espace.e16, Espace.e16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.nom, style: titre(24, espacement: -0.5)),
                      const SizedBox(height: Espace.e4),
                      Text(restaurant.nom, style: texte(14, couleur: Couleurs.gris)),
                      const SizedBox(height: Espace.e12),
                      Text(formaterXaf(context, p.prix), style: texte(20, graisse: 700, couleur: Couleurs.indigo)),
                      const SizedBox(height: Espace.e12),
                      Text(
                        description.isEmpty ? l.platSansDescription : description,
                        style: texte(15, couleur: description.isEmpty ? Couleurs.gris : Couleurs.encre),
                      ),
                      if (onRestaurant != null)
                        Padding(
                          padding: const EdgeInsets.only(top: Espace.e12),
                          child: InkWell(
                            onTap: () => fermerPuis(onRestaurant!),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: Espace.e8),
                              child: Text(
                                l.platVoirRestaurant(restaurant.nom),
                                style: texte(14, graisse: 700, couleur: Couleurs.indigo),
                              ),
                            ),
                          ),
                        ),
                      const Divider(height: Espace.e32, color: Couleurs.ligne),
                      Text(l.avisCommentaires, style: titre(Typo.section)),
                      const SizedBox(height: Espace.e8),
                      FilCommentaires(
                        restaurantId: restaurant.id,
                        cible: CibleCommentaire.plat,
                        platId: p.id,
                        sujet: p.nom,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Couleurs.ligne)),
          ),
          padding: EdgeInsets.fromLTRB(
            Espace.e16,
            Espace.e12,
            Espace.e16,
            Espace.e12 + MediaQuery.paddingOf(context).bottom,
          ),
          child: quantite == 0
              ? FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                  onPressed: commandable ? () => ref.read(panierProvider.notifier).ajouter(restaurant, p) : null,
                  child: Text(
                    !restaurant.ouvertMaintenant
                        ? l.restaurantFerme
                        : !p.disponible
                        ? l.platIndisponible
                        : l.platAjouter,
                  ),
                )
              : Row(
                  children: [
                    AjoutPanier(restaurant: restaurant, plat: p, quantite: quantite),
                    const SizedBox(width: Espace.e16),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Tailles.boutonPrincipal)),
                        onPressed: () => fermerPuis(onPanier),
                        child: Text(l.actionVoirPanier),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
