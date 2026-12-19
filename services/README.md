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
| Livraisons     | `livraisons/`   | `livraisons`    |

Les services se parlent par événements NATS (JetStream) et n'accèdent jamais à la base d'un autre service.

## Passerelle : relais et authentification

- La table de relais est dans `gateway/src/relais/routes.ts` (service par route, routes publiques selon `security: []` du contrat).
- Les URL internes se règlent par `COMPTES_URL`, `RESTAURANTS_URL`… `AVIS_RAPPORTS_URL` (par défaut `http://localhost:3001` à `3008`).
- Limite de débit par IP sur `/auth/*` : 30 appels par minute, et 5 demandes de code SMS par 10 min (`LIMITE_AUTH`, `LIMITE_OTP`), compteur dans Redis. Réponse 429 `TROP_DE_DEMANDES` avec `Retry-After`. `TRUST_PROXY` (1 par défaut) indique le nombre de proxys devant la passerelle.
- Une réponse en flux est relayée en continu : le délai de 10 s ne porte que sur l'arrivée des en-têtes. `/courses/{id}/flux` est servi par la passerelle depuis le flux JetStream `LIVRAISONS` (relecture par `livraisons.course.lire`, accès : livreur de la course, client, restaurateur propriétaire, admin).
- La passerelle retire toujours `X-Utilisateur-Id` et `X-Roles` envoyés par le client et les repose après vérification du jeton.
- Vérification JWT : `gateway/src/auth/verificateur-jwt.ts` (EdDSA, clé publique `JWT_CLE_PUBLIQUE`). Sans cette variable, toute route protégée répond 401. Sur une route publique, un jeton valide pose quand même les en-têtes ; un jeton invalide est ignoré.
- Les flux SSE (`/commandes/{id}/flux`, `/restaurants/{id}/commandes/flux`) sont servis par la passerelle depuis le flux JetStream `COMMANDES` : à chaque événement, la commande est relue par `commandes.commande.lire`. L'`id` SSE est la séquence JetStream (reprise par `Last-Event-ID`).
- Attention : un flux JetStream doit lister les sujets d'événements exacts (`SUJETS` des contrats), jamais `commandes.>`, sinon il capture aussi les requêtes `commandes.commande.lire` et y répond à la place du service.
