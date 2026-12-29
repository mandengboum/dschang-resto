# Image unique du serveur en ligne (Render) : tous les services, NATS et Redis dans un conteneur.
# Construite depuis la racine : docker build -f infra/serveur/Dockerfile .
# Render la trouve grâce à render.yaml (docs/deploiement.md).
FROM node:22-alpine AS build
RUN corepack enable
ENV CI=true
WORKDIR /repo
COPY . .
RUN pnpm install --frozen-lockfile \
 && pnpm -r build \
 && node infra/serveur/regrouper.mjs \
 && rm -rf services/*/src services/*/test packages/*/src packages/*/test

FROM nats:2-alpine AS nats
FROM redis:7-alpine AS redis

FROM node:22-alpine
ENV NODE_ENV=production RACINE=/app
WORKDIR /app
COPY --from=nats /usr/local/bin/nats-server /usr/local/bin/nats-server
COPY --from=redis /usr/local/bin/redis-server /usr/local/bin/redis-server
COPY --from=build /repo /app
COPY infra/serveur/lanceur.mjs infra/serveur/configuration.mjs /app/
USER node
EXPOSE 3000
CMD ["node", "--max-semi-space-size=1", "/app/lanceur.mjs"]
