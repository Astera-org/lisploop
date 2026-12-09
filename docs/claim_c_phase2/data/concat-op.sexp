;;; Library entry for concat (from v2/gates/unfound.lisp:76)
(:name concat :params ((x0 (:seq :int)) (x1 (:seq :int))) :returns (:seq :int) :program (tabulate (+ (length x0) (length x1)) (lambda (v0) (try (at x0 v0) (at x1 (- v0 (length x0)))))) :origin :fixture :work 0 :evidence 100.0 :note "factor-concat fixture")
