;;; Check interactions, not just each dictionary alone. The operations
;;; are ordinary learned entries and the same trial runs in both orders.
(load "gates/common.lisp")
(in-package #:lisploop2)
(let ((tests (merge-pathnames "../../v2/tests/" *load-truename*)))
  (dolist (file '("support.lisp" "synth.lisp" "observations.lisp"))
    (load (merge-pathnames file tests))))
(let ((*print-pretty* nil))
  (dolist (sites '(:root :both))
    (format t "~a cached and independent ~s~%" sites (linked-trial-prices sites)))
  (dolist (g '(nil (first-node) (last-node) (first-node last-node)))
    (let ((w (remove-if (lambda (x) (member x g)) '(first-node last-node))))
      (dolist (without '(nil first-node last-node))
        (format t "~s ~s ~s ~s~%" g w without (staged-consumer-run g w without))))))
