;;; Reuse the same oracle driver and solver settings.
(load "package.lisp")
(in-package #:lisploop2)
(defvar *replay-row*)
(destructuring-bind (cmd policy &rest args) sb-ext:*posix-argv*
  (let ((*replay-row* (ecase (intern (string-upcase policy) :keyword)
                        (:plain nil) (:test :test) (:ask :ask)))
        (sb-ext:*posix-argv* (cons cmd args)))
    (load (merge-pathnames "function-query.lisp" *load-truename*))))
