# Microservices

Un dossier par service NestJS. `gateway/` sert de modèle : copier sa structure
(package.json, tsconfig, Dockerfile, test de santé) pour créer un service.

| Service        | Dossier         | Base PostgreSQL |
| -------------- | --------------- | --------------- |
| Passerelle API | `gateway/`      | —               |
| Comptes        | `comptes/`      | `comptes`       |
| Restaurants    | `restaurants/`  | `restaurants`   |
| Commandes      | `commandes/`    | `commandes`     |
| Réservations   | `reservations/` | `reservations`  |
| Paiements      | `paiements/`    | `paiements`     |

Les services se parlent par événements NATS (JetStream) et n'accèdent jamais à la base d'un autre service.

## Passerelle : relais et authentification

- La table de relais est dans `gateway/src/relais/routes.ts` (service par route, routes publiques selon `security: []` du contrat).
- Les URL internes se règlent par `COMPTES_URL`, `RESTAURANTS_URL`… (par défaut `http://localhost:3001` à `3005`).
- La passerelle retire toujours `X-Utilisateur-Id` et `X-Roles` envoyés par le client et les repose après vérification du jeton.
- Vérification JWT : implémenter `VerificateurJeton` (`gateway/src/auth/verificateur-jeton.ts`) et le brancher dans `gateway/src/auth/auth.module.ts`. Tant que ce n'est pas fait, toute route protégée répond 401.
- Les flux SSE (`/commandes/{id}/flux`, `/restaurants/{id}/commandes/flux`) sont servis par la passerelle depuis le flux JetStream `COMMANDES` : à chaque événement, la commande est relue par `commandes.commande.lire`. L'`id` SSE est la séquence JetStream (reprise par `Last-Event-ID`).
- Attention : un flux JetStream doit lister les sujets d'événements exacts (`SUJETS` des contrats), jamais `commandes.>`, sinon il capture aussi les requêtes `commandes.commande.lire` et y répond à la place du service.
