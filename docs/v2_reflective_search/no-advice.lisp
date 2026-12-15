;;; A scoring-only copy with an unreachable key. The real checkpoint,
;;; its identity and the event journal are never modified.
(load "gates/common.lisp")
(in-package #:lisploop2)
(destructuring-bind (path digest output) (rest sb-ext:*posix-argv*)
  (let* ((*read-eval* nil) (*print-pretty* nil) (state (first (read-forms path))))
    (assert (equal (agenda-identity state) digest))
    (format t "Seed ~d jobs ~d policy ~d~%" (agenda-seed state)
            (agenda-steps state) (length (agenda-policy state)))
    (setf (agenda-identity state) "scoring-only" (agenda-policy state) '((:unreachable . t)))
    (with-open-file (f output :direction :output :if-exists :error)
      (write state :stream f :readably t))))
