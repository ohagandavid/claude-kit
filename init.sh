#!/usr/bin/env bash
# Copies the starter kit into a project folder and names it.
#   ./init.sh [--type <type>] <project-folder> "<Project Name>" [slug]
#   ./init.sh --list-types
# The folder may be new or an existing repo; files already there are never overwritten
# (they are listed so you can merge by hand). slug defaults to the name in lower-case-kebab.
# Without --type the kit asks in a terminal, and makes a js project when nobody can answer.
set -eu
KIT=$(cd "$(dirname "$0")" && pwd)/template
DEFAULT_TYPE=js

# A type is a folder of template/ with a TYPE file holding its one-line description.
# template/common/ holds what every type shares (agents, skills, swarm scripts).
list_types() {
  local d
  for d in "$KIT"/*/; do
    d=${d%/}
    if [ -f "$d/TYPE" ]; then printf '%s  %s\n' "$(basename "$d")" "$(head -n1 "$d/TYPE")"; fi
  done
}
usage() { sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

TYPE=
args=()
while [ $# -gt 0 ]; do
  case $1 in
    --list-types) list_types; exit 0 ;;
    --type) [ $# -ge 2 ] || usage; TYPE=$2; shift 2 ;;
    --type=*) TYPE=${1#--type=}; shift ;;
    -h|--help) usage ;;
    --) shift; args+=("$@"); break ;;
    -*) echo "Unknown option: $1" >&2; usage ;;
    *) args+=("$1"); shift ;;
  esac
done
[ ${#args[@]} -ge 2 ] || usage
DEST=${args[0]} NAME=${args[1]}
SLUG=${args[2]:-$(printf '%s' "$NAME" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g')}

if [ -z "$TYPE" ]; then
  if [ -t 0 ]; then
    echo "Project types:"; list_types | sed 's/^/  /'
    read -r -p "Project type? [$DEFAULT_TYPE] " TYPE || true
  fi
  TYPE=${TYPE:-$DEFAULT_TYPE}
fi
case $TYPE in common|*/*|.*|'') ok= ;; *) ok=1 ;; esac
if [ -z "$ok" ] || [ ! -f "$KIT/$TYPE/TYPE" ]; then
  echo "Unknown project type: $TYPE" >&2
  echo "Types the kit knows:" >&2; list_types | sed 's/^/  /' >&2
  exit 2
fi

mkdir -p "$DEST"
DEST=$(cd "$DEST" && pwd)

# The type's own files win over common ones of the same path.
declare -A from=()
for layer in common "$TYPE"; do
  [ -d "$KIT/$layer" ] || continue
  while IFS= read -r -d '' f; do
    rel=${f#"$KIT/$layer"/}
    case $rel in TYPE|NEXT) continue ;; esac
    from[$rel]=$f
  done < <(find "$KIT/$layer" -type f -print0)
done

skipped=()
while IFS= read -r rel; do
  f=${from[$rel]}
  if [ -e "$DEST/$rel" ]; then skipped+=("$rel"); continue; fi
  mkdir -p "$(dirname "$DEST/$rel")"
  cp -p "$f" "$DEST/$rel"
  # name the project in text files (the lockfile holds only the slug)
  if grep -Iq . "$DEST/$rel" 2>/dev/null; then
    sed -i.bak -e "s/__PROJECT__/$(printf '%s' "$NAME" | sed 's/[\/&]/\\&/g')/g" -e "s/__project__/$SLUG/g" "$DEST/$rel" && rm -f "$DEST/$rel.bak"
  fi
done < <(printf '%s\n' "${!from[@]}" | sort)

echo "Starter kit ($TYPE: $(head -n1 "$KIT/$TYPE/TYPE")) copied into $DEST as \"$NAME\" ($SLUG)."
if [ ${#skipped[@]} -gt 0 ]; then echo "Already there, left alone (merge by hand):"; printf '  %s\n' "${skipped[@]}"; fi
[ -d "$DEST/.git" ] || { git -C "$DEST" init -q -b main && echo "Started a git repo on main."; }
if [ -f "$KIT/$TYPE/NEXT" ]; then
  echo; sed -e "s|__DEST__|$DEST|g" "$KIT/$TYPE/NEXT"
fi
