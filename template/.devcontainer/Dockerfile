# __PROJECT__ test/dev image: Debian 13 with its own Node, the test libraries pinned in
# package-lock.json (Cucumber, jsdom, Playwright) and Playwright's builds of Firefox and
# Chromium (its headless shell) for the screen tests. Build context is the repo root (see .dockerignore): docker-test.sh and
# devcontainer.json both build it.

# npm runs in a throwaway stage, so the image itself carries none of Debian's npm packages.
FROM node:22-trixie-slim AS deps
WORKDIR /opt/app
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

FROM debian:trixie-slim
# Add libreoffice-writer-nogui to the list to build the design doc's .odt in the container
# too (about 300 MB more); without it, convert the .fodt on the host.
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      nodejs git ca-certificates \
      fonts-dejavu-core fonts-liberation2 fonts-noto-color-emoji \
 && rm -rf /var/lib/apt/lists/*
# The packages live outside /work, so the mounted worktree needs no node_modules of its own.
ENV HOME=/tmp LANG=C.UTF-8 PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    NODE_PATH=/opt/app/node_modules PATH=/opt/app/node_modules/.bin:$PATH
COPY --from=deps /opt/app /opt/app
RUN playwright install --with-deps --only-shell firefox chromium \
 && rm -rf /var/lib/apt/lists/* /tmp/* /tmp/.[!.]*
WORKDIR /work
