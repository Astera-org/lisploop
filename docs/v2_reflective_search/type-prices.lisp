;;; Measured calls without the type profiler. Both the old and new
;;; search use this driver. Each attempt has a separate ledger.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil *print-case* :downcase *print-pretty* nil
      *print-length* nil *print-level* nil)

(defun time-types (run case id)
  (let* ((task (validation-task case)) (bill (make-ledger)) (judge (make-ledger))
         (*search* (make-search-state :ledger bill)) (q (root-problem task (task-rows task)))
         (names (witness-operators q))
         (result (forest-search q names bill 1250000 :max-size 12))
         (answer (witness-result-program result)))
    (when answer (assert (fits-rows-p answer task (task-rows task))))
    (x5-row t run id (length names) (witness-result-status result)
            (x5-assess answer task (validation-checks case) judge)
            (ledger-total bill) (ledger-total judge) (ledger-count bill :outside)
            (ledger-count bill :context-test) (witness-result-candidates result)
            (witness-result-classes result) (witness-result-rows result)
            (and answer (term->sexp answer)))))

(destructuring-bind (root run)
    (rest sb-ext:*posix-argv*)
  (let* ((cl-user::*gates-directory* (merge-pathnames "v2/gates/" root))
         (*kernel* (fresh-kernel)) (*library* nil) (*use-scope-guards* nil)
         (a (first (read-forms (supply-path (concatenate 'string "../" run "/h01.sexp")))))
         (questions (x5-validation)))
    (assert (= 192 (length questions)))
    (dolist (e (agenda-entries a)) (define-entry (form-entry e)))
    (setf *library* (agenda-composed a))
    (assert (equal (active-library) *library*))
    (x5-row t 'run 'id 'names 'status 'verdict 'search 'judge 'outside 'tests
            'candidates 'classes 'rows 'program)
    (dotimes (i (length questions))
      (time-types run (svref questions i) i))))

