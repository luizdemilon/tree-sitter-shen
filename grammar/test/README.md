### tree-sitter native tests

The `corpus/*.txt` files are [tree-sitter's native test format](https://tree-sitter.github.io/tree-sitter/creating-parsers/5-writing-tests.html).

`tree-sitter test` (= `npm test`) discovers every file in `test/corpus/`; each file holds
one or more cases of the form **name → input → expected syntax tree**:

```
================        ← a line of '=' opens a case; the next line is its name
Booleans
================

true false              ← the input source to parse

---                     ← a line of '-' separates input from the expected tree

(source_file            ← the expected tree, as an S-expression of node types
  (boolean)
  (boolean))
```

This grammar is checked two complementary ways. Both run in CI, and both run
declaratively under `nix flake check` (see [Declaratively with Nix](#declaratively-with-nix)).

| What | Command | Checks |
| --- | --- | --- |
| **Corpus tests** (`corpus/`) | `npm test` | the exact parse **tree** is correct (structure) |
| **Corpus regression** | `npm run regress` | real Shen sources parse with **no errors** (robustness) |

`regress` clones the official [`shen-sources`](https://github.com/Shen-Language/shen-sources)
and asserts zero `ERROR`/`MISSING` nodes across 139 files (two documented exceptions
in [CORPUS-VALIDATION.md](CORPUS-VALIDATION.md)). It proves the grammar doesn't *choke*
on real code — but a clean parse can still be the *wrong shape*. The corpus tests below
pin the shape, so a change that, say, silently degrades `(define …)` to a generic
`list` is caught here even though `regress` stays green.


The runner parses the input and fails the case if the result doesn't match the tree
below the `---`. The directory layout (`test/corpus/`) and this `===`/`---` format are
required by `tree-sitter test` — that's why they're plain `.txt` and not, say, `.shen`.

## Running and updating

```sh
npm test                 # run every case
npm test -- -u           # regenerate the expected trees from the current grammar
npm test -- -f "Macro"   # run only cases whose name matches
```

After a deliberate grammar change, run `npm test -- -u` and **read the diff** — the
update is only correct if the new trees are what you intended. Don't accept it blindly;
that would defeat the point of pinning structure.

## Declaratively with Nix

Both layers also run through the [flake](../../flake.nix) — hermetic and reproducible,
with `shen-sources` pinned as a flake input (no live clone). From the repo root:

```sh
make check                                 # grammar build + corpus tests + regression
make test                                  # just the corpus tests
make regress                               # just the shen-sources regression
# or directly:
nix flake check
nix build .#checks.<system>.corpus-tests   # <system> e.g. aarch64-darwin / x86_64-linux
```

`<system>` is your platform, e.g. `aarch64-darwin` or `x86_64-linux`. These are the
same two layers as above, wrapped as flake checks so they're driven by Nix rather than
an ad-hoc `npm`/clone.

## Index of cases

| File | Covers |
| --- | --- |
| `atoms.txt` | symbols, numbers, strings, booleans, line/block comments |
| `data.txt` | lists, cons `[H \| T]`, lambdas, the `package` wrapper |
| `definitions.txt` | `define` with type signature + rules, guards, `<-`, `defmacro` |
| `datatype.txt` | `datatype` wrapper (generic body) |
| `prolog.txt` | `defprolog` wrapper (generic body) |
| `yacc.txt` | `defcc` wrapper; braces as literal terminals |
| `fallback.txt` | the homoiconic edge cases: separators (`: ; , :=`) and keywords used as **data**, and degrade-to-`list` fallbacks |

The `fallback.txt` cases are the most important to keep: they guard the deliberate
trade-offs documented in [GRAMMAR.md](../../GRAMMAR.md).

---

*Provenance: this grammar and its documentation were written by Claude under Luiz de
Milon's direction — AI-generated, human-directed. See the
[main README](../../README.md#provenance).*
