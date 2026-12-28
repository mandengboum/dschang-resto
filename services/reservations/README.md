# Service Réservations

Réserver une table sur un créneau et la gérer côté restaurant. Port 3004, base `reservations`.

## Routes (relayées par la passerelle sous `/api/v1`)

| Méthode | Route                                       | Qui                                                   |
| ------- | ------------------------------------------- | ----------------------------------------------------- |
| GET     | `/restaurants/{id}/creneaux?date&personnes` | public                                                |
| POST    | `/reservations` (`Idempotency-Key`)         | client                                                |
| GET     | `/reservations`                             | utilisateur connecté (les siennes)                    |
| POST    | `/reservations/{id}/statut`                 | client (annuler) ; restaurateur propriétaire ou admin |
| GET     | `/restaurants/{id}/reservations?date`       | restaurateur propriétaire ou admin                    |

## Règles

- **Tranches et types de table** : fixés par le restaurant (`tranchesReservation`, `typesTable`). Un type a un nom, un prix
  par réservation et un nombre de places. Sans type : une table « Standard » à 500 FCFA.
- **Créneaux** sans tranche fixée : à partir des `horaires` et de la configuration renvoyés par `restaurants.reservation.config`.
  Début à l'ouverture puis tous les `dureeCreneauMinutes`, le dernier finit au plus tard à la fermeture.
  Plusieurs plages par jour possibles ; une plage qui franchit minuit compte ses créneaux d'après minuit pour le lendemain
  (un créneau appartient à la date où il commence). Un créneau commencé n'est plus proposé (heure de Dschang).
  `personnes` (2 par défaut) masque les créneaux qui n'ont plus assez de places.
- **Places restantes**, par tranche et par type de table = places du type − personnes des réservations `demandee` ou
  `confirmee`, tenues dans `occupation_creneaux`.
- **Pas de surréservation** : la réservation prend ses places par un seul `INSERT … ON CONFLICT DO UPDATE … WHERE
places_prises + n <= capacité`, qui verrouille la ligne du créneau. Sinon 409 `CRENEAU_COMPLET`.
- **Statuts** : `TRANSITIONS_RESERVATION` ; le client ne peut qu'annuler ; sortir de `demandee`/`confirmee` rend les places.
- **Paiement** : une demande naît `en_attente` de paiement, avec 30 minutes pour payer ; le restaurant ne la voit et n'est
  prévenu qu'une fois payée. Le consommateur suit `paiements.reservation.*`. Un paiement arrivé trop tard est rendu.
- **Remboursement** : aucun si le client annule. Si le restaurant refuse, annule ou ne répond pas dans les 2 h qui suivent
  le début du créneau, `reservations.reservation.a_rembourser` demande à Paiements de tout rendre. Les 200 FCFA de la
  plateforme restent à la charge du restaurant (comptés par Avis et rapports).
- **Clôture** : `planificateur.ts` libère les demandes non payées et refuse celles restées sans réponse.
- **Événements** : `reservations.reservation.creee` (une fois payée), `.statut_change` et `.a_rembourser`, écrits dans `outbox` dans la même transaction,
  puis publiés sur le flux `RESERVATIONS` (sujets exacts, `Nats-Msg-Id` = `id` de l'enveloppe).
- **Idempotence** : `Idempotency-Key` (UUID) obligatoire sur `POST /reservations`, réponse conservée 24 h dans Redis.

## Variables

`PORT` (3004), `DATABASE_URL`, `NATS_URL`, `REDIS_URL`, `OUTBOX_INTERVALLE_MS` (500 ; 0 désactive le relais),
`CLOTURES_INTERVALLE_MS` (60000 ; 0 désactive les clôtures).
Les migrations (`migrations/NNN_*.sql`) s'appliquent au démarrage.

## Tests

`pnpm --filter @resto/reservations test` : unitaires (grille de créneaux, statuts) et intégration sur PostgreSQL
(`pnpm infra:up` ; base `reservations_test` créée au besoin, ou `DATABASE_URL_TEST`).
