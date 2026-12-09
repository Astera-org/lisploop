;;;; x3-prerequisites.lisp -- library functions in scope for the last ten of the sixteen specs
;;;; that are not themselves among the sixteen.  The bootstrap derives both by anti-unification
;;;; of the six seed functions (build-batteries.lisp:569-584); the Stage 0 harness loads them from
;;;; v2/library/sequences.sexp just before foldl (stage0-audit.lisp:195-196).
;;;; Written by base-x3/dump-prereqs.lisp.  Same conventions as x3-specs.lisp.

(:name map
 :params ((x0 (:seq :int)) (x1 (:code ((0 . :int)) :int)))
 :returns (:seq :int)
 :rows (
   ((() (code (x0) x0)) ())
   (((1 2 3) (code (x0) (+ x0 1))) (2 3 4)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :cons :int) (:app (:op :code-eval (:code ((0 . :int)) :int)) (:var 1 (:code ((0 . :int)) :int)) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:app (:op :map (:code ((0 :seq :int) (1 :code ((0 . :int)) :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 (:code ((0 . :int)) :int)))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (lit (:seq :int) ()) (cons (code-eval x1 (at x0 0)) (map (tail x0) x1)))
 :definition-bits 127
 :notes "Applies the one-argument code x1 to every element. Its two rows are a check the bootstrap replays (verify-entry-against-spec), not rows it synthesizes from.")

(:name foldr
 :params ((x0 (:seq :int)) (x1 :int) (x2 (:code ((0 . :int) (1 . :int)) :int)))
 :returns :int
 :rows (
   ((() 7 (code (x0 x1) (- x0 x1))) 7)
   (((1 2 3) 10 (code (x0 x1) (- x0 x1))) -8))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 1 :int) (:app (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)) (:var 2 (:code ((0 . :int) (1 . :int)) :int)) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :foldr (:code ((0 :seq :int) (1 . :int) (2 :code ((0 . :int) (1 . :int)) :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 :int) (:var 2 (:code ((0 . :int) (1 . :int)) :int)))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x1 (code-eval x2 (at x0 0) (foldr (tail x0) x1 x2)))
 :definition-bits 133
 :notes "Right fold: f(e0, f(e1, ... f(en, x1))), the element first and the accumulated value second. Its two rows are a check the bootstrap replays, not rows it synthesizes from.")
