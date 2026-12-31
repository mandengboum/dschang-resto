# Service Commandes

Passer une commande (sur place, à emporter, livraison) et suivre ses statuts. Port 3003, base `commandes`.

## Routes (relayées par la passerelle sous `/api/v1`)

| Méthode | Route                                         | Qui                                                      |
| ------- | --------------------------------------------- | -------------------------------------------------------- |
| POST    | `/commandes` (`Idempotency-Key`)              | client                                                   |
| GET     | `/commandes?page&taillePage`                  | utilisateur connecté (les siennes)                       |
| GET     | `/commandes/{id}`                             | client de la commande, restaurateur du restaurant, admin |
| POST    | `/commandes/{id}/statut`                      | client (annuler) ; restaurateur propriétaire ou admin    |
| GET     | `/bons`                                       | client (bons offerts après un grand retard)              |
| POST    | `/commandes/{id}/preparation`                 | restaurateur propriétaire ou admin (ajouter du temps)    |
| GET     | `/restaurants/{id}/commandes?statut=a,b&date` | restaurateur propriétaire ou admin                       |

Les flux SSE (`/commandes/{id}/flux`, `/restaurants/{id}/commandes/flux`) sont servis par la passerelle, qui relit
la commande par `commandes.commande.lire` à chaque événement du flux `COMMANDES`.

## Règles

- **Prix côté serveur** : `restaurants.carte.verifier` donne nom, état, services, frais, zone et prix. Les prix sont
  figés dans `lignes_commande` ; ceux envoyés par l'app sont ignorés. Frais de livraison seulement en mode livraison.
  Commission `calculerCommission(sousTotal)` (7,5 %, 0 en espèces), figée à la création, hors frais de livraison, gardée en base mais absente de l'API.
- **Refus à la création** (422) : `RESTAURANT_FERME` (non validé ou fermé), `MODE_NON_PROPOSE` (`sur_place` toujours
  permis), `HORS_ZONE_LIVRAISON` (zone non vide sans le quartier, sans tenir compte de la casse),
  `PLAT_INDISPONIBLE` (`details.platIds`). Restaurant inconnu : 404 `RESTAURANT_INTROUVABLE`.
- **Numéro** lisible par restaurant (`DR-0001`, `DR-0002`…), tiré d'un compteur verrouillé dans la transaction.
- **Statuts** : `transitionCommandePermise` des contrats, sinon 409 `TRANSITION_INTERDITE`. Le client ne peut
  qu'annuler une commande `recue`, ou `acceptee` à partir de `annulableLe`. Motif obligatoire pour `refusee` et `annulee` (400 `MOTIF_REQUIS`). Une commande
  Mobile Money ne passe à `acceptee` qu'avec un paiement `reussi` (409 `PAIEMENT_EN_ATTENTE`).
- **Temps** (`src/domaine/estimation.ts`) : heure prévue à chaque étape, retards annoncés au client, retard réparti
  entre restaurant et livreur. Règles dans [docs/architecture.md](../../docs/architecture.md).
- **Paiement** : `statutPaiement` vaut `a_encaisser` (espèces, `reussi` quand la commande est livrée, retirée ou
  servie) ou `en_attente` (Mobile Money), puis suit
  `paiements.paiement.reussi/echoue` (consommateur durable `commandes-paiements` sur le flux `PAIEMENTS`). Un succès
  n'est jamais écrasé par un échec ; un `id` déjà traité est ignoré (`evenements_traites`). Chaque changement publie
  `commandes.commande.paiement_change`, relayé par la passerelle dans les flux SSE.
- **Événements** : `commandes.commande.creee` et `.statut_change`, écrits dans `outbox` dans la même transaction, puis
  publiés sur le flux `COMMANDES` créé avec `sujetsDuFlux` (jamais `commandes.>`, qui capterait les requêtes internes).
- **Requêtes internes servies** : `commandes.commande.lire` (objet `Commande`), `commandes.commande.montant`
  (`total`, `modePaiement`, `statut` ; commande d'un autre client = introuvable), `commandes.client.a_commande`
  (dernière commande `livree` ou `servie` du client dans le restaurant) et `commandes.commande.livraison` (adresse,
  téléphone, `aEncaisser` = total en espèces non réglé, sinon 0 ; commande sans livraison : `MODE_NON_LIVRAISON`).
  Erreur : `{ erreur: { code: 'COMMANDE_INTROUVABLE' } }`.
- **Événement `creee`** : porte aussi les `lignes` aux prix figés (sans les notes du client), pour Avis et rapports.
- **Livraison par course (sprint 2)** : `livraisons.course.statut_change` (consommateur durable `commandes-courses` sur
  le flux `LIVRAISONS`) tient la course sur la commande (id, livreur, statut). `recuperee` fait passer une commande
  `prete` à `en_route`, `livree` ou `non_remise` la terminent (via `en_route` si besoin). En espèces,
  `statutPaiement` passe à `reussi` (+ `paiement_change`) si l'argent est encaissé. Personne ne demande `en_route`,
  `livree` ou `non_remise` par `POST /commandes/{id}/statut` pour une livraison (409, `raison: passer_par_la_course`) :
  un restaurateur qui livre lui-même s'ajoute comme livreur et saisit le code du client.
- **Espèces après achats en ligne** : la plateforme ne prend rien sur les espèces, elle gagne sur Mobile Money. Un client
  paie donc en espèces une seule fois pour 2 achats payés en ligne et reçus (`livree` ou `servie`), tous modes confondus ;
  sinon 403 `ESPECES_APRES_ACHATS` (`details.achatsManquants`). Le compteur repart à chaque commande en espèces, sauf si
  elle est refusée ou annulée ; les achats en trop ne se cumulent pas, un achat remboursé ne compte pas.
  `GET /commandes/especes` dit à l'app si le client y a droit.
- **Livraisons non remises** : après 2 retenues contre un client, 403 `ESPECES_REFUSEES` pour les espèces ; après 3,
  403 `CLIENT_BLOQUE`. Une réclamation acceptée (`livraisons.reclamation.tranchee`) retire le signalement.
- **Remboursement** : une commande Mobile Money payée puis refusée ou annulée est remboursée par Paiements ;
  `paiements.paiement.rembourse` fait passer `statutPaiement` de `reussi` à `rembourse`, définitif.
- **Idempotence** : `Idempotency-Key` (UUID) obligatoire sur `POST /commandes`, par utilisateur, réponse conservée 24 h
  dans Redis. Clé absente : 400 `IDEMPOTENCY_KEY_REQUISE` ; même clé avec un autre corps : 409 `IDEMPOTENCE_CONFLIT`.

## Variables

`PORT` (3003), `MONGODB_URL`, `NATS_URL`, `REDIS_URL`, `OUTBOX_INTERVALLE_MS` (2000 ; 0 désactive le relais),
`ACHATS_EN_LIGNE_AVANT_ESPECES` (2 ; 0 permet toujours les espèces), `RETARDS_INTERVALLE_MS` (60000 ; 0 désactive la relève
des retards).
Collections, règles et index (`src/db/collections.ts`) sont créés au démarrage.

## Tests

`pnpm --filter @resto/commandes test` : unitaires (machine à états, recalcul des prix) et intégration sur MongoDB
(`pnpm infra:up` ; base jetable `commandes_test`).
