;;; A trace leaving the finite accumulator panel of MAKE-PROBE-GRID-FOLD.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defvar *only-demand-tools* t)
(load (merge-pathnames "demand-check.lisp" *load-truename*))

(defun panel-total (xs)
  (let ((s 0))
    (dolist (x xs s) (setf s (+ x (floor (1+ s) (length xs)))))))

(defun off-panel-rows ()
  ;; The size of the state panel is the point of this constructed
  ;; counterexample. No claim about sampling from a task distribution.
  (let* ((items '(-5 -2 0 2 4 7))
         (rows (loop for a in items append
                (loop for b in items append
                 (loop for c in items append
                  (loop for d in items for xs = (list a b c d)
                        for answer = (panel-total xs) when (<= -1 answer 2)
                          collect (list (list xs) answer)))))))
    (loop for k below 16 collect (nth (floor (* k (length rows)) 16) rows))))

(defun compare-with-grid ()
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+ / length))
         (*constants* '((:int 0 1))) (*use-evidence* nil) (*max-size* 8)
         (*use-problem-memo* nil) (*vocabulary* nil)
         (bill (make-ledger)) (*search* (make-search-state :ledger bill))
         (data (off-panel-rows))
         (task (read-task 'panel '((xs (:seq :int))) :int data))
         (parent (root-problem task (task-rows task)))
         (leaf (first (problem-leaves parent))) (xs (car leaf))
         (s (var 's :int)) (x (var 'x :int))
         (one (const 1 :int))
         (body (app '+ x (app '/ (app '+ s one) (app 'length xs))))
         (sub (let ((*stepping* parent)) (make-probe-grid-fold parent xs (cdr leaf) s x)))
         (leaves (append (mapcar #'car (problem-leaves sub)) (list (const 0 :int) one)))
         (terms (direct-syntax leaves '((+ 2) (/ 2) (length 1)) :int *max-size*))
         (solutions 0) (colliding 0) (direct (make-ledger)) best)
    (format t "given ~s~%probes ~s~%aliases ~s and ~s~%spellings ~d grid ~d~%" data
            (remove-duplicates (coerce (cdar (problem-leaves sub)) 'list)) x body (length terms) (problem-n sub))
    (flet ((same (tm)
             (every (lambda (env) (cell= (run-term tm env) (run-term x env))) (row-environments sub))))
      (assert (same body))
      ;; Count all the spellings which solve the actual requirement.
      ;; Charge the comparison only through its first success.
      (loop for tm in terms do
        (loop for (start . test) in (problem-variants sub)
              for program = (fill-example test (problem-hole sub) tm) do
          (when (every (lambda (env)
                         (multiple-value-bind (value cost) (run-term program env)
                           (unless best (charge direct :check (max cost 1)))
                           (eq value t))) (problem-rows sub))
            (incf solutions)
            (when (same tm) (incf colliding))
            (unless best (setf best (list start tm (term-size tm))))))))
    (format t "complete solutions ~d colliding ~d first ~s VM through first ~d~%" solutions colliding best
            (ledger-total direct))
    (loop repeat 10000 until (or (closed-p sub) (>= (ledger-total bill) 500000000)) do
      (step-problem sub 500000000))
    (format t "grid solution ~s exhausted ~s tries ~d work ~s~%" (problem-solution sub)
            (problem-exhausted sub) (problem-tries sub) bill)
    (loop for retain in '(nil t) for ledger = (make-ledger) do
      (multiple-value-bind (trial forest) (demand-search sub leaves *grammar* *max-size* ledger 500000000 :retain retain)
        (format t "retain ~s ~s ~s~%~s~%" retain trial (forest-summary forest) ledger)
        (finish-output)))))

(defvar *only-gap-tools* nil)
(unless *only-gap-tools* (compare-with-grid))
