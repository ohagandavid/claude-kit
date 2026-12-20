#!/usr/bin/env bash
# Stop and SubagentStop hook: an implementer, designer or unit-tester subagent, or any session whose
# worktree has a claimed task (a swarm worker), may not finish with uncommitted work.
# swarm.sh counts a worker with no commit as failed, and in-session work is merged from
# the branch, so an uncommitted change is lost work. It holds an agent back once: when
# Claude Code says the agent is already continuing because of a stop hook, it lets it go.
input=$(cat)
command -v jq >/dev/null || exit 0
[ "$(jq -r '.stop_hook_active // false' <<< "$input")" = true ] && exit 0
agent=$(jq -r '.agent_type // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
cwd=${cwd:-$PWD}
top=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
[ -f "$top/.claude/hooks/own-files.sh" ] || exit 0

case $agent in
  implementer|designer|unit-tester) ;;
  *) claim=$(cd "$top" && realpath -m "$(git rev-parse --git-path orchestra-task)")
     [ -f "$claim" ] || exit 0 ;;
esac
changes=$(git -C "$top" status --porcelain --untracked-files=all)
[ -n "$changes" ] || exit 0
files=$(cut -c4- <<< "$changes" | head -n 8 | paste -sd, | sed 's/,/, /g')
jq -nc --arg r "Commit your work before you finish: uncommitted changes in $top ($files). git add <your files> && git commit -m \"...\"; undo any change that isn't yours. Then finish with DONE or STOPPED as before." \
  '{decision: "block", reason: $r}'
