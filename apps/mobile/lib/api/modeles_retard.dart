// Grands retards de livraison : bon du client, avertissements et primes du livreur
// (packages/contracts/openapi/api-v1.yaml).
import 'dart:math' show min;

import 'modeles.dart';

E _enum<E extends ValeurApi>(List<E> valeurs, Object? v) =>
    valeurs.firstWhere((e) => e.valeur == v, orElse: () => throw FormatException('Valeur inconnue : $v'));
List<T> _liste<T>(Object? v, T Function(Json) f) => (v as List? ?? const []).map((e) => f(e as Json)).toList();

enum StatutBon with ValeurApi {
  disponible('disponible'),
  utilise('utilise'),
  expire('expire');

  const StatutBon(this.valeur);
  @override
  final String valeur;
  static StatutBon depuis(Object? v) => _enum(values, v);
}

/// Réduction offerte au client après une livraison en grand retard, à utiliser une fois.
class Bon {
  const Bon({
    required this.id,
    required this.montant,
    required this.statut,
    required this.commandeId,
    required this.restaurantNom,
    required this.expireLe,
  });
  final String id;
  final int montant;
  final StatutBon statut;

  /// Commande livrée en retard.
  final String commandeId;
  final String restaurantNom;
  final DateTime expireLe;

  /// Une commande coûte au moins 100 FCFA, comme sur le serveur (`TOTAL_MINIMUM_AVEC_BON`).
  int reductionSur(int total) => min(montant, total - 100).clamp(0, montant);

  Bon avec(StatutBon statut) => Bon(
    id: id,
    montant: montant,
    statut: statut,
    commandeId: commandeId,
    restaurantNom: restaurantNom,
    expireLe: expireLe,
  );

  factory Bon.fromJson(Json j) => Bon(
    id: j['id'] as String,
    montant: j['montant'] as int,
    statut: StatutBon.depuis(j['statut']),
    commandeId: j['commandeId'] as String,
    restaurantNom: j['restaurantNom'] as String,
    expireLe: DateTime.parse(j['expireLe'] as String),
  );
}

enum StatutAvertissement with ValeurApi {
  actif('actif'),
  conteste('conteste'),
  annule('annule'),
  solde('solde');

  const StatutAvertissement(this.valeur);
  @override
  final String valeur;
  static StatutAvertissement depuis(Object? v) => _enum(values, v);
}

enum MotifExcuse with ValeurApi {
  pluie('pluie'),
  panne('panne'),
  accident('accident'),
  client('client'),
  autre('autre');

  const MotifExcuse(this.valeur);
  @override
  final String valeur;
  static MotifExcuse depuis(Object? v) => _enum(values, v);
}

class Avertissement {
  const Avertissement({
    required this.id,
    required this.commandeId,
    required this.minutes,
    required this.statut,
    required this.creeLe,
    this.contestable = false,
    this.motif,
    this.description,
    this.livreurId,
    this.livreurNom,
  });
  final String id;
  final String commandeId;

  /// Retard dû au livreur, sans l'attente au restaurant.
  final int minutes;
  final StatutAvertissement statut;
  final DateTime creeLe;

  /// Le livreur peut encore donner une raison.
  final bool contestable;
  final MotifExcuse? motif;
  final String? description;

  /// Reçus par l'admin seulement.
  final String? livreurId;
  final String? livreurNom;

  Avertissement avec({required StatutAvertissement statut, MotifExcuse? motif, String? description}) => Avertissement(
    id: id,
    commandeId: commandeId,
    minutes: minutes,
    statut: statut,
    creeLe: creeLe,
    motif: motif ?? this.motif,
    description: description ?? this.description,
    livreurId: livreurId,
    livreurNom: livreurNom,
  );

  factory Avertissement.fromJson(Json j) => Avertissement(
    id: j['id'] as String,
    commandeId: j['commandeId'] as String,
    minutes: j['minutes'] as int,
    statut: StatutAvertissement.depuis(j['statut']),
    creeLe: DateTime.parse(j['creeLe'] as String),
    contestable: j['contestable'] as bool? ?? false,
    motif: j['motif'] == null ? null : MotifExcuse.depuis(j['motif']),
    description: j['description'] as String?,
    livreurId: j['livreurId'] as String?,
    livreurNom: j['livreurNom'] as String?,
  );
}

enum StatutPrime with ValeurApi {
  enCours('en_cours'),
  bloque('bloque'),
  verse('verse');

  const StatutPrime(this.valeur);
  @override
  final String valeur;
  static StatutPrime depuis(Object? v) => _enum(values, v);
}

class Prime {
  const Prime({
    required this.id,
    required this.montant,
    required this.livraisons,
    required this.statut,
    required this.creeLe,
  });
  final String id;
  final int montant;
  final int livraisons;
  final StatutPrime statut;
  final DateTime creeLe;

  factory Prime.fromJson(Json j) => Prime(
    id: j['id'] as String,
    montant: j['montant'] as int,
    livraisons: j['livraisons'] as int,
    statut: StatutPrime.depuis(j['statut']),
    creeLe: DateTime.parse(j['creeLe'] as String),
  );
}

/// Livraisons à l'heure, primes et avertissements du livreur connecté.
class Ponctualite {
  const Ponctualite({
    required this.aLHeure,
    required this.objectif,
    required this.montantPrime,
    this.primes = const [],
    this.avertissements = const [],
    this.avertissementsActifs = 0,
    this.seuilSuspension = 0,
    this.coursesParJour,
  });

  /// Livraisons à l'heure depuis la dernière prime.
  final int aLHeure;

  /// Livraisons demandées pour une prime ; 0 : pas de prime en ce moment.
  final int objectif;
  final int montantPrime;
  final List<Prime> primes;
  final List<Avertissement> avertissements;
  final int avertissementsActifs;

  /// Avertissements qui suspendent le livreur ; 0 : jamais.
  final int seuilSuspension;

  /// Courses permises par jour, si des retards répétés les limitent.
  final int? coursesParJour;

  factory Ponctualite.fromJson(Json j) => Ponctualite(
    aLHeure: j['aLHeure'] as int,
    objectif: j['objectif'] as int,
    montantPrime: j['montantPrime'] as int,
    primes: _liste(j['primes'], Prime.fromJson),
    avertissements: _liste(j['avertissements'], Avertissement.fromJson),
    avertissementsActifs: j['avertissementsActifs'] as int,
    seuilSuspension: j['seuilSuspension'] as int,
    coursesParJour: j['coursesParJour'] as int?,
  );
}
