#!/usr/bin/env bash
# PreToolUse hook for Edit, Write, MultiEdit and NotebookEdit: refuses an edit to a file the
# agent's task doesn't own, before it happens. See .claude/orchestra.md, "One owner per file".
#   - planner, story-writer, doc-writer: only docs/plans/, tests/stories/, docs/ (their lanes);
#   - implementer, designer, unit-tester: must claim a task first (.claude/own-task.sh), then
#     only its files, never the plan's contract; a unit-tester only the unit test files among
#     them (tests/unit/ in a js project, <Class>Test files in a Java one);
#   - the main session and other agents: free, unless a task is claimed in that worktree;
#   - an approved story (tests/stories/*.feature with work committed after it) is locked: only
#     the story-writer, or a task whose plan owns the file, changes it.
# Files outside this project are never checked. Shell commands that write files are not seen.
input=$(cat)
if ! command -v jq >/dev/null; then
  echo "own-files hook: jq is missing, so file ownership is not being checked." >&2
  exit 0
fi
field() { jq -r "$1 // empty" <<< "$input"; }
file=$(field '.tool_input.file_path // .tool_input.notebook_path')
agent=$(field '.agent_type')
cwd=$(field '.cwd')
[ -n "$file" ] || exit 0
case $file in /*) ;; *) file=${cwd:-$PWD}/$file ;; esac
file=$(realpath -m "$file")

# git's own folder: a line in .git/config or a script in .git/hooks runs at the next git
# command anyone makes, which would undo every limit here, and git answers "not a worktree"
# for a path inside it, so it is looked for by name. Nobody edits it as a file.
case $file/ in
  */.git/*)
    gtop=${file%%/.git/*}
    [ "$gtop" != "$file" ] || gtop=${file%/.git}
    if [ -f "$gtop/.claude/hooks/own-files.sh" ]; then
      jq -nc --arg r "${file#"$gtop"/} is inside git's own folder, which is not edited as a file: a setting or hook there runs with the next git command. Use git's commands, or ask the owner." \
        '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
      exit 0
    fi ;;
esac

# The worktree the file is in, if it is one of this kit's projects.
d=$(dirname "$file")
while [ ! -d "$d" ]; do d=$(dirname "$d"); done
top=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || exit 0
top=$(realpath "$top")
[ -f "$top/.claude/hooks/own-files.sh" ] || exit 0
rel=${file#"$top"/}
[ "$rel" != "$file" ] || exit 0
claim=$(cd "$top" && realpath -m "$(git rev-parse --git-path orchestra-task)")

deny() {
  jq -nc --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}
under() { [ "$rel" = "${1%/}" ] || [ "${rel#"$1"}" != "$rel" ]; }
# Does a list of owned paths (one per line) cover rel? A path ending in / owns everything under it.
covered() {
  local o
  while IFS= read -r o; do
    [ -n "$o" ] || continue
    if [ "$rel" = "$o" ] || { [ "${o%/}" != "$o" ] && [ "${rel#"$o"}" != "$rel" ]; }; then return 0; fi
  done <<< "$1"
  return 1
}

# The story lock. A story that is in the branch's last commit's tree is still open while its
# own commit, "Story: ... (awaiting approval)", is the branch's last: the owner may be asking
# for changes. Once anything is committed after it, the owner has said yes and work has begun,
# so a change to it (or deleting it) is a new question for the owner. The story-writer passes
# by its lane; a task whose plan owns the file is judged by its claim; a claim made with
# --files has no plan behind it and does not open the lock. A story not committed yet is free.
story_lock() {
  case $rel in tests/stories/*.feature) ;; *) return 0 ;; esac
  git -C "$top" cat-file -e "HEAD:$rel" 2>/dev/null || return 0
  if [ "$(git -C "$top" log -1 --format=%H -- "$rel")" = "$(git -C "$top" rev-parse HEAD 2>/dev/null)" ]; then
    case $(git -C "$top" log -1 --format=%s) in "Story: "*" (awaiting approval)") return 0 ;; esac
  fi
  deny "$rel is an approved story: work was committed after it, so it is locked. A change to it goes through the story-writer and the owner's OK again: hand the change to the story-writer, which commits it as \"Story: <name> (awaiting approval)\"."
}

lane=
case $agent in
  planner) lane=docs/plans/ ;;
  story-writer) lane=tests/stories/ ;;
  doc-writer) lane=docs/ ;;
esac
if [ -n "$lane" ]; then
  under "$lane" && exit 0
  deny "The $agent edits only files under $lane; $rel is outside it. Tell the main session what you need changed there."
fi

if [ ! -f "$claim" ]; then
  case $agent in
    implementer|designer|unit-tester)
      deny "Claim a task first: .claude/own-task.sh docs/plans/<task>.json <task-id> (in this worktree), or for a small change with no plan: .claude/own-task.sh --files <file>,<file>." ;;
  esac
  story_lock
  exit 0
fi

# The unit-tester writes a task's tests before its code: of the files its claim covers, only
# the unit tests. Checked before the claim, so no claim (or --files list) widens it. In a Java
# project src/test/ also holds the story's steps, the page objects, the test harness and the
# stories' runner, which say what the story checks prove, so only the <Class>Test files outside
# them count; in a js project only the files under tests/unit/.
unit_test() {
  if [ -f "$top/build.gradle.kts" ]; then
    case $rel in
      src/test/java/*/steps/*|src/test/java/*/pages/*|src/test/java/*/support/*|*/RunStoriesTest.java) return 1 ;;
      src/test/java/*Test.java) return 0 ;;
    esac
    return 1
  fi
  [ "${rel#tests/unit/}" != "$rel" ]
}
if [ "$agent" = unit-tester ] && ! unit_test; then
  deny "The unit-tester writes only unit tests (in a js project the files under tests/unit/, in a Java one the <Class>Test files in src/test/java/ outside steps/, pages/ and support/); $rel is not one. The implementer writes the code and the steps: tell the main session what the test needs."
fi

fix="Fix the claim with .claude/own-task.sh <plan> <task-id>, or drop it with .claude/own-task.sh --clear."
jq -e . "$claim" >/dev/null 2>&1 || deny "The task claim in this worktree cannot be read. $fix"
plan=$(jq -r '.plan // empty' "$claim")
if [ -z "$plan" ]; then
  story_lock
  files=$(jq -r '.files // [] | .[]' "$claim")
  covered "$files" && exit 0
  deny "$rel is not one of the files claimed here ($(paste -sd, <<< "$files" | sed 's/,/, /g')). Ask the main session for any other file."
fi
task=$(jq -r '.task // empty' "$claim")
[ -f "$top/$plan" ] || deny "The claimed plan $plan no longer exists. $fix"
jq -e --arg id "$task" 'any(.tasks[]; .id == $id)' "$top/$plan" >/dev/null 2>&1 || deny "The plan $plan has no task \"$task\" any more. $fix"
if covered "$(jq -r '.contract // [] | .[]' "$top/$plan")"; then
  deny "$rel is the plan's contract, which is read-only: only the planner changes it. Tell the main session what the contract should say."
fi
owns=$(jq -r --arg id "$task" '.tasks[] | select(.id == $id) | .owns // [] | .[]' "$top/$plan")
covered "$owns" && exit 0
deny "$rel is not one of task $task's files ($(paste -sd, <<< "$owns" | sed 's/,/, /g')). Ask the main session for any other file."
