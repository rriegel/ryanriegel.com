# Frontend (Astro SSR, node adapter standalone) production image.
#
# NOTE: API_URL and SITE_URL are BUILD args, not runtime env. Astro statically
# inlines import.meta.env.API_URL / SITE_URL into the SSR bundle at build time,
# so values passed at runtime would never reach the server-rendered fetches.
# Build with:
#   docker build --build-arg API_URL=http://rrc-rails:3000 \
#                --build-arg SITE_URL=https://ryanriegel.com \
#                -t rrc-web .
# (compose.yml sets both automatically via the args block.)

FROM node:22-alpine AS build

WORKDIR /app

# Install deps first (cacheable layer)
COPY package.json package-lock.json ./
RUN npm ci

# Copy source and build with build-time API/SITE URLs
COPY . .

ARG API_URL=http://rrc-rails:3000
ARG SITE_URL=https://ryanriegel.com
ENV API_URL=${API_URL} \
    SITE_URL=${SITE_URL}

RUN npm run build

FROM node:22-alpine AS runtime

WORKDIR /app

# Own only what we need; run as non-root
RUN addgroup -g 1001 -S astro && adduser -u 1001 -S astro -G astro
USER astro

COPY --from=build --chown=astro:astro /app/node_modules ./node_modules
COPY --from=build --chown=astro:astro /app/dist ./dist
COPY --from=build --chown=astro:astro /app/package.json ./package.json

ENV HOST=0.0.0.0 \
    PORT=4321

EXPOSE 4321

CMD ["node", "./dist/server/entry.mjs"]
