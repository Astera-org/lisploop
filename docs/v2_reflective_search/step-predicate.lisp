;;; Supply the answers of each other candidate to the queries of
;;; a rejected one. Even a key it would never actually visit can
;;; occur in the partial interpretation of the open functions.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defvar *extra-step-check* nil)

(defun path-for (columns bindings path)
  (loop for (key . reply) in path
        for (index . args) = key
        for term = (cdr (nth index bindings))
        for env = (loop for x in (second (nth index columns)) for arg across args
                        when (eq (term-kind x) :var) collect (cons (term-head x) arg))
        collect (cons key (run-term term env))))

(defun check-partial (batch old outcomes stats)
  (assert (eq (car batch) (car old)))
  (when (and (null (first batch)) (third batch))
    (let ((claim (third batch)) (bill (make-ledger)) (path (second batch)))
      (assert (same-history-p path (second old)))
      (assert (refutes-step-p claim path bill))
      (charge stats :claims)
      (loop for (other . ok) in outcomes
            for replies = (path-for (step-claim-columns claim) other path) do
        (loop for end from 0 to (length replies)
              for prev = (subseq replies 0 end) do
          (charge stats :questions)
          (when (refutes-step-p claim prev bill)
            (assert (not ok))
            (charge stats :refuted)
            (unless (same-history-p (subseq path 0 end) prev)
              (charge stats :extended))))))))

(setf *extra-step-check* #'check-partial)
(load (merge-pathnames "step-evidence.lisp" *load-truename*))
