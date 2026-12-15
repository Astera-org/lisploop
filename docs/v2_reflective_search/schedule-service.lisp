;;; Fixed-state intervention on a separate 192-task validation stream.
;;; Each task sees the original active dictionaries and no learned
;;; controllers. The matched kernels share no accepted program state.
(defvar cl-user::*load-isolated-only* t)
(load (merge-pathnames "isolated.lisp" *load-truename*))
(in-package #:lisploop2)

(defun read-schedule-validation (fname)
  (loop for row in (read-forms fname) for task = (examples-from row)
        for checks = (task-rows (examples-from row :judging))
        do (assert (and (= 32 (length (task-rows task))) (= 200 (length checks))
                        (not (getf row :held-out)) (not (getf row :made-from))))
        collect (make-validation :task task :checks checks)))

(defun study-timing (out data tag file identity cap)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil)
         (*use-order-transport* t) (*use-degree-transport* t)
         (*use-packed-witnesses* t) (*stage-witnesses* t)
         (*refine-requirements* :select) (*open-calls* (when (find (char tag 0) "of") :branch))
         (a (first (read-forms file)))
         (panel (read-schedule-validation data))
         (shop (x5-workshop (parse-integer tag :start 1) identity 24 24 5000000 1000000 a))
         (*library* (deployed-names a)) (bill (make-ledger))
         (*callback-meter* (make-ledger)) (*demand-meter* (make-ledger)))
    (assert (and (eq a (workshop-state shop)) (= (length panel) 192)))
    (multiple-value-bind (rows calls width)
        (scoped-trial a panel cap nil bill)
      (assert (and (zerop (kernel-offers-refused *kernel*))
                   (zerop (ledger-count *callback-meter* :unverified))
                   (zerop (ledger-count *demand-meter* :unverified))))
      (loop for (verdict . paid) in rows for i from 0 do
        (x5-row out tag cap i verdict paid width (x5-names (when (eq verdict :checked) (pop calls)))))
      (assert (null calls))
      (finish-output out))))

(destructuring-bind (data dest &rest checks) (rest sb-ext:*posix-argv*)
  ;; Keep the validation tasks, which contain interned variables, local
  ;; to a single read of the active kernel.
  (with-open-file (out dest :direction :output :if-exists :error)
    (x5-row out 'run 'cap 'id 'verdict 'paid 'width 'calls)
    (loop for (tag file hash) on checks by #'cdddr do
      (dolist (cap '(1000000 5000000))
        (study-timing out data tag file hash cap))
      (sb-ext:gc :full t))))
