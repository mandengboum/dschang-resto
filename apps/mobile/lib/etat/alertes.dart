import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'plateforme/alertes.dart';

/// Autorisation d'afficher des alertes du navigateur.
enum EtatAlertes { indisponible, aDemander, accordees, refusees }

/// Alertes affichées par le navigateur quand l'onglet n'est pas au premier plan. Gratuit et sans compte :
/// elles ne demandent que l'onglet ouvert (le push Firebase, lui, marche aussi onglet fermé).
/// Sur téléphone, [etat] vaut toujours `indisponible` : le système affiche les pushs lui-même.
abstract interface class Alertes {
  EtatAlertes get etat;

  /// Pose la question à l'utilisateur ; à appeler depuis un clic.
  Future<EtatAlertes> demander();

  /// L'utilisateur regarde un autre onglet ou une autre fenêtre.
  bool get horsChamp;

  void afficher({required String id, required String titre, required String texte, required void Function() onClic});

  /// Données des pushs cliqués, transmises par `web/firebase-messaging-sw.js`.
  Stream<Map<String, String>> get ouvertures;
}

final alertesProvider = Provider<Alertes>((ref) => creerAlertes());
