(in-package #:lisploop2)

;;; Phase 4A (Full X9) contract tests (docs/plan_v2c.md §5.9, §10 Risk 11, §11.1 Gate X9;
;;; docs/research/cross-space.md §§M2-M3; docs/claim_c_reflection_plan.md §5 Phase 4.2;
;;; docs/claim_c_audit.md §10.3):
;;;   1. WL-REFINE canonical signature & colour-histogram invariance under arbitrary node/edge
;;;      permutations and row <-> col AMO(9) X-Wing / Locked-Candidate transposition
;;;   2. FIND-SPACE-MAP exact bijection recovery on asymmetric and symmetric-orbit relational
;;;      spaces via REINDEX + COLLECT + GROUP-ROWS, exact non-isomorphism rejection, and Risk-11
;;;      isolated :MAX-BACKTRACKS / WITH-WORK-LIMIT ledger caps on adversarial regular pairs
;;;   3. DISCOVER-OPERATOR-ANALOGIES (Gate X9 Clause 2): integer and cross-type (:seq :int)->:int
;;;      operator-table homomorphisms discovered as VM terms via REINDEX + 1-row early exit.

(defun p4-test-permute-graph (n src-vec dst-vec init-cols seed)
  (let* ((rs (sb-ext:seed-random-state seed))
         (m (length src-vec))
         (perm (let ((v (make-array n)))
                 (dotimes (i n v) (setf (svref v i) i))))
         (eperm (let ((v (make-array m)))
                  (dotimes (i m v) (setf (svref v i) i)))))
    (loop for i from (1- n) downto 1 do (rotatef (svref perm i) (svref perm (random (1+ i) rs))))
    (loop for i from (1- m) downto 1 do (rotatef (svref eperm i) (svref eperm (random (1+ i) rs))))
    (let ((inv (make-array n))
          (h-src (make-array m))
          (h-dst (make-array m)))
      (dotimes (u n) (setf (svref inv (svref perm u)) u))
      (dotimes (e m)
        (let ((he (svref eperm e)))
          (setf (svref h-src he) (svref perm (svref src-vec e))
                (svref h-dst he) (svref perm (svref dst-vec e)))))
      (values (make-space n :name :h-nodes)
              (mapcar (lambda (col) (reindex inv col)) init-cols)
              (list (cons h-src h-dst) (cons h-dst h-src))
              perm))))

(deftest test-phase4-wl-refine-canonical-invariance
  (with-fresh-library
    ;; 1. Row-oriented X-Wing vs Column-oriented transposed X-Wing (V=9: 1 root, 4 corners, 4 lines)
    ;;    must produce the exact same canonical 1-WL signature regardless of node/edge permutation.
    (let* ((g-space (make-space 9 :name :xwing-row))
           ;; Nodes: 0=root(r=5,c=1), 1..4=corners(1,1),(1,7),(4,1),(4,7), 5..6=rows 1,4, 7..8=cols 1,7
           (g-roles #(0 1 1 1 1 3 3 3 3))
           (g-src #(1 2 3 4 0 1 3 2 4))
           (g-dst #(5 5 6 6 7 7 7 8 8))
           (g-rels (list (cons g-src g-dst) (cons g-dst g-src)))
           (ledger (make-ledger)))
      (multiple-value-bind (g-cols g-k g-sig g-rnd) (wl-refine g-space (list g-roles) g-rels :ledger ledger)
        (declare (ignore g-cols))
        (check (> g-k 3))
        (check (>= g-rnd 2))
        (check (plusp (ledger-count ledger :wl)))
        ;; Arbitrarily permute both node order (swapping rows <-> cols) and edge order across 5 seeds
        (dolist (seed '(101 202 303 404 505))
          (multiple-value-bind (h-space h-init h-rels)
              (p4-test-permute-graph 9 g-src g-dst (list g-roles) seed)
            (multiple-value-bind (h-cols h-k h-sig) (wl-refine h-space h-init h-rels :ledger ledger)
              (declare (ignore h-cols))
              (check-equal g-k h-k)
              (check (equal g-sig h-sig)))))
        ;; Perturb one unit from line-role (3) to box-role (2) (= Pointing/Claiming topology): signature must differ
        (let ((box-roles #(0 1 1 1 1 2 3 3 3)))
          (multiple-value-bind (b-cols b-k b-sig) (wl-refine g-space (list box-roles) g-rels :ledger ledger)
            (declare (ignore b-cols b-k))
            (check (not (equalp g-sig b-sig)))))))))

(defun p4-make-cycle-union (lens)
  (let ((src '()) (dst '()) (base 0))
    (dolist (l lens)
      (dotimes (i l)
        (push (+ base i) src)
        (push (+ base (mod (1+ i) l)) dst))
      (incf base l))
    (values (make-space base :name :cycles)
            (coerce (nreverse src) 'simple-vector)
            (coerce (nreverse dst) 'simple-vector))))

(deftest test-phase4-find-space-map-orbits-and-risk11-cap
  (with-fresh-library
    (let ((ledger (make-ledger)))
      ;; 1. Asymmetric degree-tied digraph: solved in 0 backtracks and recovers the exact hidden permutation
      (let* ((n 8)
             (src #(0 1 2 3 4 5 6 7 0 2 5))
             (dst #(1 2 3 4 5 6 7 0 3 6 1))
             (g (make-space n :name :asym))
             (g-rels (list (cons src dst) (cons dst src)))
             (g-attr #(10 20 10 30 20 10 40 30)))
        (multiple-value-bind (h h-init h-rels true-perm)
            (p4-test-permute-graph n src dst (list g-attr) 777)
          (let ((res (find-space-map g h (list g-attr) h-init g-rels h-rels :ledger ledger)))
            (check-equal :isomorphic (getf res :status))
            (check-equal 0 (getf res :backtracks))
            (check-equal true-perm (getf res :map))
            (check-equal g-attr (reindex (getf res :map) (first h-init))))))
      ;; 2. Disconnected symmetric orbits (3 x C6): 1-WL leaves 1 class of 18 nodes; individualization finds a valid automorphism
      (multiple-value-bind (g src dst) (p4-make-cycle-union '(6 6 6))
        (let ((g-rels (list (cons src dst) (cons dst src))))
          (multiple-value-bind (h h-init h-rels) (p4-test-permute-graph 18 src dst '() 888)
            (declare (ignore h-init))
            (let ((res (find-space-map g h '() '() g-rels h-rels :ledger ledger)))
              (check-equal :isomorphic (getf res :status))
              (check-equal 1 (getf res :classes0))
              (check (plusp (getf res :individualizations)))
              (check (verify-space-map 18 (getf res :map) '() '() g-rels h-rels ledger))))))
      ;; 3. Non-isomorphic 1-WL-equivalent pair (2 x C6 vs C6 + 2 x C3): exhaustively refuted
      (multiple-value-bind (g1 s1 d1) (p4-make-cycle-union '(6 6))
        (multiple-value-bind (g2 s2 d2) (p4-make-cycle-union '(6 3 3))
          (declare (ignore g2))
          (multiple-value-bind (h2 h-init h2-rels) (p4-test-permute-graph 12 s2 d2 '() 999)
            (declare (ignore h-init))
            (let ((res (find-space-map g1 h2 '() '() (list (cons s1 d1) (cons d1 s1)) h2-rels
                                       :max-backtracks 2048 :ledger ledger)))
              (check-equal :not-isomorphic (getf res :status))
              (check (null (getf res :map)))))))
      ;; 4. Risk 11 guardrail (plan_v2c.md §10 Risk 11; cross-space.md §M3):
      ;;    5 x C6 vs 4 x C6 + 2 x C3 takes 257,214 uncapped backtracks; isolated cap cuts off cleanly.
      (multiple-value-bind (g1 s1 d1) (p4-make-cycle-union '(6 6 6 6 6))
        (multiple-value-bind (g2 s2 d2) (p4-make-cycle-union '(6 6 6 6 3 3))
          (declare (ignore g2))
          (multiple-value-bind (h2 h-init h2-rels) (p4-test-permute-graph 30 s2 d2 '() 1234)
            (declare (ignore h-init))
            (let ((res (find-space-map g1 h2 '() '() (list (cons s1 d1) (cons d1 s1)) h2-rels
                                       :max-backtracks 128 :ledger ledger)))
              (check-equal :cutoff (getf res :status))
              (check (null (getf res :map)))
              (check (= 129 (getf res :backtracks))))
            (let ((lim-ledger (make-ledger)))
              (check-equal :work-cutoff
                           (with-work-limit (lim-ledger 5000 :work-cutoff)
                             (find-space-map g1 h2 '() '() (list (cons s1 d1) (cons d1 s1)) h2-rels
                                             :max-backtracks 100000 :ledger lim-ledger))))))))))

(deftest test-phase4-operator-table-analogies
  (with-fresh-library
    (define-function 'p4-imax '(a b) '(:int :int) '(if (< a b) b a))
    (define-function 'p4-imin '(a b) '(:int :int) '(if (< a b) a b))
    (define-function 'p4-cat '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (+ (length a) (length b)) (lambda (i) (try (at a i) (at b (- i (length a)))))))
    (define-function 'p4-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
    (define-function 'p4-smax '(s) (list (seq-of :int))
      '(fold (at s 0) (lambda (a e) (if (< a e) e a)) s))
    (define-function 'p4-head '(s) (list (seq-of :int)) '(at s 0))
    ;; 1. Integer homomorphisms f : (:int, p4-imax) -> (:int, {+ - * p4-imax p4-imin})
    (let* ((*library* '(p4-imax p4-imin))
           (ledger (make-ledger))
           (pairs (loop for a from -5 to 5 append (loop for b from -5 to 5 collect (cons a b))))
           (a-col (map 'simple-vector #'car pairs))
           (b-col (map 'simple-vector #'cdr pairs))
           (rs (sb-ext:seed-random-state 20261212))
           (fresh-a (coerce (loop repeat 200 collect (- (random 1001 rs) 500)) 'simple-vector))
           (fresh-b (coerce (loop repeat 200 collect (- (random 1001 rs) 500)) 'simple-vector))
           (hits (discover-operator-analogies 'p4-imax '(+ - * p4-imax p4-imin) :int :int
                                              (cons a-col b-col)
                                              :grammar '(+ - *) :constants '(0 1) :max-size 3
                                              :fresh-cols (cons fresh-a fresh-b) :ledger ledger)))
      ;; Must discover De Morgan order duality (- 0 x): p4-imax -> p4-imin and dilation (+ x x): p4-imax -> p4-imax
      (check (find-if (lambda (h) (and (eq 'p4-imin (getf h :op2))
                                       (= -7 (values (run-term (getf h :term) '((x . 7)))))))
                      hits))
      (check (find-if (lambda (h) (and (eq 'p4-imax (getf h :op2))
                                       (= 14 (values (run-term (getf h :term) '((x . 7)))))))
                      hits))
      (check (every (lambda (h) (getf h :verified-p)) hits))
      (check (plusp (ledger-count ledger :analogy))))
    ;; 2. Cross-type homomorphisms f : ((:seq :int), p4-cat) -> (:int, {+ p4-imax p4-imin})
    (let* ((*library* '(p4-imax p4-imin p4-cat p4-sum p4-smax p4-head))
           (ledger (make-ledger))
           (rs (sb-ext:seed-random-state 20261213))
           (mk-seq (lambda () (coerce (loop repeat (+ 1 (random 4 rs)) collect (- (random 15 rs) 5)) 'simple-vector)))
           (xs (coerce (loop repeat 32 collect (funcall mk-seq)) 'simple-vector))
           (ys (coerce (loop repeat 32 collect (funcall mk-seq)) 'simple-vector))
           (fx (coerce (loop repeat 200 collect (funcall mk-seq)) 'simple-vector))
           (fy (coerce (loop repeat 200 collect (funcall mk-seq)) 'simple-vector))
           (hits (discover-operator-analogies 'p4-cat '(+ p4-imax p4-imin) (seq-of :int) :int
                                              (cons xs ys)
                                              :grammar '(length) :constants '() :max-size 2
                                              :fresh-cols (cons fx fy) :ledger ledger)))
      (check (find-if (lambda (h) (and (equal '(length x) (getf h :sexp)) (eq '+ (getf h :op2)))) hits))
      (check (find-if (lambda (h) (and (equal '(p4-sum x) (getf h :sexp)) (eq '+ (getf h :op2)))) hits))
      (check (find-if (lambda (h) (and (equal '(p4-smax x) (getf h :sexp)) (eq 'p4-imax (getf h :op2)))) hits))
      ;; Non-homomorphism p4-head must be rejected!
      (check (not (find-if (lambda (h) (equal '(p4-head x) (getf h :sexp))) hits))))))

(deftest test-phase4-audit-soundness-and-antismuggling-fixes
  ;; Regression tests for docs/claim_c_phase3_4_audit.md verified fixes (M1-M5, S2, S4):
  ;; 1. canonical-cell< strict weak ordering across symbols, strings, packages, and uninterned symbols
  (let ((pairs (list (cons '|foo| "foo")
                     (cons :foo 'foo)
                     (cons (make-symbol "X") 'x))))
    (dolist (pr pairs)
      (let ((a (car pr)) (b (cdr pr)))
        (check (not (cell= a b)))
        (check (not (eq (and (canonical-cell< a b) t) (and (canonical-cell< b a) t)))))))
  ;; 2. Defect M2: default *RESIDUAL-MDL* = T must never overwrite a verified 0-error exact program
  (with-fresh-library
    (let* ((*library* '())
           (rs (sb-ext:seed-random-state 20261210))
           (train (loop for r below 32
                        for a = (if (= r 3) 4 (- (random 13 rs) 6))
                        for b = (if (= r 3) 4 (let ((x (- (random 13 rs) 6))) (if (= x a) (1+ x) x)))
                        for c = (if (= r 3) 3 (+ 2 (random 5 rs)))
                        collect (list (list a b c) (if (= a b) (* c (* c c)) (+ a b)))))
           (task (read-task 'p4-m2-clean '((a :int) (b :int) (c :int)) :int train))
           (out (solve-task task :budget 5000000))
           (prog (outcome-program out)))
      (check-equal :solved (outcome-status out))
      (check (fits-rows-p prog task (task-rows task)))
      (check-equal 125 (run-on prog task 7 7 5))
      (check-equal 9 (run-on prog task 4 5 5))))
  ;; 3. Defect M3: DUAL-CHART-ROUTE must not bypass smallest-first confirmation of size-3 leaf truths
  (with-fresh-library
    (define-function 'p4-csum '(s) (list (seq-of :int)) '(scan 0 (lambda (a e) (+ a e)) s))
    (define-function 'p4-cdiff '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (if (= i 0) (at s 0) (- (at s i) (at s (- i 1)))))))
    (define-function 'p4-inc-all '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (let* ((*library* '(p4-csum p4-cdiff p4-inc-all))
           (rows '((((1 3 2 5)) (2 6 9 15))
                   (((0 -2 4 1)) (1 0 5 7))
                   (((3 3 1 -1)) (4 8 10 10))
                   (((-1 2 0 4)) (0 3 4 9))
                   (((2 0 -1 3)) (3 4 4 8))
                   (((4 -3 2 1)) (5 3 6 8))))
           (task (read-task 'p4-m3-size3 '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 500000)))
      (check-equal :solved (outcome-status out))
      (check-equal 3 (nodes (term-size (outcome-program out))))
      (check-equal #(11 22 33) (run-on (outcome-program out) task #(10 10 10)))))
  ;; 4. Smuggling S2: WHERE-INDEX-ROUTE synthesizes non-make_charts empty-match sentinels (-1 on :first,
  ;;    (length xs) on :last, and caller-supplied parameter default)
  (with-fresh-library
    (let* ((*library* '())
           (find-neg1 '((((0 0 4 0 2)) 2) (((0 7 0 1)) 1) (((5 0 0)) 0)
                        (((0 0 0 1)) 3) (((0 0 0 0)) -1) (((0 1 3 0)) 1)
                        (((0 0 2 0 8)) 2) (((0 0 0)) -1)))
           (last-len '((((0 0 4 0 1)) 4) (((0 7 0 0)) 1) (((1 0 0)) 0)
                       (((0 0 0 1)) 3) (((0 0 0 0)) 4) (((0 3 1 0)) 2)
                       (((0 0 2 0 0)) 2) (((0 0 0)) 3)))
           (find-dflt '((((0 0 4 0) -9) 2) (((0 1 0) -5) 1) (((5 0) -3) 0)
                        (((0 0 0 1) -8) 3) (((0 0 0 0) -9) -9) (((0 1 3 0) -4) 1)
                        (((0 0 2 0) -2) 2) (((0 0 0) -7) -7)))
           (t-first (read-task 'p4-s2-first-m1 '((xs (:seq :int))) :int find-neg1))
           (t-last (read-task 'p4-s2-last-len '((xs (:seq :int))) :int last-len))
           (t-dflt (read-task 'p4-s2-first-dflt '((xs (:seq :int)) (d :int)) :int find-dflt))
           (o-first (solve-task t-first :budget 500000))
           (o-last (solve-task t-last :budget 500000))
           (o-dflt (solve-task t-dflt :budget 500000)))
      (check-equal :solved (outcome-status o-first))
      (check-equal -1 (run-on (outcome-program o-first) t-first #(0 0 0 0 0)))
      (check-equal 3 (run-on (outcome-program o-first) t-first #(0 0 0 6 0)))
      (check-equal :solved (outcome-status o-last))
      (check-equal 5 (run-on (outcome-program o-last) t-last #(0 0 0 0 0)))
      (check-equal 3 (run-on (outcome-program o-last) t-last #(0 6 0 6 0)))
      (check-equal :solved (outcome-status o-dflt))
      (check-equal -42 (run-on (outcome-program o-dflt) t-dflt #(0 0 0 0) -42))))
  ;; 5. Smuggling S4: cold search with empty readings solves OOB 0-padded shift on >=24 positions
  ;;    without needing a dummy :LANDMARKS entry
  (with-fresh-library
    (let* ((*library* '())
           (rows '((((1 2 3 4 5)) (0 1 2 3 4))
                   (((7 -2 0 4 9 1)) (0 7 -2 0 4 9))
                   (((3 8 5 2)) (0 3 8 5))
                   (((-1 4 6 2 8)) (0 -1 4 6 2))
                   (((9 0 -3 5 1 2)) (0 9 0 -3 5 1))
                   (((4 1 -2 7)) (0 4 1 -2))))
           (task (read-task 'p4-s4-cold-oob '((xs (:seq :int))) '(:seq :int) rows))
           (out (solve-task task :budget 500000)))
      (check-equal 0 (hash-table-count (kernel-chart-readings *kernel*)))
      (check-equal :solved (outcome-status out))
      (check-equal #(0 10 20 30) (run-on (outcome-program out) task #(10 20 30 40)))))
  ;; 6. Defect M1: CONFIRMED-ENOUGH-AT-CUTOFF-P rejects last-moment (<1/10 own) or strict fits at cutoff
  (let ((p (%make-problem :spent 1050 :confirm-limit 2000))
        (h-low (make-fit :term (const 0 :int) :evidence 10d0 :strict nil :own 1000))
        (h-ok (make-fit :term (const 0 :int) :evidence 10d0 :strict nil :own 1100))
        (h-strict (make-fit :term (const 0 :int) :evidence 10d0 :strict t :own 500)))
    (check (not (confirmed-enough-at-cutoff-p p h-low)))
    (check (confirmed-enough-at-cutoff-p p h-ok))
    (check (not (confirmed-enough-at-cutoff-p p h-strict)))))
