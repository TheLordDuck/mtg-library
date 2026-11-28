FROM node:22-alpine3.24 AS base
RUN apk add --no-cache libc6-compat   && corepack enable && corepack prepare pnpm@10.34.7 --activate
WORKDIR /app

# Install dependencies
FROM base AS deps
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./
RUN pnpm install --frozen-lockfile

# Build (next.config.ts uses output: "standalone")
FROM base AS builder
COPY --from=deps /app/node_modules ./node_modules
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
RUN pnpm build

# Production: plain Alpine plus the node binary (no npm, yarn or corepack)
FROM alpine:3.24 AS runner
RUN apk add --no-cache libstdc++   && addgroup -g 1000 node   && adduser -D -H -u 1000 -G node node
COPY --from=base /usr/local/bin/node /usr/local/bin/node
WORKDIR /app
ENV NODE_ENV=production     NEXT_TELEMETRY_DISABLED=1     PORT=3000     HOSTNAME=0.0.0.0
COPY --from=builder --chown=node:node /app/public ./public
COPY --from=builder --chown=node:node /app/.next/standalone ./
COPY --from=builder --chown=node:node /app/.next/static ./.next/static
# Collection data lives in $DATA_DIR (mounted as a volume on the VPS)
RUN mkdir -p /data && chown node:node /data
USER node
EXPOSE 3000
CMD ["node", "server.js"]
