;;; Data-only adapter for X5, X6 and counterexample experiments.
;;; The acquisition and final scoring interfaces never return one another's rows.
(in-package #:lisploop2)

(defun supply-path (name)
  (merge-pathnames (concatenate 'string "results/tasks/" name) cl-user::*gates-directory*))

(defun examples-from (form &optional (key :rows))
  (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form key)))

(defun library-supply ()
  (read-forms (supply-path "library-supply.sexp")))

(defun recovery-data ()
  "Return the given task, a finite oracle, and an independent admission sample."
  (loop for form in (library-supply)
        collect (list (examples-from form) (task-rows (examples-from form :more-rows))
                      (task-rows (examples-from form :judging)))))

(defun recovery-tests ()
  (loop for form in (library-supply)
        collect (cons (getf form :name) (task-rows (examples-from form :held-out)))))

(defun accepted-refinement (result)
  (when (eq (refinement-status result) :consistent)
    (outcome-program (refinement-outcome result))))


;;; The fitting and oracle rows also used by X6. The independent final
;;; tests never participate in collecting alternatives or type inference.
(defun x6-instances (ledger)
  (loop for (original oracle judge) in (recovery-data) for id from 0
        for tk = (let ((task (copy-task original))) (setf (task-name task) id) task)
        for result = (solve-with-counterexamples tk oracle :budget 5000000 :ledger ledger)
        for tm = (accepted-refinement result)
        when (and tm (null (check-sample tm tk judge ledger)))
          collect (accepted-instance :task tk :program tm :checks (append oracle judge))))

(defun learn-supply-options (ledger &key (mode :wider) (typing ledger))
  (let ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*use-problem-memo* nil))
    (compressed-options (x6-instances ledger) ledger typing mode)))

