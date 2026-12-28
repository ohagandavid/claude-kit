#!/usr/bin/env bash
# Runs the ready tasks of a plan side by side, one headless Claude worker per task, each in
# its own git worktree on branch swarm/<task-id> from the current (task) branch.
#   ./swarm.sh docs/plans/<task>.json [task-id ...]        ready tasks (or just these)
#   ./swarm.sh --best-of 2 docs/plans/<task>.json <task-id> race one task on several models
#   ./swarm.sh --session docs/plans/<task>.json <task-id>   set a task up for the main session
# A task is ready when every task in its "after" list has merged (review-swarm.sh merges).
# A task that owns files Claude Code won't let a headless worker write (anything under
# .claude/, and .mcp.json) gets no worker: the main session does it, after --session makes
# its worktree, branch and claim.
# A worker that a used-up usage limit stops runs again on the next model down FALLBACK_MODELS;
# when the limit stops every model on the way, its branch and worktree wait for the limit to
# reset, and running swarm.sh again then starts it again. A worker that had committed before
# the limit stopped it is not started again: swarm.sh says to review its branch.
# Then run ./review-swarm.sh with the same plan; run swarm.sh again for the tasks that waited.
# Settings: .claude/orchestra.env (TEST_CMD, QUICK_TEST_CMD, WORKER_BASH), and the
# environment: WORKER_MODEL (the implementer agent's model), MAX_PARALLEL (3), MAX_TURNS (15),
# BEST_OF_MODELS (the implementer's model and the planner's), FALLBACK_MODELS (fable opus
# sonnet haiku), CLAUDE (claude).
set -eu
HERE=$(git rev-parse --show-toplevel)
cd "$HERE"
# shellcheck source=/dev/null
. "$HERE/.claude/swarm-lib.sh"

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; }
BEST_OF=0 SESSION=
while [ $# -gt 0 ]; do
  case $1 in
    --best-of) BEST_OF=$2; shift 2 ;;
    --session) SESSION=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || { usage; exit 2; }
PLAN=$1; shift
swarm_load_plan "$PLAN"
BASE=$(git branch --show-current)
[ -n "$BASE" ] || die "Check out the task branch first (detached HEAD)."
case $BASE in swarm/*) die "Run this from the task branch, not a swarm branch ($BASE)." ;; esac
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "Commit the plan and other changes on $BASE first: workers start from its last commit."

# What the main session is told when a task's files keep a headless worker off it.
session_line() {
  echo "session: $1 owns $(session_only_list "$1"), which Claude Code won't let a headless worker write. Do it in the main session: ./swarm.sh --session $PLAN $1"
}

# The main session takes a task itself: the same worktree, branch and claim a worker would
# get, and no worker. review-swarm.sh then reviews and merges it like the rest.
if [ -n "$SESSION" ]; then
  [ $# -eq 1 ] || die "--session sets up one task: give its id."
  id=$1
  plan_has "$id" || die "No task \"$id\" in $PLAN."
  task_merged "$id" && die "$id has merged into $BASE already."
  if git show-ref --verify --quiet "refs/heads/swarm/$id"; then
    die "$id already has branch swarm/$id, in $(worktree_for "$id"); review it with ./review-swarm.sh $PLAN $id"
  fi
  blocked=
  for dep in $(plan_task "$id" '.after // [] | .[]'); do task_merged "$dep" || blocked+=" $dep"; done
  [ -z "$blocked" ] || die "$id waits for:$blocked. Merge that first (./review-swarm.sh $PLAN), then set $id up."
  wt=$(worktree_for "$id")
  git worktree add -q -b "swarm/$id" "$wt" "$BASE"
  claim_task "$wt" "$id"
  # A worker's result left from an earlier branch of this task would make review-swarm.sh
  # take this branch for a headless worker's, and send its rejections to one.
  rm -f "$OUT/$id.json"
  why=; [ -z "$(session_only "$id")" ] || why=" (it owns $(session_only_list "$id"), which Claude Code won't let a headless worker write)"
  post_issue "$id" "Started in the main session, on branch \`swarm/$id\` (local worktree, not pushed)$why."
  echo "session: $id is set up in $wt, on branch swarm/$id, claimed there (it may change only: $(plan_task "$id" '.owns // [] | join(", ")'))."
  echo "Next: do the task in $wt, commit there, then ./review-swarm.sh $PLAN $id"
  exit 0
fi

if [ "$BEST_OF" -gt 0 ]; then
  [ $# -eq 1 ] || die "--best-of races one task: give its id."
  [ -z "$(session_only "$1")" ] || die "$1 owns $(session_only_list "$1"), which Claude Code won't let a headless worker write, so no worker can race it. Do it in the main session: ./swarm.sh --session $PLAN $1"
  read -r -a models <<< "$BEST_OF_MODELS"
  [ "${#models[@]}" -ge "$BEST_OF" ] || die "BEST_OF_MODELS has fewer than $BEST_OF models."
  jobs_=()
  for ((i = 0; i < BEST_OF; i++)); do jobs_+=("$1|${models[$i]}|$1-${models[$i]}"); done
else
  ids=("$@")
  [ ${#ids[@]} -gt 0 ] || mapfile -t ids < <(plan_ids)
  jobs_=() waiting=()
  for id in "${ids[@]}"; do
    plan_has "$id" || die "No task \"$id\" in $PLAN."
    if task_merged "$id"; then continue; fi
    if git show-ref --verify --quiet "refs/heads/swarm/$id"; then
      # Its worker was stopped by a usage limit on every model, before any commit: start it again.
      if [ "$(git rev-list --count "$BASE..swarm/$id")" -gt 0 ] || ! limit_hit "$OUT/$id.json" >/dev/null; then
        echo "$id: already has branch swarm/$id; review it with ./review-swarm.sh"; continue
      fi
      echo "$id: its last worker was stopped by a usage limit; starting it again"
    fi
    blocked=
    for dep in $(plan_task "$id" '.after // [] | .[]'); do task_merged "$dep" || blocked+=" $dep"; done
    if [ -n "$blocked" ]; then waiting+=("$id (after$blocked)"); continue; fi
    if [ -n "$(session_only "$id")" ]; then session_line "$id"; continue; fi
    jobs_+=("$id|$WORKER_MODEL|$id")
  done
  for w in ${waiting[@]+"${waiting[@]}"}; do echo "waiting: $w"; done
fi
[ ${#jobs_[@]} -gt 0 ] || { echo "No task is ready to start."; exit 0; }

mkdir -p "$OUT"
# Each job: make the worktree (or take the one a usage limit left), run the worker there, one
# model down at a time while a usage limit stops it, and note its result in $OUT/<name>.json.
run_job() {
  local id=$1 model=$2 name=$3 wt
  wt=$(worktree_for "$name")
  if ! git show-ref --verify --quiet "refs/heads/swarm/$name"; then
    git worktree add -q -b "swarm/$name" "$wt" "$BASE"
  elif [ ! -d "$wt" ]; then
    git worktree add -q "$wt" "swarm/$name"
  fi
  claim_task "$wt" "$id"
  post_issue "$id" "Started: a $model worker on branch \`swarm/$name\` (local worktree, not pushed)."
  rm -f "$OUT/$name.err"
  ( cd "$wt" && run_down "$OUT/$name" "$name" "$model" run_worker "$(task_prompt "$id")" ) || true
}

pids=() names=() taskof=()
for job in "${jobs_[@]}"; do
  IFS='|' read -r id model name <<< "$job"
  while [ "$(jobs -rp | wc -l)" -ge "$MAX_PARALLEL" ]; do wait -n || true; done
  echo "start: $name on $model in $(worktree_for "$name")"
  run_job "$id" "$model" "$name" &
  pids+=($!) names+=("$name") taskof+=("$id")
done
for p in "${pids[@]}"; do wait "$p" || true; done

echo
total=0
for i in "${!names[@]}"; do
  name=${names[$i]}
  status=$(worker_status "$name" "$BASE")
  cost=$(jq -r '.total_cost_usd // 0' "$OUT/$name.json" 2>/dev/null || echo 0)
  total=$(awk -v a="$total" -v b="$cost" 'BEGIN { printf "%.4f", a + b }')
  note=$(limits_note "$OUT/$name")
  printf '%-8s %s  ($%.4f)%s\n' "$status" "$name" "$cost" "${note:+  $note}"
  again=
  # A limit reached in the middle of a run can leave commits on the branch. swarm.sh does not
  # start that worker again (the branch is there to review), so its advice must not say so.
  ahead=$(git rev-list --count "$BASE..swarm/$name" 2>/dev/null || echo 0)
  if [ "$status" = limited ] && [ "$ahead" -gt 0 ] && [ "$name" = "${taskof[$i]}" ]; then
    again="It had committed before the limit stopped it, so its work may be unfinished: ./review-swarm.sh $PLAN $name reviews what is on swarm/$name, and a rejection goes back to a worker."
  elif [ "$status" = limited ] && [ "$ahead" -gt 0 ]; then
    again="This racer had committed before the limit stopped it, so its work may be unfinished: review-swarm.sh reviews it with the others."
  elif [ "$status" = limited ] && [ "$name" = "${taskof[$i]}" ]; then
    again="Run ./swarm.sh $PLAN $name again once the limit resets: its branch swarm/$name and worktree wait for it."
  elif [ "$status" = limited ]; then
    again="This racer never ran; review-swarm.sh reviews the others. Its branch swarm/$name and worktree are kept."
  fi
  [ -z "$again" ] || echo "         $again"
  words=$(worker_report "$OUT/$name.json" "$name" || true)
  post_issue "${taskof[$i]}" "$(printf 'Worker on `swarm/%s`: **%s** ($%.4f)%s.%s\n\n%s' "$name" "$status" "$cost" "${note:+, $note}" "${again:+ $again}" "${words:+> ${words//$'\n'/$'\n'> }}")"
done
echo "total cost: \$$total. Next: ./review-swarm.sh $PLAN"
