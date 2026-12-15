;;; Give the solver a finite oracle. Keep scoring outside the loop.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(defvar *only-recurrence-tools* t)
(load (merge-pathnames "recurrences.lisp" *load-truename*))

(defun feedback-truth (f)
  (rec-truth f)
  (let* ((task (rec-task f :oracle))
         (params (getf f :params))
         (env (if params (loop for (name type) in params collect (cons name type)) '((xs :seq :int))))
         (body (if params (getf f :body) (list 'fold (getf f :start) (list 'lambda '(s x) (getf f :body)) 'xs)))
         (tm (parse-term body env (task-returns task))))
    (assert (= 64 (length (task-rows task))))
    (assert (fits-rows-p tm task (task-rows task)))))

(defun contradicted (rows)
  (count-if-not (lambda (r)
                  (loop for arg in (car r) thereis
                        (or (cell= (cdr r) arg)
                            (and (simple-vector-p arg) (find (cdr r) arg :test #'cell=))))) rows))

(defun feedback-trial (f method mode budget)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-problem-memo* :task)
         (*work-by-reader* (make-array 9 :initial-element 0))
         (*refine-requirements* method) (*demand-meter* (make-ledger))
         (bill (make-ledger)) (judge (make-ledger))
         (task (rec-task f :rows)) (oracle (task-rows (rec-task f :oracle)))
         (trial (solve-with-counterexamples task oracle :mode mode :reuse t :budget budget :ledger bill))
         (out (refinement-outcome trial)) (p (and out (outcome-program out)))
         (status (refinement-status trial)) (rows (refinement-examples trial)))
    (assert (and (<= (ledger-total bill) budget)
                 (or (getf f :params) (zerop (contradicted (task-rows task)))) (= 16 (length (task-rows task)))
                 (= (length (task-rows (refinement-task trial))) (+ 16 (length rows)))
                 (subsetp rows oracle)))
    (flet ((check (sample)
             (if p
                 (loop for r in sample
                       count (multiple-value-bind (y work) (run-term p (row-environment task r))
                               (charge judge :judge (max 1 work)) (cell= (cdr r) y)))
                 0)))
      (let ((pool (check oracle)) (near (check (task-rows (rec-task f :test))))
            (far (check (task-rows (rec-task f :wide)))))
        (when (eq :consistent status)
          (assert (and p (= pool 64) (eq (outcome-status out) :solved)
                       (fits-rows-p p task (task-rows (refinement-task trial))))))
        (x5-row t (getf f :group) (getf f :id) method mode status (and out (outcome-status out))
                (length rows) (refinement-rounds trial) (contradicted rows) (contradicted oracle)
                (ledger-total bill) (ledger-count bill :oracle) (ledger-count *demand-meter* :selected)
                (ledger-count *demand-meter* :hit) pool near far (ledger-total judge) (and p (term->sexp p)))))))

(defun feedback-run (path part count cap &rest arms)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (forms (read-forms path)) (budget (parse-integer cap)))
    (assert (= (if (getf (first forms) :params) 160 128) (length forms)))
    (if (zerop budget)
        (progn
          (mapc #'feedback-truth forms)
          (format t "~d references validated on 272 rows each.~%" (length forms)))
        (progn
          (x5-row t 'block 'id 'method 'mode 'status 'final 'extra 'rounds 'violations 'possible
                  'cost 'queries 'selected 'hit 'pool 'near 'far 'judge 'program)
          (loop for f in forms
                when (= (mod (1- (getf f :id)) (parse-integer count)) (parse-integer part)) do
            (dolist (name arms)
              (dolist (mode '(:single :sequential :counterexample))
                (feedback-trial f (intern (string-upcase name) :keyword) mode budget)))
            (finish-output))))))

(apply #'feedback-run (cdr sb-ext:*posix-argv*))
