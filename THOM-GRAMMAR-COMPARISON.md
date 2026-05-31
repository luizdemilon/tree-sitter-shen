# tree-sitter-shen — comparison with Mark Thom's grammar

> **Provenance.** This comparison — methodology, runs, and writeup — was produced by
> **Claude** (Anthropic's Claude Code) under Luiz de Milon's direction: AI-generated,
> human-directed. Every number below comes from *this repo's own harness* against its
> pinned corpus, and is reproducible with the commands shown. (Consistent with the repo's
> provenance norm.)

## What this branch is

On `compare/thom-grammar`, `grammar/grammar.js` is **Mark Thom's `tree-sitter-shen`
grammar, verbatim** — his functor extension (behind `functor_ext`) plus *structured*
datatype sequents, schemes, and Prolog clauses. `main` carries this repo's vanilla-Shen
grammar. Both are measured against the **same pinned `shen-sources` corpus** (the revision
in `flake.lock`) with the **same `tree-sitter` 0.26.8**, through the same `make regress`.

## Headline result

| grammar | pinned corpus (138 files; `Strings/regex.shen` excluded — known limitation) |
| --- | --- |
| this repo (`main`) | **138 / 138 parse cleanly** |
| Mark Thom's (`compare/thom-grammar`) | **55 / 138 clean — 83 files produce `ERROR`/`MISSING`** |

Reproduce:

```sh
git checkout main                && make regress   # OK: 138/138
git checkout compare/thom-grammar && make regress   # FAIL: 83 file(s)
```

## What is *not* the problem (a corrected assumption)

I first assumed his structural tokenization of `:` `;` `-->` `<--` `{` would break on the
Shen code that uses those characters as **data** — e.g. `[V Is := V* Is* | Key]`
(`stlib/macros.shen`), `[: |RS]` (`Strings/regex.shen`), `(all V : number P)` (n-queens),
`[<-- | B]` (`prolog.shen`), `[{ }]`. **That assumption was wrong.** tree-sitter's lexer is
parse-state-aware, so those operator tokens are only *considered* in states that expect
them; in data position they lex as ordinary symbols. Every one of those snippets parses
**cleanly** under his grammar (see the appendix). This was worth checking empirically rather
than asserting.

## The two real causes (read straight from the failing files)

**1. No comment rule (~15 of the 83).** His `extras` is `[/\s/]` only. Every kernel/stlib
file opens with a `\\ …` line comment (and uses `\* … *\` blocks), which his grammar cannot
skip, so it errors at byte 0. Trivially fixed by adding comment rules to `extras`.

**2. Definitions aren't recognized inside `package` (the bulk, ~68 of the 83).** His grammar
recognizes `define` / `datatype` / `defprolog` — and their structured interiors — **only at
the top level** (`source_file → definition+`). But every kernel/stlib file is a single
`(package … )`, and his grammar has no `package` rule, so it parses the whole file as a
generic *application*. The nested `define`/`datatype` then degrade to applications too — and
their **pattern-only and sequent-only tokens become invalid as items**:

- `stlib/Lists/lists.shen` first errors at the **`_`** in `_ [] -> []`. `placeholder` is
  valid only inside `pattern` (a top-level `define`'s rule), not as a general item.
- `stlib/Maths/maths.shen` and `tk/types.shen` first error at the **`___`** inference line of
  a `(datatype …)` nested inside the package. `underline` is valid only inside a top-level
  `datatype_rule`.

Root cause: with no `package` rule routing the body back to definitions, structure collapses
one level in, and the prec-2 pattern/sequent tokens (`_`, `___`, `===`) lose the context that
made them valid. (This repo's grammar handles it by recursing the `package` body through the
top level, and by keeping separators as symbols outside head position via tree-sitter
keyword-extraction, `word: $ => $.symbol`.)

Comment-stripping the corpus (a quick check with a naive stripper) recovers only ~15 of the
83 failures — so the large majority, ~68, are this structural gap, not missing comments.

## Reading: the two grammars are complementary

- **Mark's** targets his **extended Scryer Shen** dialect (ISO-Prolog-style functors, etc.),
  not the vanilla corpus. It has **structured sequent / scheme / clause / functor interiors**
  that this repo deliberately keeps generic (see `GRAMMAR.md` deviation #1).
- **This repo's** targets **vanilla Shen** (OSM §12) and is validated against the full
  `shen-sources` corpus (138/138). It has **`package`-body recursion, comment handling, and a
  pinned-corpus regression harness**.

Neither is "better" — they optimize for different goals. The obvious shared win: *structured
interiors **and** corpus-completeness*. An external scanner that emits the separators only
where the parser expects them (mirroring Shen's own reader) would give both at once.

## Appendix — the data-as-separator probes (all clean under his grammar)

Each wrapped minimally to a valid top-level position and parsed with his grammar:

```
(g [V Is := V* Is* | Key])                        clean
(g [: |RS])                                       clean
(all V : number P)                                clean
(g [<-- | B])                                     clean
(g [a --> b])                                     clean
(g [{ }])                                         clean
(define inc { number --> number } X -> (+ X 1))   clean
(datatype nat ________ X : nat ;)                 clean
(g (@cons 1 2))                                   clean   (his functor extension)
\\ comment
(g x)                                             ERROR   (no comment rule)
```
