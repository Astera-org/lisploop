;;; Direct primitive programs, in a different process from any learner.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(in-package #:lisploop2)

(defun reference-rows (programs forms)
  (assert (= (length forms) (length programs)))
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (cells 0) (n 0))
    (loop for (id expr) in programs for form in forms for tk = (examples-from form)
          for env = (loop for v in (task-params tk) collect (cons (term-head v) (term-type v)))
          for tm = (parse-term expr env (task-returns tk)) do
            (assert (= id (task-name tk)))
            (loop for row in (task-rows tk) for i from 0 do
              (multiple-value-bind (v work) (run-term tm (row-environment tk row) :fuel 50000000)
                (assert (cell= v (cdr row)) () "Task ~d row ~d ~s got ~s expected ~s" id i tm v (cdr row))
                (incf n) (incf cells (1+ work)))))
    (format t "~d tasks ~d rows matched at cost ~d~%" (length programs) n cells)))

(let ((programs (read-forms (second sb-ext:*posix-argv*))))
  (dolist (p (cddr sb-ext:*posix-argv*)) (reference-rows programs (read-forms p))))
