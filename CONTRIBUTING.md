# Contributing to tree-sitter-shen

Thanks for helping improve Shen tooling! This grammar aims to follow the official
Shen syntax (see [GRAMMAR.md](GRAMMAR.md) for how it maps to the BNF).

> **Provenance.** The initial grammar, queries, tests, and docs were written by Claude
> (Anthropic's Claude Code, Opus 4.8) under Luiz de Milon's direction — AI-generated,
> human-directed (see the README's *Provenance* section). Contributions from anyone,
> human or AI-assisted, are welcome on the same terms.

## Ground rules

- **Stay faithful to the OSM.** Changes to the grammar should trace to the
  [Official Shen Manual](https://shenlanguage.org/OSM/Syntax.html). If you add or
  change a construct, update the traceability table in [GRAMMAR.md](GRAMMAR.md).
- **Never regress the kernel.** The grammar must parse every file in
  [`Shen-Language/shen-sources`](https://github.com/Shen-Language/shen-sources) with
  zero `ERROR`/`MISSING` nodes. CI enforces this; run it locally before opening a PR.
- **Add a corpus test** for any new construct (and a fallback test if it interacts
  with the keyword-as-data behavior). See [`grammar/test/README.md`](grammar/test/README.md)
  for what the `grammar/test/corpus/*.txt` files are and how to write/update them.

## Development

The tree-sitter project lives in [`grammar/`](grammar); the root `Makefile` wraps the
common tasks via Nix (run `make help`). Either workflow:

```sh
# Nix-driven, from the repo root:
make generate      # rebuild grammar/src/parser.c from grammar.js (in the dev shell)
make check         # build + corpus tests + full regression

# or raw tree-sitter, inside grammar/:
cd grammar
npm install
npm run generate
npm test
npm test -- -u     # update expected trees after an intentional change
npm run regress    # full-corpus regression
```

## Design notes

Read [GRAMMAR.md](GRAMMAR.md) first. The key idea: structure is recognized only in
head position via tree-sitter keyword extraction, so keywords-as-data stay generic.
When adding a structural rule, reference its operator tokens **only** inside that
rule, and verify with the kernel regression that they don't leak into data positions
(the `_`/`=`/`;`/`:` characters are especially sensitive).

## Commit / PR

- Keep `grammar/src/parser.c`, `grammar/src/grammar.json`, `grammar/src/node-types.json`
  committed and in sync with `grammar/grammar.js` (run `make generate`).
- Describe which OSM section your change tracks.
