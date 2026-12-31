import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/erreur_api.dart';
import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../pro/commun_pro.dart';

/// Restaurants du compte, quel que soit leur statut (vide : le restaurateur doit en inscrire un).
final mesRestaurantsProvider = FutureProvider<List<Restaurant>>((ref) => ref.watch(apiProvider).listerMesRestaurants());

/// Le restaurant géré : le premier validé, sinon le premier inscrit.
Restaurant restaurantPrincipal(List<Restaurant> mes) =>
    mes.where((r) => r.statut == StatutRestaurant.valide).firstOrNull ?? mes.first;

/// Restaurant géré, avec sa carte (un restaurateur n'en a qu'un au lancement).
final monRestaurantProvider = FutureProvider<Restaurant>((ref) async {
  final mes = await ref.watch(mesRestaurantsProvider.future);
  if (mes.isEmpty) throw const ErreurApi('RESTAURANT_INTROUVABLE', statutHttp: 404);
  return ref.watch(apiProvider).lireRestaurant(restaurantPrincipal(mes).id);
});

/// Commandes du restaurant, tenues à jour par le flux temps réel.
final commandesRestoProvider = StreamProvider.autoDispose<List<Commande>>((ref) async* {
  final api = ref.watch(apiProvider);
  final r = await ref.watch(monRestaurantProvider.future);
  final parId = {for (final c in await api.listerCommandesRestaurant(r.id)) c.id: c};
  List<Commande> trie() => parId.values.toList()..sort((a, b) => b.creeLe.compareTo(a.creeLe));
  yield trie();
  await for (final c in api.suivreCommandesRestaurant(r.id)) {
    parId[c.id] = c;
    yield trie();
  }
});

/// Réservations du restaurant pour une date AAAA-MM-JJ.
final reservationsRestoProvider = FutureProvider.autoDispose.family<List<Reservation>, String>((ref, date) async {
  final r = await ref.watch(monRestaurantProvider.future);
  return ref.watch(apiProvider).listerReservationsRestaurant(r.id, date: date);
});

/// Toutes les réservations à venir (pour les pastilles de la bande de dates).
final reservationsAVenirProvider = FutureProvider.autoDispose<List<Reservation>>((ref) async {
  final r = await ref.watch(monRestaurantProvider.future);
  return ref.watch(apiProvider).listerReservationsRestaurant(r.id);
});

final statsRestoProvider = FutureProvider.autoDispose.family<Statistiques, Periode>((ref, p) async {
  final r = await ref.watch(monRestaurantProvider.future);
  final b = p.bornes();
  return ref.watch(apiProvider).lireStatistiquesRestaurant(r.id, du: b.du, au: b.au);
});

final livreursRestoProvider = FutureProvider.autoDispose<List<Livreur>>((ref) async {
  final r = await ref.watch(monRestaurantProvider.future);
  return ref.watch(apiProvider).listerLivreursRestaurant(r.id);
});

final collaborationsRestoProvider = FutureProvider.autoDispose<List<Collaboration>>((ref) async {
  final r = await ref.watch(monRestaurantProvider.future);
  return ref.watch(apiProvider).listerCollaborationsRestaurant(r.id, statut: StatutCollaboration.demandee);
});

/// Course d'une commande en livraison (pour savoir si un livreur est attribué).
/// Relue régulièrement dès qu'un livreur est choisi : il accepte, confirme le plat, ou son code se bloque.
final courseCommandeProvider = FutureProvider.autoDispose.family<Course, String>((ref, commandeId) async {
  final k = await ref.watch(apiProvider).lireCourseCommande(commandeId);
  if (ref.mounted && const {StatutCourse.proposee, StatutCourse.acceptee, StatutCourse.recuperee}.contains(k.statut)) {
    final minuteur = Timer(const Duration(seconds: 20), ref.invalidateSelf);
    ref.onDispose(minuteur.cancel);
  }
  return k;
});
