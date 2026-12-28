#!/usr/bin/env bash
# Compares what the kit gives a new project for Context7 (the rule, the skill and the server's
# entry in .mcp.json) with what Context7's own setup writes for a project now. Prints a line for
# each thing that differs, or one line that says nothing does. It changes nothing of the kit's.
# Exit code: 0 = the same, 1 = something differs, 2 = the setup could not be run.
#
# The setup is a program from npm (npx ctx7@latest), run in a scratch folder. It gets a scratch
# home, and none of this shell's variables but what the network needs, so it neither finds nor
# changes the owner's own settings, and no key in the environment reaches it.
set -u
KIT=$(cd "$(dirname "$0")/../../.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/context7-setup.XXXXXX"); trap 'rm -rf "$W"' EXIT
mkdir "$W/home" "$W/project"
net=()
for v in HTTPS_PROXY HTTP_PROXY NO_PROXY https_proxy http_proxy no_proxy NODE_EXTRA_CA_CERTS SSL_CERT_FILE; do
  if [ -n "${!v:-}" ]; then net+=("$v=${!v}"); fi
done
if ! (cd "$W/project" && env -i HOME="$W/home" PATH="$PATH" ${net[@]+"${net[@]}"} \
      timeout 120 npx --yes ctx7@latest setup --claude --mcp --oauth --yes --project) > "$W/log" 2>&1 </dev/null \
   || [ ! -s "$W/project/.mcp.json" ]; then
  echo "Context7's setup could not be run, so nothing was compared: $(tail -n 3 "$W/log" | tr '\n' ' ' | head -c 300)"
  exit 2
fi
changed=0
differs() { echo "$1"; changed=1; }
RULE=.claude/rules/context7.md SKILL=.claude/skills/context7-mcp/SKILL.md
for f in "$RULE" "$SKILL"; do
  if [ ! -f "$W/project/$f" ]; then differs "$f: Context7's setup no longer writes it."
  elif ! cmp -s "$W/project/$f" "$KIT/template/common/$f"; then
    differs "$f: Context7's setup writes other words now ($(diff "$KIT/template/common/$f" "$W/project/$f" | grep -c '^[<>]') lines differ)."
  fi
done
entry() { jq -cS '.mcpServers.context7' "$1"; }
if [ "$(entry "$W/project/.mcp.json")" != "$(entry "$KIT/template/js/.mcp.json")" ]; then
  differs ".mcp.json: Context7's setup writes $(entry "$W/project/.mcp.json" | head -c 300) now."
fi
while IFS= read -r f; do
  case $f in .mcp.json|"$RULE"|"$SKILL") ;; *) differs "$f: Context7's setup writes this too now." ;; esac
done < <(cd "$W/project" && find . -type f | sed 's#^\./##' | sort)
if [ "$changed" -eq 0 ]; then echo "Context7: the rule, the skill and the server's address are what its setup writes now."; fi
exit "$changed"
