# Construit depuis la racine du monorepo : docker build -f services/restaurants/Dockerfile .
FROM node:22-alpine AS build
RUN corepack enable
WORKDIR /repo
COPY pnpm-lock.yaml pnpm-workspace.yaml package.json ./
COPY services/restaurants/package.json services/restaurants/
COPY packages/contracts/package.json packages/contracts/
COPY packages/base-mongo/package.json packages/base-mongo/
RUN pnpm install --frozen-lockfile --filter @resto/restaurants...
COPY packages/contracts packages/contracts
COPY packages/base-mongo packages/base-mongo
COPY services/restaurants services/restaurants
RUN pnpm --filter @resto/restaurants... build \
 && pnpm --filter @resto/restaurants deploy --prod --legacy /out

FROM node:22-alpine
ENV NODE_ENV=production
WORKDIR /app
COPY --from=build /out/node_modules ./node_modules
COPY --from=build /out/package.json ./
COPY --from=build /repo/services/restaurants/dist ./dist
USER node
EXPOSE 3002
CMD ["node", "dist/main.js"]
