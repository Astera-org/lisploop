;;;; x3-specs.lisp -- the sixteen function specs behind gate X3 (plan_v2c.md 11.2), as plain data.
;;;; Written by base-x3/dump-specs.lisp from boot-specs.sexp, the dump of the real bootstrap
;;;; (v2/bootstrap/build-batteries.lisp) run in a copy.  One form per spec, in bootstrap order.
;;;; Readable with READ in any package: integers, lists, strings, keywords and plain symbols only.
;;;;
;;;; Types are the kernel's: :int, :bool, (:seq T), (:tuple T1 T2), and (:code ((0 . T0) (1 . T1)) T)
;;;;   for quoted code with parameters 0, 1 of types T0, T1 and result type T.  (0 :seq :int) is the
;;;;   dotted pair (0 . (:seq :int)) as Lisp prints it.
;;;; :params      ((x0 TYPE) (x1 TYPE) ...), the kernel's variables 0, 1, ...
;;;; :rows        (((arg0 arg1 ...) expected) ...), in the order of the bootstrap.
;;;;   A sequence is a list of integers and () is the empty sequence.  A tuple is a list.  Booleans are
;;;;   t and nil in the kernel; no parameter or result of these specs is a Boolean.  In Lisp nil and ()
;;;;   are one object, so only the declared type tells false from the empty sequence.
;;;;   A function or predicate argument is the kernel's quoted code term, written here
;;;;   (code (x0 x1) BODY): BODY is an expression over the code's own parameters and nothing else.
;;;; :definition  the library's definition in the kernel's portable typed form, as stored in
;;;;   v2/library/*.sexp: (:app OP ARG...), (:op NAME TYPE), (:var N TYPE), (:lit TYPE VALUE).
;;;; :definition-readable  the same with types dropped: x0 x1 for variables, bare integers,
;;;;   (lit TYPE VALUE) for any other literal, (code (params) body) for a quoted code literal.
;;;; :whitelist   the operators the bootstrap's author allows for this spec; :literals and :constants
;;;;   likewise.  Gate X3 ignores the whitelist.  The Stage 0 harness keeps :constants in every regime.
;;;; :trace-closed-rows  (N :of M ...): on N of the M rows the definition evaluates when its own
;;;;   recursive calls are answered only from the table of rows (logs/analyze-rows.log).
;;;; :harness-held-out-case  the one hand-written input of v2/experiments/stage0-audit.lisp:59-84.

(:name copy
 :params ((x0 (:seq :int)))
 :returns (:seq :int)
 :rows (
   ((()) ())
   (((3)) (3))
   (((1 3)) (1 3))
   (((4 1 3)) (4 1 3)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :cons :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :copy (:code ((0 :seq :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (lit (:seq :int) ()) (cons (at x0 0) (copy (tail x0))))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 89
 :bootstrap-work 17145
 :spec-id spec/copy
 :spec-source "v2/bootstrap/build-batteries.lisp:563; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (+ :int) (* :int))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before ()
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((9 2 5)) (9 2 5))
 :notes "Seed corpus. Not stored in any battery; the definition is the program the bootstrap's seed synthesis returns. The rows are the four suffixes of (4 1 3).")

(:name inc-all
 :params ((x0 (:seq :int)))
 :returns (:seq :int)
 :rows (
   ((()) ())
   (((3)) (4))
   (((1 3)) (2 4))
   (((4 1 3)) (5 2 4)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 0 (:seq :int)) (:app (:op :cons :int) (:app (:op :+ :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:lit :int 1)) (:app (:op :inc-all (:code ((0 :seq :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x0 (cons (+ (at x0 0) 1) (inc-all (tail x0))))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 100
 :bootstrap-work 33398
 :spec-id spec/inc-all
 :spec-source "v2/bootstrap/build-batteries.lisp:564; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (+ :int) (* :int))
 :literals (1)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (copy)
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((9 -2 5)) (10 -1 6))
 :notes "Seed corpus. Not stored in any battery. The rows are the four suffixes of (4 1 3); the elements are 1, 3 and 4 only.")

(:name dbl-all
 :params ((x0 (:seq :int)))
 :returns (:seq :int)
 :rows (
   ((()) ())
   (((3)) (6))
   (((1 3)) (2 6))
   (((4 1 3)) (8 2 6)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 0 (:seq :int)) (:app (:op :cons :int) (:app (:op :+ :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:app (:op :dbl-all (:code ((0 :seq :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x0 (cons (+ (at x0 0) (at x0 0)) (dbl-all (tail x0))))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 116
 :bootstrap-work 31486
 :spec-id spec/dbl-all
 :spec-source "v2/bootstrap/build-batteries.lisp:565; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (+ :int) (* :int))
 :literals (2)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (copy inc-all)
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((9 -2 5)) (18 -4 10))
 :notes "Seed corpus. Not stored in any battery. The definition doubles by adding an element to itself, although the whitelist offers * and the literal 2.")

(:name sum-all
 :params ((x0 (:seq :int)))
 :returns :int
 :rows (
   ((()) 0)
   (((3)) 3)
   (((2 3)) 5)
   (((4 2 3)) 9))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit :int 0) (:app (:op :+ :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :sum-all (:code ((0 :seq :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) 0 (+ (at x0 0) (sum-all (tail x0))))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 85
 :bootstrap-work 25829
 :spec-id spec/sum-all
 :spec-source "v2/bootstrap/build-batteries.lisp:566; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((tail :int) (at (:seq :int)) (= (:seq :int)) (if :int) (+ :int) (* :int))
 :literals (0)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (copy inc-all dbl-all)
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((10 -3 7)) 14)
 :notes "Seed corpus. Not stored in any battery. The rows are the four suffixes of (4 2 3).")

(:name len-all
 :params ((x0 (:seq :int)))
 :returns :int
 :rows (
   ((()) 0)
   (((3)) 1)
   (((2 3)) 2)
   (((4 2 3)) 3))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit :int 0) (:app (:op :+ :int) (:app (:op :len-all (:code ((0 :seq :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int)))) (:lit :int 1)))
 :definition-readable (if (= x0 (lit (:seq :int) ())) 0 (+ (len-all (tail x0)) 1))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 69
 :bootstrap-work 34079
 :spec-id spec/len-all
 :spec-source "v2/bootstrap/build-batteries.lisp:567; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((tail :int) (at (:seq :int)) (= (:seq :int)) (if :int) (+ :int) (* :int))
 :literals (0 1)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (copy inc-all dbl-all sum-all)
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((10 -3 7 8)) 4)
 :notes "Seed corpus. Not stored in any battery. The output does not depend on the elements.")

(:name prd-all
 :params ((x0 (:seq :int)))
 :returns :int
 :rows (
   ((()) 1)
   (((3)) 3)
   (((2 3)) 6)
   (((4 2 3)) 24))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit :int 1) (:app (:op :* :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :prd-all (:code ((0 :seq :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) 1 (* (at x0 0) (prd-all (tail x0))))
 :definition-source "not stored in any battery; this is the program the bootstrap's seed synthesis returns, dumped from a run of the bootstrap in a copy (boot-specs.sexp)"
 :definition-bits 88
 :bootstrap-work 27858
 :spec-id spec/prd-all
 :spec-source "v2/bootstrap/build-batteries.lisp:568; not stored in any battery"
 :battery seed-corpus
 :function-arguments ()
 :whitelist ((:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int) (:op :+ :int) (:op :* :int))
 :whitelist-readable ((tail :int) (at (:seq :int)) (= (:seq :int)) (if :int) (+ :int) (* :int))
 :literals (1)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 90 :budget 80000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (copy inc-all dbl-all sum-all len-all)
 :calls-library-functions ()
 :trace-closed-rows (4 :of 4 :not-closed ())
 :harness-held-out-case (((2 5 3)) 30)
 :notes "Seed corpus. Not stored in any battery. The product of the empty sequence is 1.")

(:name foldl
 :params ((x0 (:seq :int)) (x1 :int) (x2 (:code ((0 . :int) (1 . :int)) :int)))
 :returns :int
 :rows (
   ((() 7 (code (x0 x1) (- x0 x1))) 7)
   ((() 9 (code (x0 x1) (- x0 x1))) 9)
   ((() 6 (code (x0 x1) (- x0 x1))) 6)
   (((3) 9 (code (x0 x1) (- x0 x1))) 6)
   (((2 3) 11 (code (x0 x1) (- x0 x1))) 6)
   (((1 2 3) 12 (code (x0 x1) (- x0 x1))) 6)
   ((() 10 (code (x0 x1) (- x0 x1))) 10)
   (((4) 10 (code (x0 x1) (- x0 x1))) 6)
   (((1 4) 11 (code (x0 x1) (- x0 x1))) 6))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 1 :int) (:app (:op :foldl (:code ((0 :seq :int) (1 . :int) (2 :code ((0 . :int) (1 . :int)) :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:app (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)) (:var 2 (:code ((0 . :int) (1 . :int)) :int)) (:var 1 :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:var 2 (:code ((0 . :int) (1 . :int)) :int))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x1 (foldl (tail x0) (code-eval x2 x1 (at x0 0)) x2))
 :definition-source "v2/library/sequences.sexp, entry :FOLDL, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 133
 :bootstrap-work 81333
 :spec-id spec/foldl
 :spec-source "v2/bootstrap/build-batteries.lisp:609-625; stored as :SPEC/FOLDL in v2/library/sequences.sexp"
 :battery sequences
 :function-arguments ((x2 (((code (x0 x1) (- x0 x1)) :rows 9))))
 :whitelist ((:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int) (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :whitelist-readable ((tail :int) (at (:seq :int)) (= (:seq :int)) (if :int) (code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "state fold: (if (= xs ()) s (self (tail xs) Z ...)); without it the kernel returns an impostor"
 :library-in-bootstrap-before (map foldr)
 :calls-library-functions ()
 :trace-closed-rows (9 :of 9 :not-closed ())
 :harness-held-out-case (((1 2 3) 10 (code (x0 x1) (- (* 2 x0) x1))) 69)
 :notes "Left fold: f(...f(f(x1, e0), e1)..., en). UNDERDETERMINED BY ITS ROWS: the function argument x2 is the same code value, (- x0 x1), in all nine rows. A program that ignores x2 and subtracts fits every row, and so does a fold from the right end. The rows are the call trace of a left fold with subtraction: the second argument steps 12, 11, 9, 6.")

(:name filter
 :params ((x0 (:seq :int)) (x1 (:code ((0 . :int)) :bool)))
 :returns (:seq :int)
 :rows (
   ((() (code (x0) (< 0 x0))) ())
   (((3) (code (x0) (< 0 x0))) (3))
   (((-2 3) (code (x0) (< 0 x0))) (3))
   (((4 -2 3) (code (x0) (< 0 x0))) (4 3))
   ((() (code (x0) (= (* (/ x0 2) 2) x0))) ())
   (((3) (code (x0) (= (* (/ x0 2) 2) x0))) ())
   (((4 3) (code (x0) (= (* (/ x0 2) 2) x0))) (4)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 0 (:seq :int)) (:app (:op :if (:seq :int)) (:app (:op :code-eval (:code ((0 . :int)) :bool)) (:var 1 (:code ((0 . :int)) :bool)) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:app (:op :cons :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :filter (:code ((0 :seq :int) (1 :code ((0 . :int)) :bool)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 (:code ((0 . :int)) :bool)))) (:app (:op :filter (:code ((0 :seq :int) (1 :code ((0 . :int)) :bool)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 (:code ((0 . :int)) :bool)))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x0 (if (code-eval x1 (at x0 0)) (cons (at x0 0) (filter (tail x0) x1)) (filter (tail x0) x1)))
 :definition-source "v2/library/sequences.sexp, entry :FILTER, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 192
 :bootstrap-work 75546
 :spec-id spec/filter
 :spec-source "v2/bootstrap/build-batteries.lisp:626-641; stored as :SPEC/FILTER in v2/library/sequences.sexp"
 :battery sequences
 :function-arguments ((x1 (((code (x0) (< 0 x0)) :rows 4) ((code (x0) (= (* (/ x0 2) 2) x0)) :rows 3))))
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :code-eval (:code ((0 . :int)) :bool)))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (code-eval (:code ((0 . :int)) :bool)))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: found without the schemas"
 :library-in-bootstrap-before (map foldr foldl)
 :calls-library-functions ()
 :trace-closed-rows (7 :of 7 :not-closed ())
 :harness-held-out-case (((-5 8 0 3 -1) (code (x0) (< 0 x0))) (8 3))
 :notes "Keeps the elements for which the predicate x1 holds, in order. The predicate is (< 0 x0) in four rows and the evenness test (= (* (/ x0 2) 2) x0) in three. The definition returns x0 itself, not a literal (), in the empty case.")

(:name map-adjacent
 :params ((x0 (:seq :int)) (x1 (:code ((0 . :int) (1 . :int)) :int)))
 :returns (:seq :int)
 :rows (
   ((() (code (x0 x1) (- x0 x1))) ())
   (((9) (code (x0 x1) (- x0 x1))) ())
   (((4 9) (code (x0 x1) (- x0 x1))) (5))
   (((1 4 9) (code (x0 x1) (- x0 x1))) (3 5))
   ((() (code (x0 x1) (+ x0 x1))) ())
   (((5) (code (x0 x1) (+ x0 x1))) ())
   (((2 5) (code (x0 x1) (+ x0 x1))) (7))
   (((1 2 5) (code (x0 x1) (+ x0 x1))) (3 7)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :cons :int) (:app (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)) (:var 1 (:code ((0 . :int) (1 . :int)) :int)) (:app (:op :at (:seq :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:lit :int 0)) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:app (:op :map-adjacent (:code ((0 :seq :int) (1 :code ((0 . :int) (1 . :int)) :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 (:code ((0 . :int) (1 . :int)) :int))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (lit (:seq :int) ()) (if (= (tail x0) (lit (:seq :int) ())) (lit (:seq :int) ()) (cons (code-eval x1 (at (tail x0) 0) (at x0 0)) (map-adjacent (tail x0) x1))))
 :definition-source "v2/library/sequences.sexp, entry :MAP-ADJACENT, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 213
 :bootstrap-work 109012
 :spec-id spec/map-adjacent
 :spec-source "v2/bootstrap/build-batteries.lisp:642-658; stored as :SPEC/MAP-ADJACENT in v2/library/sequences.sexp"
 :battery sequences
 :function-arguments ((x1 (((code (x0 x1) (- x0 x1)) :rows 4) ((code (x0 x1) (+ x0 x1)) :rows 4))))
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "lookahead: (if (= xs ()) base0 (if (= (tail xs) ()) base1 Z)); not found without it"
 :library-in-bootstrap-before (map foldr foldl filter)
 :calls-library-functions ()
 :trace-closed-rows (8 :of 8 :not-closed ())
 :harness-held-out-case (((10 3 9 1) (code (x0 x1) (- x0 x1))) (-7 6 -8))
 :notes "One output per adjacent pair: f(e[i+1], e[i]), the later element first. The function argument is (- x0 x1) in four rows and (+ x0 x1) in four. No row has a sequence longer than 3, so at most two outputs per row.")

(:name positions
 :params ((x0 (:seq :int)) (x1 :int))
 :returns (:seq :int)
 :rows (
   ((() 0) ())
   ((() 1) ())
   ((() 2) ())
   ((() 3) ())
   ((() 4) ())
   (((7) 2) (2))
   (((4) 3) (3))
   (((7) 0) (0))
   (((6 7) 1) (1 2))
   (((9 4) 2) (2 3))
   (((5 6 7) 0) (0 1 2)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 0 (:seq :int)) (:app (:op :cons :int) (:var 1 :int) (:app (:op :positions (:code ((0 :seq :int) (1 . :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:app (:op :+ :int) (:var 1 :int) (:lit :int 1)))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x0 (cons x1 (positions (tail x0) (+ x1 1))))
 :definition-source "v2/library/sequences.sexp, entry :POSITIONS, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 88
 :bootstrap-work 46196
 :spec-id spec/positions
 :spec-source "v2/bootstrap/build-batteries.lisp:659-674; stored as :SPEC/POSITIONS in v2/library/sequences.sexp"
 :battery sequences
 :function-arguments ()
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :+ :int))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (+ :int))
 :literals (0 1)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "counter: (if (= xs ()) base Z) with self(tail xs, k+1) in scope; not found without it"
 :library-in-bootstrap-before (map foldr foldl filter map-adjacent)
 :calls-library-functions ()
 :trace-closed-rows (11 :of 11 :not-closed ())
 :harness-held-out-case (((10 20 30 40) 2) (2 3 4 5))
 :notes "The index list x1, x1+1, ... as long as x0; the elements of x0 do not matter. This is not 'positions of a value'. Every recursive call the definition makes on these rows is itself a row (the bootstrap's comment at build-batteries.lisp:659-661 says so).")

(:name scan
 :params ((x0 (:seq :int)) (x1 :int) (x2 (:code ((0 . :int) (1 . :int)) :int)))
 :returns (:seq :int)
 :rows (
   ((() 4 (code (x0 x1) (+ x0 x1))) ())
   ((() 5 (code (x0 x1) (+ x0 x1))) ())
   ((() 2 (code (x0 x1) (+ x0 x1))) ())
   (((3) 2 (code (x0 x1) (+ x0 x1))) (5))
   (((-1 3) 3 (code (x0 x1) (+ x0 x1))) (2 5))
   (((2 -1 3) 1 (code (x0 x1) (+ x0 x1))) (3 2 5))
   ((() 6 (code (x0 x1) (- x0 x1))) ())
   (((4) 10 (code (x0 x1) (- x0 x1))) (6))
   (((1 4) 11 (code (x0 x1) (- x0 x1))) (10 6)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :cons :int) (:app (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)) (:var 2 (:code ((0 . :int) (1 . :int)) :int)) (:var 1 :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:app (:op :scan (:code ((0 :seq :int) (1 . :int) (2 :code ((0 . :int) (1 . :int)) :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:app (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)) (:var 2 (:code ((0 . :int) (1 . :int)) :int)) (:var 1 :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0))) (:var 2 (:code ((0 . :int) (1 . :int)) :int)))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (lit (:seq :int) ()) (cons (code-eval x2 x1 (at x0 0)) (scan (tail x0) (code-eval x2 x1 (at x0 0)) x2)))
 :definition-source "v2/library/scans.sexp, entry :SCAN, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 211
 :bootstrap-work 263277
 :spec-id spec/scan
 :spec-source "v2/bootstrap/build-batteries.lisp:786-803; stored as :SPEC/SCAN in v2/library/scans.sexp"
 :battery scans
 :function-arguments ((x2 (((code (x0 x1) (+ x0 x1)) :rows 6) ((code (x0 x1) (- x0 x1)) :rows 3))))
 :whitelist ((:op :cons :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if (:seq :int)) (:op :code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :whitelist-readable ((cons :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if (:seq :int)) (code-eval (:code ((0 . :int) (1 . :int)) :int)))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "state scan: (if (= xs ()) () (cons Z (self (tail xs) Z ...))); not found without it"
 :library-in-bootstrap-before ()
 :calls-library-functions ()
 :trace-closed-rows (9 :of 9 :not-closed ())
 :harness-held-out-case (((1 2 3) 10 (code (x0 x1) (- (* 2 x0) x1))) (19 36 69))
 :notes "Running fold: the outputs are f(x1, e0), f(f(x1, e0), e1), ... The function argument is (+ x0 x1) in six rows, three of them with an empty sequence, and (- x0 x1) in three, one of them empty. The rows are the call trace of the definition.")

(:name shift-seq
 :params ((x0 (:seq :int)) (x1 :int))
 :returns (:seq :int)
 :rows (
   ((() 0) ())
   ((() 1) ())
   ((() 2) ())
   (((5) 0) (5))
   (((1 5) 0) (1 5))
   (((4 1 5) 0) (4 1 5))
   (((5) 1) (0))
   (((1 5) 1) (5 0))
   (((4 1 5) 1) (1 5 0))
   (((1 5) 2) (0 0))
   (((4 1 5) 2) (5 0 0))
   (((3 1 4 1 5) 0) (3 1 4 1 5))
   (((3 1 4 1 5) 2) (4 1 5 0 0)))
 :definition (:app (:op :if (:seq :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit (:seq :int) ()) (:app (:op :if (:seq :int)) (:app (:op :< :int) (:lit :int 0) (:var 1 :int)) (:app (:op :concat :int) (:app (:op :cons (:seq :int)) (:app (:op :shift-seq (:code ((0 :seq :int) (1 . :int)) (:seq :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:app (:op :- :int) (:var 1 :int) (:lit :int 1))) (:lit (:seq (:seq :int)) ((0))))) (:var 0 (:seq :int))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (lit (:seq :int) ()) (if (< 0 x1) (concat (cons (shift-seq (tail x0) (- x1 1)) (lit (:seq (:seq :int)) ((0))))) x0))
 :definition-source "v2/library/sequence-shift.sexp, entry :SHIFT-SEQ, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 130
 :bootstrap-work 99009
 :spec-id spec/shift-seq
 :spec-source "v2/bootstrap/build-batteries.lisp:834-849; stored as :SPEC/SHIFT-SEQ in v2/library/sequence-shift.sexp"
 :battery sequence-shift
 :function-arguments ()
 :whitelist ((:op :concat :int) (:op :cons :int) (:op :cons (:seq :int)) (:op :tail :int) (:op := (:seq :int)) (:op :< :int) (:op :- :int) (:op :if (:seq :int)))
 :whitelist-readable ((concat :int) (cons :int) (cons (:seq :int)) (tail :int) (= (:seq :int)) (< :int) (- :int) (if (:seq :int)))
 :literals (0 1)
 :constants ((:lit (:seq :int) ()) (:lit (:seq (:seq :int)) ((0))))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "countdown: (if (= xs ()) base (if (< 0 k) Z base')) with self(tail xs, k-1) in scope; not found without it"
 :library-in-bootstrap-before ()
 :calls-library-functions ()
 :trace-closed-rows (12 :of 13 :not-closed (((3 1 4 1 5) 2)))
 :harness-held-out-case (((8 6 4 2) 2) (4 2 0 0))
 :notes "Shift left by x1 with zero fill, same length as x0. For x1 <= 0 the definition returns x0 unchanged. x1 is 0, 1 or 2 in the rows and never negative. The definition appends a zero with (concat (cons <seq> ((0)))), which needs cons at element type (:seq :int) and the author-supplied constant ((0)); the full grammar keeps the constant and lacks that cons. An equivalent for x1 >= 0 exists in the full grammar: (if (= x0 ()) x0 (cons (if (< x1 (length x0)) (at x0 x1) 0) (shift-seq (tail x0) x1))).")

(:name seq-corr
 :params ((x0 (:seq :int)) (x1 (:seq :int)))
 :returns :int
 :rows (
   ((() ()) 0)
   ((() (5)) 0)
   (((3) ()) 0)
   (((3) (5)) 15)
   (((2 3) (4 5)) 23)
   (((1 2 3) (2 4 5)) 25)
   (((2 3) (5)) 10))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:lit :int 0) (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 1 (:seq :int)) (:lit (:seq :int) ())) (:lit :int 0) (:app (:op :+ :int) (:app (:op :* :int) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :at (:seq :int)) (:var 1 (:seq :int)) (:lit :int 0))) (:app (:op :seq-corr (:code ((0 :seq :int) (1 :seq :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:app (:op :tail :int) (:var 1 (:seq :int)))))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) 0 (if (= x1 (lit (:seq :int) ())) 0 (+ (* (at x0 0) (at x1 0)) (seq-corr (tail x0) (tail x1)))))
 :definition-source "v2/library/sequence-shift.sexp, entry :SEQ-CORR, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 160
 :bootstrap-work 87499
 :spec-id spec/seq-corr
 :spec-source "v2/bootstrap/build-batteries.lisp:851-863; stored as :SPEC/SEQ-CORR in v2/library/sequence-shift.sexp"
 :battery sequence-shift
 :function-arguments ()
 :whitelist ((:op :+ :int) (:op :* :int) (:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int))
 :whitelist-readable ((+ :int) (* :int) (tail :int) (at (:seq :int)) (= (:seq :int)) (if :int))
 :literals (0)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "none needed: the kernel's own lockstep recursion finds it"
 :library-in-bootstrap-before (shift-seq)
 :calls-library-functions ()
 :trace-closed-rows (7 :of 7 :not-closed ())
 :harness-held-out-case (((2 -1 3) (4 5 2)) 9)
 :notes "Sum of the products e[i]*f[i] over the common prefix of the two sequences. Three rows have sequences of unequal length.")

(:name best-shift
 :params ((x0 (:seq :int)) (x1 (:seq :int)) (x2 :int))
 :returns (:tuple :int :int)
 :rows (
   ((() (4 1) 3) (0 3))
   ((() (4 1) 2) (0 2))
   ((() (4 1) 1) (0 1))
   (((1) (4 1) 2) (4 2))
   (((4 1) (4 1) 1) (17 1))
   (((3 4 1) (4 1) 0) (17 1))
   ((() (5 0) 2) (0 2))
   (((2) (5 0) 1) (10 1))
   (((5 2) (5 0) 0) (25 0)))
 :definition (:app (:op :if (:tuple :int :int)) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:app (:op :tuple (:tuple :int :int)) (:lit :int 0) (:var 2 :int)) (:app (:op :code-eval (:code ((0 . :int) (1 :tuple :int :int) (2 . :int)) (:tuple :int :int))) (:lit (:code ((0 . :int) (1 :tuple :int :int) (2 . :int)) (:tuple :int :int)) (:app (:op :if (:tuple :int :int)) (:app (:op :< :int) (:var 0 :int) (:app (:op :at (:tuple (:tuple :int :int) :int)) (:var 1 (:tuple :int :int)) (:lit :int 0))) (:var 1 (:tuple :int :int)) (:app (:op :tuple (:tuple :int :int)) (:var 0 :int) (:var 2 :int)))) (:app (:op :seq-corr (:code ((0 :seq :int) (1 :seq :int)) :int)) (:var 0 (:seq :int)) (:var 1 (:seq :int))) (:app (:op :best-shift (:code ((0 :seq :int) (1 :seq :int) (2 . :int)) (:tuple :int :int))) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 (:seq :int)) (:app (:op :+ :int) (:var 2 :int) (:lit :int 1))) (:var 2 :int)))
 :definition-readable (if (= x0 (lit (:seq :int) ())) (tuple 0 x2) (code-eval (lit (:code ((0 . :int) (1 :tuple :int :int) (2 . :int)) (:tuple :int :int)) (code (x0 x1 x2) (if (< x0 (at x1 0)) x1 (tuple x0 x2)))) (seq-corr x0 x1) (best-shift (tail x0) x1 (+ x2 1)) x2))
 :definition-source "v2/library/sequence-shift.sexp, entry :BEST-SHIFT, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 255
 :bootstrap-work 196019
 :spec-id spec/best-shift
 :spec-source "v2/bootstrap/build-batteries.lisp:865-877; stored as :SPEC/BEST-SHIFT in v2/library/sequence-shift.sexp"
 :battery sequence-shift
 :function-arguments ()
 :whitelist ((:op :seq-corr (:code ((0 :seq :int) (1 :seq :int)) :int)) (:op :tuple (:tuple :int :int)) (:op :at (:tuple (:tuple :int :int) :int)) (:op :tail :int) (:op := (:seq :int)) (:op :< :int) (:op :+ :int) (:op :if (:tuple :int :int)))
 :whitelist-readable (seq-corr (tuple (:tuple :int :int)) (at (:tuple (:tuple :int :int) :int)) (tail :int) (= (:seq :int)) (< :int) (+ :int) (if (:tuple :int :int)))
 :literals (0 1)
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "counter, with (seq-corr xs ys) and the tuple projections of the recursive result put in scope; not found without it"
 :library-in-bootstrap-before (shift-seq seq-corr)
 :calls-library-functions (seq-corr)
 :trace-closed-rows (9 :of 9 :not-closed ())
 :harness-held-out-case (((2 4 1) (4 1) 0) (17 1))
 :notes "Returns the tuple (best correlation, shift): the largest seq-corr of a suffix of x0 with x1, shifts counted from x2, the empty suffix scoring 0; an earlier shift wins a tie. x1 is (4 1) in six rows and (5 0) in three, always of length 2. No row has a tie or a negative correlation: the variant in which a later shift wins a tie fits all nine rows. The definition applies a quoted three-argument lambda with code-eval. Needs seq-corr.")

(:name argmax-corr
 :params ((x0 (:seq :int)) (x1 (:seq :int)))
 :returns :int
 :rows (
   (((3 4 1) (4 1)) 1)
   (((5 2) (5 0)) 0)
   (((3 1 4 1 5) (4 1 5 0 0)) 2))
 :definition (:app (:op :at (:tuple (:tuple :int :int) :int)) (:app (:op :best-shift (:code ((0 :seq :int) (1 :seq :int) (2 . :int)) (:tuple :int :int))) (:var 0 (:seq :int)) (:var 1 (:seq :int)) (:lit :int 0)) (:lit :int 1))
 :definition-readable (at (best-shift x0 x1 0) 1)
 :definition-source "v2/library/sequence-shift.sexp, entry :ARGMAX-CORR, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 53
 :bootstrap-work 36063
 :spec-id spec/argmax-corr
 :spec-source "v2/bootstrap/build-batteries.lisp:879-889; stored as :SPEC/ARGMAX-CORR in v2/library/sequence-shift.sexp"
 :battery sequence-shift
 :function-arguments ()
 :whitelist ((:op :best-shift (:code ((0 :seq :int) (1 :seq :int) (2 . :int)) (:tuple :int :int))) (:op :at (:tuple (:tuple :int :int) :int)))
 :whitelist-readable (best-shift (at (:tuple (:tuple :int :int) :int)))
 :literals (0 1)
 :constants ()
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive no :schemas-offered all-five)
 :schema-used "none: a non-recursive job, for which the schema expander returns nothing"
 :library-in-bootstrap-before (shift-seq seq-corr best-shift)
 :calls-library-functions (best-shift)
 :trace-closed-rows not-recursive
 :harness-held-out-case (((1 4 1 5) (4 1 5 0)) 1)
 :notes "Three rows. The shift of x0 that best matches x1: (at (best-shift x0 x1 0) 1). Not recursive. Needs best-shift and, through it, seq-corr. The full grammar has no tuple accessor for this spec, because no tuple type occurs in its signature, so this definition cannot be written in it.")

(:name last-or
 :params ((x0 (:seq :int)) (x1 :int))
 :returns :int
 :rows (
   ((() 7) 7)
   ((() 9) 9)
   (((4) 7) 4)
   (((1 4) 7) 4)
   (((3 1 4) 7) 4)
   (((8) 2) 8)
   (((5 8) 2) 8))
 :definition (:app (:op :if :int) (:app (:op := (:seq :int)) (:var 0 (:seq :int)) (:lit (:seq :int) ())) (:var 1 :int) (:app (:op :if :int) (:app (:op := (:seq :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:lit (:seq :int) ())) (:app (:op :at (:seq :int)) (:var 0 (:seq :int)) (:lit :int 0)) (:app (:op :last-or (:code ((0 :seq :int) (1 . :int)) :int)) (:app (:op :tail :int) (:var 0 (:seq :int))) (:var 1 :int))))
 :definition-readable (if (= x0 (lit (:seq :int) ())) x1 (if (= (tail x0) (lit (:seq :int) ())) (at x0 0) (last-or (tail x0) x1)))
 :definition-source "v2/library/sequence-shift.sexp, entry :LAST-OR, :EXPRESSION; the bootstrap run in a copy regenerates it identically"
 :definition-bits 123
 :bootstrap-work 32013
 :spec-id spec/last-or
 :spec-source "v2/bootstrap/build-batteries.lisp:891-900; stored as :SPEC/LAST-OR in v2/library/sequence-shift.sexp"
 :battery sequence-shift
 :function-arguments ()
 :whitelist ((:op :tail :int) (:op :at (:seq :int)) (:op := (:seq :int)) (:op :if :int))
 :whitelist-readable ((tail :int) (at (:seq :int)) (= (:seq :int)) (if :int))
 :literals ()
 :constants ((:lit (:seq :int) ()))
 :bootstrap-settings (:bound 130 :budget 350000 :heuristic-budget 15000 :max-depth 2 :recursive yes :schemas-offered all-five)
 :schema-used "lookahead: (if (= xs ()) base0 (if (= (tail xs) ()) base1 Z)); without it the kernel returns a program that fits the rows and passes the harness's one held-out input but is right on only 192 of the 200 held-out inputs"
 :library-in-bootstrap-before (shift-seq seq-corr best-shift argmax-corr)
 :calls-library-functions ()
 :trace-closed-rows (7 :of 7 :not-closed ())
 :harness-held-out-case (((9 5 2) 7) 2)
 :notes "The last element of x0, or the default x1 when x0 is empty. x1 is 7, 9 or 2. In the bootstrap this entry exists only to serve the guard of a solver, and no other entry calls it. In the gate's regime the present kernel returns a program that fits all seven rows and is wrong when the last element of a longer sequence equals the default.")
