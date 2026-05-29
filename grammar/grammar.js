/// <reference types="tree-sitter-cli/dsl" />
// @ts-check

// tree-sitter-shen — a grammar for Mark Tarver's Shen language.
//
// Shen is homoiconic: at the reader level everything is an s-expression, and the
// official BNF (Official Shen Manual §12, https://shenlanguage.org/OSM/Syntax.html)
// gives most tokens meaning BY POSITION rather than by being distinct syntax. In
// particular the BNF's symbol character set <alpha> includes `= - > < ! : ; { }`,
// so `->`, `-->`, `<--`, `:=`, `;`, and even lone `{`/`}` are ordinary symbols
// except where a production places them. The ONLY character excluded from base
// symbols is the cons bar `|`.
//
// This grammar is built in layers (see GRAMMAR.md): a robust s-expression backbone
// of atoms + lists, with higher BNF structure (definitions, rules, clauses,
// sequents) added as head-position overlays in later phases. This file is the
// atom layer (phase 1).

module.exports = grammar({
  name: 'shen',

  // Keyword extraction: bare keywords/operators are matched against $.symbol and
  // therefore tokenize specially ONLY in states that reference them; everywhere
  // else (inside [ ... ], argument position, strings) they stay $.symbol. This is
  // what lets `[define F | Def]` and `[{ }]` parse as ordinary data.
  word: $ => $.symbol,

  extras: $ => [/\s/, $.line_comment, $.block_comment],

  conflicts: $ => [
    // A leading form in a define body may begin a `rule` (as its first pattern) or
    // be a standalone body form; resolved by the arrow token + prec.right(rule).
    [$._rule_or_form, $._pattern],
  ],

  rules: {
    source_file: $ => repeat($._toplevel),

    // Top level (and package body): a package, a structured definition in head
    // position, or any plain form.
    _toplevel: $ => choice(
      $.package,
      $._definition,
      $._form,
    ),

    _definition: $ => choice(
      $.function_definition,
      $.macro_definition,
      $.prolog_definition,
      $.yacc_definition,
      $.datatype_definition,
    ),

    // (package <name> <exports> <forms...>). Each kernel file is one package whose
    // body routes back through _toplevel, so nested defines get structured. The
    // export list is usually `[...]` but may be any expression that computes one
    // (e.g. `(mapcan (fn external) ...)` in the standard library).
    package: $ => prec(1, seq(
      '(',
      field('keyword', 'package'),
      field('name', $.symbol),
      field('exports', $._form),
      field('body', repeat($._toplevel)),
      ')',
    )),

    // A datum in non-head position. NEVER structured — this is where homoiconic
    // keyword-as-data lives (`[define F | Def]`, `{` as atom, etc.).
    _form: $ => choice(
      $.list,
      $.bracket_list,
      $.abstraction,
      $.brace,
      $.string,
      $.number,
      $.boolean,
      $.symbol,
    ),

    // (/. <variables> <item>) — lambda abstraction. Appears in value position.
    abstraction: $ => prec(1, seq(
      '(',
      field('keyword', '/.'),
      field('params', repeat($._variable)),
      field('body', $._item),
      ')',
    )),

    // <variable> ::= symbol beginning uppercase — context-sensitive, kept generic.
    _variable: $ => $.symbol,

    // (define <lowercase> {<types>} <rules>) | (define <lowercase> <rules>)
    function_definition: $ => prec(1, seq(
      '(',
      field('keyword', 'define'),
      field('name', $._lowercase_name),
      optional(field('signature', $.type_signature)),
      field('body', repeat($._rule_or_form)),
      ')',
    )),

    // (defmacro <lowercase> <rules>) — same rule shape as define, no signature.
    macro_definition: $ => prec(1, seq(
      '(',
      field('keyword', 'defmacro'),
      field('name', $._lowercase_name),
      field('body', repeat($._rule_or_form)),
      ')',
    )),

    // <lowercase> is "a symbol not beginning uppercase" — context-sensitive, so we
    // accept any symbol here and let queries enforce the casing rule.
    _lowercase_name: $ => $.symbol,

    // { <types> } — valid ONLY immediately after a define/defmacro name. Because
    // the `{`/`}` delimiter tokens are referenced only here, lone braces elsewhere
    // stay $.brace atoms.
    // prec(1) so a `{` immediately after a define/defmacro name is always read as
    // the start of a type signature rather than a lone brace atom in the body.
    type_signature: $ => prec(1, seq(
      '{',
      repeat($._type),
      '}',
    )),

    // <types> ::= Ɛ | (<types>) | <types> --> <types> | <symbol>. Kept loose: enough
    // to bracket the region and expose the arrow; full type AST is a query concern.
    _type: $ => choice(
      $.type_arrow,
      $._form,
    ),
    type_arrow: $ => '-->',

    // A define-body element: a structured rule, or any plain form (robust fallback).
    _rule_or_form: $ => choice($.rule, $._form),

    // <rule> ::= <patterns> (-> | <-) <item> [where <item>]. Patterns and item stay
    // generic; the "(except -> <-)" restriction is enforced because the arrow tokens
    // terminate the patterns run.
    rule: $ => prec.right(seq(
      field('patterns', repeat($._pattern)),
      field('arrow', choice('->', '<-')),
      field('result', $._item),
      optional(seq('where', field('guard', $._item))),
    )),

    _pattern: $ => $._form,
    _item: $ => $._form,

    // (defprolog <lowercase> <clauses>), (defcc <name> <productions>), and
    // (datatype <lowercase> <rules>) are recognized as named forms, but their
    // bodies are kept generic. Their internal separators — `;` `:` `,` `<--` `:=`
    // `>>` and the `_`/`=` inference lines — are characters Shen ALSO uses as
    // ordinary data (`[V Is := V* Is* | Key]`, `[: |RS]`, `(all V : number ...)`).
    // Tokenizing them as structural separators breaks that data; leaving them as
    // symbols keeps every real Shen source parsing. (Deeper structure for these
    // three forms would require an external scanner; see GRAMMAR.md.)
    prolog_definition: $ => prec(1, seq(
      '(',
      field('keyword', 'defprolog'),
      field('name', $._lowercase_name),
      field('body', repeat($._form)),
      ')',
    )),

    yacc_definition: $ => prec(1, seq(
      '(',
      field('keyword', 'defcc'),
      field('name', $.symbol),
      field('body', repeat($._form)),
      ')',
    )),

    datatype_definition: $ => prec(1, seq(
      '(',
      field('keyword', 'datatype'),
      field('name', $._lowercase_name),
      field('body', repeat($._form)),
      ')',
    )),

    // ( ... ) — application / general s-expression.
    list: $ => seq('(', repeat($._form), ')'),

    // [ ... ] and the cons form [ ... | tail ]. The bar is a dedicated token.
    bracket_list: $ => seq(
      '[',
      repeat($._form),
      optional(seq(field('bar', $.cons_bar), field('tail', $._form))),
      ']',
    ),

    // The cons bar — the one character the BNF excludes from base symbols.
    cons_bar: $ => '|',

    // Lone `{` or `}` as a literal atom (e.g. `[{ }]`, `(= { LC)` in the kernel).
    // The type-signature delimiters are introduced positionally in a later phase.
    brace: $ => choice('{', '}'),

    // <number> ::= <signs> <float> | <signs> <integer> | <signs> <e-number>
    number: $ => token(prec(2, /[+-]*(\d+\.\d+|\.\d+|\d+)([eE][+-]?\d+)?/)),

    boolean: $ => token(prec(2, choice('true', 'false'))),

    // Shen strings have no backslash escapes; `c#n;` is ordinary content. A `"`
    // ends the string.
    string: $ => token(/"[^"]*"/),

    // <symbol> per the BNF, minus three characters handled structurally: `{`/`}`
    // (lone braces -> $.brace; type-sig delimiters positionally) and `|` (cons bar).
    // Note `; : ,` are deliberately KEPT as symbol constituents: real Shen uses
    // them as data (`[V Is := V* Is* | Key]`, `[: |RS]`, `(all V : number ...)`),
    // and Shen's reader interns a bare `;`/`:`/`,` as a symbol in s-expression
    // position. Keyword extraction still lets datatype/defprolog/defcc use them as
    // separators in head position.
    symbol: $ => token(/[^\s()\[\]{}"|]+/),

    // Line comment: `\\ ...` to end of line. Used in every kernel file header.
    line_comment: $ => token(seq('\\\\', /[^\n]*/)),

    // Block comment: `\* ... *\`.
    block_comment: $ => token(seq(
      '\\*',
      /[^*]*\*+([^\\*][^*]*\*+)*/,
      '\\',
    )),
  },
});
