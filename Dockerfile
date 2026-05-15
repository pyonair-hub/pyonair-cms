FROM node:22-alpine AS base

# Pyonair CMS - Headless Content Management
# Brand: Pyonair (#E63946 Red, #0F172A Navy)
LABEL maintainer="Pyonair <forge@pyonair.com>"
LABEL app.name="Pyonair CMS"

# Install dependencies only when needed
FROM base AS deps
RUN apk add --no-cache libc6-compat
WORKDIR /app

# Copy the with-postgres template as our deployable app
COPY templates/with-postgres/package.json ./
RUN corepack enable pnpm && pnpm i

# Rebuild the source code only when needed
FROM base AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY templates/with-postgres/ .

# Set standalone output for Next.js
RUN sed -i 's/const nextConfig: NextConfig = {/const nextConfig: NextConfig = {\n  output: "standalone",/' next.config.ts

ENV NEXT_TELEMETRY_DISABLED=1
ENV PAYLOAD_SECRET=pyonair-cms-build-secret
ENV DATABASE_URL=postgresql://placeholder:placeholder@localhost:5432/placeholder

RUN corepack enable pnpm && pnpm run build || true

# Production image
FROM base AS runner
WORKDIR /app

ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1

RUN addgroup --system --gid 1001 nodejs
RUN adduser --system --uid 1001 nextjs

COPY --from=builder /app/public ./public 2>/dev/null || true
RUN mkdir .next && chown nextjs:nodejs .next

COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static

USER nextjs

EXPOSE 3000
ENV PORT=3000
ENV HOSTNAME="0.0.0.0"

CMD ["node", "server.js"]
