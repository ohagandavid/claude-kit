#!/usr/bin/env bash
# Compares the Context7 rule and skill the kit gives a new project with what Context7's setup
# for Claude Code writes now. Prints a line for each that differs or could not be fetched, or
# one line that says both are the same. It changes nothing.
# Exit code: 0 = the same, 1 = one differs, 2 = one could not be fetched.
#
# The setup (npx ctx7 setup, read at version 0.13.9) fetches both from Context7's own repo on
# GitHub and writes them as they are, so they are fetched from there. The setup itself is not
# run: it is a program that comes from npm at whatever version is newest, and this check also
# runs with nobody watching.
set -u
KIT=$(cd "$(dirname "$0")/../../.." && pwd)
# The kit's tests put a folder of their own here.
FROM=${CONTEXT7_FROM:-https://raw.githubusercontent.com/upstash/context7/master}
now=$(mktemp "${TMPDIR:-/tmp}/context7-setup.XXXXXX"); trap 'rm -f "$now"' EXIT
changed=0 missing=0
# compare <its path in Context7's repo> <where the setup writes it in a project>
compare() {
  local said
  if ! said=$(curl -fsSL -m 30 -o "$now" "$FROM/$1" 2>&1); then
    echo "$2: not compared, because $FROM/$1 could not be fetched ($said)."; missing=1
  elif ! cmp -s "$now" "$KIT/template/common/$2"; then
    echo "$2: Context7's setup writes other words now (lines that differ: $(diff "$KIT/template/common/$2" "$now" | grep -c '^[<>]'))."; changed=1
  fi
}
compare rules/context7-mcp.md .claude/rules/context7.md
compare skills/context7-mcp/SKILL.md .claude/skills/context7-mcp/SKILL.md
if [ "$missing" -eq 1 ]; then exit 2; fi
if [ "$changed" -eq 0 ]; then echo "Context7: the rule and the skill are what its setup writes now."; fi
exit "$changed"
