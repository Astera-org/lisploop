;;; Capture the actual returned program at the decision boundary. Run
;;; again uninstrumented and require identical verdict, paid work and calls.
(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(defun timing-case (data tag file identity task-id)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil)
         (*use-order-transport* t) (*use-degree-transport* t)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (*refine-requirements* :select) (*open-calls* (when (find (char tag 0) "of") :branch))
         (a (first (read-forms file)))
         (row (nth (parse-integer task-id) (read-forms data)))
         (task (examples-from row)) (checks (task-rows (examples-from row :judging)))
         (panel (list (make-validation :task task :checks checks)))
         (shop (x5-workshop (parse-integer tag :start 1) identity 24 24 5000000 1000000 a))
         (*library* (deployed-names a))
         (solve #'solve-once))
    (assert (and (eq a (workshop-state shop)) (= (length checks) 200)))
    (dolist (cap '(1000000 5000000))
      (let ((last nil) (trial nil))
        (unwind-protect
            (progn
              (setf (symbol-function 'solve-once)
                    (lambda (&rest args) (setf last (apply solve args))))
              (setf trial (multiple-value-list (scoped-trial a panel cap nil (make-ledger)))))
          (setf (symbol-function 'solve-once) solve))
        (assert (and last (equal trial (multiple-value-list (scoped-trial a panel cap nil (make-ledger))))))
        (let* ((program (outcome-program last)) (*print-pretty* nil)
               (errors (when program
                         (count-if (lambda (r) (not (cell= (cdr r) (run-term program (row-environment task r)))))
                                   checks))))
          (x5-row *standard-output* tag cap task-id (caaar trial) (cdaar trial)
                  (outcome-winner last) (outcome-evidence last) errors
                  (and program (term->sexp program))))))))

(apply #'timing-case (rest sb-ext:*posix-argv*))
