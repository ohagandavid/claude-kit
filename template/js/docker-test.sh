#!/usr/bin/env bash
# Run ./run-tests.sh inside the test container (.devcontainer/Dockerfile: Debian's own Node,
# the npm packages pinned in package-lock.json, and Playwright's Firefox and Chromium).
# The screens are photographed in both browsers (Firefox's in tests/out/, Chromium's in
# tests/out/chromium/); SCREEN_BROWSER=firefox (or chromium) photographs in just one.
# Takes the same options:  ./docker-test.sh --quick | --shots | --only home,menu | --story <text> | --accept home
# UNIT_TESTS="tests/unit/<file>.test.js" ./docker-test.sh --quick runs just that file of unit tests.
# Or runs any other command in the container:  ./docker-test.sh node docs/make-design-doc.js
# Each git worktree mounts only itself, so several worktrees can test at once, plus the screens'
# approved baselines, which all worktrees share: ../__project__-baselines (or BASELINES=<dir>).
# Results land in this worktree's tests/out/, owned by you.
set -eu
cd "$(dirname "$0")"
NAME=__project__-test
IMAGE=$NAME:$(cat .devcontainer/Dockerfile package.json package-lock.json | sha1sum | cut -c1-12)
if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
  echo "Building $IMAGE (first run only, a few minutes)..." >&2
  # The Dockerfile's mounts need BuildKit: the default builder since Docker 23, and switched
  # on here for an older Docker.
  DOCKER_BUILDKIT=1 docker build -q -t "$IMAGE" -t "$NAME:latest" -f .devcontainer/Dockerfile . >&2
fi
BASE=${BASELINES:-$PWD/../__project__-baselines}; mkdir -p "$BASE"; BASE=$(cd "$BASE" && pwd)
export SCREEN_BROWSER=${SCREEN_BROWSER:-firefox chromium}
TTY=; [ -t 1 ] && TTY=-t
# a node_modules folder from a local npm install must not shadow the image's packages
MASK=; [ -d node_modules ] && MASK="--mount type=tmpfs,destination=/work/node_modules"
CMD=(./run-tests.sh "$@"); OURS=1; [ $# -gt 0 ] && [[ $1 != -* ]] && { CMD=("$@"); OURS=0; }
rm -f tests/out/fails.txt tests/out/looks.pending
set -o pipefail +e
docker run --rm --init $TTY --shm-size=1g --network=none $MASK \
  --user "$(id -u):$(id -g)" -e TEST_SEED -e SCREEN_BROWSER -e UNIT_TESTS -e BASELINES=/baselines -e LOOKS=later \
  -v "$PWD:/work" -v "$BASE:/baselines" -w /work "$IMAGE" "${CMD[@]}" \
  | sed -u "s#file:///work/#file://$PWD/#"
rc=$?
# a run of the tests (not --accept, not another command) leaves its failures in tests/out/fails.txt
{ [ $OURS = 1 ] && [ -f tests/out/fails.txt ]; } || exit $rc
mapfile -t FAILS < <(grep . tests/out/fails.txt)
QUIET=1; [ -t 1 ] && QUIET=0
for a in "$@"; do case $a in --quiet) QUIET=1 ;; --verbose) QUIET=0 ;; esac; done
B=$'\e[1m' G=$'\e[32m' R=$'\e[31m' N=$'\e[0m'; [ -t 1 ] || { B= G= R= N=; }
# the looks: the screens' pictures put to the local vision model, here on the host (tests/vision.js)
if [ -f tests/out/looks.pending ] && [ "${LOOKS:-}" != off ]; then
  [ $QUIET = 1 ] || printf '\n%s== Looks ==%s\n' "$B" "$N"
  if command -v node >/dev/null; then
    TEST_QUIET=$QUIET BASELINES=$BASE node tests/vision.js tests/out || FAILS+=("looks (what the model saw: tests/out/<screen>.json)")
  else echo "Looks: skipped: no node on this host. Look at the new and changed screens yourself."; fi
fi
rm -f tests/out/looks.pending
[ $QUIET = 1 ] || printf '\n%s== Result ==%s\n' "$B" "$N"
if [ ${#FAILS[@]} = 0 ]; then echo "${G}${B}ALL PASSED${N}"; exit 0; fi
[ $QUIET = 1 ] && echo
echo "${R}${B}${#FAILS[@]} FAILED:${N}"; printf '  - %s\n' "${FAILS[@]}"; exit 1
