;;; Compare review within and across paths. Measure the effect of
;;; spending the same search allowance on the later review in isolation.
(load "package.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

;; The integrated solver always performs this review. Only the
;; archived variants can turn it off or charge for unused rivals.
(defvar *demand-branches*)
(defun trace-policy (mode f budget)
  (assert (or (eq mode :review) (boundp '*demand-branches*)))
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*print-pretty* nil)
         (*use-problem-memo* :task) (*refine-requirements* :select)
         (*work-by-reader* (make-array 9 :initial-element 0)) (*demand-meter* (make-ledger))
         (*demand-branches* (ecase mode (:base nil) (:spent :meter) (:review t)))
         (task (rec-task f :rows)) (ledger (make-ledger))
         (out (solve-task task :budget budget :account ledger))
         (tm (outcome-program out)) (rival (outcome-rival out))
         (pass (eq (outcome-status out) :solved))
         (judge (make-ledger))
         (rows (append (task-rows (rec-task f :test)) (task-rows (rec-task f :wide)))))
    (flet ((errors (term) (if term (loop for row in rows count (check-sample term task (list row) judge)) 0))
           (d (k) (ledger-count *demand-meter* k)))
      (assert (and (= 16 (length (task-rows task))) (= 192 (length rows))
                   (<= (outcome-work out) budget)
                   (or (not pass) (and tm (fits-rows-p tm task (task-rows task)) (not rival)))
                   (or (not rival) (fits-rows-p rival task (task-rows task)))
                   (not (eq (outcome-status out) :unverified))
                   (zerop (d :unverified)) (zerop (kernel-offers-refused *kernel*))))
      (let ((n (errors tm)) (other (errors rival)))
        (put-row (or (getf f :case) (getf f :kind)) (getf f :id) mode
                 (cond ((not pass) :miss) ((plusp n) :wrong) (t :checked))
                 (outcome-status out) (outcome-winner out) (outcome-work out)
                 (ledger-total ledger) (ledger-total judge) n other
                 (d :opened) (d :tested) (d :hit) (d :reviewed) (d :rival-cost)
                 (d :different) (d :stopped) (and tm (term->sexp tm)) (and rival (term->sexp rival)))))))

(destructuring-bind (source cells &rest methods) (rest sb-ext:*posix-argv*)
  (put-row 'suite 'id 'method 'verdict 'status 'winner 'work 'paid 'judge 'errors 'rival_errors
           'opened 'tested 'hit 'reviewed 'cost 'different 'stopped 'program 'rival)
  (dolist (f (read-forms source))
    (dolist (mode methods)
      (trace-policy (intern (string-upcase mode) :keyword) f (parse-integer cells)))
    (finish-output)))
