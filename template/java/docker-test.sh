#!/usr/bin/env bash
# Runs the tests inside Playwright's own Java image (Chromium and its system libraries
# already in it), whose version follows playwrightVersion in build.gradle.kts.
#   ./docker-test.sh                          the full run: ./gradlew test
#   ./docker-test.sh --tests '*HomePage*'     options go to ./gradlew test
#   ./docker-test.sh -DtestUser="Kim Lee"     ... including the test user
#   ./docker-test.sh ./gradlew run            or any other command in the container
# Mounts only this worktree, so several worktrees can test at once (on the host's network,
# see below), and a Gradle cache kept
# for the container runs (~/.cache/__project__-gradle, or GRADLE_CACHE=<dir>), so the
# dependencies and the Java 21 toolchain download once. Results land in build/, owned by you.
set -eu
cd "$(dirname "$0")"
CMD=(./gradlew test --console=plain "$@"); [ $# -gt 0 ] && [[ $1 != -* ]] && CMD=("$@")
# A model for every job: before a test run (and before anything is pulled), the agents and the
# orchestra's table must agree. .claude/check-agents.sh says what differs and which two files
# to change together.
if [ "${CMD[0]}" = ./gradlew ] && [ -f .claude/check-agents.sh ]; then
  bash .claude/check-agents.sh || exit 1
fi
PW=$(sed -nE 's/^val playwrightVersion = "([^"]+)".*/\1/p' build.gradle.kts)
[ -n "$PW" ] || { echo "No playwrightVersion line in build.gradle.kts" >&2; exit 2; }
IMAGE=mcr.microsoft.com/playwright/java:v$PW-noble
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Pulling $IMAGE (first run only, a few minutes)..." >&2
  docker pull -q "$IMAGE" >&2
fi
CACHE=${GRADLE_CACHE:-$HOME/.cache/__project__-gradle}; mkdir -p "$CACHE"
TTY=; [ -t 1 ] && TTY=-t
# --no-daemon: the container goes when the run ends, so a daemon would only cost memory.
# --network=host: runs in several worktrees share the Gradle cache, and Gradle hands a cache
# lock from one process to the next by a message on the loopback network. Containers with
# networks of their own can't hear each other, and the second run stops after a minute with
# "Timeout waiting to lock journal cache".
# --ipc=host: Chromium keeps its pages in shared memory, and the share a container gets of
# its own (64 MB) is too small for it; pages crash. Playwright's guide asks for the host's.
exec docker run --rm --init $TTY --ipc=host --network=host --user "$(id -u):$(id -g)" \
  -e HOME=/tmp -e GRADLE_USER_HOME=/gradle -e GRADLE_OPTS=-Dorg.gradle.daemon=false \
  -e PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1 \
  -v "$PWD:/work" -v "$CACHE:/gradle" -w /work "$IMAGE" "${CMD[@]}"
