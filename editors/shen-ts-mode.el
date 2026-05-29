;;; shen-ts-mode.el --- Major mode for Shen using tree-sitter -*- lexical-binding: t; -*-

;; A tree-sitter major mode for the Shen language, built on the tree-sitter-shen
;; grammar.  Requires Emacs 29+ with tree-sitter (treesit) support compiled in
;; (check with `M-: (treesit-available-p)').

;;; Installation:
;;
;; 1. Tell Emacs where to find the grammar source, then install it.  The source
;;    can be a remote URL or a LOCAL clone (git can clone a local directory).
;;    The 4th element ("grammar/src") points treesit at the grammar/ subdirectory:
;;
;;    (add-to-list 'treesit-language-source-alist
;;                 '(shen "https://github.com/luizdemilon/tree-sitter-shen" nil "grammar/src"))
;;    ;; ...or local: '(shen "/path/to/tree-sitter-shen" nil "grammar/src")
;;    (treesit-install-language-grammar 'shen)   ; needs git + a C compiler
;;
;; 2. Load this file and enable the mode for .shen files:
;;
;;    (require 'shen-ts-mode)

;;; Code:

(require 'treesit)

(defvar shen-ts-mode--font-lock-settings
  (treesit-font-lock-rules
   :language 'shen
   :feature 'comment
   '((line_comment) @font-lock-comment-face
     (block_comment) @font-lock-comment-face)

   :language 'shen
   :feature 'string
   '((string) @font-lock-string-face)

   :language 'shen
   :feature 'number
   '((number) @font-lock-number-face
     (boolean) @font-lock-constant-face)

   ;; Definitional keywords are anonymous tokens (head position only); control
   ;; words (if/let/cond/...) are plain symbols, matched by regexp.
   :language 'shen
   :feature 'keyword
   '(["define" "defmacro" "datatype" "defprolog" "defcc" "package"]
     @font-lock-keyword-face
     "where" @font-lock-keyword-face
     "/." @font-lock-keyword-face
     ((symbol) @font-lock-keyword-face
      (:match "\\`\\(if\\|let\\|cond\\|cases\\|and\\|or\\|do\\|freeze\\|trap-error\\|protect\\|require\\|defun\\|lambda\\)\\'"
              @font-lock-keyword-face)))

   ;; Names being defined.
   :language 'shen
   :feature 'definition
   '((function_definition name: (symbol) @font-lock-function-name-face)
     (macro_definition name: (symbol) @font-lock-function-name-face)
     (prolog_definition name: (symbol) @font-lock-function-name-face)
     (yacc_definition name: (symbol) @font-lock-function-name-face)
     (datatype_definition name: (symbol) @font-lock-type-face)
     (package name: (symbol) @font-lock-constant-face))

   :language 'shen
   :feature 'operator
   '(["->" "<-"] @font-lock-operator-face
     (type_arrow) @font-lock-operator-face
     (cons_bar) @font-lock-operator-face
     ((symbol) @font-lock-operator-face
      (:match "\\`\\(-->\\|->\\|<-\\|<--\\|>>\\|:=\\|!\\)\\'" @font-lock-operator-face)))

   :language 'shen
   :feature 'delimiter
   '(["(" ")" "[" "]"] @font-lock-bracket-face
     ["{" "}"] @font-lock-bracket-face
     (brace) @font-lock-bracket-face)

   ;; Variables are Shen identifiers beginning with an uppercase letter; tuple /
   ;; vector / string constructors are @p @v @s ...; `_` is the wildcard.
   :language 'shen
   :feature 'variable
   '(((symbol) @font-lock-variable-name-face
      (:match "\\`[A-Z]" @font-lock-variable-name-face))
     ((symbol) @font-lock-builtin-face
      (:match "\\`@[a-z]+\\'" @font-lock-builtin-face))
     ((symbol) @font-lock-constant-face
      (:match "\\`_+\\'" @font-lock-constant-face))))
  "Tree-sitter font-lock settings for `shen-ts-mode'.")

;;;###autoload
(define-derived-mode shen-ts-mode prog-mode "Shen"
  "Major mode for editing Shen source, powered by tree-sitter."
  (when (treesit-ready-p 'shen)
    (treesit-parser-create 'shen)
    (setq-local treesit-font-lock-settings shen-ts-mode--font-lock-settings)
    (setq-local treesit-font-lock-feature-list
                '((comment string)
                  (keyword definition)
                  (number operator variable delimiter)))
    (setq-local comment-start "\\\\ ")
    (setq-local comment-end "")
    (treesit-major-mode-setup)))

;;;###autoload
(add-to-list 'auto-mode-alist '("\\.shen\\'" . shen-ts-mode))

(provide 'shen-ts-mode)
;;; shen-ts-mode.el ends here
