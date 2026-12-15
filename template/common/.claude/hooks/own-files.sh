#!/usr/bin/env bash
# PreToolUse hook for Edit, Write, MultiEdit and NotebookEdit: refuses an edit to a file the
# agent's task doesn't own, before it happens. See .claude/orchestra.md, "One owner per file".
#   - planner, story-writer, doc-writer: only docs/plans/, tests/stories/, docs/ (their lanes);
#   - implementer, designer: must claim a task first (.claude/own-task.sh), then only its files,
#     never the plan's contract;
#   - the main session and other agents: free, unless a task is claimed in that worktree.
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
    implementer|designer)
      deny "Claim a task first: .claude/own-task.sh docs/plans/<task>.json <task-id> (in this worktree), or for a small change with no plan: .claude/own-task.sh --files <file>,<file>." ;;
  esac
  exit 0
fi

fix="Fix the claim with .claude/own-task.sh <plan> <task-id>, or drop it with .claude/own-task.sh --clear."
jq -e . "$claim" >/dev/null 2>&1 || deny "The task claim in this worktree cannot be read. $fix"
plan=$(jq -r '.plan // empty' "$claim")
if [ -z "$plan" ]; then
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
