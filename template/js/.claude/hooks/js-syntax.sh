#!/usr/bin/env bash
# PostToolUse hook for Edit and Write: checks a saved .js file of this project with
# node --check (the same check run-tests.sh starts with), so a syntax slip comes back at
# once as a file and line instead of at the next test run. Says nothing when the file parses.
input=$(cat)
command -v jq >/dev/null && command -v node >/dev/null || exit 0
file=$(jq -r '.tool_input.file_path // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
case $file in *.js) ;; *) exit 0 ;; esac
case $file in /*) ;; *) file=${cwd:-$PWD}/$file ;; esac
[ -f "$file" ] || exit 0
top=$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$top/.claude/hooks/js-syntax.sh" ] || exit 0
case $file in */node_modules/*) exit 0 ;; esac
err=$(node --check "$file" 2>&1) && exit 0
# node prints "<file>:<line>", the source line, a caret, a blank line, then the error
line=$(head -n 1 <<< "$err" | sed -E 's/.*:([0-9]+)$/\1/')
what=$(grep -m1 -E '^[A-Za-z]*Error' <<< "$err")
jq -nc --arg r "Syntax error in ${file#"$top"/}, line $line: ${what:-$err}" '{decision: "block", reason: $r}'
