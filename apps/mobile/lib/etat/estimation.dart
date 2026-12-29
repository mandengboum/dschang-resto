import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import '../api/modeles_sprint2.dart';
import '../api/trajet.dart';

/// Attente annoncée au client, de [min] à [max] minutes.
typedef Fourchette = ({int min, int max});

/// Attente restante d'une commande, ou `null` s'il n'y a plus rien à attendre.
///
/// L'heure vient du serveur (`arriveeVers`). Quand le livreur partage sa position, le trajet qu'il lui
/// reste la précise. Avant l'acceptation : délai habituel du restaurant et trajet.
Fourchette? estimer(
  Commande c, {
  required int delaiPreparation,
  required DateTime maintenant,
  Position? restaurant,
  Course? course,
}) {
  if (c.statut.estFinal) return null;
  final livraison = c.mode == ModeCommande.livraison;
  if (!livraison && c.statut == StatutCommande.prete) return null;
  final trajet = livraison ? c.trajetMinutes ?? minutesTrajet(restaurant, c.livraison?.position) : 0;
  final livreur = course?.positionLivreur;
  final client = c.livraison?.position ?? course?.position;

  int fin;
  if (c.statut == StatutCommande.enRoute && livreur != null && client != null) {
    fin = minutesTrajet(livreur, client) + margeEstimationMinutes;
  } else if (c.arriveeVers != null) {
    fin = (c.arriveeVers!.difference(maintenant).inSeconds / 60).ceil();
    // Livreur encore loin du restaurant : c'est lui qu'on attend, pas la cuisine.
    if (livreur != null && restaurant != null && c.statut != StatutCommande.enRoute) {
      fin = math.max(fin, minutesTrajet(livreur, restaurant) + trajet + margeEstimationMinutes);
    }
  } else {
    final cuisine = switch (c.statut) {
      StatutCommande.recue || StatutCommande.acceptee => delaiPreparation,
      StatutCommande.enPreparation => (delaiPreparation / 2).ceil(),
      _ => 0,
    };
    fin = cuisine + trajet + margeEstimationMinutes;
  }
  // Au pas de 5 minutes : « 35 à 45 min » ne prétend pas à plus de précision.
  final max = math.max(margeEstimationMinutes, (fin / 5).ceil() * 5);
  return (min: math.max(5, max - margeEstimationMinutes), max: max);
}

/// Heure actuelle, relue toutes les 30 secondes pour les écrans qui affichent une attente.
final horlogeProvider = StreamProvider.autoDispose<DateTime>(
  (ref) => Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now()),
);
