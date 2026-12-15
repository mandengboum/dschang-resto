# Architecture technique (sprint 1)

Référence fonctionnelle : [cahier des charges](https://claude.ai/artifact/AXNpBisCACbWuymEdJBDe8).
Contrats : [`packages/contracts`](../packages/contracts) — API REST dans `openapi/api-v1.yaml`, événements et requêtes internes dans `src/evenements.ts`.

## Vue d'ensemble

```
App Flutter (Android, iOS, web)
        │ HTTPS  /api/v1  (+ SSE pour le temps réel)
        ▼
Passerelle API (NestJS) ── vérifie le JWT, droits par rôle, limite de débit, X-Request-Id
        │ HTTP interne (relais)            ▲ abonnements NATS → flux SSE
        ▼                                  │
┌──────────┬─────────────┬───────────┬──────────────┬───────────┐
│ comptes  │ restaurants │ commandes │ reservations │ paiements │   sprint 1
└──────────┴─────────────┴───────────┴──────────────┴───────────┘
     │ chacun sa base PostgreSQL          │ NATS JetStream (événements + request/reply)
     ▼                                    ▼
 PostgreSQL 16 · Redis 7 (codes SMS, idempotence, limite de débit) · NATS
```

Sprints suivants : `livraisons`, `notifications` (FCM + SMS), `avis-rapports` (avis, statistiques, PDF).

## Responsabilités

| Service      | Possède                                                       | Publie                                                         | Écoute                                                                                                             |
| ------------ | ------------------------------------------------------------- | -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| comptes      | utilisateurs, rôles, codes SMS, jetons                        | `comptes.utilisateur.cree`                                     | —                                                                                                                  |
| restaurants  | restaurants, horaires, services, carte, catégories, recherche | `restaurants.restaurant.*`, `restaurants.services.modifies`    | — ; répond à `restaurants.carte.verifier`, `restaurants.restaurant.proprietaire`, `restaurants.reservation.config` |
| commandes    | commandes, lignes (prix figés), historique de statuts         | `commandes.commande.creee`, `commandes.commande.statut_change` | `paiements.paiement.reussi/echoue` (met à jour `statutPaiement`) ; répond à `commandes.commande.montant`           |
| reservations | réservations, occupation par créneau                          | `reservations.reservation.*`                                   | —                                                                                                                  |
| paiements    | paiements, échanges avec l'agrégateur                         | `paiements.paiement.*`                                         | —                                                                                                                  |
| passerelle   | aucune donnée                                                 | —                                                              | `commandes.*`, `reservations.*` pour les flux SSE                                                                  |

## Règles

1. **Un service, une base.** Aucun service ne lit la base d'un autre ; il passe par une requête NATS (délai max 2 s) ou un événement.
2. **Authentification à la passerelle.** Jeton d'accès JWT de 15 min (`sub`, `roles`), rafraîchissement de 30 jours à usage unique. La passerelle transmet `X-Utilisateur-Id` et `X-Roles` aux services, qui ne sont jamais exposés directement.
3. **Contrôle de propriété dans le service** (un restaurateur ne touche qu'à ses restaurants), via `restaurants.restaurant.proprietaire`.
4. **Prix côté serveur.** Commandes relit les prix par `restaurants.carte.verifier` et les fige dans la commande. La commission (5 %, entier XAF arrondi à l'inférieur) est calculée par `calculerCommission`.
5. **Réseau instable.** Toute création (commande, réservation, paiement) exige un en-tête `Idempotency-Key` ; la réponse est conservée 24 h dans Redis.
6. **Événements idempotents.** L'`id` de l'enveloppe sert de `Nats-Msg-Id` ; un consommateur ignore un `id` déjà traité. Pour publier après une écriture en base, utiliser une table `outbox` dans la même transaction.
7. **Temps réel.** La passerelle relaie `commandes.commande.*` en Server-Sent Events (`/restaurants/{id}/commandes/flux`, `/commandes/{id}/flux`). Objectif : moins de 5 s.
8. **Statuts.** Les transitions autorisées sont dans `TRANSITIONS_COMMANDE` et `TRANSITIONS_RESERVATION` ; toute autre transition renvoie 409 `TRANSITION_INTERDITE`.
9. **Erreurs.** Corps `{ code, message, details? }` ; `code` est stable, `message` suit `Accept-Language` (fr par défaut).
10. **Paiements.** Sprint 1 : espèces + agrégateur en mode test derrière une interface `FournisseurPaiement`, pour changer d'agrégateur sans toucher au reste.

## Ports en local

| Service      | Port |
| ------------ | ---- |
| passerelle   | 3000 |
| comptes      | 3001 |
| restaurants  | 3002 |
| commandes    | 3003 |
| reservations | 3004 |
| paiements    | 3005 |

## Pile par service

NestJS 12, TypeScript strict, accès base avec migrations versionnées, tests `node:test` (unitaires sur les règles métier, intégration sur PostgreSQL de Docker Compose). Chaque service a son `Dockerfile` et une entrée dans `infra/docker-compose.yml`.
