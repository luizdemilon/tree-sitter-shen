# GRAMMAR.md — tree-sitter-shen traceability to the official Shen BNF

This document maps the grammar in [`grammar/grammar.js`](grammar/grammar.js) to the
official Shen syntax, so the implementation can be audited against the source of truth.

> **Provenance.** This grammar and document were written by Claude (Anthropic's Claude
> Code, Opus 4.8) under Luiz de Milon's direction — AI-generated, human-directed and
> reviewed. See the README's *Provenance* section.

**Primary source:** the Official Shen Manual (OSM) §12, *The Syntax of Shen* —
<https://shenlanguage.org/OSM/Syntax.html>. The OSM presents Shen "as a
context-free grammar in BNF notation annotated where necessary to explain certain
context-sensitive restrictions." Supporting pages: Comments, Numbers, Strings,
Lists, Tuples, Vectors, Prolog, Packages, and Shen-YACC (OSM §7).

**Validation:** the grammar is checked against the full
[`Shen-Language/shen-sources`](https://github.com/Shen-Language/shen-sources) corpus —
kernel, test suite, standard library, Tk bindings, and logic-lab: **139 files**, of
which **138 parse with zero `ERROR`/`MISSING` nodes**. The single exception is one known
parser limitation (`stlib/Strings/regex.shen`'s literal-`|`-as-data), detailed in
[`grammar/test/CORPUS-VALIDATION.md`](grammar/test/CORPUS-VALIDATION.md). The grammar
also passes the corpus tests in [`grammar/test/corpus/`](grammar/test/corpus).

## Design: two layers, structure recognized by position

Shen is homoiconic. The OSM's symbol set `<alpha>` includes `= - > < ! : ; , { }`,
so `->`, `-->`, `<--`, `:=`, `>>`, `;`, `:`, `,` and lone `{`/`}` are *symbols at
the reader level*; the BNF gives them meaning **by position** (e.g. `{<types>}`
only right after a `define` name, `->` only inside a `<rule>`). The single
character the BNF excludes from base symbols is the cons bar `|`.

The grammar mirrors this exactly using tree-sitter's keyword-extraction
(`word: $ => $.symbol`): a keyword/operator literal tokenizes specially **only in
states that reference it**. Inside `[ … ]`, in argument position, and inside
`(intern "…")` strings, the same characters lex as `$.symbol`. Definitional forms
(`define`, `defmacro`, `datatype`, `defprolog`, `defcc`, `package`, `/.`) are thus
recognized only in head position; `[define F | Def]` and `[{ }]` remain ordinary
data. No external scanner is used.

## Traceability table

| OSM BNF production | Grammar rule / node (`grammar.js`) | Notes |
| --- | --- | --- |
| `<Shen def> ::= (define <lowercase> {<types>} <rules>)` | `function_definition` (`name`, `signature`, `body`) | |
| `(defmacro <lowercase> <rules>)` | `macro_definition` | same rule shape, no signature |
| `<rules> ::= <rule> \| <rule> <rules>` | `body: repeat($._rule_or_form)` | body also tolerates bare forms (robust fallback) |
| `<rule> ::= <patterns> (-> \| <-) <item> [where <item>]` | `rule` (`patterns`, `arrow`, `result`, `guard`) | `->`/`<-`/`where` are tokens only here |
| `<patterns> ::= Ɛ \| <pattern> <patterns>` | `patterns: repeat($._pattern)` | the "except `->`/`<-`" restriction holds because the arrow token ends the run |
| `<pattern>` / `<item>` / `<base>` | `_pattern` / `_item` → `_form` | kept generic — an item is any datum (see *Intentionally generic*) |
| `<application> ::= (<items>)` | `list` | an application is syntactically a list |
| `<abstraction> ::= (/. <variables> <item>)` | `abstraction` (`params`, `body`) | |
| `<types> ::= Ɛ \| (<types>) \| <types> --> <types> \| <symbol>` | `type_signature` + `type_arrow` (`-->`) | only valid immediately after a define/defmacro name |
| `<number> ::= <signs> (<float> \| <integer> \| <e-number>)` | `number` token | single token (see *Deviations*) |
| `<symbol>` (the `<alpha>` set) | `symbol` token | narrowed by 3 chars `{ } \|` (see *Deviations*) |
| `<string>` (`"…"`, ASCII 0–127, `c#n;` escape) | `string` token | `c#n;` is ordinary content; a `"` ends the string |
| booleans `true` / `false` | `boolean` token | |
| Lists `[ <items> ]`, cons `[<items> ┃ <item>]` | `bracket_list` with `cons_bar` (`bar`/`tail`) | `┃` is ASCII `\|` in source |
| Tuples `@p`, vectors `@v`, string-cons `@s` | generic `list` head | constructors highlighted by query |
| `<datatype-definition> ::= (datatype <lowercase> <datatype-rules>)` | `datatype_definition` (`name`, generic `body`) | interior (sequents, `___`, `>>`, `:`, `;`) kept generic — see *Deviations* |
| `<prolog_definition> ::= (defprolog <lowercase> <clauses>)` | `prolog_definition` (`name`, generic `body`) | interior (clauses, `<--`, cut `!`, `;`) kept generic — see *Deviations* |
| Shen-YACC `(defcc <name> <productions>)` (OSM §7) | `yacc_definition` (`name`, generic `body`) | interior (productions, `:=`, `;`) kept generic — see *Deviations* |
| Packages `(package <name> <exports> …)` | `package` (`name`, `exports`, `body`) | `exports` is any form (usually `[...]`, sometimes a computed list); body routes through the top level |
| Comments: line `\\ …`, block `\* … *\` | `line_comment` / `block_comment` (extras) | |

## Documented deviations (deliberate and audited)

Each is a narrow, justified departure; all are validated against the full corpus
(138/139 official files parse with zero errors — see *Validation*).

1. **`defprolog` / `defcc` / `datatype` interiors are kept generic.** This is the one
   significant retreat from the BNF, forced by real code. Their separators — `;` `:`
   `,` `<--` `:=` `>>` `!` and the `___`/`===` inference lines — are characters Shen
   *also* uses as ordinary **data**: `[V Is := V* Is* | Key]` (`stlib/macros.shen`),
   `[: |RS]` (`stlib/Strings/regex.shen`), `(all V : number P)` (`tests/n queens`),
   `[<-- | B]` (`prolog.shen`). Shen's reader disambiguates separator-vs-data
   *positionally*; a context-free grammar cannot. Tokenizing them as separators
   breaks the data usage (it broke 34/139 files in an earlier revision); leaving them
   as symbols keeps every well-formed source parsing. So these three forms are
   recognized as named, navigable definitions with their `name` extracted, but their
   bodies are generic `_form`s. **Restoring full clause/production/sequent structure
   would require an external scanner** that emits the separators only where the parser
   expects them — a worthwhile future addition, deliberately deferred.
2. **Three characters narrowed out of `<symbol>`: `{ } |`.** The BNF keeps them in
   `<alpha>`, but Shen's *reader* tokenizes them separately. `{`/`}` are the type-sig
   delimiters (and the `brace` atom); `|` is the cons bar. As data, `{`/`}` appear via
   the `brace` node (`[{ }]`), and a literal `|` is written `bar!`. (`: ; ,` are *not*
   narrowed out — they remain ordinary symbols so the data usage above parses.)
3. **`<lowercase>` / `<variable>` casing is not enforced in the grammar.** "Symbol not
   beginning uppercase" (function names) vs. "symbol beginning uppercase" (variables)
   is context-sensitive and not safely lexable without an external scanner. It is
   recovered in [`grammar/queries/highlights.scm`](grammar/queries/highlights.scm) with `#match?`.
4. **`<number>` is a single token.** Tree-sitter cannot expose sub-structure inside a
   `token()`; the float/integer/e-number distinction is documented but not a subtree.
5. **`<types>` is bracketed, not fully parsed.** `type_signature` exposes the region
   and the `-->` arrow; the full type AST (`*`, nested `( )`, `(list A)`) is left as
   generic forms — sufficient for editor tooling, and `-->` is also valid as data.

## Intentionally generic (not structurally modeled)

`<application>` (identical to `list`), the `@p`/`@v`/`@s` constructors, YACC
combinators `(? )`/`(* )`/`(+ )` and `==>`, and the internal AST of patterns/items
are kept as generic `list`/`bracket_list`/`symbol`. Their meaning is positional or
semantic (resolved by Shen after reading), so modeling them as syntax would add
conflicts and fragility without improving editor tooling. Macros, package-name
resolution, and the sequent semantics of datatypes are post-reader concerns and out
of scope for a context-free grammar.

## Reproducing the validation

```sh
# From the repo root, via Nix (pinned shen-sources, hermetic):
make check            # build + corpus tests + full-corpus regression

# Or the raw tree-sitter workflow:
cd grammar
npm install
npm run generate
npm test
npm run regress       # parses the pinned corpus (.#shen-corpus) when nix is present
# expected: only stlib/Strings/regex.shen (known limitation)
```
