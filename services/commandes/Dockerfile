# Construit depuis la racine du monorepo : docker build -f services/commandes/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/commandes/package.json services/commandes/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/commandes...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/commandes services/commandes
RUN pnpm --filter @resto/commandes... build \
 && pnpm --filter @resto/commandes deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/commandes/dist ./dist
USER node
EXPOSE 3003
CMD ["node", "dist/main.js"]
