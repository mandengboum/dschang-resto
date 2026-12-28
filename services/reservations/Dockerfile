# Construit depuis la racine du monorepo : docker build -f services/reservations/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/reservations/package.json services/reservations/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/reservations...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/reservations services/reservations
RUN pnpm --filter @resto/reservations... build \
 && pnpm --filter @resto/reservations deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/reservations/dist ./dist
USER node
EXPOSE 3004
CMD ["node", "dist/main.js"]
