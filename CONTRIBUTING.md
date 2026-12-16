# Conventions de travail

## Branches

- `main` est protégée : on n'y pousse jamais directement, tout passe par une pull request.
- Une branche par élément du backlog : `feat/restaurants-recherche`, `fix/commandes-statut`, `chore/ci-cache`.

## Commits (Conventional Commits)

```
<type>(<portée>): <résumé à l'impératif>
```

Types : `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, `ci`, `perf`.
Portées : `gateway`, `comptes`, `restaurants`, `commandes`, `reservations`, `paiements`, `mobile`, `contracts`, `infra`.

Exemple : `feat(restaurants): recherche par nom de plat`

## Pull requests

- Petites et ciblées ; le modèle de PR est rempli.
- La CI doit être verte (format, types, tests, build, image Docker, Flutter).
- Au moins une relecture avant fusion ; fusion en « squash ».

## Code

- TypeScript strict pour les services, formaté par Prettier (`pnpm format`).
- Chaque service : un test de santé au minimum, puis des tests pour chaque règle métier.
- Un service ne lit jamais la base d'un autre service : il passe par l'API ou par un événement NATS.
- Événements NATS nommés `<domaine>.<entité>.<évènement>` (ex. `commandes.commande.creee`).
- Langue : code et noms techniques en anglais ou en français, mais cohérents dans un même service ; textes visibles en FR/EN.

## Secrets

- Jamais de secret dans le dépôt. `.env` est ignoré ; `.env.example` liste les variables.
- En CI et en production : secrets GitHub Actions et variables de l'hébergeur.

## Tests d'intégration en CI

Le job `backend` fournit PostgreSQL 16 (`localhost:5432`, utilisateur `resto`, une base par service),
Redis (`REDIS_URL`) et NATS JetStream (`NATS_URL`), comme Docker Compose en local.
Variables : `DATABASE_URL` (base `resto`) et `PGHOST`, `PGUSER`, `PGPASSWORD`. Un service remplace le nom de base par le sien (`comptes`, `restaurants`…), déjà créé par `infra/postgres/init`.
Le job `docker` construit automatiquement l'image de chaque `services/*/Dockerfile` : rien à ajouter au workflow pour un nouveau service.
