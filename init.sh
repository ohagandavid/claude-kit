#!/usr/bin/env bash
# Copies the starter kit into a project folder and names it.
#   ./init.sh [--type <type>] <project-folder> "<Project Name>" [slug]
#   ./init.sh --list-types
# The folder may be new or an existing repo; files already there are never overwritten
# (they are listed so you can merge by hand). slug defaults to the name in lower-case-kebab.
# In the template, __PROJECT__ becomes the name, __project__ the slug, __package__ a Java
# package made from the slug (orchestra-demo -> orchestra.demo), and __pkgpath__ (in a path
# or in text) that package's folders (orchestra/demo).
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
usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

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

# A Java package from the slug: one name per word, made a legal identifier.
JAVA_KEYWORDS=" abstract assert boolean break byte case catch char class const continue default do double else enum extends false final finally float for goto if implements import instanceof int interface long native new null package private protected public return short static strictfp super switch synchronized this throw throws transient true try void volatile while var record yield sealed permits "
java_package() {
  local seg out='' IFS=.
  for seg in $(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/./g'); do
    [ -n "$seg" ] || continue
    case $seg in [0-9]*) seg=_$seg ;; esac
    case $JAVA_KEYWORDS in *" $seg "*) seg=${seg}_ ;; esac
    out=${out:+$out.}$seg
  done
  printf '%s' "${out:-app}"
}
PACKAGE=$(java_package "$SLUG") PKGPATH=$(java_package "$SLUG" | tr . /)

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
while IFS= read -r src; do
  f=${from[$src]}
  rel=${src//__pkgpath__/$PKGPATH}
  if [ -e "$DEST/$rel" ]; then skipped+=("$rel"); continue; fi
  mkdir -p "$(dirname "$DEST/$rel")"
  cp -p "$f" "$DEST/$rel"
  # name the project in text files (the lockfile holds only the slug)
  if grep -Iq . "$DEST/$rel" 2>/dev/null; then
    sed -i.bak -e "s/__PROJECT__/$(printf '%s' "$NAME" | sed 's/[\/&]/\\&/g')/g" -e "s/__project__/$SLUG/g" -e "s/__package__/$PACKAGE/g" -e "s#__pkgpath__#$PKGPATH#g" "$DEST/$rel" && rm -f "$DEST/$rel.bak"
  fi
done < <(printf '%s\n' "${!from[@]}" | sort)

echo "Starter kit ($TYPE: $(head -n1 "$KIT/$TYPE/TYPE")) copied into $DEST as \"$NAME\" ($SLUG)."
if [ ${#skipped[@]} -gt 0 ]; then echo "Already there, left alone (merge by hand):"; printf '  %s\n' "${skipped[@]}"; fi
[ -d "$DEST/.git" ] || { git -C "$DEST" init -q -b main && echo "Started a git repo on main."; }
# What the project was made from, for /sync-from-kit later (never overwritten: a project that
# has one keeps it until a sync records the kit's new commit).
if [ ! -e "$DEST/.claude/kit.json" ] && [ -d "$DEST/.claude" ]; then
  commit=$(git -C "$KIT" rev-parse --short HEAD 2>/dev/null) || commit=unknown
  esc() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g'; }
  printf '{\n  "type": "%s",\n  "name": "%s",\n  "slug": "%s",\n  "kit_commit": "%s"\n}\n' \
    "$TYPE" "$(esc "$NAME")" "$(esc "$SLUG")" "$commit" > "$DEST/.claude/kit.json"
fi
# What the project needs from this machine, said now rather than found out later.
command -v jq >/dev/null || echo "Note: jq is not installed. The project's hooks need it: without it file ownership, the commit guard and the agents' limits are not checked (new sessions are told so). Install it with: sudo apt install jq"
command -v docker >/dev/null || echo "Note: docker is not installed. The full test run (./docker-test.sh) needs it; CLAUDE.md section 2 gives the run on the host instead."
if [ -f "$KIT/$TYPE/NEXT" ]; then
  echo; sed -e "s|__DEST__|$DEST|g" "$KIT/$TYPE/NEXT"
fi
