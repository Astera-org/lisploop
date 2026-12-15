;;; Compare the same jobs, including every per-row price supplied to a vote.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)
(setf *read-eval* nil)

(defun essential-fields (event)
  (loop for (k v) on event by #'cddr
        unless (member k '(:new-time :cpu :wall :allocated :dynamic :work :counts :total :calls :requirements))
          append (list k v)))

(defun comparable-state (a)
  ;; Inputs have the same signature, but the code digest differs. Preserve
  ;; prices, votes, policies and pending work. Only the transient records
  ;; that accelerate the next vote and the costs of the jobs may differ.
  (setf (agenda-identity a) nil (agenda-wall a) 0d0 (agenda-cpu a) 0d0
        (agenda-ledger a) (make-ledger) (agenda-statistics a) nil)
  (when (agenda-campaign a) (setf (campaign-columns (agenda-campaign a)) nil))
  (let ((p (agenda-module-price a)))
    (when p (setf (caar p) nil (fourth p) nil)))
  a)

(defun same-counters (a b)
  ;; Ledger differences are alists in insertion order. The first
  ;; sighting of a category can move, even in an earlier job.
  (flet ((by-name (c)
           (assert (= (length c) (length (remove-duplicates c :key #'car))))
           (sort (copy-list c) #'string< :key #'car)))
    (equal (by-name a) (by-name b))))

(defun paired-events (name left right)
  (let ((old (first (read-forms (merge-pathnames "state.sexp" left))))
        (new (first (read-forms (merge-pathnames "state.sexp" right)))))
    (assert (= (agenda-steps old) (agenda-steps new)))
    (with-open-file (l (merge-pathnames "events.sexp" left))
      (with-open-file (r (merge-pathnames "events.sexp" right))
        (loop with old-cost = 0 with new-cost = 0
              for i from 1 to (agenda-steps old) for a = (read l) for b = (read r)
              for d = (getf b :details)
              do (assert (and (= i (getf a :step)) (equalp (essential-fields a) (essential-fields b))))
                 (assert (= (incf old-cost (getf a :work)) (getf a :total)))
                 (assert (= (incf new-cost (getf b :work)) (getf b :total)))
                 (when (not (member (getf b :job) '(:campaign :ablate)))
                   (assert (and (= (getf a :work) (getf b :work))
                                (same-counters (getf a :counts) (getf b :counts))
                                (same-counters (getf a :calls) (getf b :calls))
                                (same-counters (getf a :requirements) (getf b :requirements)))))
                 (x5-row *standard-output* name i (getf b :job) (getf d :mode)
                         (getf a :work) (getf b :work) (- (getf a :work) (getf b :work))
                         (x5-paid a :solve) (x5-paid b :solve)
                         (x5-paid a :price-hit) (x5-paid b :price-hit)
                         (x5-paid a :price-miss) (x5-paid b :price-miss)
                         (x5-paid b :price-calls) (getf d :uses 0)
                         (x5-paid a :nominate) (x5-paid b :nominate))
              finally (assert (and (null (read l nil nil)) (null (read r nil nil))
                                   (= old-cost (ledger-total (agenda-ledger old)))
                                   (= new-cost (ledger-total (agenda-ledger new))))))))
    (assert (equalp (comparable-state old) (comparable-state new)))))

(x5-row *standard-output* 'run 'step 'job 'mode 'before 'after 'saving 'old-solve 'solve
        'old-hit 'hit 'old-miss 'miss 'calls 'used 'old-nominate 'nominate)
(loop for (name a b) on (rest sb-ext:*posix-argv*) by #'cdddr
      do (paired-events name (pathname a) (pathname b)))
