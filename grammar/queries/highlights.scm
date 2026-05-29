; tree-sitter-shen syntax highlighting.
;
; The grammar gives named structure to definitions, rules, type signatures, and
; lambdas. The bodies of defprolog/defcc/datatype are kept generic (their
; separators collide with Shen's data usage — see GRAMMAR.md), so the symbols
; within them — control words, operators, the prolog/yacc/datatype separators —
; are highlighted by #match? on (symbol). All predicates use #match? for
; portability across Neovim, Emacs treesit, and Zed.

; ---------------------------------------------------------------- literals
(line_comment) @comment
(block_comment) @comment
(string) @string
(number) @number
(boolean) @boolean

; --------------------------------------------------- structural keywords (tokens)
[
  "define"
  "defmacro"
  "datatype"
  "defprolog"
  "defcc"
  "package"
] @keyword
"/." @keyword.function
"where" @keyword

; ------------------------------------------------------------ defined names
(function_definition name: (symbol) @function)
(macro_definition name: (symbol) @function.macro)
(prolog_definition name: (symbol) @function)
(yacc_definition name: (symbol) @function)
(datatype_definition name: (symbol) @type)
(package name: (symbol) @namespace)

; ----------------------------------------------------------- type signatures
(type_arrow) @operator
[
  "{"
  "}"
] @punctuation.special

; --------------------------------------------------------- rule arrows / cons
[
  "->"
  "<-"
] @operator
(cons_bar) @operator

[
  "("
  ")"
  "["
  "]"
] @punctuation.bracket
(brace) @punctuation.special

; -------------------------------- control words now carried as plain symbols
((symbol) @keyword
  (#match? @keyword "^(if|let|cond|cases|and|or|do|freeze|trap-error|protect|require|defun|lambda)$"))

; ------------------------- operators / separators carried as plain symbols
; (the prolog `<--`/`!`, yacc `:=`, datatype `>>`/`:`/`;`/`,` and the type arrow
; when it appears as data)
((symbol) @operator
  (#match? @operator "^(-->|->|<-|<--|>>|:=|!)$"))

; --------------------------------------------------- symbol roles (by convention)
; Variables: Shen identifiers that begin with an uppercase letter.
((symbol) @variable
  (#match? @variable "^[A-Z]"))

; Tuple / vector / string constructors: @p @v @s ...
((symbol) @constructor
  (#match? @constructor "^@[a-z]+$"))

; Wildcard.
((symbol) @variable.builtin
  (#match? @variable.builtin "^_+$"))
