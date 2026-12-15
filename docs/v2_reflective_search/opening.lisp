(defvar cl-user::*load-opening-only* t)
(load (merge-pathnames "rescue.lisp" *load-truename*))
(in-package #:lisploop2)

(defun test-opening (shop mode arm)
  (if (eq arm :plain)
      (run-panel shop nil :base)
      (opening-trial shop mode arm)))

(credit-main #'test-opening)
