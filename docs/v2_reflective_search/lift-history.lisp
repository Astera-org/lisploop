;;; How many higher-order equation suggestions from the training
;;; journal would even be visible to a later general solver?
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil *print-pretty* nil *print-case* :downcase)

(defun retained-general (folder steps)
  (with-open-file (src (merge-pathnames "events.sexp" folder))
    (let (kept (n 0) (tries 0) (enough 0) (hits 0))
      (loop for step from 1 to steps for event = (read src)
            for detail = (getf event :details) do
        (assert (= (getf event :step) step))
        (when (eq (getf event :job) :lift)
          (incf tries)
          (when (member :general detail) (incf enough))
          (when (getf detail :general) (incf hits))
          (dolist (form (getf detail :general))
            (incf n)
            (pushnew form kept :test #'equal))))
      (values (nreverse kept) (list tries enough hits n)))))
