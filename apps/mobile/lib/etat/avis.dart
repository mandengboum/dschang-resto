import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles_sprint2.dart';
import 'fournisseurs.dart';

/// Notes d'un restaurant : moyenne, répartition, première page d'avis et ma note.
final avisRestaurantProvider = FutureProvider.autoDispose.family<PageAvis, String>(
  (ref, restaurantId) => ref.watch(apiProvider).listerAvis(restaurantId),
);

/// Moyennes de livreurs, par identifiant. Clé : les identifiants triés, séparés par des virgules.
final moyennesLivreursProvider = FutureProvider.autoDispose.family<Map<String, MoyenneLivreur>, String>((
  ref,
  ids,
) async {
  if (ids.isEmpty) return const {};
  final l = await ref.watch(apiProvider).lireMoyennesLivreurs(ids.split(','));
  return {for (final m in l) m.livreurId: m};
});

String cleMoyennes(Iterable<Livreur> livreurs) => (livreurs.map((l) => l.id).toList()..sort()).join(',');

/// Notes reçues par le livreur connecté.
final mesNotesProvider = FutureProvider.autoDispose<MesNotes>((ref) => ref.watch(apiProvider).lireMesNotes());
