\\ sample.shen — exercises every construct the grammar models.
\\ Authored for tree-sitter-shen; not part of the Shen kernel.

(package demo [factorial member classify day my-nil]

\* function with a type signature and pattern-matching rules *\
(define factorial
  { number --> number }
  0 -> 1
  N -> (* N (factorial (- N 1))))

(define member
  _ [] -> false
  X [X | _] -> true
  X [_ | R] <- (member X R) where (cons? R))

(define classify
  N -> (cond ((> N 0) positive)
             ((< N 0) negative)
             (true zero)))

(define double-all
  Xs -> (map (/. X (* 2 X)) Xs))

(defmacro unless-macro
  [unless Test Body] -> [if Test [] Body])

\* Shen Prolog: clauses with cut and an empty tail *\
(defprolog ancestor
  X Y <-- (parent X Y);
  X Y <-- (parent X Z) (ancestor Z Y);
  X X <-- !;)

\* Shen-YACC: a small recogniser *\
(defcc <digit>
  <zero>;
  D := D where (number? D);)

\* datatype: sequent-calculus type definition *\
(datatype day
  if (element? D [monday tuesday wednesday thursday friday])
  _________________________________________________________
  D : day;

  X : A; Y : (list A);
  ====================
  [X | Y] : (list A);)

(set *answer* 42.0))
