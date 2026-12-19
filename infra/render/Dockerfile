# Image unique pour l'hébergement gratuit Render : tous les services + NATS dans un conteneur.
# Construite depuis la racine : docker build -f infra/render/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
ENV CI=true
WORKDIR /repo
COPY . .
RUN pnpm install --frozen-lockfile \
 && pnpm -r build \
 && rm -rf services/*/src services/*/test packages/*/src packages/*/test

FROM nats:2-alpine AS nats

FROM node:22-alpine
ENV NODE_ENV=production RACINE=/app
WORKDIR /app
COPY --from=nats /usr/local/bin/nats-server /usr/local/bin/nats-server
COPY --from=build /repo /app
COPY infra/render/lanceur.mjs /app/lanceur.mjs
USER node
EXPOSE 10000
CMD ["node", "--max-semi-space-size=1", "/app/lanceur.mjs"]
