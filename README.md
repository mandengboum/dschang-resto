# Plateforme de restauration de Dschang

Site web et application mobile pour commander, réserver et gérer des restaurants à Dschang (Cameroun).
Référence fonctionnelle : le cahier des charges du projet.

## Architecture

- `apps/mobile` : application Flutter (client, restaurateur, livreur, admin ; web + Android/iOS)
- `services/gateway` : passerelle API NestJS (point d'entrée unique, `/api/v1`)
- `services/*` : microservices NestJS (comptes, restaurants, commandes, réservations, paiements)
- `packages/contracts` : contrats d'API et d'événements partagés
- `infra/` : Docker Compose local (PostgreSQL 16, Redis 7, NATS JetStream)

## Démarrer en local

Prérequis : Node.js 22, pnpm 10 (`corepack enable`), Docker.

```bash
cp .env.example .env
pnpm install
pnpm infra:up                     # PostgreSQL, Redis, NATS et la passerelle
curl http://localhost:3000/health # {"status":"ok",...}
```

| Outil              | Adresse locale                         |
| ------------------ | -------------------------------------- |
| Passerelle API     | http://localhost:3000                  |
| PostgreSQL         | localhost:5432 (une base par service)  |
| Redis              | localhost:6379                         |
| NATS / supervision | localhost:4222 / http://localhost:8222 |

Commandes utiles : `pnpm test`, `pnpm lint`, `pnpm build`, `pnpm format`, `pnpm infra:down`.

## Contribuer

Voir [CONTRIBUTING.md](CONTRIBUTING.md).
