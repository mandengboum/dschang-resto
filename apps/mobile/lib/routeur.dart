import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'api/modeles.dart';
import 'ecrans/aide.dart';
import 'ecrans/avis/avis_restaurant.dart';
import 'ecrans/avis/notes_livreur.dart';
import 'ecrans/bienvenue.dart';
import 'ecrans/auth/inscription.dart';
import 'ecrans/chargement.dart';
import 'ecrans/client/accueil.dart';
import 'ecrans/client/carte_restaurants.dart';
import 'ecrans/client/coquille_client.dart';
import 'ecrans/client/fiche_restaurant.dart';
import 'ecrans/client/onglets_a_venir.dart';
import 'ecrans/client/panier.dart';
import 'ecrans/client/recherche.dart';
import 'ecrans/client/reservation.dart';
import 'ecrans/client/suivi_commande.dart';
import 'ecrans/admin/commandes.dart';
import 'ecrans/admin/gestion.dart';
import 'ecrans/admin/moderation.dart';
import 'ecrans/admin/rapports.dart';
import 'ecrans/admin/avertissements.dart';
import 'ecrans/admin/reclamations.dart';
import 'ecrans/admin/tableau.dart';
import 'ecrans/connexion.dart';
import 'ecrans/livreur/course_en_cours.dart';
import 'ecrans/livreur/courses.dart';
import 'ecrans/livreur/historique.dart';
import 'ecrans/livreur/inscription_livreur.dart';
import 'ecrans/livreur/ponctualite.dart';
import 'ecrans/livreur/toutes_courses.dart';
import 'ecrans/livreur/travailler_restaurant.dart';
import 'ecrans/notifications.dart';
import 'ecrans/pro/coquilles.dart';
import 'ecrans/pro/commun_pro.dart';
import 'ecrans/regles.dart';
import 'ecrans/restaurateur/carte.dart';
import 'ecrans/restaurateur/commandes.dart';
import 'ecrans/restaurateur/inscription_restaurant.dart';
import 'ecrans/restaurateur/livreurs.dart';
import 'ecrans/restaurateur/paie_livreurs.dart';
import 'ecrans/restaurateur/reservations.dart';
import 'ecrans/restaurateur/ventes.dart';
import 'etat/fournisseurs.dart';
import 'theme/tokens.g.dart';
import 'ui/adaptatif.dart';

export 'ui/adaptatif.dart' show accueilDuRole;

/// Rôle requis pour un chemin, ou `null` pour les pages hors espace.
Role? roleDuChemin(String chemin) => espaceDuChemin(chemin);

/// Pages ouvertes sans être connecté.
const pagesPubliques = {'/connexion', '/inscription'};

/// Pages d'information, ouvertes à tous, connectés ou non.
const pagesInfo = {'/aide', '/a-propos', '/conditions', '/confidentialite', '/suppression-compte'};

/// Page bloquante d'un compte connecté qui n'a pas accepté les conditions en vigueur.
const pageAccord = '/accepter-conditions';

/// Écrans de bienvenue, montrés une fois par appareil avant la connexion (téléphone et tablette).
const pageBienvenue = '/bienvenue';

/// Décide où envoyer l'utilisateur selon sa session et son rôle.
/// [bienvenueVue] : écrans de bienvenue déjà vus sur l'appareil, `null` si on ne le sait pas encore.
String? redirection(EtatSession etat, String chemin, {bool? bienvenueVue = true}) {
  if (!etat.chargee) return chemin == '/chargement' ? null : '/chargement';
  if (pagesInfo.contains(chemin)) return null;
  final u = etat.utilisateur;
  if (u == null) {
    // Un lien direct vers l'inscription (ex. pour un restaurateur) garde son chemin.
    if (chemin == '/inscription') return null;
    if (bienvenueVue == null) return chemin == '/chargement' ? null : '/chargement';
    if (!bienvenueVue) return chemin == pageBienvenue ? null : pageBienvenue;
    return pagesPubliques.contains(chemin) ? null : '/connexion';
  }
  if (u.conditionsVersion != versionConditions) return chemin == pageAccord ? null : pageAccord;
  if (pagesPubliques.contains(chemin) || const {'/chargement', '/', pageAccord, pageBienvenue}.contains(chemin)) {
    return accueilDuRole(u.rolePrincipal);
  }
  // « /livreur » seul mène à l'onglet d'accueil de l'espace.
  for (final r in u.roles) {
    if (chemin == '/${r.valeur}') return accueilDuRole(r);
  }
  final requis = roleDuChemin(chemin);
  if (requis != null && !u.roles.contains(requis)) return accueilDuRole(u.rolePrincipal);
  // Déjà livreur : le formulaire « devenir livreur » n'a plus lieu d'être.
  if (chemin == '/devenir-livreur' && u.roles.contains(Role.livreur)) return accueilDuRole(Role.livreur);
  return null;
}

final routeurProvider = Provider<GoRouter>((ref) {
  final rafraichir = ValueNotifier<int>(0);
  ref.listen(sessionProvider, (_, _) => rafraichir.value++);
  ref.listen(bienvenueVueProvider, (_, _) => rafraichir.value++);
  ref.onDispose(rafraichir.dispose);

  return GoRouter(
    initialLocation: '/chargement',
    refreshListenable: rafraichir,
    redirect: (context, state) => redirection(
      ref.read(sessionProvider),
      state.matchedLocation,
      // Sur grand écran, la page de connexion présente déjà la plateforme.
      bienvenueVue: estLarge(context) ? true : ref.read(bienvenueVueProvider),
    ),
    routes: [
      GoRoute(path: '/chargement', builder: (_, _) => const EcranChargement()),
      GoRoute(path: pageBienvenue, builder: (_, _) => const EcranBienvenue()),
      GoRoute(path: '/connexion', builder: (_, _) => const EcranConnexion()),
      GoRoute(
        path: '/inscription',
        builder: (_, s) => EcranInscription(roleInitial: roleDepuisParametre(s.uri.queryParameters['role'])),
      ),
      GoRoute(
        path: '/aide',
        builder: (_, _) => const EcranAide(espace: Role.client),
      ),
      GoRoute(path: '/a-propos', builder: (_, _) => const EcranAPropos()),
      GoRoute(path: '/conditions', builder: (_, _) => const EcranConditions()),
      GoRoute(path: '/confidentialite', builder: (_, _) => const EcranConfidentialite()),
      GoRoute(path: '/suppression-compte', builder: (_, _) => const EcranSuppressionCompte()),
      GoRoute(path: pageAccord, builder: (_, _) => const EcranAccepterConditions()),
      ShellRoute(
        builder: (_, s, enfant) => CadreEspace(chemin: s.uri.path, child: enfant),
        routes: [
          for (final r in Role.values)
            GoRoute(
              path: '/${r.valeur}/notifications',
              builder: (_, _) => EcranNotifications(espace: r),
            ),
          for (final r in Role.values) ...[
            GoRoute(
              path: '/${r.valeur}/aide',
              builder: (_, _) => ContenuCentre(child: EcranAide(espace: r)),
            ),
            GoRoute(
              path: '/${r.valeur}/a-propos',
              builder: (_, _) => const ContenuCentre(child: EcranAPropos()),
            ),
          ],
          GoRoute(path: '/devenir-livreur', builder: (_, _) => const EcranDevenirLivreur()),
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
                    builder: (_, s) => ContenuCentre(
                      largeurMax: largeurContenuMax - 2 * (Espace.e24 - Espace.e16),
                      child: EcranRecherche(
                        requeteInitiale: s.uri.queryParameters['q'],
                        cuisine: s.uri.queryParameters['cuisine'],
                      ),
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/client/commandes',
                    builder: (_, _) => const ContenuCentre(child: OngletCommandes()),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/client/reservations',
                    builder: (_, _) => const ContenuCentre(child: OngletReservations()),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/client/profil',
                    builder: (_, _) => const ContenuCentre(child: OngletProfil()),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/client/restaurants/:id',
            builder: (_, s) => EcranFicheRestaurant(restaurantId: s.pathParameters['id']!),
            routes: [
              GoRoute(
                path: 'reserver',
                builder: (_, s) => ContenuCentre(child: EcranReservation(restaurantId: s.pathParameters['id']!)),
              ),
              GoRoute(
                path: 'avis',
                builder: (_, s) => ContenuCentre(child: EcranAvisRestaurant(restaurantId: s.pathParameters['id']!)),
              ),
            ],
          ),
          GoRoute(
            path: '/client/carte',
            builder: (_, _) => const ContenuCentre(largeurMax: largeurContenuMax, child: EcranCarteRestaurants()),
          ),
          GoRoute(
            path: '/client/panier',
            builder: (_, _) => const ContenuCentre(child: EcranPanier()),
          ),
          GoRoute(
            path: '/client/commandes/:id/suivi',
            builder: (_, s) => ContenuCentre(child: EcranSuiviCommande(commandeId: s.pathParameters['id']!)),
          ),
          StatefulShellRoute.indexedStack(
            builder: (_, _, coquille) => CoquilleRestaurateur(coquille: coquille),
            branches: [
              _branche('/restaurateur/commandes', const EcranCommandesResto()),
              _branche('/restaurateur/carte', const EcranCarteResto()),
              _branche('/restaurateur/reservations', const EcranReservationsResto()),
              _branche('/restaurateur/livreurs', const EcranLivreursResto()),
              _branche('/restaurateur/stats', const EcranVentesResto()),
            ],
          ),
          GoRoute(path: '/restaurateur/profil', builder: (_, _) => const EcranProfilSimple()),
          GoRoute(path: '/restaurateur/mon-restaurant', builder: (_, _) => const EcranMonRestaurant()),
          StatefulShellRoute.indexedStack(
            builder: (_, _, coquille) => CoquilleLivreur(coquille: coquille),
            branches: [
              _branche('/livreur/courses', const EcranCoursesLivreur()),
              _branche('/livreur/historique', const EcranHistoriqueLivreur()),
              _branche('/livreur/profil', const EcranProfilLivreur()),
            ],
          ),
          GoRoute(
            path: '/livreur/courses/:id',
            builder: (_, s) => EcranCourseEnCours(courseId: s.pathParameters['id']!),
          ),
          GoRoute(path: '/admin/commandes', builder: (_, _) => const EcranCommandesAdmin()),
          GoRoute(
            path: '/admin/avis',
            builder: (_, _) => const ContenuCentre(child: EcranModeration()),
          ),
          GoRoute(
            path: '/restaurateur/avis',
            builder: (_, _) => const ContenuCentre(child: EcranAvisMonRestaurant()),
          ),
          GoRoute(
            path: '/livreur/notes',
            builder: (_, _) => const ContenuCentre(child: EcranMesNotes()),
          ),
          GoRoute(
            path: '/admin/reclamations',
            builder: (_, _) => const ContenuCentre(child: EcranReclamationsAdmin()),
          ),
          GoRoute(
            path: '/restaurateur/paie-livreurs',
            builder: (_, _) => const ContenuCentre(child: EcranPaieLivreurs()),
          ),
          GoRoute(
            path: '/admin/avertissements',
            builder: (_, _) => const ContenuCentre(child: EcranAvertissementsAdmin()),
          ),
          GoRoute(
            path: '/livreur/ponctualite',
            builder: (_, _) => const ContenuCentre(child: EcranPonctualite()),
          ),
          GoRoute(path: '/livreur/toutes', builder: (_, _) => const EcranToutesCourses()),
          GoRoute(path: '/livreur/restaurants', builder: (_, _) => const EcranTravaillerRestaurant()),
          StatefulShellRoute.indexedStack(
            builder: (_, _, coquille) => CoquilleAdmin(coquille: coquille),
            branches: [
              _branche('/admin/tableau', const EcranTableauAdmin()),
              _branche('/admin/restaurants', const EcranRestaurantsAdmin()),
              _branche('/admin/comptes', const EcranComptesAdmin()),
              _branche('/admin/rapports', const EcranRapportsAdmin()),
              _branche('/admin/profil', const ProfilPro()),
            ],
          ),
        ],
      ),
    ],
  );
});

StatefulShellBranch _branche(String chemin, Widget ecran) => StatefulShellBranch(
  routes: [GoRoute(path: chemin, builder: (_, _) => ecran)],
);
