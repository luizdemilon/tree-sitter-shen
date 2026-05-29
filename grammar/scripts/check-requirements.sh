#!/usr/bin/env sh
# Check the toolchain needed to work on tree-sitter-shen.
# Exits non-zero if a *required* tool is missing; optional tools only warn.
#
#   sh scripts/check-requirements.sh     (or: npm run doctor)
set -u

if [ -t 1 ]; then R='\033[31m'; G='\033[32m'; Y='\033[33m'; Z='\033[0m'; else R=''; G=''; Y=''; Z=''; fi
missing=0

have() { command -v "$1" >/dev/null 2>&1; }
report() { # symbol color label detail
  printf '  %b%s%b %-12s %s\n' "$2" "$1" "$Z" "$3" "$4"
}
require() { # cmd label hint
  if have "$1"; then report "OK" "$G" "$2" "$("$1" --version 2>/dev/null | head -n1)"
  else report "XX" "$R" "$2" "missing - $3"; missing=1; fi
}
optional() { # cmd label hint
  if have "$1"; then report "OK" "$G" "$2" "$("$1" --version 2>/dev/null | head -n1)"
  else report "--" "$Y" "$2" "not found - $3"; fi
}

echo "tree-sitter-shen - requirements"
echo
echo "Required (npm workflow):"
require git  git  "install git"
require node node "install Node.js 18+  (https://nodejs.org)"
require cc   cc   "install a C compiler (macOS: xcode-select --install; Linux: gcc/clang)"
echo
echo "Tree-sitter CLI:"
if have tree-sitter; then
  report "OK" "$G" tree-sitter "$(tree-sitter --version 2>/dev/null)"
elif [ -x node_modules/.bin/tree-sitter ]; then
  report "OK" "$G" tree-sitter "$(node_modules/.bin/tree-sitter --version 2>/dev/null)  (local - via npm run / npx)"
else
  report "--" "$Y" tree-sitter "run 'npm install' (provides 'npx tree-sitter'), or use 'nix develop'"
fi
echo
echo "Optional (nix workflow):"
optional nix nix "install Nix for 'nix develop' / 'nix build' / 'nix flake check'  (https://nixos.org/download)"
echo
if [ "$missing" -eq 0 ]; then
  printf '%bcore toolchain present.%b\n' "$G" "$Z"
else
  printf '%bmissing required tool(s) above.%b\n' "$R" "$Z"
fi
exit "$missing"
