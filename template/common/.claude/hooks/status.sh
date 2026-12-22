#!/usr/bin/env bash
# SessionStart hook: tells a new session in a few lines where it stands, so it doesn't start
# cold beside other sessions: the branch and worktree, the task claimed here, how a request
# starts (the /story-first-request skill), a story waiting for the owner's OK, the last test
# run's failures, and plans with tasks not yet merged.
# Each line appears only when it has something to say. Its output goes to Claude as context.
# Standard input is read only when it is open and not a terminal: with it closed, the pipe
# of $(...) takes its place, and cat would wait on itself for ever.
input=
if [ -e /dev/fd/0 ] && ! [ -t 0 ]; then input=$(cat); fi
cwd=$(command -v jq >/dev/null && jq -r '.cwd // empty' <<< "$input" 2>/dev/null)
# A cwd that is missing or not a folder: where the hook itself runs.
[ -d "$cwd" ] || cwd=$PWD
# Git obeys these over -C and the folder it is in: a session started from inside a git hook
# or an alias would be told about that repository's checkout, not its own worktree.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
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
if [ -f "$claim" ]; then
  # A claim that can't be read (a damaged file, own-task.sh gone) is still a claim: say so,
  # or the session would be told nothing where the edit hook will refuse everything.
  held=$([ -x .claude/own-task.sh ] && .claude/own-task.sh 2>/dev/null | head -n 2)
  echo "${held:-A task is claimed here, but the claim cannot be read: .claude/own-task.sh says why, and .claude/own-task.sh --clear drops it.}"
fi
# How a request starts, for the session the owner talks to. A worktree with a claimed task
# is an implementer's or a swarm worker's, whose job is that one task: told this, it might
# start a story of its own. A project without the skill is not sent to it.
if [ ! -f "$claim" ] && [ -s .claude/skills/story-first-request/SKILL.md ]; then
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
