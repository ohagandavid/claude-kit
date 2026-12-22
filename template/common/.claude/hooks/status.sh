#!/usr/bin/env bash
# SessionStart hook: tells a new session in a few lines where it stands, so it doesn't start
# cold beside other sessions: the branch and worktree, the task claimed here, how a request
# starts (the /story-first-request skill), a story waiting for the owner's OK, the last test
# run's failures, and plans with tasks not yet merged.
# Each line appears only when it has something to say. Its output goes to Claude as context.
input=$([ -t 0 ] || cat)
cwd=$(command -v jq >/dev/null && jq -r '.cwd // empty' <<< "$input" 2>/dev/null)
cwd=${cwd:-$PWD}
top=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$top" || exit 0
branch=$(git branch --show-current 2>/dev/null)
others=$(( $(git worktree list 2>/dev/null | wc -l) - 1 ))
if [ "$(realpath "$(git rev-parse --git-dir)")" = "$(realpath "$(git rev-parse --git-common-dir)")" ]; then where="the main checkout"; else where="a worktree"; fi
# Without jq every hook lets everything through; a hook can't tell Claude so (what it writes
# to stderr is not shown), but these lines are read, so this is where it is said.
command -v jq >/dev/null || echo "jq is missing on this machine, so this project's guards are off: file ownership, the commit guard, the commit-before-stopping rule and the reading agents' limits are not being checked. Install it with: sudo apt install jq. Tell the owner before you hand work to subagents."
line="Branch ${branch:-(detached)} in $where, $top"
[ "$others" -gt 0 ] && line+=" ($others other worktree$([ "$others" -gt 1 ] && echo s); git worktree list)"
echo "$line."

claim=$(realpath -m "$(git rev-parse --git-path orchestra-task)")
[ -f "$claim" ] && [ -x .claude/own-task.sh ] && .claude/own-task.sh 2>/dev/null | head -n 2
# How a request starts, for the session the owner talks to. A worktree with a claimed task
# is an implementer's or a swarm worker's, whose job is that one task: told this, it might
# start a story of its own. A project without the skill is not sent to it.
if [ ! -f "$claim" ] && [ -f .claude/skills/story-first-request/SKILL.md ]; then
  echo "Every request from the owner (feature, change or fix) runs through /story-first-request: the story and the owner's OK before any code."
fi

subject=$(git log -1 --format=%s 2>/dev/null)
case $subject in
  "Story: "*" (awaiting approval)")
    s=${subject#Story: }; echo "The story \"${s% (awaiting approval)}\" awaits the owner's OK: no code before it." ;;
esac

if [ -s tests/out/fails.txt ]; then
  n=$(grep -c . tests/out/fails.txt)
  echo "The last test run left $n failure$([ "$n" -gt 1 ] && echo s) in tests/out/fails.txt, first: $(grep -m1 . tests/out/fails.txt)"
fi

if command -v jq >/dev/null; then
  shown=0
  for p in docs/plans/*.json; do
    [ -f "$p" ] && [ $shown -lt 2 ] || continue
    ids=$(jq -r '.tasks[]?.id' "$p" 2>/dev/null) || continue
    [ -n "$ids" ] || continue
    total=$(wc -l <<< "$ids") merged=0
    log=$(git log --format=%s HEAD)
    while IFS= read -r id; do grep -qxF "Swarm merge: $id" <<< "$log" && merged=$((merged + 1)); done <<< "$ids"
    [ "$merged" -lt "$total" ] || continue
    echo "Plan $p: $merged of $total tasks merged."
    shown=$((shown + 1))
  done
fi
exit 0
