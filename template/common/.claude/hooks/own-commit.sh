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
# git, maybe with options such as -C <dir> or -c k=v, then commit, as a word of its own
grep -Eq '(^|[^[:alnum:]_./-])git([[:space:]]+-[[:alpha:]]([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:]]|$|[;&|)])' <<< "$cmd" || exit 0

agent=$(jq -r '.agent_type // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
cwd=${cwd:-$PWD}
top=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null) || exit 0
hook=$top/.claude/hooks/own-files.sh
[ -x "$hook" ] || exit 0

reasons=() bad=()
skip= stories=
while IFS= read -r -d '' entry; do
  if [ -n "$skip" ]; then skip=; continue; fi
  st=${entry:0:2} path=${entry:3}
  case $path in tests/stories/*.feature) stories=1 ;; esac
  case $st in R*|C*) skip=1 ;; esac # a rename or copy is followed by its old path
  out=$(jq -nc --arg f "$top/$path" --arg a "$agent" --arg c "$cwd" \
    '{hook_event_name: "PreToolUse", tool_name: "Write", cwd: $c, tool_input: {file_path: $f}} + (if $a == "" then {} else {agent_type: $a} end)' | "$hook")
  [ -n "$out" ] || continue
  [ "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<< "$out")" = deny ] || continue
  bad+=("$path")
  reasons+=("$(jq -r '.hookSpecificOutput.permissionDecisionReason' <<< "$out" | sed -e 's/ edits only / commits only /' -e 's/ Ask the main session for any other file.//' -e 's/ Tell the main session what you need changed there.//')")
done < <(git -C "$top" status --porcelain=v1 -z --untracked-files=all)
# A story the story-writer commits waits for the owner's OK, and its message says so: that
# message is what reopens an approved story (own-files.sh) and what the next session is told.
if [ ${#bad[@]} -eq 0 ] && [ "$agent" = story-writer ] && [ -n "$stories" ]; then
  case $cmd in
    *"Story: "*"(awaiting approval)"*) ;;
    *) jq -nc --arg r "Not committed: a story is committed alone with the message \"Story: <name> (awaiting approval)\", so that it waits for the owner's OK. Yours does not say so." \
         '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
       exit 0 ;;
  esac
fi
[ ${#bad[@]} -gt 0 ] || exit 0

# one reason per distinct message (a lane refusal reads the same for every file but its name)
msg=$(printf '%s\n' "${reasons[@]}" | awk '!seen[$0]++' | head -n 5 | paste -sd' ')
files=$(printf '%s\n' "${bad[@]}" | paste -sd, | sed 's/,/, /g')
jq -nc --arg r "Not committed: the worktree has changes you may not commit ($files). $msg Undo your change to those files (git restore <file>, or rm a new one), or ask the main session for them." \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
