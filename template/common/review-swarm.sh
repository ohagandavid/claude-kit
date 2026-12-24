#!/usr/bin/env bash
# Gates the swarm's branches into the current (task) branch, one at a time.
#   ./review-swarm.sh docs/plans/<task>.json [task-id ...]
# For each finished swarm/<task-id> branch (or the racers of a --best-of run):
#   1. files outside the task's "owns", or in the contract: rejected, no model asked;
#   2. a headless reviewer (REVIEW_MODEL, the reviewer agent's model) reads the diff against the spec: JSON verdict;
#   3. approved: merged without committing, the full tests (TEST_CMD) run, and it is committed
#      as "Swarm merge: <task-id>" only if they pass; otherwise the merge is undone.
# A rejection goes back to a worker in the branch's worktree, at most MAX_REVIEWS (2) times;
# then the branch is left for the owner, with the reasons in tests/out/swarm/<name>.review.
# A branch no headless worker made (the main session's, after swarm.sh --session), or one whose
# task owns files a headless worker can't write, goes back to the session instead.
# A review or a rework that a used-up usage limit stops runs again on the next model down
# FALLBACK_MODELS. When the limit stops every model on the way, that is no rejection: the
# branch waits, and running review-swarm.sh again once the limit resets picks it up.
# It never resets, force-deletes or pushes a branch. Settings as in swarm.sh.
set -eu
HERE=$(git rev-parse --show-toplevel)
cd "$HERE"
# shellcheck source=/dev/null
. "$HERE/.claude/swarm-lib.sh"

case ${1:-} in ''|-h|--help) awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; exit 2 ;; esac
swarm_load_plan "$1"; shift
BASE=$(git branch --show-current)
case $BASE in ''|swarm/*) die "Run this on the task branch the swarm started from." ;; esac
[ -z "$(git status --porcelain --untracked-files=no)" ] || die "Commit or set aside the changes on $BASE first."
mkdir -p "$OUT"
REVIEW_RULES=$(awk 'f > 1; /^---$/ { f++ }' "$HERE/.claude/agents/reviewer.md" 2>/dev/null)
VERDICT='{"type":"object","properties":{"approved":{"type":"boolean"},"reason":{"type":"string"}},"required":["approved","reason"]}'

# Runs the reviewer on the branch's diff and prints Claude Code's JSON result.
#   run_review <model> <task-id> <name>
run_review() {
  local model=$1 id=$2 name=$3
  git diff "$BASE...swarm/$name" | (cd "$(worktree_for "$name")" && "$CLAUDE" -p \
    "Review the diff on standard input: branch swarm/$name, task \"$id\" of the plan $PLAN (spec: ${SPEC:-none}). The task: $(plan_task "$id" '.prompt'). It may change only: $(plan_task "$id" '.owns // [] | join(", ")')." \
    --model "$model" --max-turns "$MAX_TURNS" --output-format json --json-schema "$VERDICT" \
    --append-system-prompt "$REVIEW_RULES" --allowedTools "Read,Glob,Grep,Skill")
}

# What gate prints, before how far down it got, when a usage limit stopped the review on every
# model: no verdict, and so no rejection.
LIMITED='Not reviewed: '

# Prints nothing when the branch may be merged, else the reason it may not.
gate() {
  local id=$1 name=$2 f bad=() c json
  local -a contract
  mapfile -t contract < <(contract_files)
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    for c in ${contract[@]+"${contract[@]}"}; do
      if [ "$f" = "$c" ]; then bad+=("$f (the contract is read-only)"); continue 2; fi
    done
    owns_path "$id" "$f" || bad+=("$f")
  done < <(git diff --name-only "$BASE...swarm/$name")
  if [ ${#bad[@]} -gt 0 ]; then
    printf 'Changed files the task does not own: %s. Undo those changes (git restore --source=%s -- <file>, or git rm <file> for a file this branch added; then commit) and keep to: %s.' \
      "$(IFS=,; echo "${bad[*]}")" "$BASE" "$(plan_task "$id" '.owns // [] | join(", ")')"
    return
  fi
  echo "review: $name on $REVIEW_MODEL" >&2
  if ! run_down "$OUT/$name.verdict" "$name" "$REVIEW_MODEL" run_review "$id" "$name"; then
    printf '%s%s' "$LIMITED" "$(limits_note "$OUT/$name.verdict")"
    return
  fi
  json=$(cat "$OUT/$name.verdict.json")
  if [ "$(jq -r '(.structured_output // (.result | fromjson? ) // {}) | .approved' <<< "$json" 2>/dev/null)" = true ]; then
    jq -r '(.structured_output // (.result | fromjson?)).reason' <<< "$json" > "$OUT/$name.approved"
    return
  fi
  jq -r '(.structured_output // (.result | fromjson?) // {}) | .reason // empty' <<< "$json" 2>/dev/null \
    | grep . || echo "The reviewer gave no verdict (see tests/out/swarm/$name.verdict.json)."
}

# Merges without committing, runs the full tests, commits only if they pass.
# Prints nothing on success, else the reason.
try_merge() {
  local id=$1 name=$2 log=$OUT/$name.tests.log
  if ! git merge -q --no-ff --no-commit "swarm/$name" >/dev/null 2>&1; then
    local clash; clash=$(git diff --name-only --diff-filter=U | paste -sd, -)
    git merge --abort
    echo "It conflicts with work already merged into $BASE, in: $clash. Merge $BASE into your branch (git merge $BASE), resolve, test and commit."
    return
  fi
  echo "tests: $name merged into $BASE, running $TEST_CMD" >&2
  if bash -c "$TEST_CMD" > "$log" 2>&1; then
    local closes=; closes=$(issue_of "$id") && [ -n "$closes" ] && closes="Closes #$closes"
    # The reviewer's words go into the commit, and so to GitHub with main: without this
    # machine's folders, like a comment (for_github).
    git commit -q -m "Swarm merge: $id" -m "From branch swarm/$name. Review: $(for_github 2>/dev/null < "$OUT/$name.approved")" ${closes:+-m "$closes"}
    return
  fi
  git merge --abort
  echo "The full tests failed with this branch merged into $BASE ($TEST_CMD). The end of the output:"
  tail -n 25 "$log"
}

# Reviews one branch until it merges or runs out of rounds. Returns 0 when merged.
# The session's branches (no worker's result in tests/out/swarm/<name>.json, or a task that
# owns files a headless worker can't write) go back to the session when rejected: a headless
# worker could not fix them.
review_branch() {
  local id=$1 name=$2 model=$3 round=0 reason wt session= where back=
  wt=$(worktree_for "$name")
  if [ -n "$(session_only "$id")" ] || [ ! -f "$OUT/$name.json" ]; then session=1; fi
  where="in $wt"; [ -d "$wt" ] || where="on its branch (it has no worktree)"
  if [ "$(git rev-list --count "$BASE..swarm/$name")" -eq 0 ]; then
    if [ -n "$session" ]; then
      echo "$name: no commits yet; do the task $where and commit, then run ./review-swarm.sh $PLAN $id again." | tee "$OUT/$name.review"
    else
      echo "$name: no commits; nothing to review (see tests/out/swarm/$name.json)." | tee "$OUT/$name.review"
    fi
    return 1
  fi
  : > "$OUT/$name.review"
  while :; do
    reason=$(gate "$id" "$name")
    if [ "${reason#"$LIMITED"}" != "$reason" ]; then
      echo "waiting: $name was not reviewed: ${reason#"$LIMITED"}. Run ./review-swarm.sh $PLAN $id again once the limit resets; swarm/$name stays $where." | tee -a "$OUT/$name.review"
      return 1
    fi
    [ -z "$reason" ] && reason=$(try_merge "$id" "$name")
    if [ -z "$reason" ]; then
      echo "merged: $name into $BASE"
      post_issue "$id" "Merged \`swarm/$name\` into \`$BASE\` after review and the full tests, locally. This issue closes when the owner pushes main."
      if [ -d "$wt" ]; then git worktree remove "$wt" 2>/dev/null || echo "  (left $wt: it has files git doesn't track)"; fi
      git branch -q -d "swarm/$name"
      return 0
    fi
    round=$((round + 1))
    printf 'Round %d: %s\n\n' "$round" "$reason" >> "$OUT/$name.review"
    if [ -n "$session" ]; then
      back=$'\n\n'"It goes back to the main session, which made the branch: fix it in its worktree, commit, and run review-swarm.sh again."
    fi
    post_issue "$id" "$(printf 'Review round %d of `swarm/%s`: **rejected**.\n\n%s%s' "$round" "$name" "$reason" "$back")"
    echo "rejected ($round): $name - $(head -n1 <<< "$reason")"
    if [ -n "$session" ]; then
      echo "back to the session: fix swarm/$name $where, commit, and run ./review-swarm.sh $PLAN $id again (reasons: tests/out/swarm/$name.review)"
      return 1
    fi
    if [ "$round" -gt "$MAX_REVIEWS" ]; then
      echo "left for the owner: swarm/$name in $wt (reasons: tests/out/swarm/$name.review)"
      post_issue "$id" "\`swarm/$name\` used its $MAX_REVIEWS review rounds and is left for the owner to look at (local worktree, not pushed)."
      return 1
    fi
    [ -d "$wt" ] || git worktree add -q "$wt" "swarm/$name"
    claim_task "$wt" "$id"
    echo "rework: $name on $model (round $round of $MAX_REVIEWS)"
    if ! ( cd "$wt" && run_down "$OUT/$name.rework-$round" "$name" "$model" run_worker "$(task_prompt "$id")

Your last commit was rejected at review. Fix exactly this, run the tests again and commit:
$reason" ); then
      echo "waiting: $name's rework never ran: $(limits_note "$OUT/$name.rework-$round"). Run ./review-swarm.sh $PLAN $id again once the limit resets; swarm/$name stays $where." | tee -a "$OUT/$name.review"
      return 1
    fi
  done
}

ids=("$@")
[ ${#ids[@]} -gt 0 ] || mapfile -t ids < <(plan_ids)
read -r -a racers <<< "$BEST_OF_MODELS"
left=0
for id in "${ids[@]}"; do
  plan_has "$id" || die "No task \"$id\" in $PLAN."
  task_merged "$id" && continue
  names=()
  git show-ref --verify --quiet "refs/heads/swarm/$id" && names+=("$id|$WORKER_MODEL")
  for m in "${racers[@]}"; do
    git show-ref --verify --quiet "refs/heads/swarm/$id-$m" && names+=("$id-$m|$m")
  done
  [ ${#names[@]} -gt 0 ] || continue
  won=
  for entry in "${names[@]}"; do
    IFS='|' read -r name model <<< "$entry"
    if [ -z "$won" ] && review_branch "$id" "$name" "$model"; then won=$name; fi
  done
  if [ -z "$won" ]; then left=$((left + 1)); continue; fi
  # A race is over: the other racers' worktrees go; their branches stay for the owner.
  for entry in "${names[@]}"; do
    IFS='|' read -r name _ <<< "$entry"
    [ "$name" = "$won" ] && continue
    git show-ref --verify --quiet "refs/heads/swarm/$name" || continue
    [ -d "$(worktree_for "$name")" ] && git worktree remove --force "$(worktree_for "$name")"
    echo "lost the race: swarm/$name kept (delete it with git branch -D swarm/$name)"
  done
done

waiting=$(for id in $(plan_ids); do task_merged "$id" || echo "$id"; done | paste -sd' ' -)
echo
[ -z "$waiting" ] && echo "Every task of $PLAN has merged into $BASE." || echo "Not merged yet: $waiting. ./swarm.sh $PLAN starts the ready ones."
[ "$left" -eq 0 ]
