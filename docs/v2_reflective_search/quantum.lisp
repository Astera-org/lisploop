(defvar cl-user::*load-conflict-only* t)
(load (merge-pathnames "conflicts.lisp" *load-truename*))
(in-package #:lisploop2)

(defun trace-allowance (shop ignored denominator)
  (declare (ignore ignored))
  (let ((*prefix-fraction* (/ (parse-integer (symbol-name denominator)))))
    (trace-offers shop nil :wide)))

(credit-main #'trace-allowance)
