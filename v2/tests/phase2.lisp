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

(deftest test-phase2-endomap-roots
  ;; The proposed fold can start once per residue class, even if the
  ;; coordinate used to propose it has additional roots.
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
        (check (member (outcome-status pout) '(:solved :unsolved :underdetermined)))))))

(deftest test-persistent-conflict-cuts
  ;; For every Boolean target on three bits, check the refusal (and
  ;; acceptance) of *every* subset of keys against full dependency.
  (let* ((*use-conflict-cuts* t) (ledger (make-ledger))
         (space (make-space 8))
         (keys (loop for j below 3
                     collect (%make-cls :type :bool :term (place-var j :bool)
                                        :col (map 'simple-vector (lambda (i) (logbitp j i)) (iota-vector 8))))))
    (dotimes (y 256)
      (let* ((target (map 'simple-vector (lambda (i) (logbitp i y)) (iota-vector 8)))
             (p (%make-problem :target target :type :bool :space space)))
        (dotimes (x 8)
          (let* ((chosen (loop for c in keys for k from 0 when (logbitp k x) collect c))
                 (ref (= 1 (nth-value 1 (dependency target (mapcar #'cls-col chosen) 8))))
                 (pair (nth-value 2 (check-coordinates p chosen ledger))))
            (check-equal ref (null pair))
            (when pair
              (check (not (cell= (svref target (conflict-left pair)) (svref target (conflict-right pair)))))
              (check (notany (lambda (key) (split-pair-p (cls-col key) pair nil)) chosen)))))))
    (check (plusp (ledger-count ledger :cut)))
    (check (< (ledger-count ledger :dependency) (* 16 256 8)))))

(deftest test-guarded-projection
  (with-fresh-library
    (let* ((*record* (make-record)) (*guarded-projections* t)
           (task (read-task 'switch '((a :int) (b :int) (s :bool) (noise :int)) :int
                            (loop for i below 128 for a = (1- (mod i 8)) for b = (- (mod (floor i 8) 8) 4)
                                  for s = (< i 64)
                                  collect (list (list a b s (+ i 7)) (if s (+ (* a a) a) (* b (+ 1 (* b b))))))))
           (out (solve-task task :budget 1000000)))
      (check-equal :solved (outcome-status out))
      (check-equal (route-number :partition) (svref (aref (record-problems *record*) 0) 12))
      (check (plusp (length (record-conflicts *record*))))
      (check-equal 132 (run-on (outcome-program out) task 11 -8 t -50))
      (check-equal -520 (run-on (outcome-program out) task 11 -8 nil 99)))))

(defun direct-leaf-p (rows column target sources)
  ;; Specification by pairs, independent of grouping, indices and masks.
  (and rows (some (lambda (i) (not (cell= (svref target i) (svref target (car rows))))) rows)
       (loop for i in rows always
             (let ((value (svref column i)) (other nil))
               (and (not (status-p value))
                    (loop for j in rows when (cell= value (svref column j)) do
                      (unless (cell= (svref target i) (svref target j)) (return nil))
                      (unless (= (svref sources i) (svref sources j)) (setf other t))
                      finally (return other)))))))

(deftest test-exhaustive-support-pruning
  ;; All Boolean functions on 3 bits, all subsets and all 256 tests,
  ;; including the same key on both sides. A rejected test must lack
  ;; a supported leaf on at least one of its sides.
  (let* ((ledger (make-ledger)) (ids (iota-vector 8)) (total 0)
         (masks (loop for i below 256 collect
                  (map 'simple-bit-vector (lambda (j) (ldb (byte 1 j) i)) ids)))
         (guards (loop for mask in masks collect
                    (%make-cls :type :bool :col (map 'simple-vector #'plusp mask))))
         (columns (loop for i below 3
                        collect (%make-cls :type :int :col (map 'simple-vector
                                                                (lambda (x) (ldb (byte 1 i) x)) ids))))
         (rows (orient-tests guards 8 ledger)))
    (dolist (target (mapcar #'cls-col guards))
      (let* ((p (%make-problem :target target :type :bool :space (make-space 8)))
             (table (loop for k in columns collect (index-coordinate k target ids ledger)))
             (survivors (viable-tests guards #*11111111 rows table ledger))
             (ok (make-array 256 :initial-element nil)))
        (loop for mask in masks for at from 0 for subset = (coerce (active-rows mask) 'list)
              for keys = (supported-keys table mask ledger) do
                (loop for k in columns for entry in table
                      when (direct-leaf-p subset (cls-col k) target ids) do
                        (check (member k keys))
                        (check (<= (length subset) (support-index-capacity entry)))
                        (setf (svref ok at) t))
                (check-equal (svref ok at) (not (null (supported-coordinate p mask keys ledger ids)))))
        (loop for g in guards for i from 0
              when (and (svref ok i) (svref ok (- 255 i))) do
                (incf total)
                (check (<= (leaf-depth-bound (reduce #'max table :key #'support-index-capacity) 8) 1))
                (check (member g survivors)))))
    (check (plusp total))
    (check (plusp (ledger-count ledger :packing)))
    (check (plusp (ledger-count ledger :tested-guards)))))

(deftest test-support-domain
  (let* ((ledger (make-ledger)) (cache (make-hash-table)) (fault (make-fault '/ '(1 0)))
         (col (vector t t t t nil nil nil nil fault))
         (key (%make-cls :type :int :col (vector 1 1 2 2 3 3 4 4 fault)))
         (sources #(0 0 1 2 3 4 5 6 7)) (target #(1 1 4 4 9 9 16 16 25))
         (index (index-coordinate key target sources ledger))
         (p (%make-problem :target target :type :int :space (make-space 9))))
    (check (null (cut-support #*111111111 col ledger cache)))
    (multiple-value-bind (a b) (cut-support #*111111110 col ledger cache)
      (check-equal #*111100000 a)
      (check-equal #*000011110 b)
      (check-equal #*110000001 (support-index-veto index))
      (check (null (supported-coordinate p a (list key) ledger sources)))
      (check (supported-coordinate p b (list key) ledger sources))
      (check (supported-coordinate p a (list key) ledger (iota-vector 9)))
      (check (null (supported-coordinate p #*111100001 (list key) ledger (iota-vector 9)))))))

(deftest test-nested-chart-route
  (with-fresh-library
    (let* ((*record* (make-record)) (*guarded-projections* 2) (*separator-budget* 64)
           (rng (sb-ext:seed-random-state 922107))
           (task (read-task 'mixed '((s :bool) (q :bool) (a :int) (b :int) (c :int) (d :int)) :int
                    (loop for j below 256 for code = (mod j 4)
                          for keys = (loop repeat 4 collect (- (random 8 rng) 4))
                          for x = (- (mod (floor j 4) 8) 4) do (setf (nth code keys) x)
                          collect (list (list* (logbitp 0 code) (logbitp 1 code) keys)
                                        (ecase code
                                          (0 (* x x)) (1 (* x (+ x x))) (2 (- 1 x)) (3 (+ x x 1)))))))
           (result (solve-task task :budget 3000000))
           (answer (outcome-program result)) (ledger (kernel-last-ledger *kernel*)))
      (check-equal :solved (outcome-status result))
      (check (<= (outcome-work result) 3000000))
      (check-equal :partition (outcome-winner result))
      (check (plusp (ledger-count ledger :guard-bank)))
      (check (plusp (ledger-count ledger :packing)))
      (check-equal 144 (run-on answer task nil nil 12 -13 7 9))
      (check-equal 338 (run-on answer task t nil 12 -13 7 9))
      (check-equal -6 (run-on answer task nil t 12 -13 7 9))
      (check-equal 19 (run-on answer task t t 12 -13 7 9))
      (let* ((*search* (make-search-state)) (p (root-problem task (task-rows task)))
             (a (build-problem-memo-key p nil)))
        (let ((*guarded-projections* t))
          (check (not (memo-keys-equal-p a (build-problem-memo-key p nil)))))
        (let ((*separator-budget* 0))
          (check (not (memo-keys-equal-p a (build-problem-memo-key p nil))))))
      (let ((tiny (solve-task task :budget 10000)))
        (check (<= (outcome-work tiny) 10000))))))

(deftest test-chart-extension
  ;; A particular split is sufficient. Its first solved branch can be
  ;; valid more broadly. Try this route in isolation so ordinary X*X
  ;; enumeration cannot satisfy the test for us.
  (with-fresh-library
    (let* ((*guarded-projections* 3) (*search* (make-search-state)) (*record* nil)
           (ledger (search-ledger *search*))
           (task (read-task 'extension '((a :bool) (x :int) (id :int)) :int
                    (loop for i below 120 for x = (1+ (mod i 12))
                          collect (list (list (evenp x) x i) (* x x)))))
           (p (root-problem task (task-rows task))) (*stepping* p)
           (route (guarded-chart-route p)) (bank (ensure-bank p)))
      (raw-enumerate bank 1 ledger 100000)
      (let ((old-size (bank-size bank)) (old-level (bank-done bank)))
        (check (> (funcall (route-cost route)) (problem-n p)))
        (check-equal :working (funcall (route-step route) 100000))
        (check-equal old-size (bank-size bank))
        (check-equal old-level (bank-done bank)))
      (loop repeat 60 until (eq :exhausted (funcall (route-step route) 100000)))
      (check (held-term p))
      (check (not (top-conditional-p (held-term p))))
      (check (satisfies-p p (held-term p)))
      (check-equal 49 (run-on (held-term p) task t -7 -3))
      (check (plusp (ledger-count ledger :guard-bank)))
      (check (plusp (ledger-count ledger :verify)))
      (let ((*guarded-projections* 5000000))
        (check-equal 29 (chart-depth p))))))

;;; "How much can a position map cost?" in docs/v2_reflective_search.md.
(deftest test-position-map-domain
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*record* nil) (*search* (make-search-state))
         (ledger (search-ledger *search*)) (coord (bound-var 0 :int))
         (positions (make-space 12)) (indices (iota-vector 12))
         (seqs (make-array 12 :initial-element #(0)))
         (wanted (map 'simple-vector (lambda (i) (if (evenp i) 0 i)) indices))
         (a (map 'simple-vector (lambda (i) (mod i 2)) indices))
         (b (map 'simple-vector (lambda (i) (if (oddp i) -1 0)) indices))
         (c (copy-seq b)) (jobs (make-hash-table :test 'equalp))
         (parent (%make-problem :type '(:seq :int) :space (make-space 2))) (*stepping* parent))
    (setf (svref c 0) 9)
    (flet ((ask (column table cap)
             (solve-oob-pad-hole parent positions coord indices column seqs wanted nil nil table cap)))
      (let ((failed (make-hash-table :test 'equalp)))
        (check (null (ask a failed 0)))
        ;; A new invocation owns new jobs, including after a miss.
        (check (eq coord (ask a jobs 10000))))
      (check (eq coord (ask b jobs 10000)))
      (check-equal 1 (ledger-count ledger :pad-hit))
      (check (eq coord (ask c jobs 10000)))
      (check-equal 2 (hash-table-count jobs))
      (check (null (ask (make-array 12 :initial-element 0) jobs 10000)))
      (check-equal 2 (hash-table-count jobs)))
    ;; A collision on two defined positions refutes even a free pad.
    ;; An undefined address leaves a live alternative.
    (let* ((p (%make-problem :space positions :target wanted :type :int))
           (same (make-array 12 :initial-element 0)) (*use-conflict-cuts* t))
      (check (nth-value 2 (check-columns p (list same) ledger (constantly nil))))
      (check (address-conflict-p p seqs same ledger))
      (check (null (address-conflict-p p seqs a ledger)))
      (check (null (address-conflict-p p seqs b ledger)))
      (check-equal 1 (conflict-uses (first (problem-conflicts p)))))))

(deftest test-position-map-allowance
  (let* ((*kernel* (fresh-kernel)) (*record* nil) (*library* nil)
         (tk (read-task 0 '((n :int) (x :int) (d :int)) '(:seq :int)
                        (loop for i from 0 to 11 for n = (+ 2 (mod i 6))
                              for x = (- (* i i) 4) for d = (mod (* i 3) 5)
                              collect (list (list n x d)
                                            (loop repeat n for v = x then (+ v v d) collect v))))))
    (dolist (cap '(60000 81000 310000 1000000))
      (let* ((*search* (make-search-state)) (ledger (search-ledger *search*))
             (p (root-problem tk (task-rows tk))) (*stepping* p)
             (sizes (map 'simple-vector #'length (problem-target p)))
             (n (%make-problem :type :int :space (problem-space p) :target sizes
                               :solution (first (task-params tk)))))
        (multiple-value-bind (space home column) (explode (problem-space p) sizes)
          (let* ((ys (element-column (reindex home (problem-target p)) column))
                 (element (%make-problem :space space :target ys :type :int)))
            (try-tabulate-maps p n space home (bound-var 0 :int) column sizes element cap)
            (check (<= 1 (ledger-total ledger) (floor cap 3)))
            (check (zerop (kernel-offers-refused *kernel*)))))))))
