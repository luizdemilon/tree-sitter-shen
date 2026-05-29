# tree-sitter-shen

A [Tree-sitter](https://tree-sitter.github.io/) grammar for the
[Shen](https://shenlanguage.org/) programming language — Mark Tarver's portable
functional/logic language with an integrated type system and Prolog.

This is an implementation of a tree-sitter grammar for Shen. It follows the official
BNF (Official Shen Manual §12; [GRAMMAR.md](GRAMMAR.md) maps the grammar to it
construct by construct) and is validated against the official sources in
[`shen-sources`](https://github.com/Shen-Language/shen-sources) — currently 138 of its
139 files parse without errors (the one exception is a known limitation on our side,
noted in [grammar/test/CORPUS-VALIDATION.md](grammar/test/CORPUS-VALIDATION.md)).
It includes syntax-highlighting queries for Neovim, Emacs, and Zed.

## What it models

Beyond a robust s-expression backbone, the grammar gives named structure to the
constructs the BNF distinguishes:

- **Definitions (named, navigable):** `function_definition` (`define`),
  `macro_definition` (`defmacro`), `datatype_definition`, `prolog_definition`
  (`defprolog`), `yacc_definition` (`defcc`), and the `package` wrapper.
- **Function bodies:** `rule` (`<patterns> -> <item>`, `<-` backtracking, `where`
  guards) and `type_signature` (`{ A --> B }`).
- **Data & atoms:** `list`, `bracket_list` with `cons_bar` (`[H | T]`), `abstraction`
  (`/.`), `brace`, `string`, `number`, `boolean`, `symbol`, line/block comments.

Because Shen is homoiconic, definitions are recognized **only in head position**:
keywords used as data (`[define F | Def]`, `[{ }]`) stay generic.

The interiors of `defprolog`, `defcc`, and `datatype` are deliberately kept
**generic** (their bodies are recognized, but not sub-structured into
clauses/productions/sequents). Shen overloads their separators — `; : , <-- := >>`
and the `___`/`===` lines — as ordinary data too, which a context-free grammar
can't disambiguate from separators; keeping them as data is what lets the whole
corpus parse. Restoring that sub-structure would need an external scanner. See
[GRAMMAR.md](GRAMMAR.md) for the full traceability table and the rationale.

## Repository layout

```
grammar/    the tree-sitter project — grammar.js, src/, queries/, test/, examples/, scripts/
editors/    Emacs major mode (shen-ts-mode.el); Neovim/Helix consume queries directly
flake.nix   Nix flake: dev shell, grammar package, checks (tests + regression), scaffold app
Makefile    conventional tasks, each delegating to Nix (run `make help`)
```

## Building & testing

The root `Makefile` wraps the common tasks; every target delegates to Nix, so the
flake stays the single source of truth.

```sh
make            # list tasks
make build      # build the grammar -> ./result
make check      # end-to-end: build + corpus tests + regression + query validation
make test       # corpus tests only
make regress    # full shen-sources regression (pinned, hermetic)
make develop    # enter the dev shell
make generate   # regenerate grammar/src/parser.c from grammar.js
make doctor     # check your toolchain (node, cc, git, tree-sitter, nix)
make clean      # remove build outputs and reclaim them via nix
```

Prefer the raw tree-sitter workflow? It lives in [`grammar/`](grammar):

```sh
cd grammar
npm install
npm run generate
npm test            # corpus tests — see grammar/test/README.md
npm run regress
```

`make check` (= `nix flake check`) is the end-to-end run: it builds the grammar and
runs all three checks — corpus tests (structure), the full
[`shen-sources`](https://github.com/Shen-Language/shen-sources) regression
(robustness), and query validation (the editor-facing `queries/*.scm` compile against
the grammar and match a sample). The two documented regression exceptions are in
[grammar/test/CORPUS-VALIDATION.md](grammar/test/CORPUS-VALIDATION.md). CI runs it on
every push.

### Nix

```sh
nix develop                  # dev shell: nodejs + the tree-sitter CLI + cc
nix build .#tree-sitter-shen # compile the grammar (output: result/parser, result/queries)
nix flake check              # build + corpus tests + full regression (pinned)
nix run .#scaffold-bindings  # regenerate the gitignored language bindings on demand
```

The `tree-sitter-shen` package is a standard `tree-sitter.buildGrammar` derivation
(the grammar lives in `grammar/`), consumable from Neovim (nvim-treesitter), Emacs,
Helix, etc. With [direnv](https://direnv.net), `direnv allow` auto-loads the dev shell
on `cd` (see [`.envrc`](.envrc)).

### Language bindings

The per-language bindings (`grammar/bindings/`) and registry build files
(`Cargo.toml`, `go.mod`, `Package.swift`, `pyproject.toml`, `setup.py`,
`CMakeLists.txt`, `binding.gyp`, `Makefile`) that `tree-sitter init` produces for
publishing to crates.io / PyPI / npm are **not committed** — generated artifacts kept
out of the tree. Regenerate them on demand with `make scaffold-bindings` (or
`nix run .#scaffold-bindings`); it restores the hand-maintained config `init` would
otherwise overwrite. Editor use and the Nix build need none of it.

## Editor setup

### Neovim (nvim-treesitter)

```lua
local parsers = require('nvim-treesitter.parsers').get_parser_configs()
parsers.shen = {
  install_info = {
    url = 'https://github.com/luizdemilon/tree-sitter-shen', -- or a local path
    location = 'grammar',          -- the grammar lives in the grammar/ subdir
    files = { 'src/parser.c' },    -- relative to location
    branch = 'main',
  },
  filetype = 'shen',
}
vim.filetype.add({ extension = { shen = 'shen' } })
```

Then `:TSInstall shen`. The queries in [`grammar/queries/`](grammar/queries)
(`highlights.scm`, `indents.scm`, `folds.scm`) are consumed directly.

### Emacs (29+, treesit)

```elisp
;; The 4th element ("grammar/src") tells treesit the grammar lives in the
;; grammar/ subdirectory, not the repo root.
(add-to-list 'treesit-language-source-alist
             '(shen "https://github.com/luizdemilon/tree-sitter-shen" nil "grammar/src"))
(treesit-install-language-grammar 'shen)

(add-to-list 'load-path "/path/to/tree-sitter-shen/editors")
(require 'shen-ts-mode)
```

`shen-ts-mode` activates for `.shen` files. See
[`editors/shen-ts-mode.el`](editors/shen-ts-mode.el).

#### Doom Emacs

Doom uses its own package management, so don't `require` the file directly. Requires
Doom on Emacs 29+ with tree-sitter support (`M-x` `(treesit-available-p)` → `t`); the
`:tools tree-sitter` module is *not* needed (that's the older library — this mode uses
built-in `treesit`).

1. In `~/.config/doom/packages.el`, install the mode from this repo:

   ```elisp
   (package! shen-ts-mode
     :recipe (:host github
              :repo "luizdemilon/tree-sitter-shen"      ; your fork/remote
              :files ("editors/shen-ts-mode.el")))
   ```

   Or, to use a local clone you haven't pushed yet:

   ```elisp
   (package! shen-ts-mode
     :recipe (:local-repo "/path/to/tree-sitter-shen"
              :files ("editors/shen-ts-mode.el")))
   ```

2. In `~/.config/doom/config.el`, register the grammar source and load the mode:

   ```elisp
   (after! treesit
     ;; "grammar/src" = the grammar's subdirectory in the repo.
     (add-to-list 'treesit-language-source-alist
                  '(shen "https://github.com/luizdemilon/tree-sitter-shen" nil "grammar/src")))

   (use-package! shen-ts-mode
     :mode "\\.shen\\'")
   ```

3. Run `doom sync`, restart Emacs, then build the grammar once (needs `git` + a C
   compiler in `PATH`): `M-x treesit-install-language-grammar RET shen RET`.

Open a `.shen` file to confirm highlighting. If it loads but isn't colored,
`treesit-install-language-grammar` hasn't run or the compiler wasn't found.

### Zed

The Zed extension is maintained as its own repository (as Zed expects),
[`luizdemilon/zed-shen`](https://github.com/luizdemilon/zed-shen) — it references this
grammar via `[grammars.shen]` and provides the language queries. See its README to
install it as a dev extension or publish it to the Zed registry.

## Provenance

This grammar — `grammar.js`, the queries, tests, and documentation — was **written
by Claude** (Anthropic's [Claude Code](https://claude.com/claude-code), model Opus
4.8). **Luiz de Milon** directed the work: scoped the project, chose the design
(including the deliberate trade-offs in [GRAMMAR.md](GRAMMAR.md)), reviewed and
validated the output against the official Shen sources, and maintains it. In short,
the code is AI-generated and human-directed; commits are co-authored accordingly.

## Status & contributing

This grammar is offered to the Shen community. Contributions welcome — see
[CONTRIBUTING.md](CONTRIBUTING.md). The rule of thumb: every change traces to the
OSM and never regresses the corpus parse.

## Prior art

The only previous Shen grammar was
[`raw1z/tree-sitter-shen`](https://github.com/raw1z/tree-sitter-shen) (2023,
unmaintained, no editor queries). This grammar was written fresh against the
official BNF (see *Provenance* above), with credit to it for being first.

## License

MIT — see [LICENSE](LICENSE).
