;;; Single-entry library file providing CONCAT for testing factor-concat.sexp.
(:name concat :params ((x0 (:seq :int)) (x1 (:seq :int))) :returns (:seq :int)
 :program (tabulate (+ (length x0) (length x1))
                    (lambda (v0) (if (< v0 (length x0)) (at x0 v0) (at x1 (- v0 (length x0))))))
 :origin :library :note "concatenation of two integer sequences")
