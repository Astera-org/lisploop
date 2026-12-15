;;; Pay for training trials on demonstrations only. One row per task.
(load (merge-pathnames "input-support.lisp" *load-truename*))
(in-package #:lisploop2)

(defun context-forms (suite)
  (let* ((forms (getf (x7-suite-spec suite nil 1) :forms))
         (ids (make-array (length forms) :initial-element nil)))
    (loop for (nil . fold) in (x7-make-folds suite forms) for f from 0 do
      (dolist (i fold)
        (assert (null (svref ids i)))
        (setf (svref ids i) f)))
    (assert (every #'integerp ids))
    (values forms ids)))

(defun paired-trials (k scope names with params type rows split)
  (let* ((*kernel* (fresh-kernel k))
         (*scope-policy* (and with scope)) (*library* (and with names))
         (tk (read-task 'anonymous params type (subseq rows 0 split)))
         (cases (task-rows (read-task 'anonymous params type (nthcdr split rows))))
         (ledger (make-ledger)))
    (when with
      (setf (kernel-route-policy *kernel*) (copy-table (kernel-route-policy k))))
    (x7-call-with-arm
     (if with :full :cold-p4)
     (lambda ()
       (let* ((*use-problem-memo* :task)
              (out (validation-trial (make-validation :task tk :checks cases) 5000000 ledger)))
         (assert (and (zerop (kernel-offers-refused *kernel*)) (<= (cdr out) 5000000)))
         (list out (ledger-total ledger)))))))

(defun context-trials ()
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* (integer-solvers))
         (cold *kernel*) (*kernel* (fresh-kernel))
         (shard (x7-int-opt "shard" 0)) (n (x7-int-opt "n" 1)))
    (multiple-value-bind (cost memo entries scope) (x7-load-snapshot (x7-opt "snapshot"))
      (declare (ignore memo entries cost))
      (with-open-file (s (x7-opt "out") :direction :output :if-exists :error)
        (dolist (suite '("eclist" "lf250" "1darc-xfer"))
          (multiple-value-bind (forms folds) (context-forms suite)
            (loop for form in forms for idx from 0 for f across folds when (= shard (mod idx n)) do
              (let* ((rows (getf form :rows))
                     (split (- (length rows) (ceiling (length rows) 4)))
                     (params (getf form :params)) (type (getf form :returns)))
                (if (< split 2)
                    (format s "~s~%" (list suite idx f :few))
                    ;; Read into the two independent term tables. No
                    ;; pointer to the original form goes to either solver.
                    (flet ((trial (k with)
                             (paired-trials k scope *library* with params type rows split)))
                      (format s "~s~%" (list suite idx f (trial cold nil) (trial *kernel* t))))))
              (finish-output s))))))))

(when (x7-flag-p "trials") (context-trials))
