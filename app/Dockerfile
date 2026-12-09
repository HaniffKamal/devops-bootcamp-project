# syntax=docker/dockerfile:1
# Multi-stage build (same pattern as devops-bootcamp/docker2):
#   stage 1 = Node builds + tests the static site, stage 2 = nginx serves dist/

# ---------- Stage 1: build ----------
FROM node:22-slim AS build
WORKDIR /app

# Install dependencies first so this layer is cached between builds
COPY package.json package-lock.json ./
RUN npm ci

# Build-time facts shown on the ship's telemetry HUD
ARG VITE_CALLSIGN=HaniffKamal
ARG GIT_SHA=dev
ENV VITE_CALLSIGN=${VITE_CALLSIGN} \
    GIT_SHA=${GIT_SHA}

# vite.config.js runs `git rev-parse --short HEAD`; there is no .git inside the
# build context, so a tiny shim prints the commit SHA passed as a build arg.
RUN printf '#!/bin/sh\necho %s\n' "${GIT_SHA}" > /usr/local/bin/git \
    && chmod +x /usr/local/bin/git

COPY . .

# Pre-flight gate + unit tests must pass before the site is built
RUN npm test && npm run test:unit && npm run build

# ---------- Stage 2: runtime ----------
FROM nginx:1.29-alpine
COPY --from=build /app/dist /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1/"]
