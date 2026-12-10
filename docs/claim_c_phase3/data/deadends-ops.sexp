;;; Suite C3 sequence->int aggregate operators.
(:name de_ag_sum :params ((x0 (:seq :int))) :returns :int :program (fold 0 (lambda (v0 v1) (+ v0 v1)) x0) :origin :found)
(:name de_ag_alt :params ((x0 (:seq :int))) :returns :int :program (fold 0 (lambda (v0 v1) (- v1 v0)) x0) :origin :found)
(:name de_ag_sqsum :params ((x0 (:seq :int))) :returns :int :program (fold 0 (lambda (v0 v1) (+ v0 (* v1 v1))) x0) :origin :found)
(:name de_ag_cntp :params ((x0 (:seq :int))) :returns :int :program (length (where (length x0) (lambda (v0) (< 0 (at x0 v0))))) :origin :found)
(:name de_ag_cntn :params ((x0 (:seq :int))) :returns :int :program (length (where (length x0) (lambda (v0) (< (at x0 v0) 0)))) :origin :found)
(:name de_ag_last :params ((x0 (:seq :int))) :returns :int :program (fold 0 (lambda (v0 v1) v1) x0) :origin :found)
