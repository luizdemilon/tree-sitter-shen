#!/usr/bin/env sh
# Regenerate the language bindings and registry build files:
#   bindings/{c,go,node,python,rust,swift}/  and
#   Cargo.toml go.mod Package.swift pyproject.toml setup.py CMakeLists.txt
#   binding.gyp Makefile
#
# These are generated artifacts (a pure function of grammar.js + tree-sitter.json)
# and are NOT committed - they're gitignored to keep the tree clean. Run this only
# when you actually need them, e.g. to publish to crates.io / PyPI / npm, then
# publish from the working tree.
#
#   sh scripts/scaffold-bindings.sh        (npm run scaffold-bindings)
#   nix run .#scaffold-bindings            (reproducible: pinned tree-sitter CLI)
set -eu

cd "$(dirname "$0")/.."

if [ -n "${TS:-}" ]; then :
elif command -v tree-sitter >/dev/null 2>&1; then TS="tree-sitter"
elif [ -x node_modules/.bin/tree-sitter ]; then TS="node_modules/.bin/tree-sitter"
else TS="npx --no-install tree-sitter"; fi

# `tree-sitter init --update` regenerates the scaffold, but it also rewrites
# grammar.js (migrates it to ESM, which breaks our CommonJS module). Preserve the
# files we hand-maintain and restore them afterwards (restoring an unchanged file
# is a harmless no-op).
keep="grammar.js package.json tree-sitter.json .gitignore"
backup="$(mktemp -d)"
for f in $keep; do
  [ -f "$f" ] && cp -p "$f" "$backup/$(printf '%s' "$f" | tr / _)"
done

echo "regenerating bindings from tree-sitter.json ..."
# shellcheck disable=SC2086
$TS init --update

for f in $keep; do
  b="$backup/$(printf '%s' "$f" | tr / _)"
  [ -f "$b" ] && cp -p "$b" "$f"
done
rm -rf "$backup"

echo "done - bindings/ and the registry build files are regenerated (and gitignored)."
