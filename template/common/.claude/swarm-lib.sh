# Shared by swarm.sh and review-swarm.sh (sourced, not run). Needs bash 4.3+, git, jq and
# Claude Code (claude). HERE is the top of the worktree the script was started in.

die() { echo "$*" >&2; exit 2; }
command -v jq >/dev/null || die "jq is needed (apt install jq)."

# The model an agent's file names (its front matter's model:), or the fallback when the file
# or the line is missing.
agent_model() {
  local m
  m=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && /^---$/ { exit } /^model:/ { sub(/^model:[ \t]*/, ""); sub(/[ \t\r]+$/, ""); print; exit }' "$HERE/.claude/agents/$1.md" 2>/dev/null)
  printf '%s' "${m:-$2}"
}

# Settings: the environment wins over .claude/orchestra.env, which wins over these defaults.
swarm_settings() {
  local line key
  if [ -f "$HERE/.claude/orchestra.env" ]; then
    while IFS= read -r line; do
      case $line in ''|'#'*) continue ;; esac
      key=${line%%=*}
      [ -n "${!key+x}" ] || eval "$line"
    done < "$HERE/.claude/orchestra.env"
  fi
  : "${TEST_CMD:=./run-tests.sh}" "${QUICK_TEST_CMD:=$TEST_CMD}" "${WORKER_BASH:=}"
  # The models follow the agents' files (and so the orchestra's table, which check-agents.sh
  # holds to them): a worker is an implementer, the reviewer the reviewer, and a race puts the
  # implementer's model against the planner's.
  : "${WORKER_MODEL:=$(agent_model implementer sonnet)}" "${REVIEW_MODEL:=$(agent_model reviewer opus)}"
  : "${BEST_OF_MODELS:=$(agent_model implementer sonnet) $(agent_model planner opus)}"
  : "${MAX_PARALLEL:=3}" "${MAX_TURNS:=15}" "${MAX_REVIEWS:=2}" "${CLAUDE:=claude}" "${GH:=gh}"
  OUT=$HERE/tests/out/swarm
}
swarm_settings

swarm_load_plan() {
  PLAN=$1
  [ -f "$PLAN" ] || die "No plan at $PLAN (the planner writes docs/plans/<task>.json)."
  jq -e '.tasks | type == "array" and length > 0' "$PLAN" >/dev/null 2>&1 || die "$PLAN has no tasks."
  jq -e '[.tasks[].id] | length == (unique | length)' "$PLAN" >/dev/null || die "$PLAN has two tasks with one id."
  SPEC=$(jq -r '.spec // empty' "$PLAN")
}
plan_ids() { jq -r '.tasks[].id' "$PLAN"; }
plan_has() { jq -e --arg id "$1" 'any(.tasks[]; .id == $id)' "$PLAN" >/dev/null; }
plan_task() { jq -r --arg id "$1" ".tasks[] | select(.id == \$id) | $2" "$PLAN"; }
contract_files() { jq -r '.contract // [] | .[]' "$PLAN"; }

# A task has merged when its merge commit is on the current branch.
task_merged() { git log --format=%s HEAD | grep -qxF "Swarm merge: $1"; }

# Holds the worker in a worktree to its task: the ownership hook reads the claim.
claim_task() { (cd "$1" && .claude/own-task.sh "$PLAN" "$2" >/dev/null); }

# Worktrees sit beside this one: ../<this folder>-swarm-<name>.
worktree_for() { echo "$(dirname "$HERE")/$(basename "$HERE")-swarm-$1"; }

# Does a path belong to the task? An owned path ending in / owns everything under it.
owns_path() {
  local id=$1 path=$2 o
  while IFS= read -r o; do
    [ -n "$o" ] || continue
    if [ "$path" = "$o" ] || { [ "${o%/}" != "$o" ] && [ "${path#"$o"}" != "$path" ]; }; then return 0; fi
  done < <(plan_task "$id" '.owns // [] | .[]')
  return 1
}

# Files Claude Code refuses to let a headless worker write, as sensitive (checked on Claude
# Code 2.1.352). A task that owns any of them is done in the main session (swarm.sh
# --session), never by a headless worker, which could only fail at them. A path ending in /
# stands for everything under it.
SESSION_ONLY=(.claude/ .mcp.json)
# session_only <task-id>: the task's owned paths that only the session can write, one a line.
session_only() {
  local o s
  while IFS= read -r o; do
    [ -n "$o" ] || continue
    for s in "${SESSION_ONLY[@]}"; do
      if [ "$o" = "$s" ] || [ "$o" = "${s%/}" ] || { [ "${s%/}" != "$s" ] && [ "${o#"$s"}" != "$o" ]; }; then
        echo "$o"; break
      fi
    done
  done < <(plan_task "$1" '.owns // [] | .[]')
}
# The same as one line: "a, b".
session_only_list() { session_only "$1" | paste -sd, - | sed 's/,/, /g'; }

# A worker's last report goes on its issue as it is, so its brief caps it.
REPORT_CHARS=600

# The worker's whole brief: the task, its files, the spec with the contract, and the rules
# (the implementer agent's own instructions, so the two never drift apart).
task_prompt() {
  local id=$1
  printf 'Your task, "%s" (id %s), from the plan %s:\n\n%s\n\n' \
    "$(plan_task "$id" '.title // .id')" "$id" "$PLAN" "$(plan_task "$id" '.prompt')"
  printf 'Files you own (change only these): %s\n' "$(plan_task "$id" '.owns // [] | join(", ")')"
  printf 'Files to read first: %s\n' "$(plan_task "$id" '.reads // [] | join(", ")')"
  printf 'Read-only contract: %s\n' "$(jq -r '.contract // [] | join(", ")' "$PLAN")"
  [ -n "$SPEC" ] && printf 'Spec: %s\n' "$SPEC"
  printf '\nTest while working with: %s (narrow it to your story where it allows), and %s before you finish.\n' "$QUICK_TEST_CMD" "$QUICK_TEST_CMD"
  printf 'Commit your work before you finish (git add <your files> && git commit -m "...").\n'
  printf 'Keep your last report (DONE or STOPPED, the commit, and the tests you ran with their result) to %s characters at most: it is shown as it is, on the task'"'"'s issue when the plan is published. Anything longer goes in the commit message.\n' "$REPORT_CHARS"
}

# worker_report <result.json> <name>: the worker's last report, for its issue. Whole when it
# fits in REPORT_CHARS characters; otherwise the whole lines that fit (or, when the first line
# alone is too long, that line cut after a word), then a line saying where all of it is. jq
# counts characters, not bytes, so a cut never splits one.
worker_report() {
  jq -r --argjson max "$REPORT_CHARS" \
    --arg rest "(cut at $REPORT_CHARS characters: all of it is in tests/out/swarm/$2.json)" '
    (.result // "") as $r
    | if ($r | length) <= $max then $r
      else (reduce ($r | split("\n"))[] as $l ({kept: [], full: false};
              if .full then .
              elif ((.kept + [$l]) | join("\n") | length) <= $max then .kept += [$l]
              else .full = true end)
            | .kept | join("\n")) as $k
        | (if $k == "" then ($r[0:$max] | sub(" +[^ ]*$"; "")) else $k end) + "\n" + $rest
      end' "$1" 2>/dev/null
}

# Runs one headless worker in the current directory and prints Claude Code's JSON result.
#   run_worker <model> <prompt>
run_worker() {
  local model=$1 prompt=$2 rules
  rules=$(awk 'f > 1; /^---$/ { f++ }' "$HERE/.claude/agents/implementer.md" 2>/dev/null)
  # git restore, git rm and rm undo a stray change, and git merge brings in the task branch
  # after a conflict: the commit guard and review-swarm.sh ask a worker for exactly these.
  local tools="Read,Glob,Grep,Edit,Write,Bash(git add:*),Bash(git commit:*),Bash(git status:*),Bash(git diff:*),Bash(git log:*),Bash(git restore:*),Bash(git rm:*),Bash(rm:*),Bash(git merge:*)"
  [ -n "$WORKER_BASH" ] && tools+=",$WORKER_BASH"
  "$CLAUDE" -p "$prompt" --model "$model" --max-turns "$MAX_TURNS" --output-format json \
    --append-system-prompt "$rules" \
    --allowedTools "$tools" \
    --disallowedTools "Bash(git push:*),Bash(git reset:*),Bash(git branch -D:*),Bash(git worktree:*),Bash(git checkout:*),Bash(git switch:*)"
}

# done: the worker committed and said DONE; stopped: it ran out of turns or said STOPPED;
# failed: no commit, or Claude Code itself failed.
worker_status() {
  local name=$1 base=$2 f=$OUT/$1.json ahead
  ahead=$(git rev-list --count "$base..swarm/$name" 2>/dev/null || echo 0)
  if ! jq -e . "$f" >/dev/null 2>&1; then echo failed; return; fi
  if [ "$(jq -r '.subtype // ""' "$f")" = error_max_turns ] || jq -r '.result // ""' "$f" | grep -q '^STOPPED'; then
    echo stopped
  elif [ "$ahead" -gt 0 ] && [ "$(jq -r '.is_error // false' "$f")" = false ]; then
    echo done
  else
    echo failed
  fi
}

# GitHub issues, only for a plan the owner published with plan-issues.sh.
issues_repo() { jq -r '.issues.repo // empty' "$PLAN"; }
issue_of() { [ -n "$(issues_repo)" ] && plan_task "$1" '.issue // empty'; }
# post_issue <task-id> <text>: comments on the task's issue; a failure is one line, never fatal.
post_issue() {
  local n repo
  n=$(issue_of "$1") || return 0
  [ -n "$n" ] || return 0
  repo=$(issues_repo)
  printf '%s\n\n<sub>Posted by the starter kit'"'"'s swarm scripts, from a local run; nothing was pushed.</sub>\n' "$2" \
    | "$GH" issue comment "$n" --repo "$repo" --body-file - >/dev/null 2>&1 \
    || echo "could not post to issue #$n of $repo (carrying on)" >&2
}
