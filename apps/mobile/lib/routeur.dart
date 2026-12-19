import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'api/modeles.dart';
import 'ecrans/chargement.dart';
import 'ecrans/client/accueil.dart';
import 'ecrans/client/coquille_client.dart';
import 'ecrans/client/fiche_restaurant.dart';
import 'ecrans/client/onglets_a_venir.dart';
import 'ecrans/client/panier.dart';
import 'ecrans/client/recherche.dart';
import 'ecrans/client/reservation.dart';
import 'ecrans/client/suivi_commande.dart';
import 'ecrans/connexion.dart';
import 'ecrans/espace_a_venir.dart';
import 'etat/fournisseurs.dart';

/// Chemin d'accueil de chaque rôle.
String accueilDuRole(Role r) => switch (r) {
  Role.client => '/client/accueil',
  Role.restaurateur => '/restaurateur',
  Role.livreur => '/livreur',
  Role.admin => '/admin',
};

/// Rôle requis pour un chemin, ou `null` pour les pages publiques.
Role? roleDuChemin(String chemin) {
  for (final r in Role.values) {
    if (chemin == '/${r.valeur}' || chemin.startsWith('/${r.valeur}/')) return r;
  }
  return null;
}

/// Décide où envoyer l'utilisateur selon sa session et son rôle.
String? redirection(EtatSession etat, String chemin) {
  if (!etat.chargee) return chemin == '/chargement' ? null : '/chargement';
  final u = etat.utilisateur;
  if (u == null) return chemin == '/connexion' ? null : '/connexion';
  if (chemin == '/connexion' || chemin == '/chargement' || chemin == '/') return accueilDuRole(u.rolePrincipal);
  final requis = roleDuChemin(chemin);
  if (requis != null && !u.roles.contains(requis)) return accueilDuRole(u.rolePrincipal);
  return null;
}

final routeurProvider = Provider<GoRouter>((ref) {
  final rafraichir = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => rafraichir.value++);
  ref.onDispose(rafraichir.dispose);

  return GoRouter(
    initialLocation: '/chargement',
    refreshListenable: rafraichir,
    redirect: (context, state) => redirection(ref.read(sessionProvider), state.matchedLocation),
    routes: [
      GoRoute(path: '/chargement', builder: (_, _) => const EcranChargement()),
      GoRoute(path: '/connexion', builder: (_, _) => const EcranConnexion()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, coquille) => CoquilleClient(coquille: coquille),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/client/accueil', builder: (_, _) => const EcranAccueil())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/client/recherche',
                builder: (_, s) => EcranRecherche(
                  requeteInitiale: s.uri.queryParameters['q'],
                  cuisine: s.uri.queryParameters['cuisine'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/client/commandes', builder: (_, _) => const OngletCommandes())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/client/reservations', builder: (_, _) => const OngletReservations())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/client/profil', builder: (_, _) => const OngletProfil())],
          ),
        ],
      ),
      GoRoute(
        path: '/client/restaurants/:id',
        builder: (_, s) => EcranFicheRestaurant(restaurantId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'reserver',
            builder: (_, s) => EcranReservation(restaurantId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: '/client/panier', builder: (_, _) => const EcranPanier()),
      GoRoute(
        path: '/client/commandes/:id/suivi',
        builder: (_, s) => EcranSuiviCommande(commandeId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/restaurateur',
        builder: (_, _) => const EspaceAVenir(role: Role.restaurateur),
      ),
      GoRoute(
        path: '/livreur',
        builder: (_, _) => const EspaceAVenir(role: Role.livreur),
      ),
      GoRoute(
        path: '/admin',
        builder: (_, _) => const EspaceAVenir(role: Role.admin),
      ),
    ],
  );
});
