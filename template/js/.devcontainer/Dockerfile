# syntax=docker/dockerfile:1
# __PROJECT__ test/dev image: Debian 13 with its own Node, the test libraries pinned in
# package-lock.json (Cucumber, jsdom, Playwright) and Playwright's builds of Firefox and
# Chromium (its headless shell) for the screen tests. Build context is the repo root (see .dockerignore): docker-test.sh and
# devcontainer.json both build it.
# Written to Docker's own rules for an image (the docker-build-strategies skill, from
# github.com/docker/skills). Load that skill before changing this file (CLAUDE.md, section
# 2); where the file differs from a rule on purpose, a comment says why.

# npm runs in a throwaway stage, so the image itself carries none of Debian's npm packages.
FROM node:22-trixie-slim AS deps
WORKDIR /opt/app
# The two manifests are mounted for this one step, not copied, so neither becomes a layer;
# npm's download cache is a mount too, so it outlives the build without entering the image.
RUN --mount=type=bind,source=package.json,target=package.json \
    --mount=type=bind,source=package-lock.json,target=package-lock.json \
    --mount=type=cache,target=/root/.npm \
    npm ci --no-audit --no-fund

FROM debian:trixie-slim AS test
WORKDIR /work
# apt's lists and the packages it downloads go to cache mounts, so no layer holds them and
# none has to clean up after itself. Debian's image deletes the downloads after each install
# (docker-clean), which would leave that cache empty, so the file goes first.
# Add libreoffice-writer-nogui to the list to build the design doc's .odt in the container
# too (about 300 MB more); without it, convert the .fodt on the host.
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    rm -f /etc/apt/apt.conf.d/docker-clean \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      nodejs git ca-certificates \
      fonts-dejavu-core fonts-liberation2 fonts-noto-color-emoji
# The packages live outside /work, so the mounted worktree needs no node_modules of its own.
ENV HOME=/tmp LANG=C.UTF-8 PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    NODE_PATH=/opt/app/node_modules PATH=/opt/app/node_modules/.bin:$PATH
COPY --link --from=deps /opt/app/node_modules /opt/app/node_modules
# Playwright installs its browsers' system libraries with apt, hence the same two mounts.
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    playwright install --with-deps --only-shell firefox chromium \
 && rm -rf /tmp/* /tmp/.[!.]*
# No USER line, on purpose: docker-test.sh always runs the container as the owner's own user
# (--user "$(id -u):$(id -g)"), so what a run writes into the mounted worktree is theirs, and
# that id differs from machine to machine, so the image cannot name it.
# No ENTRYPOINT, EXPOSE or source label either: docker-test.sh names the command for each
# run, nothing in the container listens (the tests run with the network off), and a new
# project has no repository address yet.
