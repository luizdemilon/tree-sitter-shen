#!/usr/bin/env sh
# Parse every file in the official Shen sources, expecting zero ERROR/MISSING
# nodes. One file is a known exception (see test/CORPUS-VALIDATION.md):
#   Strings/regex.shen  - known limitation (literal '|' used as data)
#
#   sh scripts/regress.sh      (or: npm run regress)
# Env: SHEN_SOURCES=<dir> to reuse a checkout; TS=<cmd> to pick a tree-sitter CLI.
set -eu

cd "$(dirname "$0")/.."        # -> grammar/
ROOT="$(cd .. && pwd)"         # -> repo root (where the flake lives)

# Resolve the corpus, preferring the pinned flake artifact so a run is
# reproducible against flake.lock rather than whatever master happens to be:
#   1. an explicit $SHEN_SOURCES (used by the in-flake regression check),
#   2. the pinned `.#shen-corpus` flake output (when nix is available),
#   3. a plain clone of master (last resort, NOT pinned).
if [ -n "${SHEN_SOURCES:-}" ]; then
  SRC="$SHEN_SOURCES"
elif command -v nix >/dev/null 2>&1; then
  echo "materializing the pinned shen-corpus via nix ..."
  SRC="$(nix build "$ROOT#shen-corpus" --no-link --print-out-paths)"
else
  SRC="${TMPDIR:-/tmp}/shen-sources"
  echo "nix not found; cloning master (not pinned) -> $SRC"
  [ -d "$SRC" ] || git clone --depth 1 https://github.com/Shen-Language/shen-sources "$SRC"
fi

# Resolve a tree-sitter CLI: explicit $TS, else PATH, else local, else npx.
if [ -n "${TS:-}" ]; then :
elif command -v tree-sitter >/dev/null 2>&1; then TS="tree-sitter"
elif [ -x node_modules/.bin/tree-sitter ]; then TS="node_modules/.bin/tree-sitter"
else TS="npx --no-install tree-sitter"; fi

list="$(mktemp)"; fails="$(mktemp)"; total=0
find "$SRC" -name '*.shen' > "$list"
# Read from a file (not a pipe) so the counter survives in this shell. The
# while-read handles the spaces in some upstream filenames.
while IFS= read -r f; do
  case "$f" in */Strings/regex.shen) continue ;; esac
  total=$((total + 1))
  if $TS parse "$f" 2>&1 | grep -q -E "ERROR|MISSING"; then
    echo "$f" >> "$fails"
  fi
done < "$list"

n=$(awk 'END { print NR + 0 }' "$fails")
rm -f "$list"
if [ "$n" -gt 0 ]; then
  echo "FAIL: $n file(s) produced ERROR/MISSING nodes:"
  sed 's/^/  /' "$fails"
  rm -f "$fails"
  exit 1
fi
rm -f "$fails"
echo "OK: $total/$total files parsed cleanly (1 known exception excluded)"
