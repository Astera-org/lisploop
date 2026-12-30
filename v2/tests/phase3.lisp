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
                         (setf (svref xs lp) c
                               (svref xs (+ lp w -1)) (if (= k 1) 1 c))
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
        ;; Run Stage 1 offline store reflection into *LIBRARY* (zero hand-coded coordinates!)
        (multiple-value-bind (entries skeletons policy learn-cells)
            (reflect-record *record* :min-tasks 2)
          (declare (ignore skeletons policy))
          (check (>= (count :landmark entries :key #'entry-origin) 2))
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
      (multiple-value-bind (entries hofs policy learn-cells)
          (reflect-record *record* :min-tasks 2)
        (declare (ignore entries policy))
        (check (plusp (length hofs)))
        (check (plusp learn-cells))
        ;; Held-out adjacent-max (unsolved at 50M cold on library-61!) now solves in < 500K cells
        ;; via HOF-LIBRARY-ROUTE (:HOF) on the learned higher-order *LIBRARY* entry (§4.3 Stage 2).
        (let* ((hi-rec (make-record))
               (*record* hi-rec)
               (hi-task (read-task 'p3-adj-hi '((x0 (:seq :int))) '(:seq :int) hi-rows))
               (out (solve-task hi-task :budget 500000)))
          (check-equal :solved (outcome-status out))
          (check-equal #(7 7 4 9) (run-on (outcome-program out) hi-task #(3 7 -2 4 9)))
          (multiple-value-bind (problems pcols) (derivation hi-rec)
            (declare (ignore problems))
            (check-equal (position :hof *route-names*) (svref (column-named 'winner pcols) 0))))
        ;; Kernel isolation: FRESH-KERNEL starts with empty name-counts.
        (let ((*kernel* (fresh-kernel)))
          (check (null (kernel-name-counts *kernel*))))
        ;; Audit §4 Guarded Construct Rule: when DEPENDENCY = 1 fails on positions,
        ;; PULLBACK-AST-FIBER must return NIL and allocate ZERO banks.
        (let* ((*search* (make-search-state))
               ;; Two positions share adjacent pair (1, 2) but output differs (0 vs 2 = index i)
               (bad-rows '((((1 2 1 2)) (0 1 2)) (((5 6)) (0))))
               (bad-task (read-task 'p3-bad-dep '((x0 (:seq :int))) '(:seq :int) bad-rows))
               (root (root-problem bad-task (task-rows bad-task)))
               (banks-before (length (search-banks *search*)))
               (hits (pullback-ast-fiber root (first hofs) (search-ledger *search*))))
          (check (null hits))
          (check-equal banks-before (length (search-banks *search*))))))))

(defun fold-step-spent-of (record)
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (declare (ignore problems pcols steps))
    (let ((fold-num (position :fold *route-names*)))
      (loop for r across (column-named 'route scols)
            for sp across (column-named 'spent scols)
            when (eql r fold-num) sum sp))))

(deftest test-phase3-prior-deferral-with-full-fallback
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
      (let ((p1-rec (make-record))
            (p4-rec (make-record)))
        (let ((*record* p1-rec) (*targetless-route-prior* 1))
          (check-equal :solved (outcome-status (solve-task held-nf :budget 1500000))))
        (let ((*record* p4-rec) (*targetless-route-prior* 4))
          (check-equal :solved (outcome-status (solve-task held-nf :budget 1500000))))
        (let ((p1-fold-cells (fold-step-spent-of p1-rec)))
          (check (plusp p1-fold-cells))
          (check (<= (fold-step-spent-of p4-rec) p1-fold-cells))
          (reflect-record *record*)
          (check (listp (kernel-name-counts *kernel*)))
          ;; 100% fallback guarantee: genuine fold task still solves cleanly under prior + live PID!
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
      (reflect-record *record*)
      ;; 2. Learn TWO new library functions AFTER reflection: binary P3-HORNER and aggregate P3-SUM2
      (define-function 'p3-horner '(acc x) '(:int :int) '(+ (* acc 3) x))
      (define-function 'p3-sum2 '(xs) '((:seq :int)) '(fold 0 (lambda (a b) (+ a b)) xs))
      (let* ((*library* '(p3-bad-agg p3-horner p3-sum2))
             (*search* (make-search-state))
             (dummy (read-task 'p3-dummy '((x0 (:seq :int))) :int '((((1 2)) 3) (((3 4)) 7))))
             (root (root-problem dummy (task-rows dummy))))
        ;; Targetless routes stay at neutral *TARGETLESS-ROUTE-PRIOR* without global offline deferral
        (let ((r-bad (make-route :name '(:aggregate p3-bad-agg) :step #'identity
                                 :cost (constantly 10) :bound (constantly 3) :targetless (constantly t)))
              (r-new (make-route :name '(:aggregate p3-sum2) :step #'identity
                                 :cost (constantly 10) :bound (constantly 3) :targetless (constantly t))))
          (check-equal *targetless-route-prior* (route-cost-multiplier root r-new))
          (check-equal *targetless-route-prior* (route-cost-multiplier root r-bad)))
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

(deftest test-stage2-au-and-compositional-hof-pullbacks
  ;; 1. Arity-<=2 store-native anti-unification (§4.3.1):
  ;;    (a) Direct Plotkin DAG merge check: DROP_1 and DROP_2 merge both (1 . 2) sites into $1
  ;;        while rejecting inner binder capture.
  (let* ((env '(($0 . (:seq :int))))
         (drop1 (parse-term '(tabulate (- (length $0) 1) (lambda (v0) (at $0 (+ v0 1)))) env))
         (drop2 (parse-term '(tabulate (- (length $0) 2) (lambda (v0) (at $0 (+ v0 2)))) env))
         (cap1  (parse-term '(tabulate (length $0) (lambda (v0) (+ v0 1))) env))
         (cap2  (parse-term '(tabulate (length $0) (lambda (v0) (* v0 2))) env))
         (au-drop (anti-unify-terms drop1 drop2)))
    (check (= 1 (length au-drop)))
    (check-equal '(($0 (:seq :int)) ($1 :int)) (cdr (first au-drop)))
    (check-equal '(tabulate (- (length $0) $1) (lambda (v0) (at $0 (+ v0 $1))))
                 (term->sexp (car (first au-drop))))
    ;; Inner disagreements mentioning bound V0 cannot leak as free library parameters
    (check (null (anti-unify-terms cap1 cap2))))
  ;;    (b) End-to-end store anti-unification across 3 solved tasks (FILTER_GT_0, FILTER_GT_1,
  ;;        FILTER_GT_2, none taking a threshold parameter K!) synthesizes binary FILTER_GT($0, $1).
  (with-fresh-library
    (let* ((*record* (make-record))
           (seqs '((4 -1 2 0 5) (3 -2 8 1) (-5 6 0 4 2 3) (9 1 2 3) (8 0 6 2 -3) (1 5 0 2 7))))
      (dolist (k '(0 1 2))
        (let* ((rows (loop for s in seqs
                           collect (list (list s) (remove-if-not (lambda (x) (> x k)) s))))
               (tk (read-task (intern (format nil "S2-FILT-GT-~d" k) '#:lisploop2)
                              '((xs (:seq :int))) '(:seq :int) rows)))
          (check-equal :solved (outcome-status (solve-task tk :budget 3000000)))))
      (multiple-value-bind (entries hofs policy learn-cells)
          (reflect-record *record* :min-tasks 3 :au-min-tasks 3)
        (declare (ignore hofs policy))
        (check (plusp learn-cells))
        (check (some (lambda (e) (= 2 (length (entry-params e)))) entries))
        (let* ((frows '((((4 -1 2 0 5) 2) (4 5))
                        (((3 -2 8 1) 1) (3 8))
                        (((-5 6 0 4 2 3) 3) (6 4))
                        (((9 1 2 3) 0) (9 1 2 3))
                        (((8 0 6 2 -3) 5) (8 6))
                        (((1 5 0 2 7) 7) ())))
               (ftask (read-task 's2-filt-gt-k '((xs (:seq :int)) (k :int)) '(:seq :int) frows))
               (*record* nil)
               (fout (solve-task ftask :budget 100000)))
          (check-equal :solved (outcome-status fout))
          (check-equal #(10 8) (run-on (outcome-program fout) ftask #(3 10 -1 4 8) 4))))))
  ;; 2. Compositional AST fiber pullbacks (§4.3.2, Exp 1 table) across REV_WINDOW2, DROP1_WINDOW2,
  ;;    SCAN0, and KEEP_WHERE — zero host spy closures!
  (with-fresh-library
    (define-entry (make-entry :name 's2-rev :params '((s (:seq :int))) :returns '(:seq :int)
                              :program '(tabulate (length s) (lambda (i) (at s (- (- (length s) 1) i))))))
    (define-entry (make-entry :name 's2-drop1 :params '((s (:seq :int))) :returns '(:seq :int)
                              :program '(tabulate (- (length s) 1) (lambda (i) (at s (+ i 1))))))
    (define-entry (make-entry :name 's2-rev-win2
                              :params '((f (:fn (:int :int) :int)) (xs (:seq :int)))
                              :returns '(:seq :int)
                              :program '(s2-rev (tabulate (- (length xs) 1)
                                                          (lambda (i) (call f (at xs i) (at xs (+ i 1))))))))
    (define-entry (make-entry :name 's2-drop1-win2
                              :params '((f (:fn (:int :int) :int)) (xs (:seq :int)))
                              :returns '(:seq :int)
                              :program '(s2-drop1 (tabulate (- (length xs) 1)
                                                            (lambda (i) (call f (at xs i) (at xs (+ i 1))))))))
    (define-entry (make-entry :name 's2-scan0
                              :params '((f (:fn (:int :int) :int)) (xs (:seq :int)))
                              :returns '(:seq :int)
                              :program '(scan 0 (lambda (a x) (call f a x)) xs)))
    (define-entry (make-entry :name 's2-keep-where
                              :params '((f (:fn (:int) :bool)) (xs (:seq :int)))
                              :returns '(:seq :int)
                              :program '(gather xs (where (length xs) (lambda (i) (call f (at xs i)))))))
    (let ((inputs '((3 7 -2 4 9) (-5 2 8 -1) (6 -3 1 5) (0 4 -4 2 8) (9 1 3 -2 6) (-1 -6 4 7))))
      ;; (a) REV_WINDOW2 with adjacent max
      (let* ((rows (loop for xs in inputs
                         collect (list (list xs)
                                       (reverse (loop for (a b) on xs while b collect (max a b))))))
             (tk (read-task 's2-test-rev-win2 '((x0 (:seq :int))) '(:seq :int) rows))
             (out (solve-task tk :budget 400000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(9 4 7 7) (run-on (outcome-program out) tk #(3 7 -2 4 9))))
      ;; (b) DROP1_WINDOW2 with 2*a - b (position 0 dropped -> *NONE* wildcard slot!)
      (let* ((rows (loop for xs in inputs
                         collect (list (list xs)
                                       (rest (loop for (a b) on xs while b collect (- (* 2 a) b))))))
             (tk (read-task 's2-test-drop1-win2 '((x0 (:seq :int))) '(:seq :int) rows))
             (out (solve-task tk :budget 400000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(16 -8 -1) (run-on (outcome-program out) tk #(3 7 -2 4 9))))
      ;; (c) SCAN0 feedback recurrence acc' = 2*acc + x
      (let* ((rows (loop for xs in inputs
                         collect (list (list xs)
                                       (let ((acc 0))
                                         (loop for x in xs do (setf acc (+ (* 2 acc) x)) collect acc)))))
             (tk (read-task 's2-test-scan0 '((x0 (:seq :int))) '(:seq :int) rows))
             (out (solve-task tk :budget 400000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(3 13 24 52 113) (run-on (outcome-program out) tk #(3 7 -2 4 9))))
      ;; (d) KEEP_WHERE non-divisible by 3: (< 0 (mod x 3))
      (let* ((rows (loop for xs in inputs
                         collect (list (list xs)
                                       (remove-if (lambda (x) (zerop (mod x 3))) xs))))
             (tk (read-task 's2-test-keep-where '((x0 (:seq :int))) '(:seq :int) rows))
             (cold (let ((*use-hof-routes* nil)) (solve-task tk :budget 800000)))
             (out (solve-task tk :budget 800000)))
        (check (not (eq :solved (outcome-status cold))))
        (check-equal :solved (outcome-status out))
        (check-equal #(7 -2 4) (run-on (outcome-program out) tk #(3 7 -2 4 9)))))))

(deftest test-reflected-hof-subsumes-lifted-seq-inverse
  "With TRY-LIFTED-SEQ-INVERSE retired, TABULATE + scalar inverse solves cold compound sequence
pairings over a reflected sequence operator REF_REV, REFLECT-RECORD extracts the polymorphic
pairing HOF, and Pass 1 solves both invertible (*) dramatically faster and non-invertible (max)."
  (with-fresh-library
    (let* ((*solvers* (ensure-numeric-solvers :int))
           (*library* '())
           (*record* (make-record))
           (xs-list '((1 2 3) (10 0 -5 2) (7 1 4) (2 9) (5 -3 8 1 6))))
      (define-entry (make-entry :name 'ref_rev :params '(($0 (:seq :int))) :returns '(:seq :int)
                                :program '(tabulate (length $0) (lambda (v0) (at $0 (- (- (length $0) 1) v0))))
                                :origin :found :note :reflected))
      (flet ((mk-task (nm fn)
               (read-task nm '((x0 (:seq :int))) '(:seq :int)
                          (loop for s in xs-list for r = (reverse s)
                                collect (list (list s) (mapcar fn s r))))))
        (let* ((t-add (mk-task 'p3-rev-add #'+))
               (t-sub (mk-task 'p3-rev-sub #'-))
               (t-mul (mk-task 'p3-rev-mul #'*))
               (t-max (mk-task 'p3-rev-max #'max))
               (o-add (solve-task t-add :budget 1000000))
               (o-sub (solve-task t-sub :budget 1000000)))
          (check-equal :solved (outcome-status o-add))
          (check-equal :solved (outcome-status o-sub))
          (multiple-value-bind (entries hofs)
              (reflect-record *record* :min-tasks 2 :synthesize-guards nil
                                       :discover-laws nil :discover-datasets nil :clear nil)
            (declare (ignore entries))
            (check (plusp (length hofs)))
            (let* ((*record* nil)
                   (o-mul (solve-task t-mul :budget 500000))
                   (o-max (solve-task t-max :budget 500000)))
              (check-equal :solved (outcome-status o-mul))
              (check (< (outcome-work o-mul) 30000))
              (check-equal #(12 6 6 12) (run-on (outcome-program o-mul) t-mul #(3 2 3 4)))
              (check-equal :solved (outcome-status o-max))
              (check-equal #(4 5 5 4) (run-on (outcome-program o-max) t-max #(1 5 2 4))))))))))
