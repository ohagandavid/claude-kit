#!/usr/bin/env bash
# Copies the starter kit into a project folder and names it.
#   ./init.sh <project-folder> "<Project Name>" [slug]
# The folder may be new or an existing repo; files already there are never overwritten
# (they are listed so you can merge by hand). slug defaults to the name in lower-case-kebab.
set -eu
[ $# -ge 2 ] || { sed -n '2,5p' "$0"; exit 2; }
KIT=$(cd "$(dirname "$0")" && pwd)/template
DEST=$1 NAME=$2
SLUG=${3:-$(printf '%s' "$NAME" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g')}
mkdir -p "$DEST"
DEST=$(cd "$DEST" && pwd)
skipped=()
while IFS= read -r -d '' f; do
  rel=${f#"$KIT"/}
  if [ -e "$DEST/$rel" ]; then skipped+=("$rel"); continue; fi
  mkdir -p "$(dirname "$DEST/$rel")"
  cp -p "$f" "$DEST/$rel"
  # name the project in text files (the lockfile holds only the slug)
  if grep -Iq . "$DEST/$rel" 2>/dev/null; then
    sed -i.bak -e "s/__PROJECT__/$(printf '%s' "$NAME" | sed 's/[\/&]/\\&/g')/g" -e "s/__project__/$SLUG/g" "$DEST/$rel" && rm -f "$DEST/$rel.bak"
  fi
done < <(find "$KIT" -type f -print0)
echo "Starter kit copied into $DEST as \"$NAME\" ($SLUG)."
if [ ${#skipped[@]} -gt 0 ]; then echo "Already there, left alone (merge by hand):"; printf '  %s\n' "${skipped[@]}"; fi
[ -d "$DEST/.git" ] || { git -C "$DEST" init -q -b main && echo "Started a git repo on main."; }
cat <<EOF

Next:
  cd "$DEST"
  ./docker-test.sh            # or: npm ci && ./run-tests.sh (see CLAUDE.md section 2)
  git add -A && git commit -m "Start from the Claude starter kit"
Then replace the placeholder app (index.html, js/main.js, style.css, tests/stories/counter.feature,
tests/stories/steps/counter.js, docs/design.md) with the real one, story first.
EOF
