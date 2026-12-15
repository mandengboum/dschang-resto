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
