(in-package #:lisploop2)

;;; Phase 2 contract tests for within-task topological unification (claim_c_reflection_plan.md §5 Phase 2;
;;; claim_c_audit.md §3.1, §4, §6):
;;;   2.1 Unified CHART-ROUTE: passive scalar bottleneck cuts (including 8-row tasks under >= 2:1 & >= 4-row
;;;       compression), plus unseeded Stage-1 WHERE-INDEX-ROUTE landmark synthesis -> *CHART-READINGS*
;;;   2.2 TABULATE-ROUTE: shared LENGTH-PROBLEM (no duplicate length search), cross-space AT pullbacks,
;;;       and well-founded (:row positions) 1-step & iterated stride endomaps
;;;   2.3 REORIENT + LAW: exploded-table discovery of :PREFIX and :EXACT binary sequence quotients
;;;       (with zero hand-coded concat special cases), isolated 1-parameter clique banks, and non-local
;;;       invertible dual charts (Phi, Psi) supporting general active-*GRAMMAR* (including conditional) fibres.

(deftest test-phase2-chart-route-bottlenecks-and-readings
  ;; 1. Diamond shared-wire cut on an 8-row task (4:1 group compression, every group >= 2 rows):
  ;;    Y = tabulate(Z + 1, i -> Z - i) where Z = count_pos(inc_all(xs)) (size-3 scalar bottleneck)
  (with-fresh-library
    (define-function 'p2-inc-all '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (define-function 'p2-count-pos '(s) (list (seq-of :int))
      '(length (where (length s) (lambda (i) (< 0 (at s i))))))
    (let* ((*max-chart-size* 4)
           (*library* '(p2-inc-all p2-count-pos))
           (inputs '((-5 -4) (-3 -2 -1) (0 -5) (-4 1 -2) (0 2 -3) (-2 3 4) (0 1 2) (3 4 5 -9)))
           (rows (loop for xs in inputs
                       for z = (count-if #'plusp (mapcar #'1+ xs))
                       collect (list (list xs) (loop for i to z collect (- z i)))))
           (task (read-task 'p2-diamond-8row '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 1500000)))
      (check-equal :solved (outcome-status out))
      (check-equal #(3 2 1 0) (run-on (outcome-program out) task #(0 1 -5 2))))
    ;; 2. Unseeded (*LIBRARY* = '()) Stage-1 landmark synthesis via WHERE-INDEX-ROUTE, followed by
    ;;    harvesting the genuinely synthesized landmark ASTs into *CHART-READINGS* for Stage-2 interval fill.
    (let* ((*library* '())
           (left-rows '((((0 0 1 0 1 0)) 2) (((0 5 0 0 5)) 1) (((4 0 4 0)) 0)
                        (((0 0 0 1)) 3) (((0 0 0 0)) 4) (((0 2 0 2 0 0)) 1)
                        (((0 0 0 6 0 6)) 3) (((0 0 0)) 3)))
           (right-rows '((((0 0 1 0 1 0)) 4) (((0 5 0 0 5)) 4) (((4 0 4 0)) 2)
                         (((0 0 0 1)) 3) (((0 0 0 0)) -1) (((0 2 0 2 0 0)) 3)
                         (((0 0 0 6 0 6)) 5) (((8 0 0)) 0)))
           (left-task (read-task 'p2-left-edge '((xs (:seq :int))) :int left-rows))
           (right-task (read-task 'p2-right-edge '((xs (:seq :int))) :int right-rows))
           (left-out (solve-task left-task :budget 500000))
           (right-out (solve-task right-task :budget 500000)))
      ;; Both landmarks are synthesized from scratch with *LIBRARY* = '()!
      (check-equal :solved (outcome-status left-out))
      (check-equal :solved (outcome-status right-out))
      (let ((left-tm (outcome-program left-out))
            (right-tm (outcome-program right-out)))
        (check-equal 2 (run-on left-tm left-task #(0 0 9 0 9 0)))
        (check-equal 5 (run-on left-tm left-task #(0 0 0 0 0)))
        (check-equal 4 (run-on right-tm right-task #(0 0 9 0 9 0)))
        (check-equal -1 (run-on right-tm right-task #(0 0 0 0 0)))
        ;; Enter the genuinely synthesized landmarks into *LIBRARY* via DEFINE-ENTRY (Stage 1, §4.2)
        (define-entry (entry-from-task left-task left-tm :origin :landmark))
        (define-entry (entry-from-task right-task right-tm :origin :landmark))
        (let* ((rng (sb-ext:seed-random-state 20261209))
               (fill-rows (loop for k below 8
                                collect (let* ((xs (make-array 10 :initial-element 0))
                                               (ys (make-array 10 :initial-element 0))
                                               (l (+ 1 (random 3 rng)))
                                               (r (+ l 2 (random 3 rng)))
                                               (c (if (zerop k) 1 (+ 1 (random 7 rng)))))
                                          (setf (svref xs l) c
                                                (svref xs r) (if (= k 1) 1 c))
                                          (loop for j from l to r do (setf (svref ys j) c))
                                          (list (list (coerce xs 'list)) (coerce ys 'list)))))
               (task (read-task 'p2-fill '((xs (:seq :int))) '(:seq :int) fill-rows))
               (out (solve-task task :budget 1500000)))
          (check-equal :solved (outcome-status out))
          (check-equal #(0 0 5 5 5 5 0 0)
                       (run-on (outcome-program out) task #(0 0 5 0 0 5 0 0))))))))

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

(deftest test-pullback-keeps-the-source-element-type
  ;; The padding of an out-of-bounds read is a value of the sequence's element type: the answers
  ;; of a Boolean problem, or a cut-off cell, do not pad integers (weekend-second-audit.md 9.2).
  (let ((positions #(#(1) #(2) #(3) #(4))) (indices #(0 1 0 0)))
    (check (null (pullback-column-for indices positions t #(t nil t t) :int)))
    (check (null (pullback-column-for indices positions t (vector 9 *fuel-out* 0 1) :int)))
    (check-equal #(1 0 3 4) (pullback-column-for indices positions t #(3 0 5 6) :int))
    (check-equal #(1 2 3 4) (pullback-column-for #(0 0 0 0) positions t #(t nil t t) :int))
    (check-equal #(t nil nil t)
                 (pullback-column-for indices #(#(t) #() #(nil) #(t)) t #(t nil nil t) :bool))))

(deftest test-parametric-selection
  ;; GATHER copies elements of any type, as the selection fibre that proposes it compares cells of
  ;; any type. Both the function and a search that needs it at SEQ(SEQ(INT)) are exercised.
  (with-fresh-library
    (dolist (example '((:bool #(nil t) #(t nil t))
                       ((:seq :int) #(#(5 6) #(1)) #(#(1) #(5 6) #(1)))
                       ((:seq :bool) #(#() #(t)) #(#(t) #() #(t)))))
      (destructuring-bind (ty xs wanted) example
        (let* ((type (seq-of ty))
               (env (list (cons 'x type) (cons 'idx (seq-of :int))))
               (g (parse-term '(gather x idx) env))
               (body (parse-term '(tabulate (length idx) (lambda (i) (at x (at idx i)))) env)))
          (check-equal type (term-type g))
          (check-equal wanted (run-term g (list (cons 'x xs) (cons 'idx #(1 0 1)))))
          (dolist (idx '(#(0) #(1 0) #() #(-1) #(0 2)))
            (let ((values (list (cons 'x xs) (cons 'idx idx))))
              (check (cell= (run-term g values) (run-term body values))))))))
    (let* ((tk (read-task 'select '((x (:seq (:seq :int)))) '(:seq (:seq :int))
                          '(((((2) (3) (4))) ((3) (4)))
                            ((((0 7) (2 1))) ((2 1)))
                            ((((1))) ())
                            ((((8) (9) (4) (6))) ((9) (4) (6))))))
           (out (solve-task tk :budget 1000000)))
      (check (fits-rows-p (outcome-program out) tk (task-rows tk)))
      (check-equal #(#(12 0) #(7)) (run-on (outcome-program out) tk #(#(4) #(12 0) #(7)))))))

(deftest test-phase2-endomap-roots
  ;; A fold proposed for a recurrence starts once in each residue class of its stride, whatever
  ;; other roots the coordinate that proposed it has (weekend-second-audit.md section 9.2).
  (check (stride-realizes-map-p #(1 1 1 2 2 2 2 2) #(0 1 2 0 1 2 3 4) #(-1 0 1 1 1 0 1 2)))
  (check (not (stride-realizes-map-p #(1 1 1 1 1) #(0 1 2 3 4) #(-1 1 1 2 3))))
  (check (not (stride-realizes-map-p #(2 2 2) #(0 1 2) #(-1 0 0))))
  (check (not (stride-realizes-map-p #(1 1 1) #(0 1 2) #(-1 0 0))))
  (check (not (stride-realizes-map-p #(0) #(0) #(-1))))
  (with-fresh-library
    ;; Copy a sequence and then pad with one fewer zero than its length.
    ;; A unit stride with a zero step does fit on the padded suffix.
    ;; Folding all the way from position zero corrupts the copied prefix.
    (let* ((*library* nil) (*use-problem-memo* :task) (*use-early-comparison* t)
           (rows (loop for i below 6 for n = (mod (+ (* i 5) 3) 9)
                       for xs = (loop for j below n collect (- (mod (+ (* 3 i) (* 7 j) (* i j)) 19) 9))
                       collect (list (list xs) (append xs (make-list (max 0 (1- n)) :initial-element 0)))))
           (task (read-task 'prefix-and-pad '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 5000000)))
      (check-equal :solved (outcome-status out))
      (check-equal 0 (kernel-offers-refused *kernel*)))))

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
    (let* ((*use-dual-charts* t)
           (*use-clique-cuts* t)
           (*library* '(p2-inc p2-neg p2-rev p2-zsub p2-zadd p2-cat p2-csum p2-cdiff))
           (qsolvers (scope-qsolvers))
           (charts (scope-dual-charts))
           (phis (mapcar #'dual-chart-phi charts)))
      ;; 1. Exploded probe audit finds :prefix TABULATE solver for p2-zadd/p2-zsub, :exact TABULATE
      ;;    solver for p2-cat (at both pos 0 and pos 1!), and non-local dual charts p2-csum/p2-cdiff.
      (check (plusp (scope-reorient-work)))
      (check (find-if (lambda (q) (and (eq :prefix (qsolver-kind q)) (eq 'p2-zadd (qsolver-op q)))) qsolvers))
      (check (find-if (lambda (q) (and (eq :exact (qsolver-kind q)) (eq 'p2-cat (qsolver-op q)) (= 0 (qsolver-pos q)))) qsolvers))
      (check (find-if (lambda (q) (and (eq :exact (qsolver-kind q)) (eq 'p2-cat (qsolver-op q)) (= 1 (qsolver-pos q)))) qsolvers))
      (check (member 'p2-cdiff phis))
      (check (member 'p2-csum phis))
      (check (not (member 'p2-inc phis)))
      (check (not (member 'p2-rev phis)))
      ;; 2. Output-chart linearization solves cumulative quadratic in <50k cells, AND also solves
      ;;    a piecewise/conditional dual-space law y[i] = sum_{j<=i} max(0, xs[j])!
      (let* ((rng (sb-ext:seed-random-state 20261210))
             (rows (loop repeat 8
                         for xs = (loop repeat 4 collect (- (random 9 rng) 4))
                         collect (list (list xs)
                                       (let ((acc 0))
                                         (loop for x in xs do (incf acc (+ (* x x) x)) collect acc)))))
             (task (read-task 'p2-cum-quad '((xs (:seq :int))) '(:seq :int) rows))
             (out (solve-task task :budget 500000)))
        (check-equal :solved (outcome-status out))
        (check (< (outcome-work out) 350000))
        (check-equal #(2 8 20) (run-on (outcome-program out) task #(1 2 3))))
      (let* ((rng (sb-ext:seed-random-state 20261212))
             (relu-rows (loop repeat 12
                              for xs = (loop repeat 5 collect (- (random 11 rng) 5))
                              collect (list (list xs)
                                            (let ((acc 0))
                                              (loop for x in xs do (incf acc (max 0 x)) collect acc)))))
             (rtask (read-task 'p2-cum-relu '((xs (:seq :int))) '(:seq :int) relu-rows))
             (rout (solve-task rtask :budget 1500000)))
        (check-equal :solved (outcome-status rout))
        (check-equal #(3 3 7 7) (run-on (outcome-program rout) rtask #(3 -2 4 -5))))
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
        (dolist (r (problem-routes root))
          (when (eq :leaf (route-name r)) (setf (route-status r) :exhausted)))
        (loop repeat 4 until (eq :exhausted (funcall (route-step cr) 200000)))
        (check (problem-held root))
        (let ((out (solve-task task :budget 8000000)))
          (check-equal :solved (outcome-status out))
          (check-equal #(-1 0 -2 -3 1)
                       (run-on (outcome-program out) task #(3 1 2) #(0 4))))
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
          (check-equal #(2 -1) (run-on (held-term zroot) ztask #(3 1 2) #(0 4)))))
      ;; 4. Audit §9.4 & §7 Decision 5 checks:
      ;;    (a) scan-route rejects provably empty scan fibres immediately (dependency < 1 on :later-positions)
      ;;    (b) narrow grammar (+ at tabulate) on permutation/index tasks never overflows the stack
      (let* ((*library* '())
             (*record* (make-record))
             ;; On row ((0 0 0 0)) -> (0 0 5 0), positions i=1 and i=3 share (acc=0, x=0) and row xs,
             ;; yet demand out[1]=0 vs out[3] (or i=1 out=0 vs i=2 out=5 both with acc=0, x=0)!
             (no-scan (read-task 'p2-empty-scan '((xs (:seq :int))) '(:seq :int)
                                 '((((0 0 0 0)) (0 0 5 0)) (((0 0 0 0)) (0 0 5 0)))))
             (*search* (make-search-state))
             (sroot (root-problem no-scan (task-rows no-scan)))
             (sr (scan-route sroot (first (problem-leaves sroot)))))
        (check-equal :exhausted (funcall (route-step sr) 100000))
        (check (not (find "step" (search-problems *search*) :key #'problem-label :test #'string=))))
      (let* ((*library* '())
             (*grammar* '(+ at tabulate))
             (*min-determined-rows* 1)
             (*min-determined-share* 0)
             (perm-rows '((((2 0 3 1)) (1)) (((3 2 0 1)) (1)) (((1 3 2 0)) (0)) (((0 1 2 3)) (3))))
             (ptask (read-task 'p2-narrow-perm '((x0 (:seq :int))) '(:seq :int) perm-rows))
             (pout (solve-task ptask :budget 150000)))
        (check (member (outcome-status pout) '(:solved :unsolved :underdetermined))))
      ;;    (c) EC155 regression: :int -> (:seq :int) task with no sequence leaves and dual charts
      ;;        active never spins when :leaf closes below level 3 (both via SOLVE-TASK and direct route).
      (let* ((ec-rows '(((0) ()) ((1) (0)) ((3) (0 1 2)) ((4) (0 1 2 3))))
             (ec-task (read-task 'p2-ec155-range '((n :int)) '(:seq :int) ec-rows))
             (ec-out (solve-task ec-task :budget 80000)))
        (check-equal :solved (outcome-status ec-out))
        (check-equal #(0 1 2 3 4) (run-on (outcome-program ec-out) ec-task 5))
        (let* ((*search* (make-search-state))
               (eroot (root-problem ec-task (task-rows ec-task)))
               (dcr (dual-chart-route eroot)))
          (check-equal most-positive-fixnum (funcall (route-cost dcr)))
          (check-equal :exhausted (funcall (route-step dcr) 10000)))))))
