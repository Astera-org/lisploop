;;; Same formal unknowns. Three kinds of application. No program data
;;; from the question is read by the solver except in --truth mode.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(defvar *only-demand-tools* t)
(load (merge-pathnames "demand-check.lisp" *load-truename*))
(defparameter *joint-left* '((at 2) (length 1) (+ 2) (- 2)))
(defparameter *joint-right* '(+ - * / mod = < if try))

(defun experiment-task (row key)
  (read-task 'anonymous '((xs (:seq :int)) (y :int)) (if (eq :each (getf row :kind)) '(:seq :int) :int)
             (getf row key)))

(defun experiment-slots (kind)
  (let* ((s (var 's :int)) (x (var 'x :int)) (xs (var 'xs '(:seq :int))) (y (var 'y :int))
         (i (var 'i :int)) (first (hole '?start :int)) (next (hole '?step :int))
         (fn (lam (list s x) next))
         (body (ecase kind
                 (:fold (app 'fold first fn xs))
                 (:call (app 'call fn first y))
                 (:each (app 'tabulate (app 'length xs)
                             (lam (list i) (app 'call fn first (app 'at xs i)))))))
         (nums (list (const 0 :int) (const 1 :int))))
    (values body first next (cons xs nums) (list* s x nums))))

(defun joint-truth (row)
  (multiple-value-bind (context a b) (experiment-slots (getf row :kind))
    (let* ((start (parse-term (getf row :left) '((xs :seq :int)) :int))
           (step (parse-term (getf row :right) '((s . :int) (x . :int)) :int))
           (term (substitute-term context (list (cons a start) (cons b step)))))
      (assert (= (getf row :size) (+ (term-size start) (term-size step))))
      (loop for key in '(:rows :test :wide) for n in '(16 96 96)
            for task = (experiment-task row key) do
        (assert (= n (length (task-rows task))))
        (assert (fits-rows-p term task (task-rows task)) () "Different result for ~a ~a ~a"
                (getf row :id) (getf row :kind) key)))))

(defun experiment-problem (task context slot)
  (%make-problem :label "experiment" :type :int :hole slot
                 :requirement (app '= context (var 'expected (term-type context)))
                 :rows (loop for r in (task-rows task) collect
                         (acons 'expected (cdr r) (row-environment task r)))))

(defun independent-start-p (tm rows memo ledger)
  (let ((values
          (map 'simple-vector
               (lambda (env)
                 (multiple-value-bind (v n) (run-term tm env)
                   (charge ledger :index (max 1 n))
                   (when (fuel-out-p v) (throw 'forest-limit :fuel))
                   v)) rows)))
    ;; Each context demands the first expression on the original
    ;; arguments at least once, without catching its failure.
    (unless (or (some #'fault-p values) (gethash values memo))
      (setf (gethash values memo) t))))

(defun for-start (tm frame first ledger)
  ;; Share type closure and step grammar. Only the decision tree
  ;; for the instantiated requirement must be fresh.
  (let* ((f (copy-demand-frame frame))
         (p (copy-problem (demand-frame-problem frame)))
         (test (substitute-term (problem-requirement p) (list (cons first tm)))))
    (charge ledger :index)
    (setf (problem-requirement p) test (demand-frame-problem f) p
          (demand-frame-tests f) (list (cons (cons nil test) (make-demand-test))))
    f))

(defun separate-trials (open first step-inputs starts bound ledger budget merge)
  (let* ((trial (make-demand-trial)) (bill (ledger-total ledger))
         (memo (make-hash-table :test 'equalp))
         (graph (make-forest :ledger ledger :retain-faults t))
         (frame (make-demand-frame :trial trial :ledger ledger :problem open :inputs step-inputs :graph graph :retain t))
         (test (problem-requirement open)) (live nil) (tail nil) (added 0))
    (setf (demand-trial-status trial)
          (catch 'forest-limit
            (with-work-limit (ledger budget :cutoff)
              ;; One-time setup. Validate the common context using a
              ;; typed dummy. No solve uses the dummy as an observation.
              (let ((template (copy-problem open)))
                (setf (problem-requirement template) (substitute-term test (list (cons first (const 0 :int))))
                      (demand-frame-problem frame) template)
                (prepare-demands frame *joint-right* bound)
                (setf (demand-frame-problem frame) open))
              (loop for n from 2 to bound do
                (setf (demand-trial-level trial) n)
                (loop for tm = (first starts) while (and tm (< (term-size tm) n)) do
                  (pop starts)
                  (charge ledger :generate)
                  (when (or (not merge) (independent-start-p tm (problem-rows open) memo ledger))
                    (let ((part (list (cons tm (for-start tm frame first ledger)))))
                      (if tail (setf (cdr tail) part) (setf live part))
                      (setf tail part)
                      (incf added))))
                (loop for (tm . f) in live do
                  (charge ledger :deepen)
                  (when (demand-level f (- n (round (term-size tm))))
                    (setf (demand-trial-bindings trial) (acons first tm (demand-trial-bindings trial))
                          (demand-trial-cost trial) n)
                    (return))
                  finally (return nil))
                when (demand-trial-bindings trial) return :fit
                finally (return :miss)))))
    (setf (demand-trial-work trial) (- (ledger-total ledger) bill))
    (values trial graph added)))

(defun experiment-score (task tm bill)
  (if tm
      (loop for row in (task-rows task)
            count (multiple-value-bind (v work) (run-term tm (row-environment task row))
                    (charge bill :judge (max 1 work))
                    (cell= v (cdr row))))
      0))

(defun joint-case (row method starts bound budget)
  (let* ((task (experiment-task row :rows)) (ledger (make-ledger)) (judge (make-ledger)))
    (multiple-value-bind (body a b l r) (experiment-slots (getf row :kind))
      (multiple-value-bind (trial graph added)
          (if (member method '(:serial :distinct))
              (separate-trials (experiment-problem task body b) a r starts bound ledger budget (eq method :distinct))
              (demand-search (experiment-problem task body a) l (mapcar #'car *joint-left*) bound ledger budget
                             :retain (eq method :joint) :companions (list (list b r *joint-right*))))
        (let* ((assignment (demand-trial-bindings trial)) (term (and assignment (substitute-term body assignment)))
               (one (cdr (assoc a assignment))) (two (cdr (assoc b assignment))))
          (assert (<= (ledger-total ledger) budget))
          (assert (eq (not (null assignment)) (eq (demand-trial-status trial) :fit)))
          (when term
            (assert (= (demand-trial-cost trial) (+ (term-size one) (term-size two))))
            (assert (= 16 (experiment-score task term judge))))
          (x5-row t (getf row :id) (getf row :kind) (getf row :size) method
                  (demand-trial-status trial) (demand-trial-level trial) (or (demand-trial-cost trial) 0)
                  (ledger-total ledger) (demand-trial-tested trial) (or added 0)
                  (demand-trial-observed trial) (demand-trial-closed trial)
                  (forest-links graph) (forest-splits graph) (forest-calls graph)
                  (experiment-score (experiment-task row :test) term judge)
                  (experiment-score (experiment-task row :wide) term judge)
                  (ledger-total judge) one two))))))

(defun run-joint-cases (path start stride cap &optional link-bound)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil)
         (rows (read-forms path)) (bound 10)
         (budget (parse-integer cap)) (*forest-limit* (if link-bound (parse-integer link-bound) *forest-limit*)))
    (when (zerop budget)
      (mapc #'joint-truth rows)
      (format t "All ~d programs matched 208 observations each.~%" (length rows))
      (return-from run-joint-cases))
    (let ((starts (direct-syntax (nth-value 3 (experiment-slots :fold)) *joint-left* :int (1- bound))))
      (x5-row t 'id 'kind 'size 'method 'status 'level 'price 'work 'tests 'starts 'read 'closed
              'links 'splits 'calls 'near 'wide 'judge 'first 'second)
      (dolist (row rows)
        (when (= (mod (1- (getf row :id)) (parse-integer stride)) (parse-integer start))
          (dolist (method '(:joint :reset :serial :distinct))
            (joint-case row method starts bound budget)
            (finish-output)))))))

(apply #'run-joint-cases (rest sb-ext:*posix-argv*))
