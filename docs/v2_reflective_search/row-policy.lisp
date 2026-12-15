;;; Run the same finite-language and restart checks under each policy.
(load "package.lisp")
(in-package #:lisploop2)
(defvar *replay-row*)
(destructuring-bind (invocation name study &rest args) sb-ext:*posix-argv*
  (assert (member study '("demand-check" "retained-check" "retained-invalidation"
                          "joint-check" "row-proof" "row-tasks" "row-cost") :test #'equal))
  (let ((*replay-row* (cond ((string= name "plain") nil)
                            ((string= name "test") :test)
                            ((string= name "ask") :ask)
                            (t (error "Bad policy"))))
        (sb-ext:*posix-argv* (cons invocation args)))
    (load (merge-pathnames (concatenate 'string study ".lisp") *load-truename*))))
