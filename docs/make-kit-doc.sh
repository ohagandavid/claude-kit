#!/usr/bin/env bash
# Builds docs/Claude-Starter-Kit-design.odt from docs/design.md with the js type's generator.
set -eu
KIT=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/docs"
sed "s/__PROJECT__/Claude Starter Kit/g" "$KIT/template/js/docs/make-design-doc.js" > "$W/docs/make-design-doc.js"
cp "$KIT/docs/design.md" "$W/docs/design.md"
echo "module.exports = {};" > "$W/docs/design-data.js"
mkdir -p "$W/tests/stories" "$W/tests/unit"; cp "$KIT"/tests/stories/*.feature "$W/tests/stories/"
(cd "$W" && node docs/make-design-doc.js)
cp "$W"/docs/*.odt "$KIT/docs/"
ls "$KIT"/docs/*.odt
