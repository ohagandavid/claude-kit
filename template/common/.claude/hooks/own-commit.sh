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
# Is it a commit? This reads the command as text, so it knows the spellings Claude writes by
# habit and by mistake, not every one a shell allows (see the note at the end of this file).
# Quoted text with a space in it is an argument (a message, a search): it is set aside, unless
# the command hands text to another shell (sh -c, eval). Other quotes and backslashes are
# taken off ("git" commi"t" and comm\it are commit to a shell). Then: git, by any path, maybe
# with options and their values (-C <dir>, -c k=v, --no-pager, --work-tree <dir>), then commit
# as a word of its own; or git-commit; or an alias made on the command line or in the
# environment, which could be a commit.
if grep -Eq '(^|[^[:alnum:]_])(sh|bash|zsh|dash|eval|xargs)([[:space:]]|$)' <<< "$cmd"; then
  plain=$cmd
else
  plain=$(sed -E -e 's/"[^"]*[[:space:]][^"]*"/Q/g' -e "s/'[^']*[[:space:]][^']*'/Q/g" <<< "$cmd")
fi
plain=${plain//\"/}; plain=${plain//\'/}; plain=${plain//\\/}
G='(^|[^[:alnum:]_.-])git'
if ! grep -Eq "$G"'([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:]]|$|[;&|)<>])' <<< "$plain" \
  && ! grep -Eq '(/|^[[:space:]]*|[;&|(][[:space:]]*)git-commit([[:space:]]|$)' <<< "$plain" \
  && ! grep -Eq "$G"'[[:space:]].*alias\.[[:alnum:]_-]+=' <<< "$plain" \
  && ! grep -Eq 'GIT_CONFIG_(COUNT|KEY|VALUE)' <<< "$plain"; then
  exit 0
fi

agent=$(jq -r '.agent_type // empty' <<< "$input")
cwd=$(jq -r '.cwd // empty' <<< "$input")
cwd=${cwd:-$PWD}
deny() {
  jq -nc --arg r "$1" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}

# Where the commit lands: here, or wherever the command goes first. The command's cd, pushd,
# env -C, git -C and --work-tree= are followed in order, each from where the last one led, and
# every worktree of a kit project on the way is checked by its own rules and its own claim.
# (Checking one worktree too many only means its stray changes are named too.)
tops=()
add_top() {
  local t
  t=$(git -C "$1" rev-parse --show-toplevel 2>/dev/null) || return 0
  [ -f "$t/.claude/hooks/own-files.sh" ] || return 0
  case " ${tops[*]} " in *" $t "*) ;; *) tops+=("$t") ;; esac
}
add_top "$cwd"
at=$cwd
while read -r d; do
  [ -n "$d" ] || continue
  case $d in "~"*) d=$HOME${d#"~"} ;; esac
  case $d in /*) at=$d ;; *) at=$at/$d ;; esac
  add_top "$at"
done < <(grep -oE '((^|[[:space:];&|(])(cd|pushd)([[:space:]]+-[^[:space:]]*)*|[[:space:]]-C|--work-tree=?)[[:space:]]*[^-[:space:];&|)][^[:space:];&|)]*' <<< "$plain" | sed -E 's/.*(=|[[:space:]])//')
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
      '{hook_event_name: "PreToolUse", tool_name: "Write", cwd: $c, tool_input: {file_path: $f}} + (if $a == "" then {} else {agent_type: $a} end)' | bash "$hook")
    [ -n "$out" ] || continue
    [ "$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<< "$out")" = deny ] || continue
    bad+=("$path")
    reasons+=("$(jq -r '.hookSpecificOutput.permissionDecisionReason' <<< "$out" | sed -e 's/ edits only / commits only /' -e 's/ Ask the main session for any other file.//' -e 's/ Tell the main session what you need changed there.//')")
  done < <(git -C "$top" status --porcelain=v1 -z --untracked-files=all)
done
top=${tops[0]}
# A story the story-writer commits waits for the owner's OK, and the commit's subject says
# so: the subject is what reopens an approved story (own-files.sh) and what the next session
# is told (status.sh). The story-writer's command is one plain git command (agent-bash.sh saw
# to that), so it is read into its words here: the first message must be exactly the waiting
# subject, no option may take the subject from elsewhere (--squash, --fixup, -F, -C, -c), and
# the commit must be a new one, or an amendment of a commit that already waits: --amend
# (git takes --am, --ame, --amen for it) onto other work would carry that work along under
# the story's name.
if [ ${#bad[@]} -eq 0 ] && [ "$agent" = story-writer ] && [ -n "$stories" ]; then
  words=() word= has= q=
  for ((i = 0; i < ${#cmd}; i++)); do
    c=${cmd:i:1}
    if [ -n "$q" ]; then
      if [ "$c" = "$q" ]; then q=; else word+=$c; fi
    else
      case $c in
        "'"|'"') q=$c; has=1 ;;
        ' '|$'\t') if [ -n "$has" ]; then words+=("$word"); word= has=; fi ;;
        *) word+=$c; has=1 ;;
      esac
    fi
  done
  [ -z "$has" ] || words+=("$word")
  subject= found= amend= next=
  for w in "${words[@]}"; do
    if [ -n "$next" ]; then next=; [ -n "$found" ] || { subject=$w; found=1; }; continue; fi
    case $w in
      --message=*) [ -n "$found" ] || { subject=${w#--message=}; found=1; } ;;
      --message|-m) next=1 ;;
      --am|--ame|--amen|--amend) amend=1 ;;
      --squash*|--fixup*|--file*|--reuse-message*|--reedit-message*|--template*|-F|-C|-c|-t)
        deny "Not committed: a story's commit takes its message from -m only ($w takes it from elsewhere)." ;;
      --*) ;;
      -*m) next=1 ;; # -am, -qm: the letters run together, m last
    esac
  done
  case $subject in
    "Story: "*" (awaiting approval)") ;;
    *) deny "Not committed: a story is committed alone with the message \"Story: <name> (awaiting approval)\" as its first -m, so that it waits for the owner's OK. Yours does not say so." ;;
  esac
  if [ -n "$amend" ]; then
    case $(git -C "$top" log -1 --format=%s 2>/dev/null) in
      "Story: "*" (awaiting approval)") ;;
      *) deny "Not committed: --amend would fold the story into the last commit, which is not a story awaiting approval. Commit the story as a new commit." ;;
    esac
  fi
fi
[ ${#bad[@]} -gt 0 ] || exit 0

# one reason per distinct message (a lane refusal reads the same for every file but its name)
msg=$(printf '%s\n' "${reasons[@]}" | awk '!seen[$0]++' | head -n 5 | paste -sd' ')
files=$(printf '%s\n' "${bad[@]}" | paste -sd, | sed 's/,/, /g')
jq -nc --arg r "Not committed: the worktree has changes you may not commit ($files). $msg Undo your change to those files (git restore <file>, or rm a new one), or ask the main session for them." \
  '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'

# What this guard is, and is not. It reads a command's text before the shell does, so it
# catches the commit as Claude writes it and the slips around it. An agent with a whole shell
# can still commit in ways no reading of text will see (a variable that holds "commit", a
# script, git's plumbing), or change this file. That is why it is one of three checks and not
# the gate: review-swarm.sh compares every branch's files with its task before any merge, and
# the reviewer reads every diff.
