# Construit depuis la racine du monorepo : docker build -f services/livraisons/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/livraisons/package.json services/livraisons/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/livraisons...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/livraisons services/livraisons
RUN pnpm --filter @resto/livraisons... build \
 && pnpm --filter @resto/livraisons deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/livraisons/dist ./dist
USER node
EXPOSE 3006
CMD ["node", "dist/main.js"]
