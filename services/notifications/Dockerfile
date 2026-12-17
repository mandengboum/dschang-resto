# Construit depuis la racine du monorepo : docker build -f services/notifications/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/notifications/package.json services/notifications/
COPY packages/contracts/package.json packages/contracts/
RUN pnpm install --frozen-lockfile --filter @resto/notifications...
COPY packages/contracts packages/contracts
COPY services/notifications services/notifications
RUN pnpm --filter @resto/notifications... build \
 && pnpm --filter @resto/notifications deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/notifications/dist ./dist
COPY --from=build /repo/services/notifications/migrations ./migrations
USER node
EXPOSE 3007
CMD ["node", "dist/main.js"]
