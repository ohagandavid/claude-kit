#!/usr/bin/env bash
# A model for every job: each agent in .claude/agents/ names its model (a full id such as
# claude-sonnet-5-5, so it means the same model next year) and, for some jobs, an effort level;
# the table in .claude/orchestra.md lists the same jobs, models and efforts for the session that
# hands them out. This holds the two to each other, so a job cannot be moved in one place and
# not the other. Every test run calls it before the tests start (run-tests.sh, docker-test.sh).
#   .claude/check-agents.sh          check this project; exit 0 and one line when they agree
#   .claude/check-agents.sh <dir>    check the project in <dir>
# A row may name a job the project type does not have (the screen-describer, where a type has no
# screen pictures) when its last column says "(where the project type has one)".
set -eu
top=${1:-$(cd "$(dirname "$0")/.." && pwd)}
agents=$top/.claude/agents table=$top/.claude/orchestra.md
fail=()
bad() { fail+=("$1"); }
[ -d "$agents" ] || { echo "check-agents: no $agents" >&2; exit 1; }
[ -f "$table" ] || { echo "check-agents: no $table" >&2; exit 1; }

# The front matter's `key: value`, between the first two `---` lines.
front() { awk -v k="$2" 'NR == 1 && $0 != "---" { exit } NR > 1 && /^---$/ { exit } NR > 1 { i = index($0, ":"); if (i && substr($0, 1, i - 1) == k) { v = substr($0, i + 1); sub(/^[ \t]+/, "", v); sub(/[ \t\r]+$/, "", v); print v; exit } }' "$1"; }
# The table's rows: agent|model|effort|optional, from lines like | `planner` | `claude-opus-5-5` | low | ... |
rows=$(awk -F'|' '
  /^\| *Agent *\| *Model *\| *Effort *\|/ { on = 1; next }
  on && /^\| *-/ { next }
  on && !/^\|/ { on = 0 }
  on { a = $2; m = $3; e = $4; gsub(/[` \t]/, "", a); gsub(/[` \t]/, "", m); gsub(/[` \t]/, "", e)
       print a "|" m "|" e "|" ($0 ~ /\(where the project type has one\)/ ? 1 : 0) }' "$table")
[ -n "$rows" ] || bad "$table has no table with the columns Agent | Model | Effort: add one, a row per agent."
full='^claude-[a-z]+-[0-9]+(-[0-9]+)*$'

n=0
for f in "$agents"/*.md; do
  [ -e "$f" ] || continue
  n=$((n + 1))
  name=$(front "$f" name); name=${name:-$(basename "$f" .md)}
  model=$(front "$f" model) effort=$(front "$f" effort)
  rel=.claude/agents/$(basename "$f")
  if ! [[ $model =~ $full ]]; then
    bad "$name: $rel gives the model as \"${model:-nothing}\"; name a full model id (such as claude-sonnet-5-5), the same in $rel and the table in .claude/orchestra.md."
  fi
  row=$(awk -F'|' -v a="$name" '$1 == a' <<< "$rows" | head -n1)
  if [ -z "$row" ]; then
    bad "$name: $rel has no row in the table in .claude/orchestra.md; add one with its model ($model) and effort (${effort:-none})."
    continue
  fi
  IFS='|' read -r _ tmodel teffort _ <<< "$row"
  [ "$tmodel" = "$model" ] || bad "$name: the model is $model in $rel but $tmodel in .claude/orchestra.md; change the two together."
  [ "$teffort" = "$effort" ] || bad "$name: the effort is ${effort:-none} in $rel but ${teffort:-none} in .claude/orchestra.md; change the two together."
done
while IFS='|' read -r a m _ optional; do
  [ -n "$a" ] || continue
  [ -f "$agents/$a.md" ] || grep -lqs "^name: *$a *\$" "$agents"/*.md || [ "$optional" = 1 ] ||
    bad "$a: .claude/orchestra.md has a row for it but there is no .claude/agents/$a.md; add the agent or remove the row."
  [[ $m =~ $full ]] || bad "$a: .claude/orchestra.md gives the model as \"$m\"; name a full model id (such as claude-sonnet-5-5)."
done <<< "$rows"

if [ ${#fail[@]} -gt 0 ]; then
  echo "Agents and the orchestra's table disagree (.claude/check-agents.sh):" >&2
  printf '  %s\n' "${fail[@]}" >&2
  exit 1
fi
echo "Agents: $n checked against .claude/orchestra.md, each with its model and effort."
