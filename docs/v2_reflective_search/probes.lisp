;;; First three probes from ../v2_integration_audit/probes.lisp. Use the new binder walker for the fourth.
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

(format t "~%BINDER-BOUNDARY~%")
(let ((env '((xs . (:seq :int)))))
  (dolist (sexp '((tabulate (length xs) (lambda (i) (+ (at xs i) 1)))
                  (fold 0 (lambda (a x) (+ a x)) xs)))
    (let* ((tm (parse-term sexp env)) (ledger (make-ledger))
           (sites (abstract-lambda-sites tm 0 ledger)))
      (assert sites)
      (loop for (nil body nil build) in sites do (assert (eq tm (funcall build body))))
      (format t "term=~s reconstructed=~d cuts ~d cells~%"
              sexp (length sites) (ledger-total ledger)))))

(format t "~%LAW-BOUNDARY~%")
(load (merge-pathnames "../../v2/tests/support.lisp" *load-truename*))
(load (merge-pathnames "../../v2/tests/algebra.lisp" *load-truename*))
(let* ((*kernel* (fresh-kernel))
       (rows (rows-bank '((1 1) (2 1) (3 2)) '(a b) '(+ try /) :constants '(0 1)))
       (finite (field-bank 3 3 '(+ *) '(0 1))))
  (dolist (bank (list rows finite))
    (let* ((book (collect-laws bank :grade :certified))
           (ledger (make-ledger)))
      (enumerate bank 5 ledger 10000000)
      (let* ((rules (law-book-rules book))
             (open (count-if (lambda (r) (term-variables (rewrite-rule-from r))) rules)))
        (assert (if (eq bank rows) (zerop open) (plusp open)))
        (format t "~a collisions=~d kept=~d rules=~d nonconstant=~d cells=~d~%"
                (if (eq bank rows) "sample" "finite") (bank-collisions bank)
                (length (law-book-laws book)) (length rules) open (ledger-total ledger))))))
