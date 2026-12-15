;;; Load the same fixture against the two frozen implementations.
(load "gates/common.lisp")
(in-package #:lisploop2)
(let ((tests (merge-pathnames "../../v2/tests/" *load-truename*)))
  (dolist (file '("support.lisp" "synth.lisp" "observations.lisp"))
    (load (merge-pathnames file tests))))
(format t "Cached and independent responses, both orders~%")
(dolist (order (linked-trial-prices))
  (format t "~s~%" order))
