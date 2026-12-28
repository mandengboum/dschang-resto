# Construit depuis la racine du monorepo : docker build -f services/comptes/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/comptes/package.json services/comptes/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/comptes...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/comptes services/comptes
RUN pnpm --filter @resto/comptes... build \
 && pnpm --filter @resto/comptes deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/comptes/dist ./dist
USER node
EXPOSE 3001
CMD ["node", "dist/main.js"]
