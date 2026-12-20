#!/usr/bin/env bash
# __PROJECT__ test runner. ./docker-test.sh runs it in a container that has everything it
# needs; to run it directly you need node >= 20.19 and `npm ci` (and
# `npx playwright install firefox` for the screens).
#   ./run-tests.sh                    syntax, unit tests, stories, screens photographed, coverage
#   ./run-tests.sh --quick            syntax, unit tests, stories (screens staged in jsdom, no pictures)
#   ./run-tests.sh --shots            the screens only
#   ./run-tests.sh --only home,menu   just these screens
#   ./run-tests.sh --story <text>     just the stories whose scenario name matches <text> (a regex)
#   ./run-tests.sh --accept home,menu make the last run's pictures of these screens their baselines (all: every one)
#   --coverage / --no-coverage  measure how much of the app's code the unit tests and stories ran, or
#                        don't. A full run measures by itself, and fails below 100% (all the tests
#                        together for every script; the unit tests alone for the rules, js/README.md).
#                        A --quick run measures and holds the 100% when asked. A --story or UNIT_TESTS
#                        run measures when asked, marked as narrowed, and is not held: it ran only
#                        some tests. --shots never measures: a browser's photographs are not counted.
#   --plan               say which stages this run would have, and stop
#   --quiet / --verbose  only failures and one line of totals per stage, or every check. The default is
#                        verbose in a terminal and quiet otherwise (piped, or run by Claude)
# Screens whose story says `Then the screen shows "..."` are put to a local vision model after
# the run (tests/vision.js; LOOKS_URL, LOOKS=off). No model server: skipped, and it says so.
# UNIT_TESTS="<files>" runs just these unit test files, even alongside --story.
# TEST_OUT=<dir> writes the logs and reports there instead of tests/out (not the screens).
# Screens are compared with approved baselines in ../__project__-baselines/<browser>/ (BASELINES=<dir>
# to move them): an unchanged screen passes unseen, a changed one fails with a cropped diff picture.
# Screens use Playwright's Firefox; SCREEN_BROWSER=chromium uses Chromium instead, and a list
# ("firefox chromium", the default in ./docker-test.sh) photographs in each: the first browser's
# screens land in tests/out/, every other's in tests/out/<browser>/, each with its own baselines.
# Chromium is Playwright's own build or, when that is missing, CHROMIUM_PATH=/path/to/chrome or
# /usr/bin/chromium (a cloud session, or the host), whose baselines are kept as chromium-host.
# Results: tests/out/ (unit.log, stories.html, screens.html, <screen>.png and .json, diffs/<screen>.png
# for screens that changed from their baselines, index.html contact sheet, coverage.txt with every
# script's share and the functions and lines that never ran, coverage.json the same as data).
# Exit code 0 = all passed.
set -u
# a run that a story of another run starts keeps its own record, and adds nothing to that run's coverage
unset NODE_V8_COVERAGE
cd "$(dirname "$0")"
ROOT=$PWD OUT=${TEST_OUT:-$ROOT/tests/out}; export TEST_OUT=$OUT
QUICK=0 SHOTS_ONLY=0 ONLY="" STORY="" ACCEPT="" COVER="" PLAN=0
QUIET=1; [ -t 1 ] && QUIET=0
while [ $# -gt 0 ]; do case $1 in
  --quick) QUICK=1 ;; --shots) SHOTS_ONLY=1 ;; --only) ONLY=$2; shift ;; --story) STORY=$2; shift ;; --accept) ACCEPT=$2; shift ;; --quiet) QUIET=1 ;; --verbose) QUIET=0 ;;
  --coverage) COVER=1 ;; --no-coverage) COVER=0 ;; --plan) PLAN=1 ;;
  -h|--help) sed -n '2,34p' "$0"; exit 0 ;; *) echo "unknown option $1"; exit 2 ;; esac; shift; done
[ -n "$ONLY" ] && SHOTS_ONLY=1
if [ -n "$ACCEPT" ]; then
  # the first browser's photographs are in tests/out/, any other browser's in tests/out/<browser>/
  rc=0
  for d in "$OUT" "$OUT"/firefox "$OUT"/chromium "$OUT"/webkit; do
    [ "$d" = "$OUT" ] || [ -d "$d" ] || continue
    SHOTS_OUT=$d node tests/screens.js accept "$ACCEPT" || rc=1
  done
  exit $rc
fi
# The stages this run has. Coverage: a full run measures unless told not to, a quick or narrowed run
# when asked, and the photographs never (a browser takes them, and only Node keeps the record).
NARROW=0; { [ -n "$STORY" ] || [ -n "${UNIT_TESTS:-}" ]; } && NARROW=1
CHECKS=$((1 - SHOTS_ONLY)) UNIT=0 SCREENS=0
[ $CHECKS = 1 ] && { [ -z "$STORY" ] || [ -n "${UNIT_TESTS:-}" ]; } && UNIT=1
[ $QUICK = 0 ] && [ -z "$STORY" ] && SCREENS=1
if [ $CHECKS = 0 ]; then COVER=0; elif [ -z "$COVER" ]; then COVER=0; [ $QUICK = 0 ] && [ $NARROW = 0 ] && COVER=1; fi
if [ $PLAN = 1 ]; then
  s=(); [ $CHECKS = 1 ] && s+=(syntax); [ $UNIT = 1 ] && s+=("unit tests"); [ $CHECKS = 1 ] && s+=(stories)
  [ $SCREENS = 1 ] && s+=("screens (${SCREEN_BROWSER:-firefox})")
  if [ $COVER = 1 ]; then if [ $NARROW = 1 ]; then s+=("coverage (narrowed)"); else s+=(coverage); fi; fi
  printf 'Stages: %s' "${s[0]:-none}"; [ ${#s[@]} -gt 1 ] && printf ', %s' "${s[@]:1}"; echo; exit 0
fi
mkdir -p "$OUT"
# A model for every job: the agents and the orchestra's table must agree before any test runs
# (.claude/check-agents.sh says what differs and which two files to change together).
if [ $CHECKS = 1 ] && [ -f .claude/check-agents.sh ]; then
  if ! bash .claude/check-agents.sh >"$OUT/agents.log" 2>&1; then
    cat "$OUT/agents.log"; printf '%s\n' "agents: .claude/agents/ and .claude/orchestra.md disagree" >"$OUT/fails.txt"; exit 1
  fi
  # a quiet run stays a few lines: the check speaks there only when it fails
  [ "$QUIET" = 1 ] || cat "$OUT/agents.log"
fi
# Node's own record of the code each stage ran, one folder per stage, while the run lasts
RAW=$OUT/coverage-raw; rm -rf "$RAW"
# Runs a command of the named stage: in a run that measures, every Node process it starts keeps that record
measured() { local stage=$1; shift; if [ $COVER = 1 ]; then NODE_V8_COVERAGE="$RAW/$stage" "$@"; else "$@"; fi; }
B=$'\e[1m' G=$'\e[32m' R=$'\e[31m' Y=$'\e[33m' N=$'\e[0m'
[ -t 1 ] || { B= G= R= Y= N=; }
FAILS=()
step() { [ $QUIET = 1 ] || printf '\n%s== %s ==%s\n' "$B" "$1" "$N"; }
export TEST_QUIET=$QUIET
CUKE=cucumber-js; [ -x node_modules/.bin/cucumber-js ] && CUKE=node_modules/.bin/cucumber-js
command -v "$CUKE" >/dev/null || { echo "${R}cucumber-js not found${N}: run npm ci, or use ./docker-test.sh"; exit 2; }
shopt -s nullglob

if [ $CHECKS = 1 ]; then
  step "Syntax"
  scripts=(js/*.js js/*/*.js js/*/*/*.js tests/*.js tests/unit/*.js tests/stories/*.js tests/stories/*/*.js tests/fixtures/*/*.js tests/fixtures/*/js/*/*.js cucumber.js docs/*.js)
  ok=1; for f in "${scripts[@]}"; do
    node --check "$f" 2>"$OUT/syntax.err" || { ok=0; echo "${R}FAIL${N} $f"; cat "$OUT/syntax.err"; FAILS+=("syntax: $f"); }
  done
  if [ $ok = 1 ]; then if [ $QUIET = 1 ]; then echo "Syntax: ${G}ok${N}, all ${#scripts[@]} scripts parse"; else echo "${G}ok${N} all scripts parse"; fi; fi
  # every script the page loads must exist
  for s in $(grep -oE 'src="[^":]+\.js"' index.html | cut -d'"' -f2); do [ -f "$s" ] || { echo "${R}FAIL${N} index.html loads missing $s"; FAILS+=("missing $s"); }; done

  if [ $UNIT = 1 ]; then
    step "Unit tests"
    if [ -n "${UNIT_TESTS:-}" ]; then read -ra units <<<"$UNIT_TESTS"; else units=(tests/unit/*.test.js); fi
    if [ ${#units[@]} = 0 ]; then echo "${Y}none${N}"; else
      measured unit node --test --test-reporter=spec "${units[@]}" >"$OUT/unit.log" 2>&1; rc=$?
      if [ $QUIET = 1 ]; then
        echo "Unit tests: $(grep -oE '^ℹ pass [0-9]+' "$OUT/unit.log" | grep -oE '[0-9]+') passed, $(grep -oE '^ℹ fail [0-9]+' "$OUT/unit.log" | grep -oE '[0-9]+') failed (every test: tests/out/unit.log)"
      else grep -E '^[[:space:]]*(✔|✖)' "$OUT/unit.log" | grep -v 'failing tests' | sed -E 's/ \([0-9.]+ms\)$//' | awk '!seen[$0]++' \
        | sed -e "s/✔/${G}✔${N}/" -e "s/✖/${R}✖${N}/"; fi
      if [ $rc != 0 ]; then
        FAILS+=("unit tests")
        echo; echo "${R}Failure details${N} (full log: tests/out/unit.log):"
        sed -n '/failing tests:/,$p' "$OUT/unit.log" | grep -vE '^\s+at (node:|async |Test\.|process\.|new Promise)' | head -60
      fi
    fi
  fi

  step "Stories"
  # the screens are staged here too, in jsdom and without pictures, in every run: a full run
  # photographs them in a browser below, but only what runs in Node counts towards coverage
  args=(--profile stories --tags 'not @wip'); [ -n "$STORY" ] && args+=(--name "$STORY")
  TEST_STAGE=Stories measured stories "$CUKE" "${args[@]}" || FAILS+=("stories (report: tests/out/stories.html)")
fi

if [ $SCREENS = 1 ]; then
  # Playwright's own build of a browser is installed (for Chromium, its headless shell is enough)
  has_pw() { node -e "const fs = require('fs'), p = require('path'), x = require('playwright')['$1'].executablePath();
    const dir = p.join(x, '..', '..', '..'), shell = '$1' === 'chromium' && fs.existsSync(dir) && fs.readdirSync(dir).some(d => d.startsWith('chromium_headless_shell-'));
    process.exit(fs.existsSync(x) || shell ? 0 : 1)" 2>/dev/null; }
  read -ra ENGINES <<<"$(echo "${SCREEN_BROWSER:-firefox}" | tr , ' ')"
  names=$(grep -oE '^ +@[a-z0-9-]+' tests/stories/screens.feature | tr -d ' @')
  tags='@screen'
  if [ -n "$ONLY" ]; then names=$(echo "$ONLY" | tr , ' '); tags="@screen and ($(echo "$ONLY" | sed -e 's/[a-z0-9-]*/@&/g' -e 's/,/ or /g'))"; fi
  # a second browser's photographs from an earlier run must not be accepted later as this run's
  for b in firefox chromium webkit; do [[ " ${ENGINES[*]:1} " == *" $b "* ]] || rm -rf "${OUT:?}/$b"; done
  for ENGINE in "${ENGINES[@]}"; do
    # the first browser writes to tests/out/, every other one to tests/out/<browser>/
    if [ "$ENGINE" = "${ENGINES[0]}" ]; then SO=$OUT; else SO=$OUT/$ENGINE; fi
    LABEL=${SO#"$ROOT"/}; STAGE=Screens; [ ${#ENGINES[@]} -gt 1 ] && STAGE="Screens ($ENGINE)"
    step "$STAGE"
    CP=${CHROMIUM_PATH:-}
    # no Playwright Chromium: fall back on an installed one (a cloud session's, or the host's)
    if [ "$ENGINE" = chromium ] && [ -z "$CP" ] && ! has_pw chromium && [ -x /usr/bin/chromium ]; then CP=/usr/bin/chromium; fi
    if { [ "$ENGINE" != chromium ] || [ -z "$CP" ]; } && ! has_pw "$ENGINE"; then
      echo "$STAGE: ${Y}skipped${N}: needs Playwright's $ENGINE (npx playwright install $ENGINE, use ./docker-test.sh, or set SCREEN_BROWSER=chromium CHROMIUM_PATH=...)"
      FAILS+=("screens in $ENGINE skipped: no browser")
      continue
    fi
    mkdir -p "$SO"
    for n in $names; do rm -f "$SO/$n.png" "$SO/$n.json"; done
    SCREEN_BROWSER=$ENGINE CHROMIUM_PATH=$CP SHOTS_OUT=$SO SHOTS_LABEL=$LABEL TEST_STAGE=$STAGE \
      "$CUKE" --profile screens --tags "$tags" || FAILS+=("screens in $ENGINE (report: $LABEL/screens.html)")
    # contact sheet of every photograph: changed screens first
    SHOTS_OUT=$SO SHOTS_LABEL=$LABEL node tests/screens.js sheet >"$SO/index.html"
    changed=$(grep -l '"baseline": "changed"' "$SO"/*.json 2>/dev/null | wc -l); new=$(grep -l '"baseline": "new"' "$SO"/*.json 2>/dev/null | wc -l)
    if [ $QUIET = 1 ]; then
      [ $((changed + new)) = 0 ] || echo "Baselines${STAGE#Screens}: ${changed} changed ($LABEL/diffs/), ${new} new; accept with --accept <name,name|all>"
    else
      echo "Baselines: ${changed} changed (pictures in $LABEL/diffs/), ${new} new; accept with --accept <name,name|all>"
      echo "Contact sheet: file://$SO/index.html"
    fi
  done
  # what the first browser's screens show, as the local vision model sees it (tests/vision.js);
  # ./docker-test.sh sets LOOKS=later and runs this on the host, as the container has no network
  if [ "${LOOKS:-}" = later ]; then touch "$OUT/looks.pending"
  else
    step "Looks"
    node tests/vision.js "$OUT" || FAILS+=("looks (what the model saw: tests/out/<screen>.json)")
  fi
fi

if [ $COVER = 1 ]; then
  step "Coverage"
  # the share of the app's code that the stages above ran. A run of every test holds the 100%:
  # below it the stage fails, naming what never ran. A narrowed run only reports.
  hold=(--hold); [ $NARROW = 1 ] && hold=(--narrowed)
  node tests/coverage.js report "$RAW" --out "$OUT" "${hold[@]}" || FAILS+=("coverage below 100% (what never ran: tests/out/coverage.txt)")
  rm -rf "$RAW"
fi

printf '%s\n' "${FAILS[@]}" >"$OUT/fails.txt"
# ./docker-test.sh prints the result itself, once the looks are checked
[ "${LOOKS:-}" = later ] && { [ ${#FAILS[@]} = 0 ]; exit; }
step "Result"
[ $QUIET = 1 ] && [ ${#FAILS[@]} != 0 ] && echo
if [ ${#FAILS[@]} = 0 ]; then echo "${G}${B}ALL PASSED${N}"; exit 0; fi
echo "${R}${B}${#FAILS[@]} FAILED:${N}"; printf '  - %s\n' "${FAILS[@]}"; exit 1
