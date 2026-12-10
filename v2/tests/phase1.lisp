(in-package #:lisploop2)

;;; Phase 1 contract tests for Claim (c) reflection prerequisites (claim_c_reflection_plan.md §5 Phase 1):
;;;   1. Store record enrichment (:problems columns PATH, SIG, and REASON + *VOCABULARY* bridge)
;;;   2. Amortized component FIT-SIZE, conditional-only strictness, and DETERMINED-PROBLEM support
;;;   3. Kraft-valid two-mode quasi-metric CORRECTION-BITS over :INT, :BOOL, (:SEQ T), (:TUPLE ...)
;;;      and bounded-exception noisy-channel MDL recovery.

(deftest test-phase1-record-path-sig-and-reason
  (with-fresh-library
    ;; Define a sequence->int library aggregate so :AGGREGATE -> ?E and TABULATE -> ?E both occur.
    (define-function 'p1-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
    (define-function 'p1-inc '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (let* ((*library* '(p1-sum p1-inc))
           (*vocabulary* (build-vocabulary *library* :words 3 :rows 48))
           (*record* (make-record))
           (seq-task (read-task 'p1-map '((x0 (:seq :int))) '(:seq :int)
                                '((((1 2 3)) (3 5 7)) (((0 4)) (1 9)) (((-2)) (-3)) (((5 1)) (11 3))
                                  (((2 2 2 2)) (5 5 5 5)))))
           (agg-task (read-task 'p1-agg '((x0 (:seq :int))) :int
                                '((((1 2 3)) 14) (((2 4)) 20) (((5)) 25) (((0 -3 2)) 13) (((1 1 1 1)) 4))))
           ;; Undetermined 2-row riddle to exercise :UNDERDETERMINED reason
           (undet-task (read-task 'p1-undet '((x0 (:seq :int))) :int '((((1 2)) 1) (((3 4)) 0))))
           ;; Unproducible tuple task under (+ -) to exercise :EMPTY-FIBER reason on leaf/cutoff
           (empty-task (let ((*grammar* '(+ -)) (*library* '()))
                         (read-task 'p1-pair '((x0 :int)) '(:tuple :int :int)
                                    '(((1) (2 0)) ((2) (3 1)) ((3) (4 0)))))))
      (solve-task seq-task :budget 2000000)
      (solve-task agg-task :budget 2000000)
      (solve-task undet-task :budget 500000)
      (let ((*grammar* '(+ -)) (*library* '()))
        (solve-task empty-task :budget 500000))
      ;; Also record an explicit :WORD-REFUTED problem row
      (let* ((*search* (make-search-state))
             (wp (make-problem :label "word-refuted-probe" :space (make-space 3)
                               :leaves (list (cons (var 'x0 :int) #(1 2 3)))
                               :type :int :target #(10 20 30))))
        (refute-problem-by-words wp)
        (settle-record *record*))
      (multiple-value-bind (problems pcols steps scols) (derivation *record*)
        (declare (ignore steps))
        (let ((paths (column-named 'path pcols))
              (sigs (column-named 'sig pcols))
              (reasons (column-named 'reason pcols))
              (winners (column-named 'winner pcols))
              (outcomes (column-named 'outcome pcols))
              (parents (column-named 'parent pcols))
              (own (column-named 'own scols))
              (spent (column-named 'spent scols))
              (sprob (column-named 'problem scols))
              (path-table (record-paths *record*)))
          (check (= (space-n problems) (length paths) (length sigs) (length reasons) (length winners)))
          ;; Root problems always receive PATH = 0 ('())
          (loop for par across parents for pid across paths
                when (none-p par) do (check-equal 0 pid))
          ;; Distinct coded paths exist for root (), ((tabulate . ?e)), and ((:aggregate . ?e))
          (check-equal 0 (position '() path-table :test #'equal))
          (check (position '((tabulate . ?e)) path-table :test #'equal))
          (check (position '((:aggregate . ?e)) path-table :test #'equal))
          (check (/= (position '((tabulate . ?e)) path-table :test #'equal)
                     (position '((:aggregate . ?e)) path-table :test #'equal)))
          ;; Vocabulary signature work was metered into RECORD-WORK and produced word bits (>= bit 12)
          (check (plusp (record-work *record*)))
          (check (some (lambda (s) (>= s (ash 1 12))) sigs)
                 "no problem received universal vocabulary word-invariant bits in SIG")
          ;; Step 0 (claim_c_audit.md §6 Step 0): every solved problem has a valid WINNER route,
          ;; every step has non-negative OWN <= SPENT, and sum(OWN) equals total root SPENT.
          (loop for out across outcomes for win across winners
                do (if (= out 1)
                       (check (and (integerp win) (<= 0 win (1- (length *route-names*)))))
                       (check (none-p win))))
          (check (every (lambda (o s) (and (>= o 0) (<= o s))) own spent))
          (check-equal (loop for sp across sprob for s across spent
                             when (none-p (svref parents sp)) sum s)
                       (reduce #'+ own))
          (multiple-value-bind (ltable lcols lkinds path-cells total-cells) (step-ledger *record*)
            (declare (ignore lkinds))
            (check (plusp (space-n ltable)))
            (check-equal total-cells (reduce #'+ (column-named 'own lcols)))
            (check (and (plusp path-cells) (<= path-cells total-cells))))
          ;; All five reason codes (:solved, :empty-fiber, :word-refuted, :underdetermined, :cutoff) are valid
          (check (every (lambda (r) (and (integerp r) (<= 0 r (1- (length *reason-names*))))) reasons))
          (dolist (expected '(:solved :empty-fiber :word-refuted :underdetermined))
            (check (find (position expected *reason-names*) reasons)
                   (format nil "expected reason ~s to appear in :PROBLEMS" expected))))))))

(deftest test-phase1-amortized-fit-size-and-support-guards
  ;; 1. Amortized component FIT-SIZE lies on the 2^-20 grid and orders ubiquitous vs. rare readings
  (let ((ubiq (component-fit-size 3 '() :prior 0.88d0))
        (rare (component-fit-size 12 '() :prior (/ 2d0 61d0)))
        (m11 (component-fit-size 11 '(1d0) :prior 0.25d0))
        (m12 (component-fit-size 12 '(1d0) :prior 0.25d0)))
    (check (= ubiq (as-cost ubiq)))
    (check (= rare (as-cost rare)))
    (check (< 1.0d0 ubiq 1.15d0))
    (check (< 2.3d0 rare 2.6d0))
    ;; Equal-arity tie-breaking by +expanded-nodes/64
    (check (< m11 m12))
    (check (= (/ 1d0 64d0) (- m12 m11))))
  ;; 2. Conditional-only strictness blocks >*max-size* unconfirmed conditionals while keeping
  ;;    non-conditional ahead-of-size decode/index hits fast under *USE-SIZE-ORDER* = NIL.
  (with-fresh-library
    (let ((*use-size-order* nil) (*strict-conditionals-only* t)
          (*grammar* '(+ - * < =)) (*max-size* 6))
      (let ((out (solve-task (read-task 'mag '((x0 :int)) :int *abs-rows*) :budget 2000000)))
        (check (null (outcome-program out)))
        (check-equal :unsolved (outcome-status out))))
    (let* ((*use-size-order* nil) (*strict-conditionals-only* t) (*max-size* 6) (*use-scan* nil)
           (rows '(((()) ()) (((3)) (10)) (((1 3)) (8 10)) (((4 1 3)) (11 8 10)) (((5 5)) (12 12))))
           (out (solve-task (read-task 'decode-ahead '((x0 (:seq :int))) '(:seq :int) rows) :budget 500000)))
      ;; 9-node sequence decode (non-conditional) is still accepted ahead of *max-size* = 6
      (check-equal :solved (outcome-status out))
      (check (= 9 (nodes (term-size (outcome-program out)))))))
  ;; 3. SUPPORTED-DETERMINED-PROBLEM rejects under-supported proper subspaces (<3 rows or <1/4 share)
  ;;    while keeping 100%-determined spaces and supported proper subspaces.
  (with-fresh-library
    (let* ((*search* (make-search-state))
           (s3 (make-space 3))
           (s8 (make-space 8))
           (s16 (make-space 16))
           (x (var 'x :int)))
      ;; 1/3 and 2/3 proper subspaces are rejected (< 3 rows)
      (check (null (supported-determined-problem s3 (vector 1 *none* *none*)
                                                 (list (cons x #(10 20 30))) '() :label "p" :type :int)))
      (check (null (supported-determined-problem s3 (vector 1 2 *none*)
                                                 (list (cons x #(10 20 30))) '() :label "p" :type :int)))
      ;; 3/3 (100% determined) is accepted on S3 itself (no extra subspace bank)
      (let ((full (supported-determined-problem s3 (vector 1 2 3)
                                                (list (cons x #(10 20 30))) '() :label "p" :type :int)))
        (check (and full (eq s3 (problem-space full)))))
      ;; 3/16 proper subspace (< 1/4 share) is rejected
      (let ((w16 (make-array 16 :initial-element *none*)))
        (setf (svref w16 0) 1 (svref w16 1) 2 (svref w16 2) 3)
        (check (null (supported-determined-problem s16 w16
                                                   (list (cons x (make-array 16 :initial-element 0)))
                                                   '() :label "p" :type :int))))
      ;; 3/8 proper subspace (>= 3 rows and >= 1/4 share) is accepted
      (let ((w8 (vector 1 *none* 2 *none* 3 *none* *none* *none*)))
        (check-equal 3 (problem-n (supported-determined-problem
                                   s8 w8 (list (cons x #(0 1 2 3 4 5 6 7))) '() :label "p" :type :int)))))))

(deftest test-phase1-kraft-two-mode-quasi-metric-and-noisy-mdl
  ;; 1. Exact identity, sparse locality, dense offset compression, and quasi-metric asymmetry
  (let* ((have (vector #(10 20 30 40 50) #(1 2 3 4 5) #(-3 0 8 9) #(7 7 7 7 7)))
         (one-cell (vector #(11 20 30 40 50) #(1 2 3 4 5) #(-3 0 8 9) #(7 7 7 7 7)))
         (all-plus1 (vector #(11 21 31 41 51) #(2 3 4 5 6) #(-2 1 9 10) #(8 8 8 8 8))))
    (check-equal 1 (correction-bits have have '(:seq :int)))
    (check (< (correction-bits one-cell have '(:seq :int)) 25))
    (check (< (correction-bits all-plus1 have '(:seq :int))
              (column-bits all-plus1 '(:seq :int))))
    ;; Oriented Lawvere quasi-metric asymmetry across irreversible projections and statuses
    (let ((long-col (vector #(10 20 30 40 50)))
          (empty-col (vector #()))
          (fault-col (vector (make-fault '/ '(1 0)) 5))
          (clean-col (vector 12345 5)))
      (check (/= (correction-bits long-col empty-col '(:seq :int))
                 (correction-bits empty-col long-col '(:seq :int))))
      (check (/= (correction-bits clean-col fault-col :int)
                 (correction-bits fault-col clean-col :int)))))
  ;; 2. Exhaustive / dense grid Kraft inequality (sum_Y 2^{-L(Y | Y_hat)} <= 1) across:
  ;;    :INT, :BOOL, (:SEQ :BOOL), (:SEQ :INT), and (:TUPLE :INT :BOOL)
  (flet ((kraft-check (candidates base type label)
           (let ((sum 0d0))
             (dolist (y candidates)
               (incf sum (expt 2d0 (- (correction-bits y base type)))))
             (check (<= sum 1.0000001d0) (format nil "Kraft sum ~,6f > 1 for ~a" sum label)))))
    (let ((int-cols (loop for a from -10 to 10
                          append (loop for b from -10 to 10 collect (vector a b)))))
      (kraft-check int-cols #(0 0) :int ":int clean base")
      (kraft-check int-cols (vector *none* 0) :int ":int partial base"))
    (let ((bool-cols (loop for m below 16
                           collect (coerce (loop for r below 4 collect (logbitp r m)) 'simple-vector))))
      (kraft-check bool-cols #(t nil t nil) :bool ":bool exhaustive"))
    (let* ((bseqs (list #() #(nil) #(t) #(nil nil) #(nil t) #(t nil) #(t t)))
           (seq-bool-cols (loop for a in bseqs append (loop for b in bseqs collect (vector a b)))))
      (kraft-check seq-bool-cols (vector #(t nil) #(nil)) '(:seq :bool) "(:seq :bool) variable-length"))
    (let* ((iseqs (append (list #())
                          (loop for a from -2 to 2 collect (vector a))
                          (loop for a from -2 to 2 append (loop for b from -2 to 2 collect (vector a b)))))
           (seq-int-cols (loop for u in iseqs append (loop for v in iseqs collect (vector u v)))))
      (kraft-check seq-int-cols (vector #(0 1) #(-1)) '(:seq :int) "(:seq :int) variable-length"))
    (let* ((tuples (loop for a from -4 to 4 append (list (list a nil) (list a t))))
           (tuple-cols (loop for u in tuples append (loop for v in tuples collect (vector u v)))))
      (kraft-check tuple-cols (vector '(0 t) '(2 nil)) '(:tuple :int :bool) "(:tuple :int :bool)")))
  ;; 3. Single-cell noise recovery on a 32-row sequence task (*MIN-RESIDUAL-ROWS* = 16)
  (with-fresh-library
    (define-function 'p1-inc-all '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (+ (at x0 i) 1))))
    (define-function 'p1-rev '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (at x0 (- (length x0) (+ i 1))))))
    (let* ((*library* '(p1-inc-all p1-rev))
           (state (sb-ext:seed-random-state 20261208))
           (rows (loop for r below 32
                       for xs = (loop repeat (1+ (mod r 5)) collect (- (random 15 state) 7))
                       for ys = (reverse (mapcar #'1+ xs))
                       collect (list (list xs)
                                     (if (= r 11) (cons (+ 1 (first ys)) (rest ys)) ys))))
           (task (read-task 'noisy-32 '((xs (:seq :int))) '(:seq :int) rows)))
      (let ((plain (let ((*residual-mdl* nil)) (solve-task task :budget 500000))))
        (check (not (eq :solved (outcome-status plain)))))
      (let* ((out (solve-task task :budget 500000))
             (prog (outcome-program out)))
        (check-equal :solved (outcome-status out))
        (check-equal #(4 3 2) (run-on prog task #(1 2 3)))))))
