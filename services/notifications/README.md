# Service Notifications

Push Firebase Cloud Messaging (gratuit), boîte de notifications, rappels de réservation et annonces de l'admin.
Port 3007, base `notifications`.

## Routes (relayées par la passerelle sous `/api/v1`)

| Méthode | Route                                       | Qui                                                               |
| ------- | ------------------------------------------- | ----------------------------------------------------------------- |
| POST    | `/appareils` `{ jetonFcm, plateforme }`     | utilisateur connecté ; idempotent par jeton (204)                 |
| DELETE  | `/appareils/{jetonFcm}`                     | utilisateur connecté, son propre jeton seulement (204)            |
| GET     | `/notifications?page&taillePage`            | utilisateur connecté : sa boîte, plus récentes d'abord, `nonLues` |
| POST    | `/notifications/lues` `{ ids? }`            | utilisateur connecté ; toutes si `ids` est absent (204)           |
| POST    | `/admin/annonces` `{ cible, titre, texte }` | admin ; 202 `{ id }`                                              |

## Qui reçoit quoi

Un consommateur JetStream durable par flux (`notifications-<flux>`), filtré sur les sujets utiles :

| Événement                                                              | Destinataire                                            | Type                                               |
| ---------------------------------------------------------------------- | ------------------------------------------------------- | -------------------------------------------------- |
| `commandes.commande.creee`                                             | restaurateur                                            | `commande_nouvelle`                                |
| `commandes.commande.statut_change`                                     | client (annulation par le client : restaurateur)        | `commande_statut`, `commande_annulee_client`       |
| `commandes.commande.paiement_change` (reussi/echoue, hors espèces)     | client                                                  | `paiement_reussi`, `paiement_echoue`               |
| `commandes.commande.estimation_change` (ajout, retard)                 | client                                                  | `commande_retard`                                  |
| `livraisons.course.plat_remis` (livreur pas encore confirmé)           | livreur                                                 | `plat_remis`                                       |
| `commandes.bon.offert`                                                 | client ; restaurateur s'il paie le bon                  | `bon_offert`, `bon_a_charge`                       |
| `livraisons.avertissement.donne/tranche`                               | livreur                                                 | `avertissement`, `raison_tranchee`                 |
| `livraisons.avertissement.conteste`                                    | admins connus                                           | `raison_a_examiner`                                |
| `livraisons.prime.a_verser`                                            | livreur                                                 | `prime_gagnee`                                     |
| `paiements.prime.reussi/echoue`                                        | livreur                                                 | `prime_versee`, `prime_bloquee`                    |
| `reservations.reservation.creee`                                       | restaurateur                                            | `reservation_nouvelle`                             |
| `reservations.reservation.statut_change` (confirmee, refusee, annulee) | client (annulation par le client : restaurateur)        | `reservation_statut`, `reservation_annulee_client` |
| `livraisons.course.statut_change` (proposee)                           | livreur                                                 | `course_proposee`                                  |
| `livraisons.collaboration.demandee`                                    | restaurateur                                            | `collaboration_demandee`                           |
| `livraisons.collaboration.acceptee/refusee`                            | livreur                                                 | `collaboration_decidee`                            |
| `livraisons.course.statut_change` (refus ou abandon du livreur)        | restaurateur                                            | `course_refusee`                                   |
| `livraisons.livreur.inscrit` (indépendant)                             | admins connus                                           | `livreur_a_valider`                                |
| `livraisons.livreur.statut_change` (valide, refuse, suspendu)          | livreur                                                 | `livreur_decide`                                   |
| `restaurants.restaurant.soumis`                                        | admins connus                                           | `restaurant_a_valider`                             |
| `restaurants.restaurant.valide/refuse/suspendu`                        | restaurateur                                            | `restaurant_decide`                                |
| `avis.avis.publie`                                                     | restaurateur                                            | `avis_publie`                                      |
| `avis.reponse.publiee`                                                 | client                                                  | `avis_reponse`                                     |
| `avis.commentaire.publie`                                              | restaurateur, et auteur du commentaire auquel on répond | `commentaire_nouveau`, `commentaire_reponse`       |
| `avis.livreur.note`                                                    | livreur                                                 | `livreur_note`                                     |
| `avis.contenu.signale`                                                 | admins connus                                           | `contenu_signale`                                  |
| `avis.contenu.retire`                                                  | auteur du contenu retiré                                | `contenu_retire`                                   |
| `notifications.annonce.publiee`                                        | utilisateurs connus de la cible                         | `annonce`                                          |
| rappel programmé                                                       | client, 2 h avant le créneau                            | `reservation_rappel`                               |

- **Restaurateur** : `restaurants.restaurant.resume` (nom, propriétaire), gardé en cache dans `proprietaires`. Le cache
  est rempli par `restaurants.restaurant.soumis` et vidé par `valide`, `refuse`, `suspendu`. Si Restaurants ne répond
  pas, l'événement est relivré 5 s plus tard (écarté et journalisé après 20 essais).
- **Langue** : `comptes.utilisateur.contact` à chaque notification ; à défaut, la dernière langue connue
  (`comptes.utilisateur.cree`, réponses précédentes), sinon le français. Textes dans `src/textes/textes.ts`.
- **Annonces** : enregistrées puis publiées par l'outbox ; le consommateur du flux `NOTIFICATIONS` crée une
  notification par utilisateur connu de la cible. Les rôles viennent de `comptes.utilisateur.cree` et `comptes.utilisateur.roles_modifies` (liste complète, qui remplace la précédente), complétés par `X-Roles` sur les routes de ce service, `livraisons.livreur.inscrit` et `restaurants.restaurant.soumis`.
- **Rappels** : date et heure retenues depuis `reservations.reservation.creee` ; `confirmee` programme le rappel à
  créneau − 2 h (heure de Dschang, UTC+1) ; `annulee`, `refusee`, `honoree`, `absent` le suppriment. La collection `rappels`
  est relue chaque minute ; un rappel dont le créneau a commencé est clos sans envoi.
- **Idempotence** : `evenements_traites` (règle 6), et une seule notification par origine et destinataire.
- **Push** : chaque notification est enregistrée, puis poussée après validation à tous les appareils du destinataire.
  Interface `EnvoyeurPush` : `EnvoyeurFcm` (API HTTP v1, sans SDK) si `FCM_COMPTE_SERVICE` est fourni, sinon
  `EnvoyeurConsole` (journal). Un jeton refusé par Firebase (`UNREGISTERED`) est supprimé. Un push raté laisse la
  notification dans la boîte.

## Variables

`PORT` (3007), `MONGODB_URL`, `NATS_URL`, `FCM_COMPTE_SERVICE` (JSON du compte de service Firebase, brut ou en
base64 ; jamais dans le dépôt), `RAPPELS_INTERVALLE_MS` (60000 ; 0 désactive), `OUTBOX_INTERVALLE_MS` (2000 ; 0 désactive).
Collections, règles et index (`src/db/collections.ts`) sont créés au démarrage.

## Tests

`pnpm --filter @resto/notifications test` : textes et horaires (unitaires), routage, langues, rappels, jetons, API et
annonces sur MongoDB (base jetable `notifications_test`), client FCM avec un faux
Google, consommateur durable sur un vrai NATS JetStream (ignoré s'il est injoignable).
