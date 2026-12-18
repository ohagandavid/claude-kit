#!/usr/bin/env bash
# PostToolUse hook for Edit and Write: compiles the project when a .java file of it is saved
# (Gradle's incremental compile of the main and test sources, offline), so a slip comes back at
# once as a file, a line and the compiler's words instead of at the next test run. Says
# nothing when everything compiles. It never holds an edit back for its own troubles: without
# jq or Java, when Gradle can't run offline yet, or when the compile takes more than 90
# seconds (another Gradle run holds the project), it says nothing and the edit stands.
input=$(cat)
command -v jq >/dev/null && command -v java >/dev/null && command -v timeout >/dev/null || exit 0
file=$(jq -r '.tool_input.file_path // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
case $file in *.java) ;; *) exit 0 ;; esac
case $file in /*) ;; *) file=${cwd:-$PWD}/$file ;; esac
[ -f "$file" ] || exit 0
top=$(git -C "$(dirname "$file")" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$top/.claude/hooks/java-compile.sh" ] && [ -x "$top/gradlew" ] || exit 0

out=$(cd "$top" && timeout 90 ./gradlew -q --offline --console=plain compileTestJava 2>&1) && exit 0
# javac writes "<file>:<line>: error: <what>"; anything else (no network for a new library,
# a lock, the timeout) is not this edit's slip.
errors=$(grep -E '^[^ ].*\.java:[0-9]+: error: ' <<< "$out") || exit 0
n=$(grep -c . <<< "$errors")
first=$(head -n 3 <<< "$errors" | sed -e "s#^$top/##" -e 's/: error: /: /' | paste -sd'|' | sed 's/|/; /g')
more=; [ "$n" -gt 3 ] && more=" (and $((n - 3)) more)"
jq -nc --arg r "Java does not compile: $first$more" '{decision: "block", reason: $r}'
