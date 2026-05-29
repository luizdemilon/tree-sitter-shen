# Corpus validation against the official Shen sources

The grammar is validated by parsing every `.shen` file in
[`Shen-Language/shen-sources`](https://github.com/Shen-Language/shen-sources)
(kernel, test suite, standard library, Tk bindings, logic-lab).

Validated against commit
[`93ed67e`](https://github.com/Shen-Language/shen-sources/commit/93ed67eb2ba12558a165147142fb356483578cce)
(the `master` HEAD as of 2026-05-30, and the revision pinned by the flake):
**139 `.shen` files, of which 138 parse with zero `ERROR`/`MISSING` nodes.** The single
exception is a known limitation on our side, characterized below.

## `lib/stlib/Strings/regex.shen` — our limitation, NOT an upstream bug

**Do not report this upstream.** It is valid, shipped Shen — the standard library loads
and uses this file — so Shen's reader accepts it. The gap is on our side:

- Line 228: `[| |RS]    -> (re-or RS)` uses a bare `|` (the regex alternation symbol) as
  a literal list element, immediately before a cons tail.
- Our grammar reserves `|` exclusively for the cons bar, so it reports an `ERROR` at
  line 228, col 5–6 (`[227, 5] - [227, 6]`).
- The **next line** writes the same pattern as `[bar! |RS]` (the escaped form), which we
  parse with zero errors.

### Why it fails

In Shen, `|` is positionally overloaded. The reader (`sources/reader.shen`) turns every
`|` into the symbol `bar!` (`<bar> <s-exprs> := [bar! | <s-exprs>]`), and `cons-form`
then decides whether a given `bar!` is a structural cons or a literal symbol *by its
position* in the bracket. A context-free grammar can't make that positional call, so we
commit `|` to a single role (the cons bar). This is the same overload that affects
`; : ,` and the `defprolog`/`defcc`/`datatype` separators (see
[GRAMMAR.md](../../GRAMMAR.md)).

By the reader's own definition, `[| |RS]` and `[bar! |RS]` both read to `(cons bar! RS)`
— so the two clauses on lines 228–229 look like the **same pattern written twice** (the
first likely redundant). This is the *only* un-escaped literal `|`-as-data in all 139
files; everywhere else a literal bar is written `bar!`. (Raised with the Shen mailing
list as a question, not a bug.)

### What could be done

- **In our grammar:** also allow `|` as a data atom, resolving the `[H | T]` ambiguity
  with a GLR conflict that prefers the cons reading in tail position. Local fix, but adds
  ambiguity to satisfy a single corpus occurrence.
- **External scanner:** the general fix for every positional overload (`| ; : ,` and the
  datatype/prolog/yacc separators at once), and the path to restoring their
  sub-structure. Larger investment.
- **Upstream:** Shen already provides `bar!` as the unambiguous spelling, and
  `[bar! |RS]` reads identically — so standardizing this one line on the escaped form
  would make the file parse under any tooling that reads `|` as cons, not just ours.

## Resolved: `tests/lisp.shen` (was truncated)

Validation originally flagged `tests/lisp.shen` as a genuinely truncated upstream file
(unbalanced parentheses, a `datatype` that was never closed). It was reported as
[Shen-Language/shen-sources#113](https://github.com/Shen-Language/shen-sources/issues/113)
and **fixed upstream** (commit `93ed67e`); it now parses cleanly and is counted among
the 138.

## Reproduce

The corpus is pinned as a flake input (revision in `flake.lock`), so the regression
runs hermetically — no ad-hoc clone of a moving `master`:

```sh
make regress         # parses the pinned corpus; expects 138/138 (1 exception excluded)
nix flake check      # runs it as part of build + corpus tests + regression + queries
```

To see the one exception yourself, parse the pinned corpus directly:

```sh
corpus=$(nix build .#shen-corpus --no-link --print-out-paths)   # the pinned tree
cd grammar && npm install        # provides the tree-sitter CLI (or: nix develop)
find "$corpus" -name '*.shen' | while IFS= read -r f; do
  npx tree-sitter parse "$f" 2>/dev/null | grep -qE "ERROR|MISSING" && echo "fails: $f"
done
# Expected: only lib/stlib/Strings/regex.shen (our known limitation).
```
