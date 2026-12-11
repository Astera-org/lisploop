(in-package #:lisploop2)

;;; Gate X7 unit and contract tests (docs/plan_v2c.md §7.2 step 1, §7.4, §10 Risk 5, §11.2 X7;
;;; docs/claim_c_phase3_4_second_audit.md §§2.2 S5, 4.3, 8.2, 10 D5/D9):
;;;   1. Explicit Step-1 solution replay (:REPLAY), parameter-name invariance, out-of-scope safety,
;;;      and decoupling of CHART-ROUTE exact-target shortcuts when *USE-REPLAY* is NIL
;;;   2. Canonical row-order-invariant Problem Memo (:MEMO) across branches, permuted spaces,
;;;      HOLD-BACK subspace reuse, and tasks, without poisoning on budget-cut partial searches
;;;   3. Derivation-space counts (:NAME-COUNTS -> *PRICE-BY-NAMES* :USE, ORDER-LIBRARY-BY-COUNTS,
;;;      and orthogonal *USE-SCOPE-ORDER* / *USE-ROUTE-POLICY* ablations)
;;;   4. Minton per-item utility accounting (SAVED - SPENT) and automatic eviction of negative-ROI
;;;      readings while retaining positive-ROI items
;;;   5. 2-mode Kraft evidence-margin guard on ahead-of-size macro conditionals (no <8 row cutoff).

(deftest test-x7-step1-replay-and-chart-decoupling
  (with-fresh-library
    (define-function 'x7-inc '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (define-function 'x7-dec '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (- (at s i) 1))))
    (define-function 'x7-rev '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (at s (- (length s) (+ i 1))))))
    (define-function 'x7-dbl '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (+ (at s i) (at s i)))))
    (define-function 'x7-neg '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (- 0 (at s i)))))
    (define-function 'x7-sq '(s) (list (seq-of :int))
      '(tabulate (length s) (lambda (i) (* (at s i) (at s i)))))
    (let* ((lib '(x7-dec x7-neg x7-sq x7-inc x7-rev x7-dbl))
           (*library* (copy-list lib))
           (*record* (make-record))
           (train-in '((1 2 3) (-2 0 4 5) (7 -1) (0 3 -3 2) (4 1 8) (-5 2 0 1) (2 -4 6) (3 1 -2)))
           (test-in  '((3 0 -4 2) (9 1) (-1 -2 5) (6 4 2 0) (2 -3 7) (0 8 1 -5) (5 -1 2) (-3 4 0)))
           (fn (lambda (xs) (mapcar #'- (reverse (mapcar (lambda (x) (* 2 (1+ x))) xs)))))
           (task-a (read-task 'x7-train '((xs (:seq :int))) '(:seq :int)
                              (loop for s in train-in collect (list (list s) (funcall fn s)))))
           (task-b (read-task 'x7-test '((arr (:seq :int))) '(:seq :int)
                              (loop for s in test-in collect (list (list s) (funcall fn s))))))
      ;; 1. Cold solve on TASK-A records the 4-operator composition in *RECORD*
      (let ((cold-b (let ((*record* nil)) (solve-task task-b :budget 5000000)))
            (out-a (solve-task task-a :budget 5000000)))
        (check-equal :solved (outcome-status out-a))
        (check-equal :solved (outcome-status cold-b))
        (multiple-value-bind (readings skeletons policy learn-cells replay)
            (reflect-record *record*)
          (declare (ignore readings skeletons policy))
          (check (plusp learn-cells))
          (check (plusp (length (gethash '(:seq :int) replay)))))
        ;; 2. Replay alone (all other reflection switches NIL) solves TASK-B on Step 1 via :REPLAY
        (let* ((rep-rec (make-record))
               (*record* rep-rec)
               (*use-replay* t)
               (*use-chart-readings* nil)
               (*use-learned-skeletons* nil)
               (*use-route-policy* nil)
               (*use-scope-order* nil)
               (warm-b (solve-task task-b :budget 5000000))
               (led (kernel-last-ledger *kernel*)))
          (check-equal :solved (outcome-status warm-b))
          (check-equal #(-12 4 -8) (run-on (outcome-program warm-b) task-b #(3 -3 5)))
          (check (plusp (ledger-count led :replay)))
          (check (< (* 10 (outcome-work warm-b)) (outcome-work cold-b)))
          (multiple-value-bind (problems pcols) (derivation rep-rec)
            (declare (ignore problems))
            (check-equal (position :replay *route-names*)
                         (svref (column-named 'winner pcols) 0))))
        ;; 3. Out-of-scope safety: removing X7-DBL from *LIBRARY* blocks replay of X7-DBL terms
        (let* ((*library* '(x7-dec x7-neg x7-sq x7-inc x7-rev))
               (*search* (make-search-state))
               (root-b (root-problem task-b (task-rows task-b))))
          (check (null (replay-candidates-for root-b))))
        ;; 4. Decoupling CHART-ROUTE exact-target shortcuts when *USE-REPLAY* is NIL (second audit D5)
        (let* ((*library* '())
               (stask (read-task 'x7-scalar '((x0 (:seq :int))) :int
                                 '((((1 2 3)) 5) (((4 5)) 10) (((0 2 1 3)) 4)
                                   (((3 3 2)) 9) (((6 1)) 14) (((2 4 1)) 7))))
               (*search* (make-search-state))
               (sroot (root-problem stask (task-rows stask))))
          (clrhash (kernel-chart-readings *kernel*))
          (setf (gethash '() (kernel-chart-readings *kernel*))
                '((:sexp (+ (+ (at $0 0) (at $0 0)) (length $0))
                   :places (($0 (:seq :int))) :type :int)))
          (ensure-bank sroot)
          (let ((*use-replay* t))
            (check-equal :replay (first (determining-chart-level1 sroot (problem-bank sroot)
                                                                  (search-ledger *search*)))))
          (let ((*use-replay* nil))
            (check (not (eq :replay (first (determining-chart-level1 sroot (problem-bank sroot)
                                                                     (search-ledger *search*))))))))))))

(deftest test-x7-problem-memo-across-branches-holdback-and-tasks
  (with-fresh-library
    (let* ((*library* '())
           (*use-problem-memo* t)
           (rows1 '(((3 1) 10) ((-2 4) 8) ((5 -3) 22) ((0 2) 2) ((4 -1) 15) ((-3 -2) 7)))
           ;; Same mathematical problem with reversed row order and renamed parameters!
           (rows2 (reverse rows1))
           (t1 (read-task 'x7-m1 '((a :int) (b :int)) :int rows1))
           (t2 (read-task 'x7-m2 '((u :int) (v :int)) :int rows2)))
      ;; 1. First solve populates KERNEL-PROBLEM-MEMO; second solve with permuted rows & renamed vars
      ;;    hits :MEMO on its first step without allocating any enumeration bank!
      (let ((o1 (solve-task t1 :budget 1000000)))
        (check-equal :solved (outcome-status o1))
        (check (plusp (hash-table-count (kernel-problem-memo *kernel*))))
        (let* ((rec2 (make-record))
               (*record* rec2)
               (o2 (solve-task t2 :budget 1000000))
               (led2 (kernel-last-ledger *kernel*)))
          (check-equal :solved (outcome-status o2))
          (check-equal 52 (run-on (outcome-program o2) t2 7 3))
          (check (plusp (ledger-count led2 :memo)))
          (check-equal 0 (ledger-count led2 :enumerate))
          (check (< (* 10 (outcome-work o2)) (outcome-work o1)))
          (multiple-value-bind (problems pcols) (derivation rec2)
            (declare (ignore problems))
            (check-equal (position :memo *route-names*)
                         (svref (column-named 'winner pcols) 0)))))
      ;; 2. Budget-truncated search must NEVER record a false :EXHAUSTED entry in the memo
      (clrhash (kernel-problem-memo *kernel*))
      (let* ((hard (read-task 'x7-hard '((a :int) (b :int)) :int rows1))
             (tiny-out (solve-task hard :budget 15))
             (full-out (solve-task hard :budget 1000000)))
        (check-equal :unsolved (outcome-status tiny-out))
        (check-equal :solved (outcome-status full-out)))
      ;; 3. Within-task (:TASK) memoization under :HOLD-BACK T reuses identical determined subspaces
      ;;    (holding back either empty-sequence OOB row leaves the exact same determined index subspace!)
      (let* ((oob-rows '(((()) 0) ((()) 0)
                         (((9 4 7 2)) 7) (((3 1 8 5 6)) 8) (((-2 0 5)) 5)
                         (((4 -1 3 9)) 3) (((7 2 6)) 6) (((1 5 4 8)) 4)))
             (otask (read-task 'x7-oob-hb '((xs (:seq :int))) :int oob-rows))
             (o-nomemo (let ((*use-problem-memo* nil)) (solve-task otask :budget 1000000 :hold-back t)))
             (o-memo   (let ((*use-problem-memo* :task)) (solve-task otask :budget 1000000 :hold-back t))))
        (check-equal :solved (outcome-status o-nomemo))
        (check-equal :solved (outcome-status o-memo))
        (check (plusp (ledger-count (kernel-last-ledger *kernel*) :memo)))
        (check (< (outcome-work o-memo) (outcome-work o-nomemo)))))))

(deftest test-x7-derivation-counts-and-ablation-switches
  (with-fresh-library
    (define-function 'x7-used1 '(x) '(:int) '(+ (* x x) 1))
    (define-function 'x7-used2 '(x) '(:int) '(- (* x 3) 2))
    (define-function 'x7-unused1 '(x) '(:int) '(+ x 99))
    (define-function 'x7-unused2 '(x) '(:int) '(- x 99))
    (let* ((lib '(x7-unused1 x7-unused2 x7-used1 x7-used2))
           (*library* (copy-list lib))
           (*record* (make-record))
           (inputs '((-3) (-1) (0) (2) (4) (5) (-2) (3)))
           (t1 (read-task 'x7-c1 '((x :int)) :int
                          (loop for (v) in inputs collect (list (list v) (- (* (+ (* v v) 1) 3) 2)))))
           (t2 (read-task 'x7-c2 '((x :int)) :int
                          (loop for (v) in inputs collect (list (list v) (+ (* (- (* v 3) 2) (- (* v 3) 2)) 1))))))
      (check-equal :solved (outcome-status (solve-task t1 :budget 500000)))
      (check-equal :solved (outcome-status (solve-task t2 :budget 500000)))
      (reflect-record *record* :min-tasks 1 :prior-cells 5000)
      (let* ((policy (kernel-route-policy *kernel*))
             (nc (gethash :name-counts policy)))
        (check (equal nc (names-used *record*)))
        (check (plusp (or (cdr (assoc 'x7-used1 nc)) 0)))
        (check (null (assoc 'x7-unused1 nc)))
        ;; ORDER-LIBRARY-BY-COUNTS puts used operators before unused distractors
        (let ((ordered (order-library-by-counts lib)))
          (check (< (position 'x7-used1 ordered) (position 'x7-unused1 ordered)))
          (check (< (position 'x7-used2 ordered) (position 'x7-unused2 ordered))))
        ;; USE-PRICES automatically reads reflected :NAME-COUNTS when *NAME-COUNTS* is empty
        (let* ((*name-counts* '())
               (prices (use-prices)))
          (check (< (gethash 'x7-used1 prices) (gethash 'x7-unused1 prices))))
        ;; Ablation switches *USE-SCOPE-ORDER* and *USE-ROUTE-POLICY* cleanly isolate mechanisms
        (let* ((*search* (make-search-state))
               (stask (read-task 'x7-s '((xs (:seq :int))) :int '((((1 2)) 3) (((3 4)) 7))))
               (sroot (root-problem stask (task-rows stask)))
               (froute (make-route :name :fold :step #'identity :cost (constantly 10)
                                   :bound (constantly 3) :targetless (constantly t))))
          (setf (gethash (cons '() :fold) policy) 12
                (gethash :seen-scope policy) #(x7-used1 x7-unused1)
                (gethash (cons :ops '()) policy) #(x7-used1))
          (check-equal 1 (let ((*use-scope-order* t)) (path-scope-rank sroot (find-op 'x7-unused1 '(:int)))))
          (check-equal 0 (let ((*use-scope-order* nil)) (path-scope-rank sroot (find-op 'x7-unused1 '(:int)))))
          (check-equal 12 (let ((*use-route-policy* t)) (policy-route-multiplier sroot froute policy)))
          (check-equal *targetless-route-prior*
                       (let ((*use-route-policy* nil)) (policy-route-multiplier sroot froute policy))))))))

(deftest test-x7-minton-utility-eviction
  (with-fresh-library
    (let* ((*library* '())
           (*use-minton-utility* t)
           (*minton-min-trials* 3)
           (*minton-grace-cells* 20)
           (good-entry '(:sexp (try (at (where (length $0) (lambda (v0) (< 0 (at $0 v0)))) 0) (length $0))
                         :places (($0 (:seq :int))) :type :int))
           (bad-entry  '(:sexp (fold 0 (lambda (v0 v1) (+ (* v0 3) (+ v1 7))) $0)
                         :places (($0 (:seq :int))) :type :int))
           (good-key (reading-item-key good-entry))
           (bad-key  (reading-item-key bad-entry)))
      (setf (gethash :landmarks (kernel-chart-readings *kernel*))
            (list good-entry bad-entry))
      (flet ((make-idx-task (name seed)
               (let* ((rows (make-floating-obj-rows seed 10 :crop))
                      (idx-rows (loop for ((xs) nil) in rows
                                      for pos = (or (position-if #'plusp xs) (length xs))
                                      collect (list (list xs) (+ pos 1)))))
                 (read-task name '((x0 (:seq :int))) :int idx-rows))))
        (dolist (seed '(20261230 20261231 20261232))
          (check-equal :solved (outcome-status (solve-task (make-idx-task 'x7-idx seed) :budget 500000))))
        (let ((good-st (gethash good-key (kernel-item-utility *kernel*)))
              (bad-st  (gethash bad-key  (kernel-item-utility *kernel*)))
              (summary (minton-utility-summary)))
          (check (and good-st (plusp (item-stat-wins good-st)) (not (item-stat-evicted good-st))))
          (check (and bad-st (zerop (item-stat-wins bad-st)) (item-stat-evicted bad-st)))
          (check-equal 1 (getf summary :evicted))
          (check-equal 1 (getf summary :active))
          ;; On the 4th task, evicted BAD-ENTRY spends ZERO additional cells!
          (let ((spent-before (item-stat-spent bad-st)))
            (check-equal :solved (outcome-status (solve-task (make-idx-task 'x7-idx4 20261233) :budget 500000)))
            (check-equal spent-before (item-stat-spent bad-st))))))))

(deftest test-x7-principled-kraft-conditional-guard
  (with-fresh-library
    ;; 3-row sequence task with a reflected shift reading may NOT accept a >*max-size* color-specific
    ;; conditional patch whose local and root Kraft margins are both < *MIN-MACRO-CONDITIONAL-EVIDENCE*.
    (let* ((*library* '())
           (rows3 '((((0 0 2 0 0 1 0 0)) (0 0 0 0 2 1 0 0))
                    (((0 2 0 0 1 0 0 0)) (0 0 0 2 1 0 0 0))
                    (((2 0 0 0 0 0 1 0)) (0 0 2 0 0 0 1 0))))
           (tk3 (read-task 'x7-3row-spurious '((x0 (:seq :int))) '(:seq :int) rows3)))
      (setf (gethash '((tabulate . ?e)) (kernel-chart-readings *kernel*))
            '((:sexp (try (at $0 (- v0 (+ 1 1))) 0) :places (($0 (:seq :int))) :type :int)))
      (let ((out (solve-task tk3 :budget 1500000)))
        (check (not (eq :solved (outcome-status out))))))))
