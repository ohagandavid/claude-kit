#!/usr/bin/env bash
# PreToolUse hook for Bash: holds the agents that only read (and the story-writer, who commits
# one story) to the git commands their job needs. The "Bash(git diff:*)" form in an agent's
# tools limits nothing in Claude Code: the agent gets all of Bash, and whatever the settings
# allow. So this hook is the limit:
#   - reviewer: git diff, log, show, status;
#   - planner: git log, diff, status;
#   - story-writer: git status, log, add, commit (the commit guard still checks what it commits).
# One git command per call: no pipe, redirect, &&, ;, $(...) or backtick, and no option that
# writes a file (--output). Every other agent and the main session pass unchecked.
input=$(cat)
command -v jq >/dev/null || exit 0 # status.sh tells the session that the guards are off
agent=$(jq -r '.agent_type // empty' <<< "$input")
case $agent in
  reviewer) may="diff log show status" ;;
  planner) may="log diff status" ;;
  story-writer) may="status log add commit" ;;
  *) exit 0 ;;
esac
cmd=$(jq -r '.tool_input.command // empty' <<< "$input")
[ -n "$cmd" ] || exit 0

list=$(sed -e 's/ /, git /g' -e 's/^/git /' <<< "$may")
deny() {
  jq -nc --arg r "The $agent runs only $list: $1 For less output use git's own options: -n <count>, --stat, --name-only, -- <path>, and --grep or -G to search. Tell the main session what else you need." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $r}}'
  exit 0
}
one="one git command per call, with no pipe, redirect, &&, ;, \$(...) or backtick."

# What the shell would act on is what stands outside quotes, so the command is read a
# character at a time, as the shell would: quoted text is set aside (double quotes still run
# $(...) and backticks, so those are refused wherever they stand), and an operator outside
# quotes, a backslash or an unclosed quote refuses the command.
case $cmd in *$'\n'*|*'$('*|*'`'*|*\\*) deny "$one" ;; esac
bare= q=
for ((i = 0; i < ${#cmd}; i++)); do
  c=${cmd:i:1}
  if [ -n "$q" ]; then
    [ "$c" = "$q" ] && q=
    continue
  fi
  case $c in
    "'"|'"') q=$c; bare+=Q ;;
    ';'|'&'|'|'|'<'|'>') deny "$one" ;;
    *) bare+=$c ;;
  esac
done
[ -z "$q" ] || deny "$one"

read -r -a words <<< "$bare"
[ "${words[0]:-}" = git ] || deny "\"${cmd%% *}\" is not one of them."
sub=${words[1]:-}
case " $may " in *" $sub "*) ;; *) deny "\"git ${sub:-(nothing)}\" is not one of them." ;; esac
# --output makes diff, log and show write a file; it is refused inside quotes too.
case $sub:$cmd in diff:*--output*|log:*--output*|show:*--output*) deny "--output writes a file." ;; esac
exit 0
