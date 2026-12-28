# Construit depuis la racine du monorepo : docker build -f services/avis-rapports/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/avis-rapports/package.json services/avis-rapports/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/avis-rapports...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/avis-rapports services/avis-rapports
RUN pnpm --filter @resto/avis-rapports... build \
 && pnpm --filter @resto/avis-rapports deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/avis-rapports/dist ./dist
USER node
EXPOSE 3008
CMD ["node", "dist/main.js"]
