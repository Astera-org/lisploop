;;; Boundary probes against the unchanged kernel. Run from any working directory.
(load (merge-pathnames "../../v2/load.lisp" *load-truename*))
(in-package #:lisploop2)

(format t "~%MEMO-BOUND~%")
(let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+))
       (*constants* nil) (*use-evidence* nil) (*use-decode* nil)
       (*use-projection* nil) (*use-problem-memo* t)
       (tk (read-task 'audit-double '((x :int)) :int
                      '(((2) 4) ((3) 6) ((5) 10) ((7) 14) ((11) 22)))))
  (dolist (cap '(1 5))
    (let* ((*max-size* cap) (out (solve-task tk :budget 100000)))
      (format t "warm cap=~d status=~s program=~s cells=~d memo-buckets=~d~%"
              cap (outcome-status out) (and (outcome-program out) (term->sexp (outcome-program out)))
              (outcome-work out) (hash-table-count (kernel-problem-memo *kernel*)))))
  (clrhash (kernel-problem-memo *kernel*))
  (let* ((*max-size* 5) (out (solve-task tk :budget 100000)))
    (format t "cold cap=5 status=~s program=~s cells=~d~%"
            (outcome-status out) (and (outcome-program out) (term->sexp (outcome-program out)))
            (outcome-work out))))

(format t "~%KERNEL-ENTRY-ISOLATION~%")
(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (entry (make-entry :name 'audit-inc :params '((x :int)) :returns :int
                          :program '(+ x 1) :guard 'true)))
  (define-entry entry)
  (let* ((parent *kernel*) (child (fresh-kernel))
         (ce (gethash 'audit-inc (kernel-library-entries child))))
    (format t "same-entry=~s~%" (eq ce (gethash 'audit-inc (kernel-library-entries parent))))
    (let ((*kernel* child))
      (setf (entry-guard ce) 'false
            (entry-guard-fn ce) (compile-entry-guard-sexp 'false)))
    (format t "parent-guard-after-child-edit=~s~%" (entry-guard entry))))

(format t "~%GUARD-QUOTIENT~%")
(let* ((features (make-list 12 :initial-element nil))
       (obs (loop for i below 32 collect (cons features (if (zerop i) 1 0))))
       (rows (quotient-guard-observations obs (make-ledger))))
  (format t "observed-wins=1/32 synthesized-target-true=~d/~d~%"
          (count-if #'cdr rows) (length rows)))

(format t "~%HOF-SPINE-BOUNDARY~%")
(let ((env '((xs . (:seq :int)))))
  (dolist (sexp '((tabulate (length xs) (lambda (i) (+ (at xs i) 1)))
                  (fold 0 (lambda (a x) (+ a x)) xs)))
    (multiple-value-bind (vars body tag build) (split-hof-spine (parse-term sexp env))
      (declare (ignore body build))
      (format t "term=~s extracted=~s tag=~s~%" sexp (not (null vars)) tag))))
