# syntax=docker/dockerfile:1

# The runtime image is debian-slim plus the official Node binary alone, so the
# final image does not carry npm, corepack, or the build toolchain.
FROM node:22-bookworm-slim AS node-source

FROM node:22-bookworm AS deps
WORKDIR /app
RUN corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
RUN pnpm install --frozen-lockfile --prod

FROM node:22-bookworm AS build
WORKDIR /app
RUN corepack enable
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
RUN pnpm install --frozen-lockfile
COPY src ./src
COPY tsconfig.json tsdown.config.ts ./
RUN pnpm build

FROM debian:bookworm-slim

# The service timezone is a product constant, not deployment configuration.
# ENV covers Node; /etc/localtime covers child processes that do not inherit it.
ENV TZ=Asia/Shanghai

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates openssh-client \
 && rm -rf /var/lib/apt/lists/* \
 && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime \
 && printf 'Asia/Shanghai\n' > /etc/timezone

COPY --from=node-source /usr/local/bin/node /usr/local/bin/node

WORKDIR /app

COPY --from=deps /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY package.json ./
COPY drizzle ./drizzle
COPY scripts ./scripts

ENV NODE_ENV=production

CMD ["node", "dist/index.mjs"]
