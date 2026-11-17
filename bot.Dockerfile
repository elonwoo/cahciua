FROM node:22-bookworm

RUN corepack enable \
 && apt-get update \
 && apt-get install -y --no-install-recommends openssh-client ca-certificates \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
RUN pnpm install --frozen-lockfile

COPY src ./src
COPY scripts ./scripts
COPY assets ./assets
COPY drizzle ./drizzle
COPY tsconfig.json tsdown.config.ts drizzle.config.ts ./

CMD ["pnpm", "start"]
