import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import 'fournisseurs.dart';

final categoriesProvider = FutureProvider<Categories>((ref) => ref.watch(apiProvider).listerCategories());

final restaurantsPopulairesProvider = FutureProvider<List<RestaurantResume>>((ref) async {
  final page = await ref.watch(apiProvider).listerRestaurants(taillePage: 10);
  return page.elements;
});

final restaurantProvider = FutureProvider.family<Restaurant, String>(
  (ref, id) => ref.watch(apiProvider).lireRestaurant(id),
);

/// Plat mis en avant sur l'accueil : le premier plat disponible du restaurant le mieux noté.
/// (Le contrat n'a pas encore de « plat du jour » ni de promotion : sprint 2.)
final platDuJourProvider = FutureProvider<(Plat, RestaurantResume)?>((ref) async {
  final populaires = await ref.watch(restaurantsPopulairesProvider.future);
  for (final r in populaires.where((r) => r.ouvertMaintenant)) {
    final fiche = await ref.watch(restaurantProvider(r.id).future);
    for (final p in fiche.carte) {
      if (p.disponible && p.categorie == 'plat') return (p, r);
    }
  }
  return null;
});

/// Quartier affiché tant que le client n'en a pas choisi.
const quartierInitial = 'foreke';

/// Quartier de livraison choisi par le client (en-tête de l'accueil, adresse du panier).
class ControleurQuartier extends Notifier<String> {
  @override
  String build() => quartierInitial;
  void choisir(String code) => state = code;
}

final quartierLivraisonProvider = NotifierProvider<ControleurQuartier, String>(ControleurQuartier.new);
