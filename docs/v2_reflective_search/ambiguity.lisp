;;; A held-out input splits the target class into its distinct predictions.
;;; This script receives no expected output for that input.
(in-package #:lisploop2)

(defun varied-closures (tasks ledger)
  (let ((types (remove-duplicates (loop for tk in tasks append
                                  (loop for x in (task-params tk) when (fn-type-p (term-type x))
                                        collect (term-type x))) :test #'equal)))
    (loop for type in types for vars = (fresh-binders (second type) 0 nil)
          for envs = (made-up-rows vars 32)
          for cols = (loop for v in vars
                           collect (map 'simple-vector (lambda (env) (cdr (assoc (term-head v) env))) envs))
          for terms = (probe-closures type cols ledger :budget 1000000)
          do (assert terms)
             (charge ledger :pool (+ (length terms) (* 32 (length vars))))
          collect (cons type (map 'simple-vector (lambda (term) (make-closure term nil)) terms)))))

(defun challenge-rows (task pool)
  (let ((rows (task-probe-rows task 16)) (state (sb-ext:seed-random-state 2026121351)))
    (when pool
      (loop for v in (task-params task) for choices = (cdr (assoc (term-type v) pool :test #'equal))
            when choices do (dolist (env rows)
                              (setf (cdr (assoc (term-head v) env))
                                    (svref choices (random (length choices) state))))))
    rows))

(defun explain-row (task env)
  (loop for v in (task-params task) for val = (cdr (assoc (term-head v) env))
        collect (if (fnval-p val)
                    (let ((name (fnval-name val)))
                      (assert (and (consp name) (null (second name))))
                      (cons 'code (rest (term->sexp (first name)))))
                    val)))

(defun frozen-evidence (p names bound graph)
  (let ((ledger (forest-ledger graph)))
    (multiple-value-bind (bank nodes) (first-quotient graph p names 0)
      (unless (forest-supported-p bank) (throw 'forest-limit :unsupported))
      ;; Complete the level, including derivations after any first fit.
      (unless (eq :done (raw-enumerate bank bound ledger (remaining-work ledger most-positive-fixnum)))
        (throw 'forest-limit :cutoff))
      (gethash (lookup bank (vector (svref (problem-target p) 0)) (problem-type p)) nodes))))

(defun charge-evaluation (tm env ledger)
  (multiple-value-bind (v work) (run-term tm env)
    (charge ledger :probe (1+ work))
    v))

(defun separate-predictions (g q p size task answer probe)
  ;; Split by the prediction first. All the work spent splitting a
  ;; prediction we already know we agree with can be avoided.
  (let* ((ledger (forest-ledger g)) (value (charge-evaluation answer probe ledger))
         (leaves (loop for v in (task-params task) collect (cons v (vector (cdr (assoc (term-head v) probe)))))))
    (unless (status-p value)
      (dolist (other (nth-value 1 (split-quotient g q 0 leaves value size)))
        (unless (cell= (derivations-value other) value)
          (let ((seen '(0)))
            (loop while other for rival = (forest-program other)
                  for r = (witness-mismatch rival (problem-leaves p) (problem-target p) ledger)
                  do (cond
                       ((null r)
                        (let ((alt (charge-evaluation rival probe ledger)))
                          (when (and (not (status-p alt)) (not (cell= value alt)))
                            (assert (<= (term-size rival) (term-size answer)))
                            (return-from separate-predictions
                              (list (term->sexp rival) (explain-row task probe) value alt)))))
                       ((member r seen) (throw 'forest-limit :unverified))
                       (t (push r seen)
                          (setf other (split-quotient g other r (problem-leaves p)
                                                     (svref (problem-target p) r) size))))
                  when (null r) do (return))))))))

(defun ambiguity (task tm available cap pool)
  (let* ((*search* (make-search-state)) (*use-scope-guards* nil)
         (ledger (make-ledger)) (g (make-forest :ledger ledger :visit (constantly nil)))
         (p (root-problem task (task-rows task))) (size (floor (term-size tm)))
         (extra (min available (floor cap 4)))
         (status
           (catch 'forest-limit
             (with-work-limit (ledger extra :cutoff)
               (charge ledger :probe (* 16 (length (task-params task))))
               (let ((node (frozen-evidence p (witness-operators p) size g)))
                 (cond ((null node) :absent)
                       (t (or (loop for env in (challenge-rows task pool)
                                    thereis (separate-predictions g node p size task tm env))
                              :none))))))))
    (assert (<= (ledger-total ledger) extra))
    (list (if (listp status) :rival status) (ledger-total ledger)
          (forest-links g) (forest-splits g) (forest-calls g) (and (listp status) status))))

(defun ambiguity-header ()
  (x5-row t 'sample 'id 'mode 'status 'search 'answer 'decision 'extra 'links 'splits 'calls 'rival))

(defun ambiguity-test (task p sample i search cap &optional fresh)
  (dolist (mode (if fresh '(:sample :functions) '(:sample)))
    (let ((result (if p (ambiguity task p (- cap search) cap (and (eq mode :functions) fresh))
                      '(:skip 0 0 0 0 nil))))
      (apply #'x5-row t sample i mode (if p 'solved 'miss) search (and p (term->sexp p)) result))))
