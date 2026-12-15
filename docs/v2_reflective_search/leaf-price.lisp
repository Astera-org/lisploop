;;; Run from an archived or current kernel. Reuse the same trial in both.
(load "load.lisp")
(in-package #:lisploop2)
(let ((tests (merge-pathnames "../../v2/tests/" *load-truename*)))
  (dolist (file '("support.lisp" "kernel.lisp")) (load (merge-pathnames file tests))))
(let ((*print-pretty* nil))
  (format t "leaf | size | code | baseline | reused | evidence | underdetermined~%")
  (dolist (row (memo-leaf-prices))
    (format t "~{~s~^ | ~}~%" row)))
