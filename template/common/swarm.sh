#!/usr/bin/env bash
# Runs the ready tasks of a plan side by side, one headless Claude worker per task, each in
# its own git worktree on branch swarm/<task-id> from the current (task) branch.
#   ./swarm.sh docs/plans/<task>.json [task-id ...]        ready tasks (or just these)
#   ./swarm.sh --best-of 2 docs/plans/<task>.json <task-id> race one task on several models
# A task is ready when every task in its "after" list has merged (review-swarm.sh merges).
# Then run ./review-swarm.sh with the same plan; run swarm.sh again for the tasks that waited.
# Settings: .claude/orchestra.env (TEST_CMD, QUICK_TEST_CMD, WORKER_BASH), and the
# environment: WORKER_MODEL (the implementer agent's model), MAX_PARALLEL (3), MAX_TURNS (15),
# BEST_OF_MODELS (the implementer's model and the planner's), CLAUDE (claude).
set -eu
HERE=$(git rev-parse --show-toplevel)
cd "$HERE"
# shellcheck source=/dev/null
. "$HERE/.claude/swarm-lib.sh"

BEST_OF=0
while [ $# -gt 0 ]; do
  case $1 in
    --best-of) BEST_OF=$2; shift 2 ;;
    -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) break ;;
  esac
done
[ $# -ge 1 ] || { sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
PLAN=$1; shift
swarm_load_plan "$PLAN"
BASE=$(git branch --show-current)
[ -n "$BASE" ] || die "Check out the task branch first (detached HEAD)."
case $BASE in swarm/*) die "Run this from the task branch, not a swarm branch ($BASE)." ;; esac
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "Commit the plan and other changes on $BASE first: workers start from its last commit."

if [ "$BEST_OF" -gt 0 ]; then
  [ $# -eq 1 ] || die "--best-of races one task: give its id."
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
      echo "$id: already has branch swarm/$id; review it with ./review-swarm.sh"; continue
    fi
    blocked=
    for dep in $(plan_task "$id" '.after // [] | .[]'); do task_merged "$dep" || blocked+=" $dep"; done
    if [ -n "$blocked" ]; then waiting+=("$id (after$blocked)"); continue; fi
    jobs_+=("$id|$WORKER_MODEL|$id")
  done
  for w in ${waiting[@]+"${waiting[@]}"}; do echo "waiting: $w"; done
fi
[ ${#jobs_[@]} -gt 0 ] || { echo "No task is ready to start."; exit 0; }

mkdir -p "$OUT"
# Each job: make the worktree, run the worker there, note its result in $OUT/<name>.json.
run_job() {
  local id=$1 model=$2 name=$3 wt
  wt=$(worktree_for "$name")
  git worktree add -q -b "swarm/$name" "$wt" "$BASE"
  claim_task "$wt" "$id"
  post_issue "$id" "Started: a $model worker on branch \`swarm/$name\` (local worktree, not pushed)."
  ( cd "$wt" && run_worker "$model" "$(task_prompt "$id")" ) > "$OUT/$name.json" 2> "$OUT/$name.err" || true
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
  printf '%-8s %s  ($%.4f)\n' "$status" "$name" "$cost"
  words=$(jq -r '.result // empty' "$OUT/$name.json" 2>/dev/null | head -c 600)
  post_issue "${taskof[$i]}" "$(printf 'Worker on `swarm/%s`: **%s** ($%.4f).\n\n%s' "$name" "$status" "$cost" "${words:+> ${words//$'\n'/$'\n'> }}")"
done
echo "total cost: \$$total. Next: ./review-swarm.sh $PLAN"
