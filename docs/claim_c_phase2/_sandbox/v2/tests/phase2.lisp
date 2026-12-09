(in-package #:lisploop2)

;;; Phase 2 contract tests for within-task topological unification:
;;;   2.1 Unified CHART-ROUTE: scalar bottleneck & diamond shared-wire cuts + *CHART-READINGS* & :LANDMARKS
;;;   2.2 TABULATE-ROUTE: shared LENGTH-PROBLEM (no duplicate length search), cross-space AT pullbacks,
;;;       and well-founded (:row positions) 1-step & iterated stride endomaps
;;;   2.3 REORIENT + LAW: automatic probe-table discovery of :PREFIX / :CONCAT binary quotients,
;;;       isolated 1-parameter clique banks, and non-local invertible dual charts (Phi, Psi).

(deftest test-phase2-chart-route-bottlenecks-and-readings
  ;; 1. Diamond shared-wire cut on 24 rows: Y = tabulate(Z + 1, i -> Z - i) where Z = count_pos(inc_all(xs))
  (with-fresh-library
    (define-function 'p2-inc-all '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (define-function 'p2-count-pos '(s) (list (seq-of :int))
      '(length (where (length s) (lambda (i) (< 0 (at s i))))))
    (let* ((*library* '(p2-inc-all p2-count-pos))
           (rng (sb-ext:seed-random-state 20261208))
           (rows (loop repeat 24
                       for xs = (loop repeat (+ 2 (random 4 rng)) collect (- (random 9 rng) 4))
                       for z = (count-if #'plusp (mapcar #'1+ xs))
                       collect (list (list xs) (loop for i to z collect (- z i)))))
           (task (read-task 'p2-diamond '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 2000000)))
      (check-equal :solved (outcome-status out))
      (check-equal #(3 2 1 0) (run-on (outcome-program out) task #(0 1 -5 2))))
    ;; 2. Reflected *CHART-READINGS* + :LANDMARKS root->positions pullback via PROBLEM-HOME
    (let* ((*library* '())
           (*chart-readings* (make-hash-table :test 'equal))
           (rng (sb-ext:seed-random-state 20261209))
           (rows (loop repeat 6
                       collect (let* ((xs (make-array 10 :initial-element 0))
                                      (ys (make-array 10 :initial-element 0))
                                      (l (+ 1 (random 3 rng)))
                                      (r (+ l 2 (random 3 rng)))
                                      (c (+ 1 (random 7 rng))))
                                 (setf (svref xs l) c (svref xs r) c)
                                 (loop for j from l to r do (setf (svref ys j) c))
                                 (list (list (coerce xs 'list)) (coerce ys 'list))))))
      ;; Register Stage-1-style root landmarks and exploded element interval/color readings
      (setf (gethash :landmarks *chart-readings*)
            '((try (at (where (length xs) (lambda (j) (< 0 (at xs j)))) 0) (length xs)))
            (gethash '((tabulate . ?e)) *chart-readings*)
            '((< 0 (* (+ (- v0 (try (at (where (length xs) (lambda (j) (< 0 (at xs j)))) 0) (length xs))) 1)
                      (+ (- (try (at (where (length xs) (lambda (j) (< 0 (at xs j))))
                                     (- (length (where (length xs) (lambda (j) (< 0 (at xs j))))) 1))
                                 -1)
                            v0)
                         1)))
              (try (at xs (try (at (where (length xs) (lambda (j) (< 0 (at xs j)))) 0) 0)) 0)))
      (let* ((task (read-task 'p2-fill '((xs (:seq :int))) '(:seq :int) rows))
             (out (solve-task task :budget 1500000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(0 0 5 5 5 5 0 0)
                     (run-on (outcome-program out) task #(0 0 5 0 0 5 0 0)))))))

(deftest test-phase2-tabulate-endomaps-and-shared-length
  (with-fresh-library
    ;; 1. Multi-step recurrence y[0] = s, y[i] = 2*y[i-1] + d (no sequence leaf!)
    ;;    Must share TABULATE-ROUTE's single LENGTH-PROBLEM (only 1 "length" problem posed).
    (let* ((*library* '())
           (*search* (make-search-state))
           (rows '(((3 1 2) (1 4 10)) ((4 0 3) (0 3 9 21)) ((2 -2 1) (-2 -3))
                   ((5 1 0) (1 2 4 8 16)) ((3 2 -1) (2 3 5)) ((4 -1 2) (-1 0 2 6))))
           (task (read-task 'p2-recur '((n :int) (s :int) (d :int)) '(:seq :int) rows))
           (out (solve-task task :budget 2000000)))
      (check-equal :solved (outcome-status out))
      (check-equal #(3 7 15 31) (run-on (outcome-program out) task 4 3 1))
      ;; Verify single length problem when stepping root directly
      (let* ((*search* (make-search-state))
             (root (root-problem task (task-rows task))))
        (advance root 2000000)
        (check (problem-solution root))
        (check-equal 1 (count "length" (search-problems *search*) :key #'problem-label :test #'string=))))
    ;; 2. 1-step mirror reflection endomap: xs followed by negated reverse of xs
    (let* ((*library* '())
           (rows '((((1 2)) (1 2 -2 -1)) (((3 -1 4)) (3 -1 4 -4 1 -3))
                   (((-5 0)) (-5 0 0 5)) (((2 2 7)) (2 2 7 -7 -2 -2))
                   (((6 -3)) (6 -3 3 -6)) (((1 -4 2 -2)) (1 -4 2 -2 2 -2 4 -1))))
           (task (read-task 'p2-reflect '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 2000000)))
      (check-equal :solved (outcome-status out))
      (check-equal #(8 -3 5 -5 3 -8) (run-on (outcome-program out) task #(8 -3 5))))))

(deftest test-phase2-quotient-cliques-and-dual-charts
  (with-fresh-library
    ;; Define library operators: pointwise (inc), permutation (rev), truncating binary (zadd/zsub),
    ;; concatenation (cat), and non-local invertible charts (csum <-> cdiff).
    (define-function 'p2-inc '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (define-function 'p2-neg '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (- 0 (at s i)))))
    (define-function 'p2-rev '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (at s (- (- (length s) 1) i)))))
    (define-function 'p2-zsub '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (if (< (length b) (length a)) (length b) (length a))
                 (lambda (i) (- (at a i) (at b i)))))
    (define-function 'p2-zadd '(a b) (list (seq-of :int) (seq-of :int)) '(p2-zsub a (p2-neg b)))
    (define-function 'p2-cat '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (+ (length a) (length b)) (lambda (i) (try (at a i) (at b (- i (length a)))))))
    (define-function 'p2-csum '(s) (list (seq-of :int)) '(scan 0 (lambda (a e) (+ a e)) s))
    (define-function 'p2-cdiff '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (if (= i 0) (at s 0) (- (at s i) (at s (- i 1)))))))
    (let* ((*library* '(p2-inc p2-neg p2-rev p2-zsub p2-zadd p2-cat p2-csum p2-cdiff))
           (qsolvers (scope-qsolvers))
           (charts (scope-dual-charts))
           (phis (mapcar #'dual-chart-phi charts)))
      ;; 1. Probe audit finds :prefix for p2-zadd/p2-zsub, :concat for p2-cat,
      ;;    and non-local dual charts p2-csum/p2-cdiff while filtering out pointwise p2-inc & permutation p2-rev!
      (check (plusp (scope-reorient-work)))
      (check (find-if (lambda (q) (and (eq :prefix (qsolver-kind q)) (eq 'p2-zadd (qsolver-op q)))) qsolvers))
      (check (find-if (lambda (q) (and (eq :concat (qsolver-kind q)) (eq 'p2-cat (qsolver-op q)))) qsolvers))
      (check (member 'p2-cdiff phis))
      (check (member 'p2-csum phis))
      (check (not (member 'p2-inc phis)))
      (check (not (member 'p2-rev phis)))
      ;; 2. Output-chart linearization solves cumulative quadratic y[i] = sum_{j<=i} (xs[j]^2 + xs[j]) in <50k cells
      (let* ((rng (sb-ext:seed-random-state 20261210))
             (rows (loop repeat 8
                         for xs = (loop repeat 4 collect (- (random 9 rng) 4))
                         collect (list (list xs)
                                       (let ((acc 0))
                                         (loop for x in xs do (incf acc (+ (* x x) x)) collect acc)))))
             (task (read-task 'p2-cum-quad '((xs (:seq :int))) '(:seq :int) rows))
             (out (solve-task task :budget 500000)))
        (check-equal :solved (outcome-status out))
        (check (< (outcome-work out) 50000))
        (check-equal #(2 8 20) (run-on (outcome-program out) task #(1 2 3))))
      ;; 3. Isolated 1-parameter clique join solves 7-op factored p2-cat and non-commutative p2-zsub compositions
      (let* ((rng (sb-ext:seed-random-state 20261211))
             (rows (loop repeat 8
                         for xs = (loop repeat 3 collect (- (random 9 rng) 4))
                         for ys = (loop repeat 3 collect (- (random 9 rng) 4))
                         for a = (mapcar #'1+ (reverse (mapcar #'- xs)))
                         for b = (reverse (mapcar #'1+ (mapcar #'- ys)))
                         collect (list (list xs ys) (append a b))))
             (task (read-task 'p2-cat-7op '((xs (:seq :int)) (ys (:seq :int))) '(:seq :int) rows))
             (*search* (make-search-state))
             (root (root-problem task (task-rows task)))
             (cr (clique-route root)))
        ;; Exercise clique-route directly ( exhausting leaf-route so clique-route steps immediately )
        (dolist (r (problem-routes root))
          (when (eq :leaf (route-name r)) (setf (route-status r) :exhausted)))
        (loop repeat 4 until (eq :exhausted (funcall (route-step cr) 200000)))
        (check (problem-held root))
        (let ((out (solve-task task :budget 8000000)))
          (check-equal :solved (outcome-status out))
          (check-equal #(-1 0 -2 -3 1)
                       (run-on (outcome-program out) task #(3 1 2) #(0 4))))
        ;; Also check non-commutative :prefix join p2-zsub(A(xs), B(ys))
        (let* ((zrows (loop for ((xs ys)) in rows
                            for a = (mapcar #'1+ (reverse (mapcar #'- xs)))
                            for b = (reverse (mapcar #'1+ (mapcar #'- ys)))
                            collect (list (list xs ys) (mapcar #'- a b))))
               (ztask (read-task 'p2-zsub-7op '((xs (:seq :int)) (ys (:seq :int))) '(:seq :int) zrows))
               (*search* (make-search-state))
               (zroot (root-problem ztask (task-rows ztask)))
               (zcr (clique-route zroot)))
          (dolist (r (problem-routes zroot))
            (when (eq :leaf (route-name r)) (setf (route-status r) :exhausted)))
          (loop repeat 4 until (eq :exhausted (funcall (route-step zcr) 200000)))
          (check (problem-held zroot))
          (check-equal #(2 -1) (run-on (held-term zroot) ztask #(3 1 2) #(0 4))))))))
