import 'dart:math' as math;

import 'modeles.dart';

/// Mêmes valeurs que `packages/contracts/src/trajet.ts` : à changer ensemble.
const trajetParDefautMinutes = 15;
const margeEstimationMinutes = 10;

/// Durée estimée d'un trajet en ville : distance à vol d'oiseau, +40 % de route, 20 km/h, 3 minutes de manœuvre.
int minutesTrajet(Position? de, Position? vers) {
  if (de == null || vers == null) return trajetParDefautMinutes;
  double rad(double d) => d * math.pi / 180;
  final h =
      math.pow(math.sin(rad(vers.lat - de.lat) / 2), 2) +
      math.cos(rad(de.lat)) * math.cos(rad(vers.lat)) * math.pow(math.sin(rad(vers.lng - de.lng) / 2), 2);
  final metres = (2 * 6371000 * math.asin(math.sqrt(h))).round();
  return math.min(90, (metres * 1.4 / 1000 / 20 * 60).ceil() + 3);
}
