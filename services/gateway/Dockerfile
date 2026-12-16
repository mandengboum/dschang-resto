# Construit depuis la racine du monorepo : docker build -f services/gateway/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/gateway/package.json services/gateway/
COPY packages/contracts/package.json packages/contracts/
RUN pnpm install --frozen-lockfile --filter @resto/gateway...
COPY packages/contracts packages/contracts
COPY services/gateway services/gateway
RUN pnpm --filter @resto/gateway... build \
 && pnpm --filter @resto/gateway deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/gateway/dist ./dist
USER node
EXPOSE 3000
CMD ["node", "dist/main.js"]
