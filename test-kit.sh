#!/usr/bin/env bash
# Tests the kit itself: plays tests/stories/*.feature against init.sh and the swarm scripts,
# in temporary folders, with a stand-in for Claude Code (no model is called, nothing costs).
#   ./test-kit.sh             the kit's scenarios (a minute or two: one real Gradle run, for the
#                             Java type's traces; the first one downloads Gradle and the libraries)
#   ./test-kit.sh --no-gradle the same without that Gradle run (a few seconds)
#   ./test-kit.sh --full      also make a project of each type and run its full Docker test run
# Exit code 0 = all passed.
set -u
KIT=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d "${TMPDIR:-/tmp}/kit-test.XXXXXX")
trap 'rm -rf "$TMP"' EXIT
export GIT_AUTHOR_NAME=kit-test GIT_AUTHOR_EMAIL=kit@test.local GIT_COMMITTER_NAME=kit-test GIT_COMMITTER_EMAIL=kit@test.local
PASS=0 FAIL=0 SCENARIO=
scenario() { SCENARIO=$1; }
ok() { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); echo "FAIL [$SCENARIO] $*"; }
check() { local what=$1; shift; if "$@" >/dev/null 2>&1; then ok; else bad "$what"; fi; }
has() { grep -qF -- "$2" "$1"; }
init() { "$KIT/init.sh" "$@" </dev/null; }
FULL= GRADLE=1
for a in "$@"; do case $a in --full) FULL=1 ;; --no-gradle) GRADLE= ;; esac; done

# ---------- Picking the type ----------
scenario "The owner names the project type"
out=$(init --type js "$TMP/shop" "Corner Shop" 2>&1); rc=$?
check "init exits 0 ($out)" test $rc -eq 0
check "index.html copied" test -f "$TMP/shop/index.html"
check "js/main.js copied" test -f "$TMP/shop/js/main.js"
check "name put in" has "$TMP/shop/CLAUDE.md" "# Corner Shop: working rules"
check "slug put in" has "$TMP/shop/CLAUDE.md" "corner-shop-baselines"
check "CLAUDE.md names the type" has "$TMP/shop/CLAUDE.md" "Project type: JavaScript/HTML"
check "TYPE and NEXT stay in the kit" test ! -e "$TMP/shop/TYPE" -a ! -e "$TMP/shop/NEXT"
check "says which type" grep -q 'Starter kit (js: JavaScript/HTML' <<< "$out"
check "next steps printed" grep -q 'docker-test.sh' <<< "$out"
check "git repo started" test -d "$TMP/shop/.git"
check "swarm.sh executable" test -x "$TMP/shop/swarm.sh"
check "review-swarm.sh executable" test -x "$TMP/shop/review-swarm.sh"
check "no __PROJECT__ left" bash -c "! grep -rIl '__PROJECT__\|__project__' '$TMP/shop' --exclude-dir=.git"

scenario "The kit lists the types it knows"
out=$("$KIT/init.sh" --list-types); rc=$?
check "exits 0" test $rc -eq 0
check "js line" grep -qx 'js  JavaScript/HTML in the browser, no build step' <<< "$out"
check "one line per type" test "$(wc -l <<< "$out")" -eq "$(ls "$KIT"/template/*/TYPE | wc -l)"
check "common is not a type" bash -c "! grep -q '^common' <<< '$out'"

scenario "Without --type the kit asks, and defaults to js"
if command -v script >/dev/null; then
  out=$(printf '\n' | script -qec "'$KIT/init.sh' '$TMP/asked' 'Asked App'" /dev/null 2>&1)
  check "asks with the default" grep -q 'Project type? \[js\]' <<< "$out"
  check "lists the types when asking" grep -q 'js  JavaScript/HTML' <<< "$out"
  check "Enter makes js" has "$TMP/asked/CLAUDE.md" "Project type: JavaScript/HTML"
else
  echo "skip: no 'script' command to fake a terminal"
fi
out=$(init "$TMP/quiet" "Quiet App" 2>&1)
check "no terminal: no question" bash -c "! grep -q 'Project type?' <<< '$out'"
check "no terminal: js" has "$TMP/quiet/CLAUDE.md" "Project type: JavaScript/HTML"

scenario "An unknown type is refused before anything is copied"
out=$(init --type cobol "$TMP/cobol" "Corner Shop" 2>&1); rc=$?
check "exits non-zero" test $rc -ne 0
check "says unknown" grep -q 'Unknown project type: cobol' <<< "$out"
check "lists types" grep -q 'js  JavaScript/HTML' <<< "$out"
check "folder not created" test ! -e "$TMP/cobol"
out=$(init --type common "$TMP/common" "X" 2>&1); rc=$?
check "common refused" test $rc -ne 0 -a ! -e "$TMP/common"

# ---------- The orchestra ----------
scenario "The new project comes with its orchestra of subagents"
A=$TMP/shop/.claude/agents
field() { awk -v k="$2" 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } index($0, k ": ") == 1 { sub(/^[^:]*: /, ""); print }' "$1"; }
for row in planner:opus story-writer:sonnet implementer:sonnet designer:sonnet test-runner:haiku reviewer:opus doc-writer:haiku; do
  a=${row%%:*} m=${row#*:}
  check "$a exists" test -f "$A/$a.md"
  check "$a name" test "$(field "$A/$a.md" name)" = "$a"
  check "$a model $m" test "$(field "$A/$a.md" model)" = "$m"
  check "$a description" test -n "$(field "$A/$a.md" description)"
  check "$a tools" test -n "$(field "$A/$a.md" tools)"
  check "$a has instructions" test "$(awk 'f > 1; /^---$/ { f++ }' "$A/$a.md" | wc -l)" -gt 5
done
check "exactly seven agents" test "$(ls "$A" | wc -l)" -eq 7
check "implementer isolation: worktree" test "$(field "$A/implementer.md" isolation)" = worktree
check "reviewer cannot write" bash -c "! grep -qE '\b(Write|Edit)\b' <<< '$(field "$A/reviewer.md" tools)'"
check "reviewer has no free Bash" bash -c "! grep -qE 'Bash(,|$)' <<< '$(field "$A/reviewer.md" tools)'"
check "planner writes only docs/plans" grep -q 'nothing outside docs/plans/' "$A/planner.md"
check "planner has no free Bash" bash -c "! grep -qE 'Bash(,|$)' <<< '$(field "$A/planner.md" tools)'"
check "agents named after the project" has "$A/implementer.md" "Corner Shop"

scenario "The planner writes the contract before anyone codes"
P=$A/planner.md
for w in 'docs/plans/<task>.md' 'docs/plans/<task>.json' '**Contract**' 'exactly one task' '"after"' '"reads"' 'read-only'; do
  check "planner: $w" has "$P" "$w"
done

scenario "Each worker sees only what its task needs"
check "implementer: only owned files" has "$A/implementer.md" "Change only the files your task owns"
check "orchestra: scoped context" has "$TMP/shop/.claude/orchestra.md" "not
  the whole repo"

# ---------- Swarming (with a stand-in for Claude Code) ----------
mkdir -p "$TMP/bin" "$TMP/fake"
cat > "$TMP/bin/claude" <<'EOF'
#!/usr/bin/env bash
# Stand-in for `claude -p`: logs its arguments, and acts on behaviour files in $FAKE.
prompt= model= schema=
args=("$@")
while [ $# -gt 0 ]; do
  case $1 in -p) prompt=$2; shift ;; --model) model=$2; shift ;; --json-schema) schema=1; shift ;;
    --max-turns|--output-format|--append-system-prompt|--allowedTools|--disallowedTools) shift ;; esac
  shift
done
id=$(sed -nE 's/.*\(id ([^)]+)\).*/\1/p; s/.*task "([^"]+)" of the plan.*/\1/p' <<< "$prompt" | head -n1)
printf '%s\n' "$(date +%s.%N) $model ${schema:+review} ${id:-?} $PWD $(printf '%s ' "${args[@]}" | tr '\n' ' ')" >> "$FAKE/log"
reply() { jq -nc --arg r "$1" --argjson s "${2:-null}" '{type:"result",subtype:"success",is_error:false,result:$r,structured_output:$s,num_turns:3,total_cost_usd:0.0125}'; }
if [ -n "$schema" ]; then
  cat > /dev/null
  b=$(cat "$FAKE/review-$id" 2>/dev/null || echo approve)
  if [ "$b" = reject-once ] && [ ! -e "$FAKE/rejected-$id" ]; then
    touch "$FAKE/rejected-$id"; reply x '{"approved":false,"reason":"out.txt:1 - say hello properly"}'
  elif [ "$b" = reject ]; then reply x '{"approved":false,"reason":"out.txt:1 - never good enough"}'
  else reply x '{"approved":true,"reason":"Does what the task says."}'; fi
  exit 0
fi
own=$(sed -nE 's/^Files you own \(change only these\): ([^,]*).*/\1/p' <<< "$prompt")
b=$(cat "$FAKE/work-$id" 2>/dev/null || echo ok)
[ -n "${FAKE_SLEEP:-}" ] && sleep "$FAKE_SLEEP"
if grep -q 'rejected at review' <<< "$prompt"; then
  case $b in stray) git rm -q stray.txt ;; badtest|*) echo "hello from $id, fixed ($model)" > "$own" ;; esac
  git add -A . && git commit -qm "fix $id" && reply DONE
  exit 0
fi
case $b in
  nothing) reply "STOPPED: could not" ;;
  turns) jq -nc '{type:"result",subtype:"error_max_turns",is_error:true,total_cost_usd:0.02}' ;;
  *)
    echo "hello from $id ($model)" > "$own"
    [ "$b" = stray ] && echo stray > stray.txt
    [ "$b" = badtest ] && echo FAIL >> "$own"
    [ "$b" = "badtest-$model" ] && echo FAIL >> "$own"
    git add -A . && git commit -qm "task $id" && reply "DONE
committed" ;;
esac
EOF
chmod +x "$TMP/bin/claude"
export FAKE=$TMP/fake PATH=$TMP/bin:$PATH
# The stand-in project's "full tests": no owned file may say FAIL.
export TEST_CMD='! grep -rqs FAIL --include=*.txt .' QUICK_TEST_CMD=true

newproj() { # a fresh project (of type $PTYPE, js by default) on task branch "feature" with the given plan
  local d=$TMP/$1; rm -rf "$d" "$d"-swarm-* "$FAKE"; mkdir -p "$FAKE"
  init --type "${PTYPE:-js}" "$d" "Swarm Test" >/dev/null 2>&1
  mkdir -p "$d/docs/plans"; cat > "$d/docs/plans/feature.json"
  echo "# Spec" > "$d/docs/plans/feature.md"
  git -C "$d" add -A && git -C "$d" commit -qm start && git -C "$d" switch -qc feature
  echo "$d"
}
plan3='{"spec":"docs/plans/feature.md","contract":["docs/plans/feature.md"],"tasks":[
 {"id":"a","title":"A","owns":["a.txt"],"reads":[],"after":[],"prompt":"Write a.txt"},
 {"id":"b","title":"B","owns":["b.txt"],"reads":["a.txt"],"after":[],"prompt":"Write b.txt"},
 {"id":"c","title":"C","owns":["c.txt"],"reads":[],"after":["a"],"prompt":"Write c.txt"}]}'

scenario "The swarm script runs the plan's tasks side by side"
D=$(newproj sw <<< "$plan3")
out=$(cd "$D" && FAKE_SLEEP=1 ./swarm.sh docs/plans/feature.json 2>&1); rc=$?
check "exits 0 ($out)" test $rc -eq 0
check "a has a worktree" test -d "$D-swarm-a"
check "b has a worktree" test -d "$D-swarm-b"
check "c waits for a" grep -q 'waiting: c (after a)' <<< "$out"
check "c not started" bash -c "! git -C '$D' show-ref -q refs/heads/swarm/c"
check "branches from the task branch" test "$(git -C "$D" merge-base feature swarm/a)" = "$(git -C "$D" rev-parse feature)"
check "worker committed" test "$(git -C "$D" rev-list --count feature..swarm/a)" -eq 1
check "two workers, both sonnet" test "$(grep -c ' sonnet  ' "$FAKE/log")" -eq 2
check "workers ran at once" awk 'NR == 1 || $1 < lo { lo = $1 } $1 > hi { hi = $1 } END { exit !(hi - lo < 1) }' "$FAKE/log"
check "15 turns" grep -q -- '--max-turns 15' "$FAKE/log"
check "headless JSON" grep -q -- '--output-format json' "$FAKE/log"
check "may commit" grep -qF 'Bash(git commit:*)' "$FAKE/log"
check "may run the tests" grep -q 'docker-test.sh' "$FAKE/log"
check "may not push" bash -c "! grep -oE -- '--allowedTools [^ ]*' '$FAKE/log' | grep -q push && grep -qF -- '--disallowedTools Bash(git push:*)' '$FAKE/log'"
check "the prompt carries the contract" grep -qF 'Read-only contract: docs/plans/feature.md' "$FAKE/log"
check "the prompt carries the reads" grep -qF 'Files to read first: a.txt' "$FAKE/log"
check "result json kept" jq -e '.total_cost_usd' "$D/tests/out/swarm/a.json"
check "summary line a" grep -qE '^done +a +\(\$0\.0125\)' <<< "$out"
check "summary line b" grep -qE '^done +b ' <<< "$out"
check "total cost" grep -q 'total cost: \$0.0250' <<< "$out"
out=$(cd "$D" && MAX_PARALLEL=1 FAKE_SLEEP=0 ./swarm.sh docs/plans/feature.json a 2>&1)
check "a task with a branch is not started twice" grep -q 'already has branch swarm/a' <<< "$out"

scenario "The swarm script refuses an unclean start"
echo x >> "$D/CLAUDE.md"
out=$(cd "$D" && ./swarm.sh docs/plans/feature.json 2>&1); rc=$?
check "dirty base refused" test $rc -ne 0
git -C "$D" checkout -q -- CLAUDE.md
out=$(cd "$D" && ./swarm.sh docs/plans/nope.json 2>&1); rc=$?
check "missing plan refused" grep -q 'No plan at' <<< "$out"

scenario "The review script gates every merge"
echo reject-once > "$FAKE/review-b"
out=$(cd "$D" && ./review-swarm.sh docs/plans/feature.json 2>&1); rc=$?
check "exits 0 ($out)" test $rc -eq 0
check "a merged with its own commit" git -C "$D" log --format=%s feature --grep='^Swarm merge: a$'
check "b merged after one rework" git -C "$D" log --format=%s feature --grep='^Swarm merge: b$'
check "b was rejected once" grep -q 'rejected (1): b' <<< "$out"
check "rework on sonnet" grep -q 'rework: b on sonnet' <<< "$out"
check "reviewer on opus" test "$(grep -c ' opus review ' "$FAKE/log")" -eq 3
check "merged branches removed" bash -c "! git -C '$D' show-ref -q refs/heads/swarm/a && ! git -C '$D' show-ref -q refs/heads/swarm/b"
check "merged worktrees removed" test ! -d "$D-swarm-a" -a ! -d "$D-swarm-b"
check "merges are real merges" test "$(git -C "$D" rev-list --merges --count main..feature)" -eq 2
check "says c is still to do" grep -q 'Not merged yet: c' <<< "$out"
out=$(cd "$D" && ./swarm.sh docs/plans/feature.json 2>&1)
check "c starts once a merged" grep -qE '^done +c ' <<< "$out"
out=$(cd "$D" && ./review-swarm.sh docs/plans/feature.json 2>&1)
check "all merged" grep -q 'Every task of docs/plans/feature.json has merged' <<< "$out"

scenario "A branch that strays is rejected before any model is asked"
D=$(newproj stray <<< "$plan3")
echo stray > "$FAKE/work-a"
(cd "$D" && ./swarm.sh docs/plans/feature.json a >/dev/null 2>&1)
n0=$(grep -c ' review ' "$FAKE/log")
out=$(cd "$D" && ./review-swarm.sh docs/plans/feature.json a 2>&1)
check "named the stray file" grep -q 'does not own: stray.txt' <<< "$out"
check "first round asked no model" grep -q 'Round 1: Changed files the task does not own' "$D/tests/out/swarm/a.review"
check "merged after the fix" git -C "$D" log --format=%s --grep='^Swarm merge: a$'
check "reviewer asked once (after the fix)" test "$(grep -c ' review ' "$FAKE/log")" -eq $((n0 + 1))
D=$(newproj contract <<< '{"spec":"docs/plans/feature.md","contract":["docs/plans/feature.md"],"tasks":[{"id":"a","owns":["docs/plans/"],"prompt":"x"}]}')
(cd "$D" && git switch -qc swarm/a && echo changed >> docs/plans/feature.md && git commit -qam "touch contract" && git switch -q feature)
out=$(cd "$D" && MAX_REVIEWS=0 ./review-swarm.sh docs/plans/feature.json 2>&1)
check "contract is read-only even when owned" grep -q 'contract is read-only' "$D/tests/out/swarm/a.review"

scenario "A merge that breaks the tests is undone"
D=$(newproj broken <<< "$plan3")
echo badtest > "$FAKE/work-a"
(cd "$D" && ./swarm.sh docs/plans/feature.json a >/dev/null 2>&1)
before=$(git -C "$D" rev-parse feature)
out=$(cd "$D" && MAX_REVIEWS=0 ./review-swarm.sh docs/plans/feature.json a 2>&1); rc=$?
check "exits non-zero when a branch is left" test $rc -ne 0
check "task branch unchanged" test "$(git -C "$D" rev-parse feature)" = "$before"
check "no merge in progress" test ! -e "$D/.git/MERGE_HEAD"
check "work tree clean" test -z "$(git -C "$D" status --porcelain --untracked-files=no)"
check "branch kept" git -C "$D" show-ref -q refs/heads/swarm/a
check "reason says the tests failed" grep -q 'full tests failed' "$D/tests/out/swarm/a.review"

scenario "Rejections go back to the worker, a limited number of times"
D=$(newproj capped <<< "$plan3")
echo reject > "$FAKE/review-a"
(cd "$D" && ./swarm.sh docs/plans/feature.json a >/dev/null 2>&1)
out=$(cd "$D" && ./review-swarm.sh docs/plans/feature.json a 2>&1); rc=$?
check "two reworks" test "$(grep -c '^rework: a' <<< "$out")" -eq 2
check "three reviews" test "$(grep -c ' review a ' "$FAKE/log")" -eq 3
check "left for the owner" grep -q 'left for the owner: swarm/a' <<< "$out"
check "reasons kept" test "$(grep -c '^Round' "$D/tests/out/swarm/a.review")" -eq 3
check "exits non-zero" test $rc -ne 0
check "worktree kept for the owner" test -d "$D-swarm-a"
check "implementer's 3-try cap" grep -q 'At most 3 tries' "$A/implementer.md"
for f in swarm.sh review-swarm.sh .claude/swarm-lib.sh; do
  check "$f never resets/force-deletes/pushes" bash -c "! grep -nE 'git (-C [^ ]+ )?(reset|push|branch -D|branch -q -D)' '$TMP/shop/$f' | grep -vE 'echo|disallowedTools|^[0-9]+:#'"
done
D=$(newproj stopped <<< "$plan3")
echo nothing > "$FAKE/work-a"; echo turns > "$FAKE/work-b"
out=$(cd "$D" && ./swarm.sh docs/plans/feature.json 2>&1)
check "a worker that gives up shows as stopped" grep -qE '^stopped +a ' <<< "$out"
check "a worker out of turns shows as stopped" grep -qE '^stopped +b ' <<< "$out"

scenario "A stubborn task can be raced"
D=$(newproj race <<< "$plan3")
echo badtest-sonnet > "$FAKE/work-a"
out=$(cd "$D" && ./swarm.sh --best-of 2 docs/plans/feature.json a 2>&1)
check "two racers" test -d "$D-swarm-a-sonnet" -a -d "$D-swarm-a-opus"
check "one on sonnet, one on opus" grep -q 'start: a-sonnet on sonnet' <<< "$out"
check "opus racer" grep -q 'start: a-opus on opus' <<< "$out"
out=$(cd "$D" && MAX_REVIEWS=0 ./review-swarm.sh docs/plans/feature.json 2>&1)
check "the passing racer merged" git -C "$D" log --format=%b --grep='^Swarm merge: a$' feature
check "it was the opus one" bash -c "git -C '$D' log -1 --format=%b --grep='^Swarm merge: a$' feature | grep -q 'swarm/a-opus'"
check "loser's worktree removed" test ! -d "$D-swarm-a-sonnet"
check "loser's branch kept" git -C "$D" show-ref -q refs/heads/swarm/a-sonnet

# ---------- Wiring ----------
scenario "CLAUDE.md tells the main session how to conduct"
C=$TMP/shop/CLAUDE.md O=$TMP/shop/.claude/orchestra.md
check "imports the conductor's guide" grep -qx '@.claude/orchestra.md' "$C"
check "conductor" has "$O" "The main session (the one the owner talks to) is the conductor"
for a in story-writer planner implementer designer test-runner reviewer doc-writer; do check "names $a" has "$O" "\`$a\`"; done
check "step per agent" has "$C" "Who does each step"
check "subagents or swarm" has "$O" "**In the session**"
check "swarm" has "$O" "**Swarmed**"
check "waits for OK" has "$O" "wait for their OK"
check "never pushes" has "$O" "never push without the owner's say-so"
check "workflow still says wait" has "$C" "wait for their OK"

scenario "The settings let the orchestra work without needless prompts"
S=$TMP/shop/.claude/settings.json
check "valid JSON" jq -e . "$S"
for r in 'Bash(./docker-test.sh:*)' 'Bash(./swarm.sh:*)' 'Bash(./review-swarm.sh:*)' 'Bash(node:*)' 'Bash(git commit:*)' 'Bash(git worktree:*)'; do
  check "allows $r" jq -e --arg r "$r" '.permissions.allow | index($r)' "$S"
done
for r in 'Bash(git push:*)' 'Bash(git reset --hard:*)' 'Bash(git branch -D:*)'; do
  check "asks $r" jq -e --arg r "$r" '.permissions.ask | index($r)' "$S"
done
for r in 'Bash(git push --force:*)' 'Bash(git stash)' 'Bash(git stash pop:*)'; do
  check "denies $r" jq -e --arg r "$r" '.permissions.deny | index($r)' "$S"
done

scenario "An existing repo keeps its own Claude setup"
R=$TMP/existing; mkdir -p "$R/.claude/agents"; git -C "$R" init -q -b main
echo "my rules" > "$R/CLAUDE.md"; echo "my reviewer" > "$R/.claude/agents/reviewer.md"
out=$(init --type js "$R" "Existing" 2>&1)
check "CLAUDE.md kept" test "$(cat "$R/CLAUDE.md")" = "my rules"
check "reviewer kept" test "$(cat "$R/.claude/agents/reviewer.md")" = "my reviewer"
check "listed" grep -q '^  CLAUDE.md$' <<< "$out"
check "reviewer listed" grep -q '^  .claude/agents/reviewer.md$' <<< "$out"
check "others added" test -f "$R/.claude/agents/planner.md" -a -f "$R/.claude/agents/designer.md"

# ---------- The Java type (tests/stories/java-orchestra.feature) ----------
scenario "Java is one of the project types"
out=$("$KIT/init.sh" --list-types)
check "java line" grep -qx 'java  Java 21 web app, Gradle, Playwright and Cucumber-JVM' <<< "$out"
check "js line still there" grep -qx 'js  JavaScript/HTML in the browser, no build step' <<< "$out"

scenario "Make a Java project"
J=$TMP/orchestra-demo
out=$(init --type java "$J" "Orchestra Demo" 2>&1); rc=$?
check "init exits 0 ($out)" test $rc -eq 0
check "says which type" grep -q 'Starter kit (java: Java 21 web app' <<< "$out"
for f in build.gradle.kts settings.gradle.kts gradlew gradlew.bat gradle/wrapper/gradle-wrapper.jar gradle/wrapper/gradle-wrapper.properties; do
  check "has $f" test -f "$J/$f"
done
check "gradlew executable" test -x "$J/gradlew"
check "wrapper jar is a real jar" bash -c "unzip -l '$J/gradle/wrapper/gradle-wrapper.jar' | grep -q GradleWrapperMain"
check "wrapper on Gradle 9" grep -q 'gradle-9\.[0-9.]*-bin\.zip' "$J/gradle/wrapper/gradle-wrapper.properties"
check "root project named orchestra-demo" grep -qx 'rootProject.name = "orchestra-demo"' "$J/settings.gradle.kts"
check "Java 21 toolchain" grep -q 'JavaLanguageVersion.of(21)' "$J/build.gradle.kts"
check "App.java at the package's path" test -f "$J/src/main/java/orchestra/demo/App.java"
check "App.java in package orchestra.demo" grep -qx 'package orchestra.demo;' "$J/src/main/java/orchestra/demo/App.java"
check "App uses the JDK's HTTP server" grep -q 'com.sun.net.httpserver.HttpServer' "$J/src/main/java/orchestra/demo/App.java"
check "main class set" grep -q 'mainClass = "orchestra.demo.App"' "$J/build.gradle.kts"
check "counter page" grep -q 'id="count"' "$J/src/main/resources/public/index.html"
check "counter story" test -f "$J/tests/stories/counter.feature"
check "CounterPage page object" grep -qx 'package orchestra.demo.pages;' "$J/src/test/java/orchestra/demo/pages/CounterPage.java"
check "steps drive the CounterPage" grep -q 'new CounterPage(' "$J/src/test/java/orchestra/demo/steps/CounterSteps.java"
check "stories read from tests/stories" grep -q '@SelectDirectories("tests/stories")' "$J/src/test/java/orchestra/demo/RunStoriesTest.java"
check "BasePlaywrightTest is a TestWatcher" grep -q 'implements TestWatcher' "$J/src/test/java/orchestra/demo/support/BasePlaywrightTest.java"
check "a JUnit test uses it" grep -q 'extends BasePlaywrightTest' "$J/src/test/java/orchestra/demo/HomePageTest.java"
check "no package.json" test ! -e "$J/package.json"
check "no js/ folder" test ! -e "$J/js"
check "no Node test harness" test ! -e "$J/run-tests.sh" -a ! -e "$J/cucumber.js" -a ! -e "$J/.devcontainer"
check "CLAUDE.md says Java" has "$J/CLAUDE.md" "Project type: Java"
check "CLAUDE.md names the package" has "$J/CLAUDE.md" "src/test/java/orchestra/demo/pages/"
check "no placeholder left" bash -c "! grep -rIl '__PROJECT__\|__project__\|__package__\|__pkgpath__' '$J' --exclude-dir=.git"
check "no placeholder in a path" bash -c "! find '$J' -name '*__*' | grep -q ."
check "docker image follows the Playwright version" grep -q 'playwright/java:v$PW-noble' "$J/docker-test.sh"
check "docker-test.sh executable" test -x "$J/docker-test.sh"
check "Playwright MCP server" jq -e '.mcpServers.playwright.args | index("@playwright/mcp@latest")' "$J/.mcp.json"
init --type java "$TMP/pkg1" "3D Shop" >/dev/null 2>&1
check "a digit-first word becomes a legal package" test -f "$TMP/pkg1/src/main/java/_3d/shop/App.java"
init --type java "$TMP/pkg2" "New Class" >/dev/null 2>&1
check "a Java keyword becomes a legal package" grep -qx 'package new_.class_;' "$TMP/pkg2/src/main/java/new_/class_/App.java"

scenario "The project comes with the same seven agents as the JS type"
JS=$TMP/orchestra-demo-js; init --type js "$JS" "Orchestra Demo" >/dev/null 2>&1
JA=$J/.claude/agents
check "same agent files" test "$(ls "$JA")" = "$(ls "$JS/.claude/agents")"
for a in $(ls "$JS/.claude/agents"); do
  check "${a%.md}: same name" test "$(field "$JA/$a" name)" = "$(field "$JS/.claude/agents/$a" name)"
  check "${a%.md}: same model" test "$(field "$JA/$a" model)" = "$(field "$JS/.claude/agents/$a" model)"
done
for a in planner story-writer implementer test-runner reviewer doc-writer; do
  check "$a: the shared file, unchanged" cmp "$JA/$a.md" "$JS/.claude/agents/$a.md"
done
check "designer owns the page objects" has "$JA/designer.md" "The page objects are yours alone"
check "designer knows the pages folder" has "$JA/designer.md" "src/test/java/orchestra/demo/pages/"
check "designer: role and label locators" has "$JA/designer.md" "getByRole"
check "designer starts in a worktree" test "$(field "$JA/designer.md" isolation)" = worktree
C=$J/CLAUDE.md
check "only the designer changes page objects" has "$C" "**Only the \`designer\` changes page objects.**"
check "implementer never touches pages/" has "$C" "never
  \`pages/\`"
check "test-runner runs Gradle, reports trace paths" has "$C" "\`test-runner\` (Haiku): runs \`./gradlew test\`"
check "test-runner: only failures and traces" has "$C" "reports only
  the failed tests"
check "agents speak Gradle" has "$C" "./gradlew test --tests"
check "agents speak Playwright for Java" has "$C" "Playwright for Java"
for w in getByRole getByLabel getByTestId Thread.sleep XPath -DtestUser 'TestUser.name()'; do check "Java rule: $w" has "$C" "$w"; done
check "says who does each step" has "$C" "Who does each step"
check "imports the conductor's guide" grep -qx '@.claude/orchestra.md' "$C"
check "conductor's guide shared with js" cmp "$J/.claude/orchestra.md" "$JS/.claude/orchestra.md"
check "test user read from -DtestUser" grep -q 'getProperty("testUser"' "$J/src/test/java/orchestra/demo/support/TestUser.java"
code() { grep -rhi -- "$1" "$J/src" | grep -vE '^[[:space:]]*(\*|//)'; } # code lines, not comments
check "no Thread.sleep in the tests" test -z "$(code Thread.sleep)"
check "no XPath in the tests" test -z "$(code xpath)"
S=$J/.claude/settings.json
check "valid JSON" jq -e . "$S"
for r in 'Bash(./gradlew:*)' 'Bash(./docker-test.sh:*)' 'Bash(./swarm.sh:*)' 'Bash(./review-swarm.sh:*)' 'Bash(git add:*)' 'Bash(git commit:*)' 'Bash(git worktree:*)' 'Bash(git merge:*)'; do
  check "allows $r" jq -e --arg r "$r" '.permissions.allow | index($r)' "$S"
done
check "denies git push" jq -e '.permissions.deny | index("Bash(git push:*)")' "$S"
check "allows no push" bash -c "! jq -r '.permissions.allow[]' '$S' | grep -q push"
check "allows no npm or node" bash -c "! jq -r '.permissions.allow[]' '$S' | grep -qE 'npm|Bash\(node:'"

scenario "Java swarms with the same scripts as the JS type"
for f in swarm.sh review-swarm.sh .claude/swarm-lib.sh; do check "$f identical to js" cmp "$J/$f" "$JS/$f"; done
check "swarm.sh executable" test -x "$J/swarm.sh"
E=$J/.claude/orchestra.env
check "full run is Gradle" grep -qx 'TEST_CMD="./gradlew clean test --console=plain"' "$E"
check "quick run is Gradle" grep -qx 'QUICK_TEST_CMD="./gradlew test --console=plain"' "$E"
check "workers may run Gradle tests and Playwright only" grep -qx 'WORKER_BASH="Bash(./gradlew test:\*),Bash(./gradlew clean test:\*),Bash(./gradlew playwright:\*)"' "$E"
check "review checklist in CLAUDE.md" has "$C" "## 6. Review checklist"
for w in 'Thread.sleep' 'XPath' 'an empty test' 'fixed test user'; do check "checklist: $w" bash -c "sed -n '/## 6. Review checklist/,/## 7/p' '$C' | grep -qF '$w'"; done
check "env and checklist are all that differ in .claude/ besides the designer and settings" bash -c "diff -rq '$J/.claude' '$JS/.claude' | grep -vE 'orchestra.env|designer.md|settings.json' | grep -q . && exit 1 || exit 0"

scenario "Swarm a request across parallel workers (Java)"
D=$(PTYPE=java newproj jsw <<< "$plan3")
check "a Java project" has "$D/CLAUDE.md" "Project type: Java"
out=$(cd "$D" && FAKE_SLEEP=1 env -u QUICK_TEST_CMD ./swarm.sh docs/plans/feature.json 2>&1); rc=$?
check "exits 0 ($out)" test $rc -eq 0
check "a worktree per ready task" test -d "$D-swarm-a" -a -d "$D-swarm-b"
check "on swarm/<task-id>" git -C "$D" show-ref -q refs/heads/swarm/a
check "c waits for a" grep -q 'waiting: c (after a)' <<< "$out"
check "sonnet workers" test "$(grep -c ' sonnet  ' "$FAKE/log")" -eq 2
check "at once" awk 'NR == 1 || $1 < lo { lo = $1 } $1 > hi { hi = $1 } END { exit !(hi - lo < 1) }' "$FAKE/log"
check "15 turns" grep -q -- '--max-turns 15' "$FAKE/log"
check "may run Gradle tests" grep -qF 'Bash(./gradlew test:*)' "$FAKE/log"
check "may run Playwright" grep -qF 'Bash(./gradlew playwright:*)' "$FAKE/log"
check "may commit" grep -qF 'Bash(git commit:*)' "$FAKE/log"
check "no Node or Docker commands" bash -c "! grep -oE -- '--allowedTools [^ ]*' '$FAKE/log' | grep -qE 'docker-test|node|run-tests'"
check "may not push" grep -qF -- '--disallowedTools Bash(git push:*)' "$FAKE/log"
check "told to test with Gradle" grep -qF 'Test while working with: ./gradlew test --console=plain' "$FAKE/log"
check "told to commit" grep -qF 'Commit your work before you finish' "$FAKE/log"
check "results and cost logged" jq -e '.total_cost_usd' "$D/tests/out/swarm/a.json"
check "swarm logs ignored by git" test -z "$(git -C "$D" status --porcelain)"
D=$(PTYPE=java newproj jrace <<< "$plan3")
echo badtest-sonnet > "$FAKE/work-a"
out=$(cd "$D" && ./swarm.sh --best-of 2 docs/plans/feature.json a 2>&1)
check "raced on sonnet" grep -q 'start: a-sonnet on sonnet' <<< "$out"
check "and opus" grep -q 'start: a-opus on opus' <<< "$out"
out=$(cd "$D" && MAX_REVIEWS=0 ./review-swarm.sh docs/plans/feature.json 2>&1)
check "the one that passes wins" bash -c "git -C '$D' log -1 --format=%b --grep='^Swarm merge: a$' feature | grep -q 'swarm/a-opus'"

scenario "Review and merge the swarm (Java)"
D=$(PTYPE=java newproj jrev <<< "$plan3")
echo stray > "$FAKE/work-a"; echo reject > "$FAKE/review-b"
(cd "$D" && ./swarm.sh docs/plans/feature.json >/dev/null 2>&1)
out=$(cd "$D" && ./review-swarm.sh docs/plans/feature.json 2>&1); rc=$?
check "stray branch rejected without a model" grep -q 'Round 1: Changed files the task does not own' "$D/tests/out/swarm/a.review"
check "stray branch merged after the fix" git -C "$D" log --format=%s feature --grep='^Swarm merge: a$'
check "reviewer on opus" grep -q ' opus review ' "$FAKE/log"
check "reviewer reads the Java checklist" bash -c "awk '/ opus review /{print \$5}' '$FAKE/log' | tail -n1 | xargs -I{} grep -q 'Review checklist' {}/CLAUDE.md"
check "two review rounds, then left" test "$(grep -c '^rework: b' <<< "$out")" -eq 2
check "left for the owner" grep -q 'left for the owner: swarm/b' <<< "$out"
check "its worktree kept" test -d "$D-swarm-b"
check "exits non-zero" test $rc -ne 0
check "merges one at a time" test "$(git -C "$D" rev-list --merges --count main..feature)" -eq 1
check "never git reset --hard" bash -c "! grep -q 'reset --hard' '$FAKE/log' && ! grep -nE 'git (-C [^ ]+ )?reset' '$D/review-swarm.sh' '$D/.claude/swarm-lib.sh' | grep -vE 'disallowedTools|#'"
D=$(PTYPE=java newproj jbroken <<< "$plan3")
echo badtest > "$FAKE/work-a"
(cd "$D" && ./swarm.sh docs/plans/feature.json a >/dev/null 2>&1)
before=$(git -C "$D" rev-parse feature)
out=$(cd "$D" && MAX_REVIEWS=0 ./review-swarm.sh docs/plans/feature.json a 2>&1)
check "committed only after the full run passes" test "$(git -C "$D" rev-parse feature)" = "$before"
check "merge undone without a reset" test ! -e "$D/.git/MERGE_HEAD" -a -z "$(git -C "$D" status --porcelain --untracked-files=no)"
check "the full run is the project's Gradle run by default" bash -c "cd '$D' && env -u TEST_CMD bash -c 'HERE=\$PWD; . .claude/swarm-lib.sh; [ \"\$TEST_CMD\" = \"./gradlew clean test --console=plain\" ]'"

scenario "The JavaScript/HTML project is unchanged"
# The js output must match the last merge of a feature that changed it on purpose, except for
# the template files this branch changes (none on main).
REF=$(git -C "$KIT" log --format=%H -1 -E --grep='^Merge (orchestra-js|own-files)' 2>/dev/null)
mine=$(git -C "$KIT" diff --name-only "$REF"...HEAD -- template/common template/js 2>/dev/null | sed -E 's#^template/(common|js)/##' | sort -u)
if [ -n "$REF" ]; then
  mkdir -p "$TMP/ref-kit" && git -C "$KIT" archive "$REF" | tar -x -C "$TMP/ref-kit"
  "$TMP/ref-kit/init.sh" --type js "$TMP/plain-ref" "Plain Test" </dev/null >/dev/null 2>&1
  init --type js "$TMP/plain-now" "Plain Test" >/dev/null 2>&1
  for f in $mine; do rm -f "$TMP/plain-ref/$f" "$TMP/plain-now/$f"; done
  find "$TMP/plain-ref" "$TMP/plain-now" -mindepth 1 -type d -empty -not -path "*/.git/*" -delete
  check "same files, same bytes as the JS orchestra merge makes" diff -r --exclude=.git "$TMP/plain-ref" "$TMP/plain-now"
  # git keeps only the executable bit; the other mode bits follow whoever's umask wrote the files
  xbits() { (cd "$1" && find . -path ./.git -prune -o -type f -perm -u+x -print | sort); }
  check "same executable files" test "$(xbits "$TMP/plain-ref")" = "$(xbits "$TMP/plain-now")"
else
  echo "skip: no 'Merge orchestra-js' commit to compare the js output with"
fi

scenario "A failing browser test leaves a trace"
if [ -z "$GRADLE" ]; then
  echo "skip: --no-gradle (traces need a real Gradle run)"
elif ! java -version 2>&1 | grep -qE 'version "(2[1-9]|[3-9][0-9])'; then
  echo "skip: no Java 21 or later on this machine to run Gradle"
else
  T=$TMP/traced; init --type java "$T" "Traced App" >/dev/null 2>&1
  cat > "$T/tests/stories/broken.feature" <<'EOF'
Feature: Broken on purpose
  Scenario: A count that never comes
    Given the test user opens the app
    When they click Count 1 time
    Then the page says "Counted 99 times."
EOF
  mkdir -p "$T/build/traces"; echo stale > "$T/build/traces/one-click-is-counted-in-the-singular.zip"
  (cd "$T" && env -u TEST_CMD -u QUICK_TEST_CMD ./gradlew test --console=plain > "$TMP/traced.log" 2>&1); rc=$?
  check "the run fails" test $rc -ne 0
  check "the failing scenario is named" grep -q 'A count that never comes FAILED' "$TMP/traced.log"
  check "the passing ones ran" test "$(grep -ho '<testcase ' "$T"/build/test-results/test/*.xml | wc -l)" -eq 8
  check "its trace is saved" unzip -l "$T/build/traces/a-count-that-never-comes.zip"
  check "the run says where" grep -qx 'trace: build/traces/a-count-that-never-comes.zip' "$TMP/traced.log"
  check "passing scenarios leave no trace" test "$(ls "$T/build/traces")" = a-count-that-never-comes.zip
  if [ $rc -eq 0 ] || [ ! -f "$T/build/traces/a-count-that-never-comes.zip" ]; then tail -n 30 "$TMP/traced.log"; fi
fi

if [ -n "$FULL" ]; then
  for t in $("$KIT/init.sh" --list-types | cut -d' ' -f1); do
    scenario "A fresh $t project passes its full test run"
    d=$TMP/full-$t
    init --type "$t" "$d" "Full $t" >/dev/null
    (cd "$d" && git add -A && git commit -qm start) >/dev/null
    if (cd "$d" && BASELINES=$TMP/baselines-$t env -u TEST_CMD -u QUICK_TEST_CMD ./docker-test.sh > "$TMP/full-$t.log" 2>&1); then ok; tail -n 8 "$TMP/full-$t.log"
    else bad "./docker-test.sh failed:"; tail -n 30 "$TMP/full-$t.log"; fi
  done
fi

echo "Kit tests: $PASS passed, $FAIL failed."
[ "$FAIL" -eq 0 ]
