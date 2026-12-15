#!/usr/bin/env bash
# Claims a task for this worktree, so the ownership hook (.claude/hooks/own-files.sh) lets
# agents here edit only that task's files.
#   .claude/own-task.sh docs/plans/<task>.json <task-id>   claim a task of a plan
#   .claude/own-task.sh --files js/main.js,style.css       claim files by name (no plan)
#   .claude/own-task.sh                                    show the claim here
#   .claude/own-task.sh --clear                            drop it
# The claim lives in git's private folder for this worktree: never committed or shared.
set -eu
top=$(git rev-parse --show-toplevel)
claim=$(cd "$top" && realpath -m "$(git rev-parse --git-path orchestra-task)")
command -v jq >/dev/null || { echo "jq is needed (apt install jq)." >&2; exit 2; }
usage() { sed -n '4,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

show() {
  if [ ! -f "$claim" ]; then echo "No task claimed here."; return; fi
  local plan task
  plan=$(jq -r '.plan // empty' "$claim") task=$(jq -r '.task // empty' "$claim")
  if [ -n "$plan" ]; then
    echo "Claimed: task $task of $plan"
    echo "Files: $(jq -r --arg id "$task" '.tasks[] | select(.id == $id) | .owns // [] | join(", ")' "$top/$plan" 2>/dev/null || echo "(the plan cannot be read)")"
  else
    echo "Claimed files: $(jq -r '.files | join(", ")' "$claim")"
  fi
}

case ${1:-} in
  '') show ;;
  --clear) rm -f "$claim"; echo "Claim dropped." ;;
  --files)
    [ $# -eq 2 ] && [ -n "$2" ] || usage
    jq -nc --arg f "$2" '{files: ($f | split(",") | map(gsub("^ +| +$"; "")) | map(select(. != "")))}' > "$claim"
    show ;;
  -h|--help) usage ;;
  -*) usage ;;
  *)
    [ $# -eq 2 ] || usage
    plan=$(realpath -m --relative-to="$top" "$1") task=$2
    [ -f "$top/$plan" ] || { echo "No plan at $plan." >&2; exit 2; }
    jq -e --arg id "$task" 'any(.tasks[]; .id == $id)' "$top/$plan" >/dev/null || { echo "No task \"$task\" in $plan." >&2; exit 2; }
    jq -nc --arg p "$plan" --arg t "$task" '{plan: $p, task: $t}' > "$claim"
    show ;;
esac
