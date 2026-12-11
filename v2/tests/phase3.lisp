(in-package #:lisploop2)

;;; Phase 3 contract tests for cross-task store reflection (claim_c_reflection_plan.md §5 Phase 3;
;;; claim_c_audit.md §§4, 6 Steps 2-4, 9.5, 10.1; docs/claim_c_phase3/README.md §5):
;;;   1. Shared 32-row probe-space canonicalization via GROUP-ROWS (zero laws.lisp unsoundness)
;;;      and parameter-name-agnostic positional ($0, $1) instantiation
;;;   2. End-to-end unseeded Stage-1 landmark synthesis -> REFLECT-RECORD -> Stage-2 floating-object
;;;      flip, fill, and crop tasks (zero hand-written landmark ASTs or coordinates)
;;;   3. Two-boundary leaf-restricted TABULATE skeletons (REFLECT-SKELETONS) and Audit §4 zero-bank
;;;      guarded construct enforcement when Guard 1 or Guard 2 (DEPENDENCY = 1) fails
;;;   4. Empirical :TARGET NIL route deferral (REFLECT-POLICY) cutting wasted :FOLD cells while
;;;      preserving 100% fallback on genuine fold tasks.

(deftest test-phase3-probe-canonicalization-and-positional-transfer
  (with-fresh-library
    (let* ((ledger (make-ledger))
           (cache (make-hash-table :test 'equal))
           (xs (var 'xs (seq-of :int))) (ys (var 'ys (seq-of :int)))
           (x0 (var 'x0 (seq-of :int))) (x1 (var 'x1 (seq-of :int)))
           (env-xy '((xs . (:seq :int)) (ys . (:seq :int))))
           (env-01 '((x0 . (:seq :int)) (x1 . (:seq :int))))
           ;; Extensionally identical truncating-length formulas from different routes/var names
           (len-where (parse-term '(try (at (where (length xs) (lambda (v0) (= v0 (length ys)))) 0) (length xs))
                                  env-xy :int))
           (len-if (parse-term '(if (< (length x1) (length x0)) (length x1) (length x0))
                               env-01 :int))
           ;; Unsound under laws.lisp ((try a b) -> a), but distinct on boundary probe rows
           (raw-prev (parse-term '(at xs (- v0 1)) (acons 'v0 :int env-xy) :int))
           (safe-prev (parse-term '(try (at x0 (- v0 1)) 0) (acons 'v0 :int env-01) :int)))
      (multiple-value-bind (a1 p1) (anonymize-term len-where (list xs ys))
        (multiple-value-bind (a2 p2) (anonymize-term len-if (list x0 x1))
          (let ((canon (probe-canonicalize (list (list a1 p1 10) (list a2 p2 20)) ledger cache)))
            (check-equal 1 (length canon))
            (check-equal 2 (getf (first canon) :support))
            (check (< (term-size (getf (first canon) :term)) (term-size a1)))
            (check (plusp (ledger-total ledger))))))
      (multiple-value-bind (b1 q1) (anonymize-term raw-prev (list xs))
        (multiple-value-bind (b2 q2) (anonymize-term safe-prev (list x0))
          (let ((canon2 (probe-canonicalize (list (list b1 q1 1) (list b2 q2 2)) ledger cache)))
            (check-equal 2 (length canon2))))))))

(defun make-floating-obj-rows (seed count mode)
  (let ((rng (sb-ext:seed-random-state seed)))
    (loop for k below count
          collect (let* ((lp (random 3 rng))
                         (rp (random 3 rng))
                         (w (+ 3 (random 2 rng)))
                         (n (+ lp w rp))
                         (xs (make-array n :initial-element 0)))
                    (ecase mode
                      (:flip
                       (let ((objs (loop for i below w collect (+ 1 (mod (+ k i) 8)))))
                         (dotimes (i w) (setf (svref xs (+ lp i)) (nth i objs)))
                         (let ((ys (make-array n :initial-element 0)))
                           (dotimes (i w) (setf (svref ys (+ lp i)) (nth (- w 1 i) objs)))
                           (list (list (coerce xs 'list)) (coerce ys 'list)))))
                      (:fill
                       (let ((c (+ 1 (mod k 7)))
                             (ys (make-array n :initial-element 0)))
                         (setf (svref xs lp) c (svref xs (+ lp w -1)) c)
                         (dotimes (i w) (setf (svref ys (+ lp i)) c))
                         (list (list (coerce xs 'list)) (coerce ys 'list))))
                      (:crop
                       (let ((objs (loop for i below w collect (+ 1 (random 8 rng)))))
                         (dotimes (i w) (setf (svref xs (+ lp i)) (nth i objs)))
                         (list (list (coerce xs 'list)) objs))))))))

(deftest test-phase3-unseeded-stage1-to-stage2-landmarks
  (with-fresh-library
    ;; Stage 1 (*LIBRARY* = '()): synthesize left & right nonzero indices from raw arrays alone
    (let* ((*library* '())
           (*record* (make-record))
           (lrows1 '((((0 0 1 0 1 0)) 2) (((0 5 0 0 5)) 1) (((4 0 4 0)) 0)
                     (((0 0 0 1)) 3) (((0 0 0 0)) 4) (((0 2 0 2 0 0)) 1)
                     (((0 0 0 6 0 6)) 3) (((0 0 0)) 3)))
           (lrows2 '((((0 1 3 0)) 1) (((0 0 1 0 0)) 2) (((9 0 0)) 0)
                     (((0 0 0 0 0)) 5) (((0 0 0 4 1)) 3) (((0 8 0 2)) 1)
                     (((0 0 5 5)) 2) (((0 0)) 2)))
           (rrows1 '((((0 0 1 0 1 0)) 4) (((0 5 0 0 5)) 4) (((4 0 4 0)) 2)
                     (((0 0 0 1)) 3) (((0 0 0 0)) -1) (((0 2 0 2 0 0)) 3)
                     (((0 0 0 6 0 6)) 5) (((8 0 0)) 0)))
           (rrows2 '((((0 4 0 1 0 0)) 3) (((2 1 0)) 1) (((0 0 0 9)) 3)
                     (((0 0 0 0 0)) -1) (((0 7 3 0)) 2) (((0 0 6 0 1 0)) 4)
                     (((5 0 0 0)) 0) (((0 0)) -1))))
      (dolist (spec (list (list 'p3-la '((xs (:seq :int))) :int lrows1)
                          (list 'p3-lb '((arr (:seq :int))) :int lrows2)
                          (list 'p3-ra '((xs (:seq :int))) :int rrows1)
                          (list 'p3-rb '((arr (:seq :int))) :int rrows2)))
        (check-equal :solved (outcome-status (solve-task (apply #'read-task spec) :budget 500000))))
      ;; Cold Stage-2 check before reflection: floating-object flip is unsolved at 600K cells
      (let* ((flip-task (read-task 'p3-flip '((x0 (:seq :int))) '(:seq :int)
                                   (make-floating-obj-rows 20261210 10 :flip)))
             (fill-task (read-task 'p3-fill '((x0 (:seq :int))) '(:seq :int)
                                   (make-floating-obj-rows 20261211 10 :fill)))
             (crop-task (read-task 'p3-crop '((x0 (:seq :int))) '(:seq :int)
                                   (make-floating-obj-rows 20261212 10 :crop)))
             (cold-flip (let ((*record* nil)) (solve-task flip-task :budget 600000))))
        (check (not (eq :solved (outcome-status cold-flip))))
        ;; Run Phase 3 offline store reflection (zero hand-coded coordinates!)
        (multiple-value-bind (readings skeletons policy learn-cells)
            (reflect-record *record* :min-tasks 2)
          (declare (ignore skeletons policy))
          (check (>= (length (gethash :landmarks readings)) 2))
          (check (plusp learn-cells)))
        ;; Stage 2 (*LIBRARY* = '(), parameter X0 != XS/ARR): solves flip, fill, and crop!
        (let ((*record* nil))
          (let ((out-flip (solve-task flip-task :budget 1500000))
                (out-fill (solve-task fill-task :budget 1500000))
                (out-crop (solve-task crop-task :budget 1500000)))
            (check-equal :solved (outcome-status out-flip))
            (check-equal #(0 0 8 5 3 0) (run-on (outcome-program out-flip) flip-task #(0 0 3 5 8 0)))
            (check-equal :solved (outcome-status out-fill))
            (check-equal #(0 5 5 5 5 0 0) (run-on (outcome-program out-fill) fill-task #(0 5 0 0 5 0 0)))
            (check-equal :solved (outcome-status out-crop))
            (check-equal #(8 1 9 3) (run-on (outcome-program out-crop) crop-task #(0 0 8 1 9 3 0)))))))))

(deftest test-phase3-two-boundary-skeleton-and-audit-guard
  (with-fresh-library
    (let* ((*library* '())
           (*record* (make-record))
           (inputs '(() (7) (-1 -3 -2 0 -9) (9 -5) (6 -8) (-6 4 -9 3 9) (-8 -6 7 -8) (3 7) (-2 -6) (-9 3 -8 2 6)))
           (sum-rows (loop for xs in inputs
                           collect (list (list xs) (loop for (a b) on xs while b collect (+ a b)))))
           (mul-rows (loop for xs in inputs
                           collect (list (list xs) (loop for (a b) on xs while b collect (* a b)))))
           (hi-rows (loop for xs in inputs
                          collect (list (list xs) (loop for (a b) on xs while b collect (max a b))))))
      (check-equal :solved (outcome-status (solve-task (read-task 'p3-adj-sum '((xs (:seq :int))) '(:seq :int) sum-rows)
                                                       :budget 8000000)))
      (check-equal :solved (outcome-status (solve-task (read-task 'p3-adj-prod '((arr (:seq :int))) '(:seq :int) mul-rows)
                                                       :budget 10000000)))
      (multiple-value-bind (readings skeletons policy learn-cells)
          (reflect-record *record* :min-tasks 2)
        (declare (ignore readings policy))
        (check (plusp (length skeletons)))
        (check (plusp learn-cells)))
      ;; Held-out adjacent-max (unsolved at 50M cold on library-61!) now solves in < 500K cells
      ;; and records winning route :SKELETON (distinct from built-in :TABULATE).
      (let* ((hi-rec (make-record))
             (*record* hi-rec)
             (hi-task (read-task 'p3-adj-hi '((x0 (:seq :int))) '(:seq :int) hi-rows))
             (out (solve-task hi-task :budget 500000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(7 7 4 9) (run-on (outcome-program out) hi-task #(3 7 -2 4 9)))
        (multiple-value-bind (problems pcols) (derivation hi-rec)
          (declare (ignore problems))
          (check-equal (position :skeleton *route-names*) (svref (column-named 'winner pcols) 0))))
      ;; Kernel isolation (kernel.lisp 2 Dec 2026 ruling): FRESH-KERNEL starts with empty reflection tables.
      (let ((*kernel* (fresh-kernel)))
        (check (null (kernel-learned-skeletons *kernel*)))
        (check-equal 0 (hash-table-count (kernel-chart-readings *kernel*)))
        (check-equal 0 (hash-table-count (kernel-route-policy *kernel*))))
      ;; Audit §4 Guarded Construct Rule: when Guard 2 (DEPENDENCY = 1) fails on positions,
      ;; INSTANTIATE-SKELETON-ON must return NIL and allocate ZERO banks.
      (let* ((*search* (make-search-state))
             ;; Two positions share adjacent pair (1, 2) but output differs (0 vs 1 = index i)
             (bad-rows '((((1 2 1 2)) (0 1 2)) (((5 6)) (0))))
             (bad-task (read-task 'p3-bad-dep '((x0 (:seq :int))) '(:seq :int) bad-rows))
             (root (root-problem bad-task (task-rows bad-task)))
             (lengths (map 'simple-vector #'length (problem-target root))))
        (multiple-value-bind (positions home idx-col) (explode (problem-space root) lengths)
          (let* ((telem (element-column (reindex home (problem-target root)) idx-col))
                 (idx (bound-var 0 :int))
                 (banks-before (length (search-banks *search*)))
                 (hits (instantiate-skeleton-on root (first (kernel-learned-skeletons *kernel*)) lengths
                                                positions home idx idx-col telem (search-ledger *search*))))
            (check (null hits))
            (check-equal banks-before (length (search-banks *search*)))))))))

(defun fold-step-spent-of (record)
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (declare (ignore problems pcols steps))
    (let ((fold-num (position :fold *route-names*)))
      (loop for r across (column-named 'route scols)
            for sp across (column-named 'spent scols)
            when (eql r fold-num) sum sp))))

(deftest test-phase3-policy-deferral-with-full-fallback
  (with-fresh-library
    (let* ((*library* '())
           (*record* (make-record))
           (rng (sb-ext:seed-random-state 20261215))
           (base-seqs (loop repeat 10 collect (loop repeat (+ 3 (random 4 rng)) collect (- (random 13 rng) 6))))
           (t1 (read-task 'p3-nf1 '((x0 (:seq :int))) :int
                          (loop for s in base-seqs collect (list (list s) (+ (* (first s) (second s)) (length s))))))
           (t2 (read-task 'p3-nf2 '((x0 (:seq :int))) :int
                          (loop for s in base-seqs collect (list (list s) (- (* (first s) (second s)) (length s))))))
           (t3 (read-task 'p3-nf3 '((x0 (:seq :int))) :int
                          (loop for s in base-seqs collect (list (list s) (+ (* (first s) (length s)) (second s))))))
           (held-nf (read-task 'p3-nf-held '((x0 (:seq :int))) :int
                               (loop for s in base-seqs collect (list (list s) (- (* (second s) (length s)) (first s))))))
           (held-fold (read-task 'p3-sum-held '((x0 (:seq :int))) :int
                                 (loop for s in base-seqs collect (list (list s) (reduce #'+ s))))))
      (dolist (tk (list t1 t2 t3))
        (check-equal :solved (outcome-status (solve-task tk :budget 1500000))))
      (let ((cold-rec (make-record)))
        (let ((*record* cold-rec))
          (check-equal :solved (outcome-status (solve-task held-nf :budget 1500000))))
        (let ((cold-fold-cells (fold-step-spent-of cold-rec)))
          (check (plusp cold-fold-cells))
          (reflect-record *record* :prior-cells 10000)
          (let ((mult (gethash (cons '() :fold) (kernel-route-policy *kernel*))))
            (check (and (integerp mult) (> mult 1))))
          (let ((warm-rec (make-record)))
            (let ((*record* warm-rec))
              (check-equal :solved (outcome-status (solve-task held-nf :budget 1500000))))
            (check (<= (fold-step-spent-of warm-rec) (floor (* cold-fold-cells 65) 100))))
          ;; 100% fallback guarantee: genuine fold task still solves cleanly!
          (let* ((*record* nil)
                 (fout (solve-task held-fold :budget 1000000)))
            (check-equal :solved (outcome-status fout))
            (check-equal 10 (run-on (outcome-program fout) held-fold #(4 -1 7)))))))))

(deftest test-phase3-step2-step4-learned-library-interaction
  (with-fresh-library
    ;; 1. Define an unproductive aggregate BAD-AGG in training scope, run 3 non-fold tasks, and reflect
    (define-function 'p3-bad-agg '(xs) '((:seq :int)) '(try (at xs 99) -777))
    (let* ((*library* '(p3-bad-agg))
           (*record* (make-record))
           (rng (sb-ext:seed-random-state 20261221))
           (seqs (loop repeat 10 collect (loop repeat (+ 3 (random 3 rng)) collect (- (random 11 rng) 5)))))
      (dolist (spec (list (cons 'p3-tr-0 (lambda (s) (+ (* (first s) (second s)) (length s))))
                          (cons 'p3-tr-1 (lambda (s) (- (* (first s) (second s)) (length s))))
                          (cons 'p3-tr-2 (lambda (s) (+ (* (first s) (length s)) (second s))))))
        (let ((tk (read-task (car spec) '((x0 (:seq :int))) :int
                             (loop for s in seqs collect (list (list s) (funcall (cdr spec) s))))))
          (check-equal :solved (outcome-status (solve-task tk :budget 1500000)))))
      (reflect-record *record* :prior-cells 5000)
      ;; 2. Learn TWO new library functions AFTER reflection: binary P3-HORNER and aggregate P3-SUM2
      (define-function 'p3-horner '(acc x) '(:int :int) '(+ (* acc 3) x))
      (define-function 'p3-sum2 '(xs) '((:seq :int)) '(fold 0 (lambda (a b) (+ a b)) xs))
      (let* ((*library* '(p3-bad-agg p3-horner p3-sum2))
             (*search* (make-search-state))
             (dummy (read-task 'p3-dummy '((x0 (:seq :int))) :int '((((1 2)) 3) (((3 4)) 7))))
             (root (root-problem dummy (task-rows dummy)))
             (policy (kernel-route-policy *kernel*)))
        ;; Newly learned P3-HORNER gets pass-0 rank 0 (never deferred behind training scope)
        (check-equal 0 (path-scope-rank root (find-op 'p3-horner '(:int :int))))
        ;; Newly learned (:AGGREGATE P3-SUM2) stays at neutral *TARGETLESS-ROUTE-PRIOR* while
        ;; unproductive training aggregate (:AGGREGATE P3-BAD-AGG) is deferred further
        (let ((r-bad (make-route :name '(:aggregate p3-bad-agg) :step #'identity
                                 :cost (constantly 10) :bound (constantly 3) :targetless (constantly t)))
              (r-new (make-route :name '(:aggregate p3-sum2) :step #'identity
                                 :cost (constantly 10) :bound (constantly 3) :targetless (constantly t))))
          (check-equal *targetless-route-prior* (policy-route-multiplier root r-new policy))
          (check (>= (policy-route-multiplier root r-bad policy) *targetless-route-prior*)))
        ;; 3. Audit Step 4 prefix-row FOLD synthesizes ?step calling newly learned P3-HORNER with a conditional!
        (labels ((horner-pos (xs)
                   (let ((acc 0))
                     (dolist (x xs acc)
                       (setf acc (if (> x 0) (+ (* acc 3) x) acc))))))
          (let* ((p-inputs '(() (2) (2 -4) (2 -4 5) (1) (1 0) (1 3) (1 3 -2) (1 3 -2 4)
                             (3) (3 2) (3 2 -1) (3 2 -1 5)))
                 (p-rows (loop for s in p-inputs collect (list (list s) (horner-pos s))))
                 (ptask (read-task 'p3-prefix-horner '((x0 (:seq :int))) :int p-rows))
                 (*record* nil)
                 (pout (solve-task ptask :budget 800000)))
            (check-equal :solved (outcome-status pout))
            (check-equal (horner-pos '(4 -1 2 0 5))
                         (run-on (outcome-program pout) ptask #(4 -1 2 0 5)))))))))
