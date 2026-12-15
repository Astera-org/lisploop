;;; Inspect every change of verdict against ordinary joint search.
;;; Instrument the same call as in timing-case and check the recorded
;;; verdict and work before printing the candidate and its rival.
(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(defun inspect-step (tag key a row id cap mode verdict paid)
  (let* ((*observe-steps* mode) (task (examples-from row))
         (checks (task-rows (examples-from row :judging)))
         (panel (list (make-validation :task task :checks checks)))
         (solve #'solve-once) last result)
    (unwind-protect
         (progn
           (setf (symbol-function 'solve-once)
                 (lambda (&rest args) (setf last (apply solve args))))
           (setf result (first (scoped-trial a panel cap nil (make-ledger)))))
      (setf (symbol-function 'solve-once) solve))
    (assert (and last (= (length checks) 200) (eq verdict (car result)) (= paid (cdr result))))
    (let* ((program (outcome-program last)) (other (outcome-rival last)) (*print-pretty* nil))
      (flet ((mistakes (p)
               (when p
                 (count-if (lambda (r) (not (cell= (cdr r) (run-term p (row-environment task r)))))
                           checks))))
        (x5-row *standard-output* tag key cap id (or mode :ordinary) verdict paid
                (outcome-status last) (outcome-winner last) (outcome-evidence last)
                (mistakes program) (and program (term->sexp program))
                (mistakes other) (and other (term->sexp other)))))))

(defun inspect-steps (questions tests)
  (let* ((panel (read-forms questions)) (*use-order-transport* t) (*use-degree-transport* t)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (*refine-requirements* :select) (*open-calls* :branch))
    (x5-row *standard-output* 'tag 'key 'cap 'id 'mode 'verdict 'paid 'status 'winner 'bits
            'errors 'answer 'mistakes 'rival)
    (loop for (tag key file identity requests) in (read-forms tests) do
      (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil)
             (a (first (read-forms file)))
             (shop (x5-workshop (parse-integer tag :start 1) identity 24 24 5000000 1000000 a))
             (*library* (deployed-names a)))
        (assert (eq a (workshop-state shop)))
        (loop for (id cap mode verdict paid) in requests do
          (inspect-step tag key a (nth id panel) id cap mode verdict paid))))))

(apply #'inspect-steps (rest sb-ext:*posix-argv*))
