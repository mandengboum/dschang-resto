# Construit depuis la racine du monorepo : docker build -f services/paiements/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/paiements/package.json services/paiements/
COPY packages/contracts/package.json packages/contracts/
RUN pnpm install --frozen-lockfile --filter @resto/paiements...
COPY packages/contracts packages/contracts
COPY services/paiements services/paiements
RUN pnpm --filter @resto/paiements... build \
 && pnpm --filter @resto/paiements deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/paiements/dist ./dist
USER node
EXPOSE 3005
CMD ["node", "dist/src/main.js"]
