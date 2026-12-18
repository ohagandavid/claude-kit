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

# The command is read a character at a time into the words a shell would make of it, so
# that what is checked is what runs: quotes are taken off and their text joined to its word
# ("--out""put" is --output). Whatever could make the shell do more than run one git command
# refuses it: an operator or a bracket outside quotes (zsh, the shell on many machines, runs
# code from =(...) and from glob qualifiers such as *(e:'...':)), a $ outside single quotes
# (substitution, and words built from variables), a brace outside quotes (--{output=f,stat}
# becomes --output=f; write "HEAD@{1}" in quotes), a backtick, a backslash, a line break, an
# unclosed quote.
case $cmd in *$'\n'*|*$'\r'*|*'`'*|*\\*) deny "$one" ;; esac
words=() word= has= q=
for ((i = 0; i < ${#cmd}; i++)); do
  c=${cmd:i:1}
  if [ "$q" = "'" ]; then
    if [ "$c" = "'" ]; then q=; else word+=$c; fi
  elif [ "$q" = '"' ]; then
    case $c in '"') q= ;; '$') deny "$one" ;; *) word+=$c ;; esac
  else
    case $c in
      "'"|'"') q=$c; has=1 ;;
      ' '|$'\t') if [ -n "$has" ]; then words+=("$word"); word= has=; fi ;;
      ';'|'&'|'|'|'<'|'>'|'('|')'|'$'|'{'|'}') deny "$one" ;;
      *) word+=$c; has=1 ;;
    esac
  fi
done
[ -z "$q" ] || deny "$one"
[ -z "$has" ] || words+=("$word")

[ "${words[0]:-}" = git ] || deny "\"${words[0]:-}\" is not one of them."
sub=${words[1]:-}
case " $may " in *" $sub "*) ;; *) deny "\"git ${sub:-(nothing)}\" is not one of them." ;; esac
# --output makes diff, log and show write a file.
case $sub in diff|log|show)
  for w in "${words[@]:2}"; do case $w in --output*) deny "--output writes a file." ;; esac; done ;;
esac
exit 0
