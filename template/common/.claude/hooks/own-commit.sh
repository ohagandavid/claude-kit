#!/usr/bin/env bash
# PreToolUse hook for Bash: refuses a git commit while the worktree holds a change the agent
# may not make. own-files.sh checks each Edit and Write but can't see files a shell command
# changed (sed -i, >, a script); this catches them at the commit, before they reach a branch.
# Every changed file counts (staged, modified and untracked, not ignored), because
# "git add -A && git commit" stages them inside the same command. Each one is judged by
# own-files.sh, so the rules are the same: a claimed task's files, an agent's lane, and the
# main session free unless it claims a task. Commands that are not a git commit pass.
input=$(cat)
command -v jq >/dev/null || exit 0
cmd=$(jq -r '.tool_input.command // empty' <<< "$input")
# Is it a commit? Quotes are taken off first ("git" commi"t" is git commit to a shell). Then:
# git, by any path, maybe with options (-C <dir>, -c k=v, --no-pager, --git-dir=...), then
# commit as a word of its own; or an alias made on the command line, which could be one.
plain=${cmd//\"/}; plain=${plain//\'/}; plain=${plain//\\/} # comm\it is commit too
if ! grep -Eq '(^|[^[:alnum:]_.-])git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]]+|-[^[:space:]]+))*[[:space:]]+commit([[:space:]]|$|[;&|)])' <<< "$plain" \
  && ! grep -Eq '(^|[^[:alnum:]_.-])git[[:space:]].*alias\.' <<< "$plain"; then
  exit 0
fi

agent=$(jq -r '.agent_type // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
cwd=${cwd:-$PWD}
deny() {
  jq -nc --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

# Where the commit lands: here, or wherever the command goes first (git -C <dir>, cd <dir>).
# Each such worktree of a kit project is checked by its own rules and its own claim.
tops=()
add_top() {
  local d=$1 t
  case $d in /*) ;; *) d=$cwd/$d ;; esac
  t=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || return 0
  [ -x "$t/.claude/hooks/own-files.sh" ] || return 0
  case " ${tops[*]} " in *" $t "*) ;; *) tops+=("$t") ;; esac
}
add_top "$cwd"
while read -r d; do [ -n "$d" ] && add_top "$d"; done < <(grep -oE '(^|[[:space:];&|(])(cd|git[[:space:]]+(-[^C[:space:]][^[:space:]]*[[:space:]]+)*-C)[[:space:]]+[^[:space:];&|)]+' <<< "$plain" | awk '{print $NF}')
[ ${#tops[@]} -gt 0 ] || exit 0

reasons=() bad=()
stories=
for top in "${tops[@]}"; do
  hook=$top/.claude/hooks/own-files.sh
  old=
  while IFS= read -r -d '' entry; do
    # A rename or copy is followed by its old path, with no status letters. A copy leaves the
    # old file as it was; a rename takes it away, so the old path is judged as well (a locked
    # story must not leave under a new name).
    if [ "$old" = copy ]; then old=; continue; fi
    if [ "$old" = rename ]; then old=; st='D ' path=$entry; else st=${entry:0:2} path=${entry:3}; fi
    case $path in tests/stories/*.feature) stories=1 ;; esac
    case $st in R*) old=rename ;; C*) old=copy ;; esac
    out=$(jq -nc --arg f "$top/$path" --arg a "$agent" --arg c "$top" \
      '{hook_event_name: "PreToolUse", tool_name: "Write", cwd: $c, tool_input: {file_path: $f}} + (if $a == "" then {} else {agent_type: $a} end)' | "$hook")
    [ -n "$out" ] || continue
    [ "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<< "$out")" = deny ] || continue
    bad+=("$path")
    reasons+=("$(jq -r '.hookSpecificOutput.permissionDecisionReason' <<< "$out" | sed -e 's/ edits only / commits only /' -e 's/ Ask the main session for any other file.//' -e 's/ Tell the main session what you need changed there.//')")
  done < <(git -C "$top" status --porcelain=v1 -z --untracked-files=all)
done
top=${tops[0]}
# A story the story-writer commits waits for the owner's OK, and the commit's subject says
# so: the subject is what reopens an approved story (own-files.sh) and what the next session
# is told (status.sh). So the first message of the command must be exactly that, and the
# commit must be a new one, or an amendment of a commit that already waits: --amend onto
# other work would carry that work along under the story's name.
if [ ${#bad[@]} -eq 0 ] && [ "$agent" = story-writer ] && [ -n "$stories" ]; then
  subject=
  if [[ $cmd =~ [[:space:]]-[a-zA-Z]*m[[:space:]]*\"([^\"]*)\" ]] || [[ $cmd =~ [[:space:]]-[a-zA-Z]*m[[:space:]]*\'([^\']*)\' ]]; then subject=${BASH_REMATCH[1]}; fi
  case $subject in
    "Story: "*" (awaiting approval)") ;;
    *) deny "Not committed: a story is committed alone with the message \"Story: <name> (awaiting approval)\" as its first -m, so that it waits for the owner's OK. Yours does not say so." ;;
  esac
  case " $plain " in *" --amend "*)
    case $(git -C "$top" log -1 --format=%s 2>/dev/null) in
      "Story: "*" (awaiting approval)") ;;
      *) deny "Not committed: --amend would fold the story into the last commit, which is not a story awaiting approval. Commit the story as a new commit." ;;
    esac ;;
  esac
fi
[ ${#bad[@]} -gt 0 ] || exit 0

# one reason per distinct message (a lane refusal reads the same for every file but its name)
msg=$(printf '%s\n' "${reasons[@]}" | awk '!seen[$0]++' | head -n 5 | paste -sd' ')
files=$(printf '%s\n' "${bad[@]}" | paste -sd, | sed 's/,/, /g')
jq -nc --arg r "Not committed: the worktree has changes you may not commit ($files). $msg Undo your change to those files (git restore <file>, or rm a new one), or ask the main session for them." \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
