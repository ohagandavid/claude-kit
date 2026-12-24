#!/usr/bin/env bash
# Publishes a plan's tasks as GitHub issues: one per task (label "orchestra") and one tracking
# issue for the request with a checklist of them. Run again after the plan changes: bodies are
# updated and new tasks get issues; nothing is closed or deleted.
#   ./plan-issues.sh docs/plans/<task>.json
# It posts to GitHub, so the main session asks the owner first. It records the issue numbers in
# the plan (commit it afterwards); from then on swarm.sh and review-swarm.sh comment on them.
# Needs a GitHub remote and gh signed in (GH=gh); without them it says why and changes nothing.
set -eu
HERE=$(git rev-parse --show-toplevel)
cd "$HERE"
# shellcheck source=/dev/null
. "$HERE/.claude/swarm-lib.sh"
case ${1:-} in ''|-h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;; esac
swarm_load_plan "$1"

command -v "$GH" >/dev/null || die "Not published: GitHub's gh command is not installed. The plan stays local."
"$GH" auth status >/dev/null 2>&1 || die "Not published: gh is not signed in (gh auth login). The plan stays local."
repo=$(issues_repo)
[ -n "$repo" ] || repo=$("$GH" repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null) || repo=
[ -n "$repo" ] || die "Not published: this project has no GitHub remote gh can see. The plan stays local."

task=$(basename "$PLAN" .json)
story=tests/stories/$task.feature
feature=$(sed -nE 's/^Feature: *//p' "$story" 2>/dev/null | head -n1)
: "${feature:=$(jq -r '.title // empty' "$PLAN")}"
: "${feature:=$task}"
"$GH" label create orchestra --repo "$repo" --color 5319e7 --description "A task of a planned request" --force >/dev/null 2>&1 || true
url() { echo "https://github.com/$repo/issues/$1"; }
link() { echo "https://github.com/$repo/blob/main/$1"; }

# create_or_edit <number or empty> <title> <body>: prints the issue number. The title and the
# body are posted with the folders of this machine taken out (for_github): the plan is checked
# for them, but a title can come from the story's Feature line.
create_or_edit() {
  local n=$1 out title body
  title=$(for_github <<< "$2") && body=$(for_github <<< "$3") || die "Could not rewrite the issue \"$2\" for GitHub, so it was not posted."
  if [ -n "$n" ]; then
    printf '%s\n' "$body" | "$GH" issue edit "$n" --repo "$repo" --title "$title" --body-file - >/dev/null || die "Could not update issue #$n."
    echo "$n"
  else
    out=$(printf '%s\n' "$body" | "$GH" issue create --repo "$repo" --title "$title" --body-file - --label orchestra) || die "Could not create the issue \"$2\"."
    basename "$(tail -n1 <<< "$out")"
  fi
}

# codes <task-id> <list>: the list's paths in backticks, comma-separated
codes() { jq -r --arg id "$1" --arg k "$2" --arg t '`' '.tasks[] | select(.id == $id) | .[$k] // [] | map($t + . + $t) | join(", ")' "$PLAN"; }
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
jq --arg r "$repo" '.issues.repo = $r' "$PLAN" > "$tmp" && cp "$tmp" "$PLAN"
for id in $(plan_ids); do
  title=$(plan_task "$id" '.title // .id')
  after=$(plan_task "$id" '.after // [] | join(", ")')
  owns=$(codes "$id" owns) reads=$(codes "$id" reads)
  body=$(cat <<EOF
$(plan_task "$id" '.prompt')

**Owns** (only these may change): $owns
**Reads**: ${reads:-nothing else}
**After**: ${after:-nothing; it can start at once}
**Spec and contract**: $(if [ -n "$SPEC" ]; then echo "[\`$SPEC\`]($(link "$SPEC")) (on main once pushed)"; else echo "none"; fi)

<sub>Task \`$id\` of \`$PLAN\`, published by the starter kit. Work happens locally in worktree branch \`swarm/$id\`; this issue closes when its merge reaches main.</sub>
EOF
)
  was=$(plan_task "$id" '.issue // empty')
  n=$(create_or_edit "$was" "$title" "$body")
  jq --arg id "$id" --argjson n "$n" '(.tasks[] | select(.id == $id) | .issue) = $n' "$PLAN" > "$tmp" && cp "$tmp" "$PLAN"
  printf '#%-5s %-8s %s  %s\n' "$n" "$([ -n "$was" ] && echo updated || echo new)" "$id" "$(url "$n")"
done

checklist=$(jq -r '.tasks[] | "- [ ] #\(.issue) \(.title // .id)"' "$PLAN")
body=$(cat <<EOF
The request: **$feature**

Planned as $(jq '.tasks | length' "$PLAN") task(s) in \`$PLAN\`$( [ -f "$story" ] && echo ", from the story [\`$story\`]($(link "$story"))").

$checklist

<sub>Tracking issue published by the starter kit. The planner stays the source of the plan; run ./plan-issues.sh again after it changes.</sub>
EOF
)
was=$(jq -r '.issues.tracking // empty' "$PLAN")
n=$(create_or_edit "$was" "$feature" "$body")
jq --argjson n "$n" '.issues.tracking = $n' "$PLAN" > "$tmp" && cp "$tmp" "$PLAN"
printf '#%-5s %-8s %s  %s\n' "$n" "$([ -n "$was" ] && echo updated || echo new)" "(tracking)" "$(url "$n")"
echo "The plan now records the issue numbers: commit $PLAN."
