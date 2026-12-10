(in-package #:lisploop2)

;;; Readers of the record of a search (plan section 7.4).
;;;
;;; The record is two spaces, the problems and the steps (record.lisp). A reader is a function
;;; from those to a table, and a table is again a space with columns: one row for each group of
;;; rows of the record, with the cells that the group shares and the sums over it. So what a
;;; reader returns can be read by another reader, enumerated in a bank, or given to a problem as
;;; its leaves, with the operations that read anything else in the store.
;;;
;;; Every table is made by TALLY, which is the store's group-by (GROUP-ROWS) followed by its
;;; move of a column back along a map (COLLECT). Two readers are built on it:
;;;   ROUTE-CALIBRATION  what the steps of a route cost, beside what the route said they would
;;;   CONSTRUCT-TABLE    which constructs pose problems that get solved, and at what cost
;;; A third reader does not return a table. It walks the answers and returns a list:
;;;   NAMES-USED         how often each operator is used in the answers that were accepted
;;; No search reads any of them yet. They are what the order of the routes and the price of a
;;; name by use would be set from. The scheduler's predictions are not set from them: a search
;;; corrects those from its own steps (CELL-COST in store.lisp).

(defun column-named (name columns)
  "The column of the variable named NAME among COLUMNS, an alist from a variable to its column."
  (cdr (or (find name columns :key (lambda (c) (term-head (car c)))) (error "No column ~a" name))))

(defun coded (values &key (test #'equal))
  "A column of whole numbers for VALUES, a sequence of anything: equal values get one number, and
the numbers go from 0 in the order in which the values first appear. Returns the column and the
list of the values in the order of their numbers. A cell cannot hold a name (README, decision
15), so this is how a name becomes the key of a table."
  (let ((seen '()))
    (values (map 'simple-vector
                 (lambda (value)
                   (or (position value seen :test test)
                       (progn (setf seen (append seen (list value))) (1- (length seen)))))
                 values)
            seen)))

(defun tally (keys sums n)
  "Group N rows by the columns KEYS and add up each of the columns SUMS within a group. KEYS and
SUMS are alists from a variable to its column, as the leaves of a problem are. Returns the table:
a space with one row for each group, in the order in which the groups first appear, and its
columns, which are the keys, then COUNT, the number of rows in the group, then the sums. The
third value is the map from the N rows to the rows of the table. A cell of SUMS must be a number."
  (multiple-value-bind (groups count) (group-rows (mapcar #'cdr keys) n)
    (flet ((gathered (column reduce)
             (map 'simple-vector reduce (collect groups count column))))
      (values (make-space count :name :groups)
              (append (loop for (variable . column) in keys
                            ;; every row of a group has the same cell here: the first stands for all
                            collect (cons variable
                                          (let ((cells (make-array count :initial-element nil))
                                                (filled (make-array count :initial-element nil)))
                                            (dotimes (r n cells)
                                              (let ((g (svref groups r)))
                                                (unless (svref filled g)
                                                  (setf (svref filled g) t (svref cells g) (svref column r))))))))
                      (list (cons (var 'count :int)
                                  (let ((counts (make-array count :initial-element 0)))
                                    (dotimes (r n counts) (incf (svref counts (svref groups r)))))))
                      (loop for (variable . column) in sums
                            collect (cons variable (gathered column (lambda (cells) (reduce #'+ cells))))))
              groups))))

;;; --- what a problem is asked for, and how it was posed ---

(defun problem-kind (requirement)
  "What a problem is asked for, read off its requirement: the names of its holes, and :PULLED-BACK
when the requirement is not the solved form (= hole wanted) but was pulled back through a
construct. A list, such as (ELEMENT) or (KEEP :PULLED-BACK)."
  (append (mapcar #'term-head (term-holes requirement))
          (unless (eq :hole (term-kind (first (term-args requirement)))) '(:pulled-back))))

(defun construct-kind (construct library)
  "How a problem was posed, read off the construct, which is the parent's requirement with the
construct chosen in its hole: the name of the construct's outermost operator, :AGGREGATE where
that is one of the functions named in LIBRARY, and :SAME-HOLE where the parent's hole was not
filled at all and the problem is the parent's on another space."
  (let ((inner (first (term-args construct))))
    (cond ((eq :hole (term-kind inner)) :same-hole)
          ((member (op-name (term-head inner)) library) :aggregate)
          (t (op-name (term-head inner))))))

;;; --- the three readers ---

(defun step-readings (problems problem-columns step-columns &key (cap 100000000))
  "Three columns over the steps, from which the tables of steps are made. ROOT is true for a
step of a root problem. MOVE is the route of the step as its number in *ROUTE-NAMES*, and -1 for
a step that had no route and for the first step of a root problem: that step makes the problem's
bank and its routes, and its cost is not the route's. PREDICTED is what the route said the step
would cost, counted up to CAP, since a route with nothing cheap left to try predicts a very large
cost; it is 0 where MOVE is -1."
  (let* ((problem (column-named 'problem step-columns))
         (root (map 'simple-vector #'none-p (reindex problem (column-named 'parent problem-columns))))
         (seen (make-array (space-n problems) :initial-element nil))
         (move (map 'simple-vector
                    (lambda (p route root)
                      (prog1 (if (or (none-p route) (and root (not (svref seen p)))) -1 route)
                        (setf (svref seen p) t)))
                    problem (column-named 'route step-columns) root))
         (predicted (map 'simple-vector
                         (lambda (m cost) (if (minusp m) 0 (min cost cap)))
                         move (column-named 'predicted step-columns))))
    (values root move predicted)))

(defun route-calibration (record &key (cap 100000000))
  "What the steps of each route cost, beside what the route said they would, by what the step's
problem was asked for. Returns a table with one row for each kind of problem and route that
occur, and its columns: KIND, a number; ROUTE, as STEP-READINGS gives a move; COUNT, the steps;
PREDICTED and SPENT, in cells. The third value is the list of the kinds (PROBLEM-KIND) in the
order of their numbers. SPENT over PREDICTED is the factor by which that route's predictions
were off for that kind of problem. This is the count of moves of plan section 7.4."
  (multiple-value-bind (problems problem-columns steps step-columns) (derivation record)
    (multiple-value-bind (root move predicted) (step-readings problems problem-columns step-columns :cap cap)
      (declare (ignore root))
      (multiple-value-bind (kind kinds)
          (coded (map 'list #'problem-kind (column-named 'requirement problem-columns)))
        (multiple-value-bind (table columns)
            (tally (list (cons (var 'kind :int) (reindex (column-named 'problem step-columns) kind))
                         (cons (var 'route :int) move))
                   (list (cons (var 'predicted :int) predicted)
                         (cons (var 'spent :int) (column-named 'spent step-columns))
                         (cons (var 'own :int) (column-named 'own step-columns)))
                   (space-n steps))
          (values table columns kinds))))))

(defun construct-table (record &key (library *library*))
  "Which constructs pose problems that get solved. Returns a table with one row for each way a
problem was posed and each kind of problem posed that way, and its columns: HOW and KIND,
numbers; COUNT, the problems posed; SOLVED, how many of them were solved; and SPENT, the cells
spent under them. The third and fourth values are the lists of the ways (CONSTRUCT-KIND, with
LIBRARY) and of the kinds (PROBLEM-KIND), in the order of their numbers. A root problem was posed
by no construct and is not in the table. This is a first form of the table from a problem to the
move that succeeded (plan section 7.4)."
  (multiple-value-bind (problems problem-columns) (derivation record)
    (let* ((construct (column-named 'construct problem-columns))
           ;; the problems that a construct posed, as the map from them into the problems
           (posed (nth-value 1 (subspace problems (map 'simple-vector (lambda (c) (not (none-p c))) construct)
                                         :name :posed))))
      (multiple-value-bind (how ways)
          (coded (map 'list (lambda (c) (construct-kind c library)) (reindex posed construct)))
        (multiple-value-bind (kind kinds)
            (coded (map 'list #'problem-kind (reindex posed (column-named 'requirement problem-columns))))
          (multiple-value-bind (table columns)
              (tally (list (cons (var 'how :int) how) (cons (var 'kind :int) kind))
                     (list (cons (var 'solved :int)
                                 (map 'simple-vector (lambda (outcome) (if (= outcome 1) 1 0))
                                      (reindex posed (column-named 'outcome problem-columns))))
                           (cons (var 'spent :int) (reindex posed (column-named 'spent problem-columns))))
                     (length posed))
            (values table columns ways kinds)))))))

(defun names-used (record)
  "How often each operator is used in the answers of the root problems that were solved: a list
of (name . count), the most used first, and by name among equals. This is the form of
*NAME-COUNTS*, from which a name is priced by its use (plan section 7.1, change 5), and the
counts of use of plan section 7.4."
  (multiple-value-bind (problems columns) (derivation record)
    (declare (ignore problems))
    (let ((counts (make-hash-table :test 'eq)))
      (labels ((walk (term)
                 (case (term-kind term)
                   (:app (incf (gethash (op-name (term-head term)) counts 0))
                    (mapc #'walk (term-args term)))
                   (:lam (mapc #'walk (term-args term))))))
        (loop for parent across (column-named 'parent columns)
              for outcome across (column-named 'outcome columns)
              for answer across (column-named 'answer columns)
              ;; the answer of a root is its requirement (= ?h wanted) with the program in the hole
              do (when (and (none-p parent) (= outcome 1)) (walk (first (term-args answer))))))
      (sort (loop for name being the hash-keys of counts using (hash-value count)
                  collect (cons name count))
            (lambda (a b)
              (or (> (cdr a) (cdr b))
                  (and (= (cdr a) (cdr b)) (string< (symbol-name (car a)) (symbol-name (car b))))))))))

(defun hole-fill-term (requirement answer)
  "The subterm that ANSWER holds where REQUIREMENT has its hole."
  (cond ((eq requirement answer) nil)
        ((eq :hole (term-kind requirement)) answer)
        (t (loop for x in (term-args requirement) for y in (term-args answer)
                 for f = (and (term-p x) (term-p y) (hole-fill-term x y))
                 when f return f))))

(defun collect-subterms (term &optional (seen (make-hash-table :test 'eq)))
  (unless (gethash term seen)
    (setf (gethash term seen) t)
    (dolist (a (term-args term)) (when (term-p a) (collect-subterms a seen))))
  seen)

(defun on-answer-path (problems problem-columns)
  "Boolean vector over :PROBLEMS marking the problems whose accepted answer is a subterm of their
root's accepted program (claim_c_audit.md section 2, section 6 Step 0)."
  (let* ((np (space-n problems))
         (parent (column-named 'parent problem-columns))
         (outcome (column-named 'outcome problem-columns))
         (req (column-named 'requirement problem-columns))
         (ans (column-named 'answer problem-columns))
         (root-subs (make-array np :initial-element nil))
         (on (make-array np :initial-element nil)))
    (dotimes (p np on)
      (when (and (= 1 (svref outcome p)) (not (none-p (svref ans p))))
        (let ((fill (hole-fill-term (svref req p) (svref ans p)))
              (par (svref parent p)))
          (cond ((none-p par)
                 (when fill
                   (setf (svref on p) t
                         (svref root-subs p) (collect-subterms fill))))
                ((and fill (svref on par) (gethash fill (svref root-subs par)))
                 (setf (svref on p) t
                       (svref root-subs p) (svref root-subs par)))))))))

(defun step-ledger (record)
  "Step 0 ledger reader (claim_c_audit.md section 2, section 3.4-3.5, section 6 Step 0): tallies
step-exclusive OWN cells by (KIND, ROUTE, WANTED) via TALLY, and sums exact answer-path cells from
:PROBLEMS's recorded WINNER route with zero heuristic path inference. Returns
(VALUES TABLE COLUMNS KINDS PATH-CELLS TOTAL-CELLS)."
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (let* ((sp (column-named 'problem scols))
           (sr (column-named 'route scols))
           (own (column-named 'own scols))
           (winner (column-named 'winner pcols))
           (wanted (map 'simple-vector (lambda (b) (if (none-p b) 0 1))
                        (reindex sp (column-named 'bits pcols))))
           (move (map 'simple-vector (lambda (r) (if (none-p r) -1 r)) sr))
           (on-p (on-answer-path problems pcols))
           (path-cells (loop for s below (space-n steps)
                             for p = (svref sp s)
                             for r = (svref sr s)
                             when (and (svref on-p p)
                                       (or (none-p r) (eql r (svref winner p))))
                               sum (svref own s)))
           (total-cells (reduce #'+ own)))
      (multiple-value-bind (kind kinds)
          (coded (map 'list #'problem-kind (column-named 'requirement pcols)))
        (multiple-value-bind (table columns)
            (tally (list (cons (var 'kind :int) (reindex sp kind))
                         (cons (var 'route :int) move)
                         (cons (var 'wanted :int) wanted))
                   (list (cons (var 'own :int) own))
                   (space-n steps))
          (values table columns kinds path-cells total-cells))))))

;;; --- Phase 3: Cross-task store reflection (claim_c_reflection_plan.md §5 Phase 3 & §A.1-A.3;
;;;     claim_c_audit.md §§4, 6 Steps 2-4, 9.5, 10.1; docs/claim_c_phase3/README.md §5) ---
;;;
;;; Three store learners turn settled :PROBLEMS and :STEPS spaces into guarded search priors:
;;;   1. REFLECT-READINGS   Module 3A: parameter-anonymized bottom-cut coordinate readings by
;;;                         PATH-CHAIN and root/sequence boundary :LANDMARKS, canonicalized across
;;;                         tasks on a shared 32-row probe space via GROUP-ROWS (never laws.lisp).
;;;   2. REFLECT-SKELETONS  Module 3C: two-boundary leaf-restricted TABULATE skeletons (L(X), G(X))
;;;                         paired across outer length L and 1..3-element inner access basis G.
;;;   3. REFLECT-POLICY     Module 3B: empirical (PATH-CHAIN . ROUTE) deferral multipliers for
;;;                         low-yield :TARGET NIL routes (:FOLD, :AGGREGATE, :SELECT) from route
;;;                         SPENT-per-win normalized by intrinsic PREDICTED cost (linear in SPENT),
;;;                         with 100% unscaled confirmation fallback
;;;                         (docs/claim_c_phase3_4_audit.md section 1.2 Defect M5).

(defparameter *probe-edge-seq0*
  (vector #() #(0) #(1) #(-1) #(0 0 0) #(1 -1 2) #(2 0 -2 2) #(3 1 4 1 5))
  "Eight universal boundary sequences for $0 (empty, singletons 0/1/-1, constant, signed/ties;
docs/plan_v2c.md section 7.5 Rule 4).")

(defparameter *probe-edge-seq1*
  (vector #(1 2) #() #(0) #(-1 0 1 2) #(0 0) #(1 -1 2) #(5 -3) #(-2 4 0 3 1))
  "Eight universal boundary sequences for $1 testing unequal, empty, singleton, and matching lengths.")

(defparameter *probe-edge-idx*
  #(0 0 1 2 1 3 0 4)
  "Eight deterministic index values for V0 spanning 0, interior positions, and sequence boundaries.")

(defun joint-anonymize-terms (terms root-vars &key (max-places 2))
  "Replace free variables of TERMS that belong to ROOT-VARS with positional placeholders $0, $1 in
order of first appearance (docs/claim_c_phase3/README.md §4.3, §5 Module 3A/3C). Returns
(VALUES ANON-TERMS PLACE-SPECS), or NIL if any term contains holes or > MAX-PLACES root variables."
  (when (some #'term-holes terms) (return-from joint-anonymize-terms nil))
  (let ((rvars '()))
    (dolist (tm terms)
      (dolist (v (term-variables tm))
        (when (and (member v root-vars :test #'eq) (not (member v rvars :test #'eq)))
          (push v rvars))))
    (setf rvars (nreverse rvars))
    (when (> (length rvars) max-places) (return-from joint-anonymize-terms nil))
    (let* ((places (loop for rv in rvars for k from 0 collect (place-var k (term-type rv))))
           (subst (mapcar #'cons rvars places)))
      (values (if subst (mapcar (lambda (tm) (substitute-term tm subst)) terms) terms)
              (loop for pv in places collect (list (term-head pv) (term-type pv)))))))

(defun anonymize-term (term root-vars)
  "Anonymize a single candidate TERM against ROOT-VARS into (VALUES ANON-TERM PLACE-SPECS)."
  (multiple-value-bind (anon places) (joint-anonymize-terms (list term) root-vars)
    (when anon (values (first anon) places))))

(defun program-generated-probe-seq (row-idx state)
  "Generate a (:seq :int) probe input by evaluating small language programs (TABULATE over arithmetic
and conditionals) rather than task-shaped distributions (docs/plan_v2c.md section 7.5 Rule 4;
docs/claim_c_phase3_4_audit.md section 2.2 S4, Directive D2.3)."
  (let* ((n (+ 2 (random 7 state)))
         (a (random (max 1 n) state))
         (b (- (random 11 state) 5))
         (c (+ a (random (max 1 (- n a)) state)))
         (k (+ 2 (random 3 state)))
         (prog-kind (mod row-idx 8))
         (vec (make-array n)))
    (dotimes (i n vec)
      (setf (svref vec i)
            (ecase prog-kind
              (0 (- i a))                                              ; (tabulate n (i -> (- i a)))
              (1 (* b (mod i k)))                                      ; (tabulate n (i -> (* b (mod i k))))
              (2 (if (< i a) 0 (- b i)))                               ; (tabulate n (i -> (if (< i a) 0 (- b i))))
              (3 (if (< c i) 0 (+ b i)))                               ; (tabulate n (i -> (if (< c i) 0 (+ b i))))
              (4 (if (= i a) (if (zerop b) 1 b) 0))                    ; (tabulate n (i -> (if (= i a) b 0)))
              (5 (if (< (mod i 2) 1) a b))                             ; (tabulate n (i -> (if (< (mod i 2) 1) a b)))
              (6 (- (* i i) a))                                        ; (tabulate n (i -> (- (* i i) a)))
              (7 (if (< i a) 0 (if (< c i) 0 (+ 1 (mod (+ i b) k)))))))))) ; two-step conditional

(defun canonical-var-column (var &optional (nrows 32))
  "Deterministic NROWS probe column for variable VAR, shared across all candidates so behavioral
equivalence via GROUP-ROWS is independent of arity or discovery order (claim_c_audit.md §10.1 L3)."
  (let* ((name (term-head var)) (type (term-type var))
         (seed (logand #x7fffffff (+ 20261209 (* 131 (sxhash (list (symbol-name name) type))))))
         (state (sb-ext:seed-random-state (max 1 seed)))
         (col (make-array nrows)))
    (dotimes (r nrows col)
      (setf (svref col r)
            (cond ((and (< r 8) (eq name '$0) (equal type (seq-of :int))) (svref *probe-edge-seq0* r))
                  ((and (< r 8) (eq name '$1) (equal type (seq-of :int))) (svref *probe-edge-seq1* r))
                  ((and (< r 8) (eq name 'v0) (eq type :int)) (svref *probe-edge-idx* r))
                  ((and (eq name 'v0) (eq type :int)) (mod (+ (* r 5) 1) 11))
                  ((and (eq name 'v1) (eq type :int)) (mod (+ (* r 7) 2) 11))
                  ((and (equal type (seq-of :int)) (zerop (mod r 2))) (program-generated-probe-seq r state))
                  (t (made-up-value type state)))))))

(defun canonical-probe-envs (vars col-cache &optional (nrows 32))
  "List of NROWS evaluation environments over VARS, reading/populating COL-CACHE."
  (let ((cols (loop for v in vars
                    for key = (cons (term-head v) (term-type v))
                    collect (cons (term-head v)
                                  (or (gethash key col-cache)
                                      (setf (gethash key col-cache) (canonical-var-column v nrows)))))))
    (loop for r below nrows
          collect (loop for (nm . col) in cols collect (cons nm (svref col r))))))

(defun informative-probe-vec-p (vec require-non-constant)
  (let ((first-val *none*) (varied nil) (any-val nil))
    (loop for v across vec
          unless (status-p v)
            do (setf any-val t)
               (if (none-p first-val)
                   (setf first-val v)
                   (unless (cell= v first-val) (setf varied t))))
    (and any-val (or (not require-non-constant) varied))))

(defun eval-probe-vector (term col-cache ledger &key (nrows 32) (require-non-constant t))
  "Evaluate anonymized TERM on the NROWS canonical probe rows, charging LEDGER (:REFLECT)."
  (let ((envs (canonical-probe-envs (term-variables term) col-cache nrows))
        (vec (make-array nrows)))
    (loop for env in envs for r from 0
          do (multiple-value-bind (val work) (run-term term env :fuel 20000)
               (charge ledger :reflect (max 1 work))
               (setf (svref vec r) val)))
    (and (informative-probe-vec-p vec require-non-constant) vec)))

(defun dedup-raw-probe-items (items)
  "Collapse pointer-identical hash-consed terms before probe evaluation, unioning root support."
  (let ((by-term (make-hash-table :test 'eq)) (order '()))
    (dolist (it items)
      (destructuring-bind (tm places root-id) it
        (let ((cur (gethash tm by-term)))
          (cond ((null cur)
                 (setf (gethash tm by-term) (list tm places (list root-id)))
                 (push tm order))
                (t (pushnew root-id (third cur)))))))
    (loop for tm in (nreverse order) collect (gethash tm by-term))))

(defun better-rep-term-p (cand-tm best-tm)
  (let ((cs (term-size cand-tm)) (bs (term-size best-tm)))
    (or (< cs bs)
        (and (= cs bs)
             (string< (prin1-to-string (term->sexp cand-tm))
                      (prin1-to-string (term->sexp best-tm)))))))

(defun probe-canonicalize-same-type (items ledger col-cache &key (nrows 32) (require-non-constant t))
  "Group behaviorally identical terms of one type via GROUP-ROWS on NROWS canonical probe observations,
picking the smallest deterministic AST representative and unioning distinct task roots."
  (let ((evaled '()))
    (dolist (entry (dedup-raw-probe-items items))
      (let ((vec (eval-probe-vector (first entry) col-cache ledger
                                    :nrows nrows :require-non-constant require-non-constant)))
        (when vec (push (cons vec entry) evaled))))
    (setf evaled (nreverse evaled))
    (unless evaled (return-from probe-canonicalize-same-type nil))
    (let* ((m (length evaled))
           (arr (coerce evaled 'simple-vector))
           (obs-cols (loop for r below nrows
                           collect (let ((c (make-array m)))
                                     (dotimes (i m c) (setf (svref c i) (svref (car (svref arr i)) r)))))))
      (multiple-value-bind (groups ngroups) (group-rows obs-cols m)
        (charge ledger :reflect (* nrows m))
        (let ((best-tm (make-array ngroups :initial-element nil))
              (best-pl (make-array ngroups :initial-element nil))
              (roots (make-array ngroups :initial-element '()))
              (members (make-array ngroups :initial-element '())))
          (dotimes (i m)
            (destructuring-bind (vec tm places rids) (svref arr i)
              (declare (ignore vec))
              (let ((g (svref groups i)))
                (push tm (svref members g))
                (dolist (rid rids) (pushnew rid (svref roots g)))
                (when (or (null (svref best-tm g)) (better-rep-term-p tm (svref best-tm g)))
                  (setf (svref best-tm g) tm (svref best-pl g) places)))))
          (loop for g below ngroups
                for tm = (svref best-tm g)
                collect (list :term tm :sexp (term->sexp tm) :type (term-type tm)
                              :places (svref best-pl g) :roots (svref roots g)
                              :members (svref members g)
                              :support (length (svref roots g)) :group-id g)))))))

(defun probe-canonicalize (items ledger col-cache &key (nrows 32) (require-non-constant t))
  "Partition ITEMS by TERM-TYPE and canonicalize each type bucket on the shared probe space."
  (let ((by-type (make-hash-table :test 'equal)) (types '()))
    (dolist (it items)
      (let ((tp (term-type (first it))))
        (unless (nth-value 1 (gethash tp by-type)) (push tp types))
        (push it (gethash tp by-type))))
    (loop for tp in (nreverse types)
          append (probe-canonicalize-same-type (nreverse (gethash tp by-type)) ledger col-cache
                                               :nrows nrows :require-non-constant require-non-constant))))

;;; --- Module 3A: Bottom-cut coordinate readings & landmarks (docs/claim_c_phase3/README.md §5 3A) ---

(defun scalar-reading-type-p (type)
  (and (member (type-kind type) '(:int :bool :gf)) t))

(defun uses-root-sequence-p (term root-vars)
  (some (lambda (v) (and (member v root-vars :test #'eq) (seq-type-p (term-type v))))
        (term-variables term)))

(defun compound-reading-p (term root-vars)
  "True when TERM references at least one root parameter in ROOT-VARS and contracts >= 2 variable-
bearing levels of AST structure (excluding flat depth-1 leaf ops and constant-argument wrappers)."
  (and (intersection (term-variables term) root-vars :test #'eq)
       (eq :app (term-kind term))
       (some (lambda (a) (and (member (term-kind a) '(:app :lam)) (term-variables a)))
             (term-args term))))

(defun problem-roots-and-vars (np parent req ans on-p)
  "Compute (VALUES ROOT-OF ROOT-VARS TOTAL-SOLVED-ROOTS) across settled :PROBLEMS rows."
  (let ((root-of (make-array np :initial-element 0))
        (root-vars (make-array np :initial-element '()))
        (solved-roots 0))
    (dotimes (p np (values root-of root-vars solved-roots))
      (let ((par (svref parent p)))
        (if (none-p par)
            (let ((fill (and (svref on-p p) (hole-fill-term (svref req p) (svref ans p)))))
              (setf (svref root-of p) p)
              (when fill
                (incf solved-roots)
                (setf (svref root-vars p) (term-variables fill))))
            (setf (svref root-of p) (svref root-of par)
                  (svref root-vars p) (svref root-vars par)))))))

(defun harvest-subterms-at-path (term sem-path root-id root-vars lm-box path-ht)
  (when (some (lambda (seg) (member (car seg) '(scan fold))) sem-path)
    (return-from harvest-subterms-at-path nil))
  (let ((seen (make-hash-table :test 'eq)))
    (labels ((walk (sub inner-bound)
               (unless (gethash sub seen)
                 (setf (gethash sub seen) t)
                 (let ((sz (term-size sub)) (fvars (term-variables sub)))
                   (when (and (scalar-reading-type-p (term-type sub)) (not (term-holes sub))
                              (compound-reading-p sub root-vars))
                     (when (and (<= 4d0 sz 16d0) (not (top-conditional-p sub))
                                (uses-root-sequence-p sub root-vars)
                                (null (set-difference fvars root-vars :test #'eq)))
                       (multiple-value-bind (anon places) (anonymize-term sub root-vars)
                         (when anon (push (list anon places root-id) (car lm-box)))))
                     (when (and (<= 3d0 sz 10d0)
                                (or (not (top-conditional-p sub))
                                    (and (eq sub term) (equal sem-path '((tabulate . ?n)))))
                                (null (intersection fvars inner-bound :test #'eq)))
                       (multiple-value-bind (anon places) (anonymize-term sub root-vars)
                         (when anon (push (list anon places root-id) (gethash sem-path path-ht)))))))
                 (case (term-kind sub)
                   (:app (dolist (a (term-args sub)) (walk a inner-bound)))
                   (:lam (walk (term-body sub) (append (term-head sub) inner-bound)))))))
      (walk term '()))))

(defun harvest-fill-readings (fill path-chain is-root-p root-id root-vars lm-box path-ht)
  "Walk solved hole-fill AST FILL, collecting closed-binder sequence :LANDMARKS into (CAR LM-BOX)
and well-scoped compound coordinate subterms for semantic PATH-CHAIN into PATH-HT."
  (let ((sem-path (semantic-path-chain path-chain)))
    (when (and is-root-p (scalar-reading-type-p (term-type fill))
               (<= 4d0 (term-size fill) 16d0) (uses-root-sequence-p fill root-vars)
               (compound-reading-p fill root-vars))
      (multiple-value-bind (anon places) (anonymize-term fill root-vars)
        (when anon (push (list anon places root-id) (car lm-box)))))
    (harvest-subterms-at-path fill sem-path root-id root-vars lm-box path-ht)
    ;; Also harvest ?n and ?e subterms from root TABULATE answers solved directly by dual-chart/law routes
    (when (and (null sem-path) (eq :app (term-kind fill)) (eq 'tabulate (op-name (term-head fill))))
      (harvest-subterms-at-path (first (term-args fill)) '((tabulate . ?n)) root-id root-vars lm-box path-ht)
      (let ((fn (second (term-args fill))))
        (when (and (eq :lam (term-kind fn)) (= 1 (length (term-head fn)))
                   (eq 'v0 (term-head (first (term-head fn)))))
          (harvest-subterms-at-path (term-body fn) '((tabulate . ?e)) root-id root-vars lm-box path-ht))))))

(defun rank-canonical-readings (canon-items total-roots min-tasks cap)
  "Select readings with SUPPORT >= MIN-TASKS, ranked by support * (size - 1.5), capped at CAP."
  (let* ((supported (remove-if (lambda (it) (< (getf it :support) min-tasks)) canon-items))
         (scored (mapcar (lambda (it)
                           (let* ((sup (getf it :support))
                                  (sz (float (term-size (getf it :term)) 1d0))
                                  (prior (/ (float sup 1d0) (max 1 total-roots)))
                                  (score (* sup (max 0.5d0 (- sz 1.5d0)))))
                             (list score sz (prin1-to-string (getf it :sexp))
                                   (list :sexp (getf it :sexp) :type (getf it :type)
                                         :places (getf it :places) :prior prior :support sup))))
                         supported))
         (sorted (sort scored (lambda (a b)
                                (cond ((/= (first a) (first b)) (> (first a) (first b)))
                                      ((/= (second a) (second b)) (< (second a) (second b)))
                                      (t (string< (third a) (third b))))))))
    (mapcar #'fourth (subseq sorted 0 (min cap (length sorted))))))

(defun reflect-readings (record &key (min-tasks 2) (max-per-path 12) (max-landmarks 12)
                                  (ledger (make-ledger)) (probe-cache (make-hash-table :test 'equal)))
  "Harvest probe-canonicalized coordinate readings by PATH-CHAIN and root/sequence :LANDMARKS from
RECORD's solved ON-ANSWER-PATH problems (docs/claim_c_reflection_plan.md section 5 Phase 3;
docs/claim_c_audit.md section 6 Step 3). Returns (VALUES READINGS-TABLE LEDGER)."
  (multiple-value-bind (problems pcols) (derivation record)
    (let* ((np (space-n problems))
           (parent (column-named 'parent pcols))
           (req (column-named 'requirement pcols))
           (ans (column-named 'answer pcols))
           (path-col (column-named 'path pcols))
           (paths-vec (record-paths record))
           (on-p (on-answer-path problems pcols))
           (lm-box (list '()))
           (raw-by-path (make-hash-table :test 'equal))
           (readings-ht (make-hash-table :test 'equal)))
      (multiple-value-bind (root-of root-vars solved-roots)
          (problem-roots-and-vars np parent req ans on-p)
        (dotimes (p np)
          (when (svref on-p p)
            (let ((fill (hole-fill-term (svref req p) (svref ans p))))
              (when fill
                (harvest-fill-readings fill (aref paths-vec (svref path-col p))
                                       (none-p (svref parent p)) (svref root-of p)
                                       (svref root-vars p) lm-box raw-by-path)))))
        (let ((lms (rank-canonical-readings
                    (probe-canonicalize (nreverse (car lm-box)) ledger probe-cache)
                    solved-roots min-tasks max-landmarks)))
          (when lms (setf (gethash :landmarks readings-ht) lms)))
        (maphash (lambda (path raw)
                   (let ((kept (rank-canonical-readings
                                (probe-canonicalize (nreverse raw) ledger probe-cache)
                                solved-roots min-tasks max-per-path)))
                     (when kept (setf (gethash path readings-ht) kept))))
                 raw-by-path)
        (values readings-ht ledger)))))

;;; --- Module 3C: Two-boundary leaf-restricted TABULATE skeletons (docs/claim_c_phase3/README.md §5 3C) ---

(defun atomic-coord-access-p (tm elem-tm root-vars)
  (and (not (eq tm elem-tm)) (eq :app (term-kind tm)) (binder-free-p tm) (null (term-holes tm))
       (let ((name (op-name (term-head tm))) (args (term-args tm)))
         (or (and (eq name 'at) (<= (term-size tm) 9d0)
                  (intersection (term-variables (first args)) root-vars :test #'eq))
             (and (eq name 'try) (<= (term-size tm) 10d0)
                  (eq :const (term-kind (second args)))
                  (eq :app (term-kind (first args)))
                  (eq 'at (op-name (term-head (first args))))
                  (intersection (term-variables (first (term-args (first args))))
                                root-vars :test #'eq))))))

(defun extract-element-basis (elem-tm root-vars)
  "Top-down coordinate access basis G(X, v0) of ELEM-TM (1..3 scalar leaves), or NIL if trivial."
  (let ((basis '()) (bad nil))
    (labels ((walk (tm)
               (unless bad
                 (cond ((atomic-coord-access-p tm elem-tm root-vars)
                        (pushnew tm basis :test #'eq))
                       ((and (eq :app (term-kind tm)) (eq 'length (op-name (term-head tm)))
                             (member (first (term-args tm)) root-vars :test #'eq))
                        (pushnew tm basis :test #'eq))
                       ((eq :var (term-kind tm))
                        (if (seq-type-p (term-type tm))
                            (setf bad t)
                            (pushnew tm basis :test #'eq)))
                       ((member (term-kind tm) '(:lam :hole)) (setf bad t))
                       ((eq :app (term-kind tm)) (mapc #'walk (term-args tm)))))))
      (walk elem-tm))
    (setf basis (nreverse basis))
    (and (not bad) (<= 1 (length basis) 3)
         (not (member elem-tm basis :test #'eq))
         (every (lambda (g) (scalar-reading-type-p (term-type g))) basis)
         basis)))

(defun nontrivial-skeleton-p (len-tm basis)
  "Audit §3.3 & §9.5 Row 4: reject bare (TABULATE (LENGTH $0) ...) wrappers without >= 2 genuine coordinate cuts."
  (let ((savings (loop for g in basis sum (max 0d0 (- (term-size g) 1d0))))
        (deep-g (count-if (lambda (g) (> (term-size g) 2d0)) basis)))
    (or (and (> (term-size len-tm) 2.1d0) (>= savings 2d0))
        (and (>= deep-g 2) (>= savings 4d0)))))

(defun parse-root-tabulate-skeleton (root-id fill root-vars)
  "If root FILL is (TABULATE L (LAMBDA (V0) ELEM)) with non-trivial (L, G), return jointly anonymized
(ROOT-ID ELEM-TYPE ANON-L ANON-GS PLACES)."
  (unless (and (eq :app (term-kind fill)) (eq 'tabulate (op-name (term-head fill))))
    (return-from parse-root-tabulate-skeleton nil))
  (let* ((len-tm (first (term-args fill)))
         (fn-tm (second (term-args fill)))
         (bvars (and (eq :lam (term-kind fn-tm)) (term-head fn-tm)))
         (elem-tm (and (= 1 (length bvars)) (eq 'v0 (term-head (first bvars))) (term-body fn-tm)))
         (basis (and elem-tm (binder-free-p len-tm) (extract-element-basis elem-tm root-vars))))
    (when (and basis (nontrivial-skeleton-p len-tm basis))
      (multiple-value-bind (anons places) (joint-anonymize-terms (cons len-tm basis) root-vars)
        (when anons
          (list root-id (term-type elem-tm) (first anons) (rest anons) places))))))

(defun index-canonical-members (canon-items)
  (let ((table (make-hash-table :test 'eq)))
    (dolist (c canon-items table)
      (dolist (m (getf c :members)) (setf (gethash m table) c)))))

(defun actual-skeleton-places (lc g-sorted)
  "Place specs ($0, $1) that actually occur free in canonical length LC or basis G-SORTED."
  (let ((used '()))
    (dolist (tm (cons (getf lc :term) (mapcar (lambda (c) (getf c :term)) g-sorted)))
      (dolist (v (term-variables tm))
        (when (and (place-var-p v) (not (assoc (term-head v) used)))
          (push (list (term-head v) (term-type v)) used))))
    (sort used #'string< :key (lambda (s) (symbol-name (first s))))))

(defun group-canonical-skeletons (raw-skels l-map g-map)
  (let ((groups (make-hash-table :test 'equal)))
    (dolist (it raw-skels groups)
      (destructuring-bind (rid elem-type ltm gs places) it
        (declare (ignore places))
        (let ((lc (gethash ltm l-map))
              (gcs (loop for g in gs for gc = (gethash g g-map) unless gc return nil collect gc)))
          (when (and lc gcs)
            (let* ((g-sorted (sort (remove-duplicates (copy-list gcs) :test #'eq)
                                   #'string< :key (lambda (c) (prin1-to-string (getf c :sexp)))))
                   (key (list elem-type (getf lc :sexp) (mapcar (lambda (c) (getf c :sexp)) g-sorted)))
                   (cur (gethash key groups)))
              (if cur
                  (pushnew rid (getf cur :roots))
                  (setf (gethash key groups)
                        (list :elem-type elem-type :len (getf lc :sexp) :len-term (getf lc :term)
                              :leaves (mapcar (lambda (c) (getf c :sexp)) g-sorted)
                              :leaf-types (mapcar (lambda (c) (getf c :type)) g-sorted)
                              :places (actual-skeleton-places lc g-sorted)
                              :roots (list rid)
                              :savings (+ (max 0d0 (- (term-size (getf lc :term)) 2d0))
                                          (loop for c in g-sorted
                                                sum (max 0d0 (- (term-size (getf c :term)) 1d0))))))))))))))

(defun reflect-skeletons (record &key (min-tasks 2) (max-skeletons 12)
                                   (ledger (make-ledger)) (probe-cache (make-hash-table :test 'equal)))
  "Discover recurring two-boundary leaf-restricted TABULATE skeletons (L(X), G(X)) across solved
roots in RECORD, canonicalizing both L and G via shared probe evaluation (claim_c_reflection_plan.md
§A.1 #3; claim_c_audit.md §4). Returns (VALUES SKELETONS LEDGER)."
  (multiple-value-bind (problems pcols) (derivation record)
    (let* ((np (space-n problems))
           (parent (column-named 'parent pcols))
           (req (column-named 'requirement pcols))
           (ans (column-named 'answer pcols))
           (on-p (on-answer-path problems pcols))
           (raw-skels '()))
      (multiple-value-bind (root-of root-vars solved-roots)
          (problem-roots-and-vars np parent req ans on-p)
        (declare (ignore root-of))
        (dotimes (p np)
          (when (and (none-p (svref parent p)) (svref on-p p))
            (let* ((fill (hole-fill-term (svref req p) (svref ans p)))
                   (parsed (and fill (parse-root-tabulate-skeleton p fill (svref root-vars p)))))
              (when parsed (push parsed raw-skels)))))
        (unless raw-skels (return-from reflect-skeletons (values '() ledger)))
        (let* ((l-map (index-canonical-members
                       (probe-canonicalize
                        (loop for (rid nil ltm nil pl) in raw-skels collect (list ltm pl rid))
                        ledger probe-cache :require-non-constant nil)))
               (g-map (index-canonical-members
                       (probe-canonicalize
                        (loop for (rid nil nil gs pl) in raw-skels
                              append (loop for g in gs collect (list g pl rid)))
                        ledger probe-cache :require-non-constant t)))
               (groups (group-canonical-skeletons (nreverse raw-skels) l-map g-map))
               (out '()))
          (maphash (lambda (k v)
                     (declare (ignore k))
                     (let ((sup (length (getf v :roots)))
                           (need (if (> (term-size (getf v :len-term)) 2.1d0)
                                     min-tasks
                                     (max 4 min-tasks))))
                       (when (>= sup need)
                         (push (list :len (getf v :len) :leaves (getf v :leaves)
                                     :leaf-types (getf v :leaf-types) :elem-type (getf v :elem-type)
                                     :places (getf v :places) :support sup
                                     :prior (/ (float sup 1d0) (max 1 solved-roots))
                                     :score (* sup (max 1d0 (getf v :savings))))
                               out))))
                   groups)
          (setf out (sort out #'> :key (lambda (s) (getf s :score))))
          (values (subseq out 0 (min max-skeletons (length out))) ledger))))))

;;; --- Module 3B: Direct route calibration policy & :TARGET NIL deferral (docs/claim_c_audit.md §6 Steps 0, 2 & 4, §9.5) ---

(defparameter *deferred-routes* '(:fold :aggregate :select)
  "Low-yield :TARGET NIL routes eligible for soft cost deferral under REFLECT-POLICY.")

(defun route-cost-per-win-rate (key wins rspent pred prior-cells)
  "Smoothed empirical cells-per-win per predicted cell for KEY = (PATH . RKEY):
(SPENT + PRIOR-CELLS) / (MAX(1, PREDICTED) * (WINS + 1)). Linear in SPENT so multiplying a route's
intrinsic predicted cost by RATE / BEST-RATE orders routes by true cells-per-win without squaring
SPENT (docs/claim_c_phase3_4_audit.md section 1.2 Defect M5)."
  (/ (+ (gethash key rspent 0) prior-cells)
     (* (float (max 1 (gethash key pred 0)) 1d0) (+ (gethash key wins 0) 1d0))))

(defun best-constructive-rate (path wins rspent pred prior-cells)
  "Lowest smoothed cells-per-win per predicted cell among winning non-deferred routes at PATH, or NIL."
  (let ((best nil))
    (dolist (rkey *route-names* best)
      (unless (member rkey *deferred-routes*)
        (let ((key (cons path rkey)))
          (when (plusp (gethash key wins 0))
            (let ((rate (route-cost-per-win-rate key wins rspent pred prior-cells)))
              (when (or (null best) (< rate best)) (setf best rate)))))))))

(defun deferred-route-multiplier (path rkey best-rate wins rspent pred prior-cells max-mult)
  "Empirical deferral multiplier (> 1) for RKEY at PATH from route SPENT-per-win normalized by
intrinsic PREDICTED cost relative to constructive BEST-RATE, or NIL when RKEY needs no deferral."
  (let* ((key (cons path rkey))
         (sp (gethash key rspent 0)))
    (when (>= sp prior-cells)
      (let* ((cap-m (if (null path) (min 6 max-mult) max-mult))
             (rate (route-cost-per-win-rate key wins rspent pred prior-cells))
             (mult (min cap-m (max 1 (round (/ rate (max 1d-9 best-rate)))))))
        (and (> mult 1) mult)))))

(defun reflect-policy (record &key (prior-cells 50000) (max-mult 24) (ledger (make-ledger)))
  "Learn (PATH-CHAIN . ROUTE-KEY) -> COST-MULTIPLIER (> 1) from RECORD's intrinsic step PREDICTED
and route SPENT cells at each semantic PATH (plan section 7.4 ROUTE-CALIBRATION;
docs/claim_c_phase3_4_audit.md section 1.2 Defect M5), preserving 100% confirmation fallback."
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (let* ((np (space-n problems))
           (ns (space-n steps))
           (parent-col (column-named 'parent pcols))
           (construct-col (column-named 'construct pcols))
           (path-col (column-named 'path pcols))
           (win-col (column-named 'winner pcols))
           (sprob (column-named 'problem scols))
           (sroute (column-named 'route scols))
           (spred (column-named 'predicted scols))
           (sspent (column-named 'spent scols))
           (paths-vec (record-paths record))
           (on-p (on-answer-path problems pcols))
           (path-wins (make-hash-table :test 'equal))
           (wins (make-hash-table :test 'equal))
           (rspent (make-hash-table :test 'equal))
           (pred (make-hash-table :test 'equal))
           (policy (make-hash-table :test 'equal)))
      (charge ledger :reflect (+ np ns))
      (flet ((projected-side-problem-p (pid)
               ;; PROJECTED-PROBLEM sets :CONSTRUCT without :PARENT; exclude from root '() tallies.
               (and (none-p (svref parent-col pid)) (not (none-p (svref construct-col pid))))))
        (dotimes (p np)
          (when (and (svref on-p p) (not (none-p (svref win-col p))) (not (projected-side-problem-p p)))
            (let ((path (semantic-path-chain (aref paths-vec (svref path-col p))))
                  (rkey (nth (svref win-col p) *route-names*)))
              (incf (gethash path path-wins 0))
              (incf (gethash (cons path rkey) wins 0)))))
        (dotimes (s ns)
          (let ((r (svref sroute s)) (pid (svref sprob s)))
            (unless (or (none-p r) (projected-side-problem-p pid))
              (let* ((path (semantic-path-chain (aref paths-vec (svref path-col pid))))
                     (key (cons path (nth r *route-names*)))
                     (pr (svref spred s)))
                (incf (gethash key rspent 0) (svref sspent s))
                (unless (none-p pr) (incf (gethash key pred 0) (min pr 100000000))))))))
      (maphash (lambda (path total-w)
                 (when (>= total-w 2)
                   (let ((best-rate (best-constructive-rate path wins rspent pred prior-cells)))
                     (when best-rate
                       (dolist (rkey *deferred-routes*)
                         (let ((mult (deferred-route-multiplier path rkey best-rate wins
                                                                rspent pred prior-cells max-mult)))
                           (when mult (setf (gethash (cons path rkey) policy) mult))))))))
               path-wins)
      (values policy ledger))))

(defun clear-reflection (&optional (kernel *kernel*))
  "Reset all Phase 3 cross-task reflection tables on KERNEL (isolated per kernel; kernel.lisp)."
  (clrhash (kernel-chart-readings kernel))
  (clrhash (kernel-route-policy kernel))
  (setf (kernel-learned-skeletons kernel) '())
  nil)

(defun reflect-record (record &key (min-tasks 2) (max-per-path 12) (max-landmarks 12)
                                (max-skeletons 12) (prior-cells 50000) (install t))
  "Run Phase 3 offline store reflection (Modules 3A, 3B, and 3C) over RECORD on one unified learning
ledger, optionally installing into *KERNEL*'s reflection tables.
Returns (VALUES READINGS SKELETONS POLICY LEARNING-CELLS)."
  (let* ((ledger (make-ledger))
         (probe-cache (make-hash-table :test 'equal))
         (readings (reflect-readings record :min-tasks min-tasks :max-per-path max-per-path
                                            :max-landmarks max-landmarks :ledger ledger :probe-cache probe-cache))
         (skeletons (reflect-skeletons record :min-tasks min-tasks :max-skeletons max-skeletons
                                              :ledger ledger :probe-cache probe-cache))
         (policy (reflect-policy record :prior-cells prior-cells :ledger ledger)))
    (when install
      (clear-reflection)
      (maphash (lambda (k v) (setf (gethash k (kernel-chart-readings *kernel*)) v)) readings)
      (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
      (setf (kernel-learned-skeletons *kernel*) skeletons))
    (values readings skeletons policy (+ (record-work record) (ledger-total ledger)))))
