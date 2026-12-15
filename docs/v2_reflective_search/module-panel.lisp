;;; Obtain actual task indices through the frozen learner's panel selector.
(load "gates/common.lisp")
(in-package #:lisploop2)
(destructuring-bind (seed n) (mapcar #'parse-integer (cdr sb-ext:*posix-argv*))
  (let ((shop (make-workshop :state (make-agenda :seed seed) :validation (iota-vector n))))
    (format t "~{~d~^ ~}~%" (workshop-panel shop :modules))))
