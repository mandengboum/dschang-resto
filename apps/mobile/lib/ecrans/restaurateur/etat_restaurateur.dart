import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/modeles.dart';
import '../../api/modeles_sprint2.dart';
import '../../etat/fournisseurs.dart';
import '../pro/commun_pro.dart';

/// Restaurant géré (le premier de la liste ; un restaurateur n'en a qu'un au lancement).
final monRestaurantProvider = FutureProvider<Restaurant>((ref) async {
  final api = ref.watch(apiProvider);
  final mes = await api.listerMesRestaurants();
  return api.lireRestaurant(mes.first.id);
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
final courseCommandeProvider = FutureProvider.autoDispose.family<Course, String>(
  (ref, commandeId) => ref.watch(apiProvider).lireCourseCommande(commandeId),
);
