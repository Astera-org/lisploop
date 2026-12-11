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
;;; No search reads the first two. NAMES-USED is read: REFLECT-POLICY stores it as :NAME-COUNTS,
;;; from which the price of a name by use is set. The learners further down (REFLECT-READINGS,
;;; REFLECT-SKELETONS, REFLECT-POLICY, REFLECT-REPLAY) are readers of the same record whose
;;; results a search does read (synth.lisp): the chart, skeleton and replay routes, the cost
;;; multiplier of a target-less route, and the order of operators in a bank. The scheduler's
;;; predictions are not set from any of them: a search corrects those from its own steps
;;; (CELL-COST in store.lisp).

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

(defun place-specs-of-anon (anon-tm)
  "Recover sorted ($k type) place specifications directly from an anonymized (:TERM T) cell."
  (let ((used '()))
    (dolist (v (term-variables anon-tm))
      (when (and (place-var-p v) (not (assoc (term-head v) used)))
        (push (list (term-head v) (term-type v)) used)))
    (sort used #'string< :key (lambda (s) (symbol-name (first s))))))

;;; --- Unnested (:TERM T) answer space (plan_v2c.md §5.4; claim_c_audit.md §4 "Of answers") ---
;;;
;;; Recorded ANSWER and REQUIREMENT cells in :PROBLEMS have store type (:TERM :BOOL), and VALUES.LISP
;;; hashes and compares hash-consed TERM objects natively as cells. UNNEST-ANSWER-SUBTERMS unnests
;;; solved hole-fill terms once into a store space :SUBTERMS with (:ROW PROBLEMS) maps and (:TERM T)
;;; spine columns (TERM, ANON, ARG0, ARG1), so NAMES-USED, REFLECT-READINGS, and REFLECT-SKELETONS
;;; all read one flat store table via SUBSPACE, GROUP-ROWS, and TALLY.

(defun unnest-subterm-tree (fill sem-path pid rid rvars dedup-p rows-box)
  (let ((seen (and dedup-p (make-hash-table :test 'eq))))
    (labels ((emit (sub inner-bound top-p)
               (when (or (null seen) (not (gethash sub seen)))
                 (when seen (setf (gethash sub seen) t))
                 (let* ((args (and (eq :app (term-kind sub)) (term-args sub)))
                        (scoped (null (intersection (term-variables sub) inner-bound :test #'eq)))
                        (anon (and dedup-p (or (anonymize-term sub rvars) *none*))))
                   (push (list pid rid sem-path top-p scoped
                               (if (eq :app (term-kind sub)) (op-name (term-head sub)) nil)
                               sub (or anon *none*)
                               (or (first args) *none*) (or (second args) *none*))
                         (car rows-box)))
                 (case (term-kind sub)
                   (:app (dolist (a (term-args sub)) (emit a inner-bound nil)))
                   (:lam (emit (term-body sub) (append (term-head sub) inner-bound) nil))))))
      (emit fill '() t))))

(defun unnest-answer-subterms (record &key roots-only (dedup-per-fill t) (ledger (make-ledger)))
  "Unnest ON-ANSWER-PATH hole-fill (:TERM T) cells of RECORD into a flat :SUBTERMS store space.
Returns (VALUES SPACE COLUMNS PATHS OP-NAMES SOLVED-ROOTS)."
  (multiple-value-bind (problems pcols) (derivation record)
    (let* ((np (space-n problems))
           (parent (column-named 'parent pcols))
           (req (column-named 'requirement pcols))
           (ans (column-named 'answer pcols))
           (path-col (column-named 'path pcols))
           (paths-vec (record-paths record))
           (on-p (on-answer-path problems pcols))
           (rows-box (list '())))
      (multiple-value-bind (root-of root-vars solved-roots)
          (problem-roots-and-vars np parent req ans on-p)
        (dotimes (p np)
          (when (and (svref on-p p) (or (not roots-only) (none-p (svref parent p))))
            (let ((fill (hole-fill-term (svref req p) (svref ans p))))
              (when fill
                (let ((sem (semantic-path-chain (aref paths-vec (svref path-col p))))
                      (rid (svref root-of p)) (rv (svref root-vars p)))
                  (unnest-subterm-tree fill sem p rid rv dedup-per-fill rows-box)
                  (when (and (not roots-only) (null sem)
                             (eq :app (term-kind fill)) (eq 'tabulate (op-name (term-head fill))))
                    (unnest-subterm-tree (first (term-args fill)) '((tabulate . ?n)) p rid rv t rows-box)
                    (let ((fn (second (term-args fill))))
                      (when (and (eq :lam (term-kind fn)) (= 1 (length (term-head fn)))
                                 (eq 'v0 (term-head (first (term-head fn)))))
                        (unnest-subterm-tree (term-body fn) '((tabulate . ?e)) p rid rv t rows-box)))))))))
        (let* ((rows (nreverse (car rows-box)))
               (m (length rows))
               (raw-ops (mapcar #'sixth rows))
               (present-ops (remove nil raw-ops)))
          (charge ledger :reflect (max 1 m))
          (multiple-value-bind (path-ids paths) (coded (mapcar #'third rows))
            (multiple-value-bind (op-codes op-names) (coded present-ops :test #'eq)
              (let ((head-col (make-array m :initial-element -1)) (k 0))
                (loop for op in raw-ops for i from 0
                      when op do (setf (svref head-col i) (svref op-codes k)) (incf k))
                (values (make-space m :name :subterms)
                        (list (cons (var 'problem (list :row problems)) (map 'simple-vector #'first rows))
                              (cons (var 'root (list :row problems)) (map 'simple-vector #'second rows))
                              (cons (var 'path :int) path-ids)
                              (cons (var 'fill :bool) (map 'simple-vector #'fourth rows))
                              (cons (var 'scoped :bool) (map 'simple-vector #'fifth rows))
                              (cons (var 'head :int) head-col)
                              (cons (var 'term '(:term t)) (map 'simple-vector #'seventh rows))
                              (cons (var 'anon '(:term t)) (map 'simple-vector #'eighth rows))
                              (cons (var 'arg0 '(:term t)) (map 'simple-vector #'ninth rows))
                              (cons (var 'arg1 '(:term t)) (map 'simple-vector #'tenth rows)))
                        paths op-names solved-roots)))))))))

(defun names-used (record &key (ledger (make-ledger)))
  "How often each operator is used in the answers of the root problems that were solved: a list
of (name . count), the most used first, and by name among equals — computed by TALLY over the
unnested (:TERM T) :SUBTERMS store space (plan section 5.4, section 7.4; claim_c_audit.md section 4)."
  (multiple-value-bind (sub-space sub-cols paths op-names)
      (unnest-answer-subterms record :roots-only t :dedup-per-fill nil :ledger ledger)
    (declare (ignore paths))
    (let* ((head (column-named 'head sub-cols))
           (apps (nth-value 1 (subspace sub-space (map 'simple-vector (lambda (h) (>= h 0)) head)
                                        :name :app-nodes))))
      (if (zerop (length apps))
          '()
          (multiple-value-bind (table tcols)
              (tally (list (cons (var 'head :int) (reindex apps head))) '() (length apps))
            (declare (ignore table))
            (let ((codes (column-named 'head tcols))
                  (counts (column-named 'count tcols)))
              (sort (loop for code across codes for cnt across counts
                          collect (cons (nth code op-names) cnt))
                    (lambda (a b)
                      (or (> (cdr a) (cdr b))
                          (and (= (cdr a) (cdr b))
                               (string< (symbol-name (car a)) (symbol-name (car b)))))))))))))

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

;;; --- Store-native (:TERM T) canonicalization on a compact probe space (plan_v2c.md §§5.4-5.5) ---

(defun boundary-probe-cell (name type r)
  "Universal boundary cell for row R in 0..3 (empty and singleton sequences, small indices)."
  (cond ((equal type (seq-of :int))
         (svref #(#() #(0) #(1 2) #(-1 0 1)) (mod (if (eq name '$1) (1+ r) r) 4)))
        ((eq type :int)
         (svref #(0 1 2 0) (mod (if (eq name 'v1) (1+ r) r) 4)))))

(defun canonical-var-column (var &optional (nrows 24))
  "Deterministic NROWS probe column for variable VAR (4 universal boundary cells + MADE-UP-VALUE),
shared across all candidates so GROUP-ROWS canonicalization is order-independent (claim_c_audit.md §10.1)."
  (let* ((name (term-head var)) (type (term-type var))
         (seed (logand #x7fffffff (+ 20261209 (* 131 (sxhash (list (symbol-name name) type))))))
         (state (sb-ext:seed-random-state (max 1 seed)))
         (col (make-array nrows)))
    (dotimes (r nrows col)
      (setf (svref col r)
            (or (and (< r 4) (boundary-probe-cell name type r))
                (if (and (member name '(v0 v1)) (eq type :int))
                    (mod (+ (* r 5) 1) 9)
                    (made-up-value type state)))))))

(defun probe-var-columns (vars col-cache nrows)
  (loop for v in vars
        for key = (cons (term-head v) (term-type v))
        collect (cons (term-head v)
                      (or (gethash key col-cache)
                          (setf (gethash key col-cache) (canonical-var-column v nrows))))))

(defun informative-probe-vec-p (vec require-non-constant)
  (let ((first-val *none*) (varied nil) (any-val nil))
    (loop for v across vec
          unless (status-p v)
            do (setf any-val t)
               (if (none-p first-val)
                   (setf first-val v)
                   (unless (cell= v first-val) (setf varied t))))
    (and any-val (or (not require-non-constant) varied))))

(defun eval-probe-vector (term col-cache ledger &key (nrows 24) (require-non-constant t))
  "Evaluate anonymized (:TERM T) cell TERM on the NROWS probe space—column-wise via TERM-COLUMN when
binder-free, otherwise via RUN-TERM—charging LEDGER (:REFLECT)."
  (let* ((vcols (probe-var-columns (term-variables term) col-cache nrows))
         (vec (if (binder-free-p term)
                  (multiple-value-bind (col work)
                      (term-column term (make-space nrows :name :probe) vcols)
                    (charge ledger :reflect (max 1 work))
                    col)
                  (let ((out (make-array nrows)))
                    (dotimes (r nrows out)
                      (let ((env (loop for (nm . col) in vcols collect (cons nm (svref col r)))))
                        (multiple-value-bind (val work) (run-term term env :fuel 20000)
                          (charge ledger :reflect (max 1 work))
                          (setf (svref out r) val))))))))
    (and (informative-probe-vec-p vec require-non-constant) vec)))

(defun group-identical-term-items (items ledger)
  "Deduplicate ITEMS = ((TERM PLACES ROOT-ID) ...) in the store by GROUP-ROWS on their (:TERM T)
column before probe evaluation (values.lisp hashes hash-consed TERM cells directly)."
  (let ((n (length items)))
    (when (plusp n)
      (let ((term-col (map 'simple-vector #'first items)))
        (multiple-value-bind (groups ngroups) (group-rows (list term-col) n)
          (charge ledger :reflect n)
          (let ((rep-tm (make-array ngroups :initial-element nil))
                (rep-pl (make-array ngroups :initial-element nil))
                (roots (make-array ngroups :initial-element '())))
            (loop for (tm pl rid) in items for i from 0
                  for g = (svref groups i)
                  do (unless (svref rep-tm g) (setf (svref rep-tm g) tm (svref rep-pl g) pl))
                     (pushnew rid (svref roots g)))
            (loop for g below ngroups
                  collect (list (svref rep-tm g) (svref rep-pl g) (svref roots g)))))))))

(defun better-rep-term-p (cand-tm best-tm)
  (let ((cs (term-size cand-tm)) (bs (term-size best-tm)))
    (or (< cs bs)
        (and (= cs bs)
             (string< (prin1-to-string (term->sexp cand-tm))
                      (prin1-to-string (term->sexp best-tm)))))))

(defun probe-canonicalize-same-type (items ledger col-cache &key (nrows 24) (require-non-constant t))
  "Quotient (:TERM T) ITEMS of one type first by exact (:TERM T) GROUP-ROWS and then by extensional
GROUP-ROWS on NROWS probe columns, keeping the smallest deterministic AST representative."
  (let ((evaled '()))
    (dolist (entry (group-identical-term-items items ledger))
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

(defun probe-canonicalize (items ledger col-cache &key (nrows 24) (require-non-constant t))
  "Partition ITEMS by TERM-TYPE and canonicalize each type bucket via store GROUP-ROWS."
  (let ((by-type (make-hash-table :test 'equal)) (types '()))
    (dolist (it items)
      (let ((tp (term-type (first it))))
        (unless (nth-value 1 (gethash tp by-type)) (push tp types))
        (push it (gethash tp by-type))))
    (loop for tp in (nreverse types)
          append (probe-canonicalize-same-type (nreverse (gethash tp by-type)) ledger col-cache
                                               :nrows nrows :require-non-constant require-non-constant))))

;;; --- Module 3A: Bottom-cut coordinate readings & landmarks over :SUBTERMS (claim_c_audit.md §4, §6 Step 3) ---

(defun scalar-reading-type-p (type)
  (and (member (type-kind type) '(:int :bool :gf)) t))

(defun uses-place-sequence-p (anon-tm)
  (some (lambda (v) (and (place-var-p v) (seq-type-p (term-type v))))
        (term-variables anon-tm)))

(defun compound-place-reading-p (anon-tm)
  "True when anonymized (:TERM T) cell ANON-TM references >= 1 place variable ($0, $1) and contracts
>= 2 variable-bearing levels of AST structure."
  (and (some #'place-var-p (term-variables anon-tm))
       (eq :app (term-kind anon-tm))
       (some (lambda (a) (and (member (term-kind a) '(:app :lam)) (term-variables a)))
             (term-args anon-tm))))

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

(defun collect-subterm-readings (sub-space sub-cols paths)
  "Scan flat :SUBTERMS columns (ANON, PATH, ROOT, FILL, SCOPED) into (VALUES LM-ITEMS RAW-BY-PATH)."
  (let ((prob-col (column-named 'problem sub-cols))
        (root-col (column-named 'root sub-cols))
        (path-col (column-named 'path sub-cols))
        (fill-col (column-named 'fill sub-cols))
        (scoped-col (column-named 'scoped sub-cols))
        (anon-col (column-named 'anon sub-cols))
        (lms '())
        (by-path (make-hash-table :test 'equal)))
    (dotimes (i (space-n sub-space) (values (nreverse lms) by-path))
      (let ((anon (svref anon-col i))
            (sem-path (nth (svref path-col i) paths)))
        (when (and (term-p anon)
                   (scalar-reading-type-p (term-type anon))
                   (compound-place-reading-p anon)
                   (notany (lambda (seg) (member (car seg) '(scan fold))) sem-path))
          (let ((sz (term-size anon))
                (rid (svref root-col i))
                (top-p (svref fill-col i))
                (places (place-specs-of-anon anon)))
            (when (and (<= 4d0 sz 26d0)
                       (uses-place-sequence-p anon)
                       (every #'place-var-p (term-variables anon))
                       (or (not (top-conditional-p anon))
                           (and top-p (= (svref prob-col i) rid))))
              (push (list anon places rid) lms))
            (when (and (<= 3d0 sz 10d0)
                       (svref scoped-col i)
                       (or (not (top-conditional-p anon))
                           (and top-p (equal sem-path '((tabulate . ?n))))))
              (push (list anon places rid) (gethash sem-path by-path)))))))))

(defun reflect-readings (record &key (min-tasks 2) (max-per-path 12) (max-landmarks 12)
                                  (ledger (make-ledger)) (probe-cache (make-hash-table :test 'equal)))
  "Harvest canonicalized coordinate readings by PATH-CHAIN and root/sequence :LANDMARKS directly
from RECORD's unnested (:TERM T) :SUBTERMS store space (claim_c_audit.md §§4, 6 Step 3)."
  (multiple-value-bind (sub-space sub-cols paths op-names solved-roots)
      (unnest-answer-subterms record :ledger ledger)
    (declare (ignore op-names))
    (multiple-value-bind (lm-items raw-by-path)
        (collect-subterm-readings sub-space sub-cols paths)
      (let ((readings-ht (make-hash-table :test 'equal))
            (lms (rank-canonical-readings
                  (probe-canonicalize lm-items ledger probe-cache)
                  solved-roots min-tasks max-landmarks)))
        (when lms (setf (gethash :landmarks readings-ht) lms))
        (maphash (lambda (path raw)
                   (let ((kept (rank-canonical-readings
                                (probe-canonicalize (nreverse raw) ledger probe-cache)
                                solved-roots min-tasks max-per-path)))
                     (when kept (setf (gethash path readings-ht) kept))))
                 raw-by-path)
        (values readings-ht ledger)))))

;;; --- Module 3C: Two-boundary leaf-restricted TABULATE skeletons over :SUBTERMS (claim_c_audit.md §4) ---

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

(defun parse-subterm-skeleton-row (root-id fill-tm len-tm fn-tm)
  "Extract jointly anonymized (ROOT-ID ELEM-TYPE ANON-L ANON-GS PLACES) from a root TABULATE row of :SUBTERMS."
  (let* ((root-vars (term-variables fill-tm))
         (bvars (and (term-p fn-tm) (eq :lam (term-kind fn-tm)) (term-head fn-tm)))
         (elem-tm (and (= 1 (length bvars)) (eq 'v0 (term-head (first bvars))) (term-body fn-tm)))
         (basis (and elem-tm (term-p len-tm) (binder-free-p len-tm)
                     (extract-element-basis elem-tm root-vars))))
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
  "Discover recurring two-boundary leaf-restricted TABULATE skeletons (L(X), G(X)) from root rows
of RECORD's unnested (:TERM T) :SUBTERMS store space (claim_c_audit.md §4)."
  (multiple-value-bind (sub-space sub-cols paths op-names solved-roots)
      (unnest-answer-subterms record :roots-only t :ledger ledger)
    (declare (ignore paths))
    (let ((tab-code (position 'tabulate op-names :test #'eq))
          (root-col (column-named 'root sub-cols))
          (fill-col (column-named 'fill sub-cols))
          (head-col (column-named 'head sub-cols))
          (term-col (column-named 'term sub-cols))
          (arg0-col (column-named 'arg0 sub-cols))
          (arg1-col (column-named 'arg1 sub-cols))
          (raw-skels '()))
      (when tab-code
        (dotimes (i (space-n sub-space))
          (when (and (svref fill-col i) (= tab-code (svref head-col i)))
            (let ((parsed (parse-subterm-skeleton-row (svref root-col i) (svref term-col i)
                                                      (svref arg0-col i) (svref arg1-col i))))
              (when parsed (push parsed raw-skels))))))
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
        (values (subseq out 0 (min max-skeletons (length out))) ledger)))))

;;; --- Audit Step 2: Store-derived Simon-Kadane route ratios & per-path operator scope (claim_c_audit.md §6 Step 2;
;;;     claim_c_phase3_4_second_audit.md §§8.1, 10 D4) ---
;;;
;;; Replaces the three-route *DEFERRED-ROUTES* list with one store table over :PROBLEMS, :STEPS, and
;;; :SUBTERMS:
;;;   1. Every route RKEY at semantic PATH (including per-function (:AGGREGATE F) entries read off
;;;      :PROBLEMS CONSTRUCT so newly learned *LIBRARY* functions never inherit another aggregate's
;;;      history) gets a Simon-Kadane efficiency score P(win | PATH, RKEY) / calibrated-cost.
;;;      Target-less routes start from prior win weight 1/4 (reproducing D4's 4x default prior when
;;;      empty) and move down toward 1x where they win or up to 12x/24x where other routes win.
;;;   2. Every semantic PATH with >= 3 solved problems records (:OPS . PATH) -> #(OP1 OP2 ...) from
;;;      TALLY over :SUBTERMS, plus :SEEN-SCOPE -> #(NAME ...), so LEAF-ROUTE tries empirically active
;;;      and newly learned *LIBRARY* operators in pass 1 and falls back to the full grammar in pass 2.

(defun targetless-route-key-p (rkey)
  (or (member rkey '(:fold :aggregate :select))
      (and (consp rkey) (eq :aggregate (first rkey)))))

(defun aggregate-key-of-construct (construct)
  "When CONSTRUCT is (= ?h (F (TABULATE ...))) for a library aggregate F, return (:AGGREGATE F)."
  (when (and (term-p construct) (eq :app (term-kind construct)))
    (let ((inner (first (term-args construct))))
      (when (and (term-p inner) (eq :app (term-kind inner)))
        (let ((fname (op-name (term-head inner)))
              (a0 (first (term-args inner))))
          (when (and (term-p a0) (eq :app (term-kind a0))
                     (eq 'tabulate (op-name (term-head a0))))
            (list :aggregate fname)))))))

(defun simon-kadane-efficiency (key wins rspent pred total-w prior-cells)
  "Smoothed Simon-Kadane win-probability over calibrated cost ratio for KEY = (PATH . RKEY)
(Simon & Kadane 1975; second audit section 8.1, section 10 D4). Exposure grows with SPENT / PRIOR-CELLS
so routes that burn cells without winning decay smoothly while untried routes stay near their prior,
and step calibration is floored at 1.0 so budget-truncated steps never receive a spurious discount."
  (let* ((pw (if (targetless-route-key-p (cdr key)) 0.25d0 1.0d0))
         (sp (float (gethash key rspent 0) 1d0))
         (pr (float (gethash key pred 0) 1d0))
         (p-win (/ (+ (gethash key wins 0) pw)
                   (+ (float total-w 1d0) 4.0d0 (/ sp (float (max 1 prior-cells) 1d0)))))
         (cal (min 8.0d0 (max 1.0d0 (/ (+ sp prior-cells) (+ (max 1.0d0 pr) prior-cells))))))
    (/ p-win cal)))

(defun reflect-scope-vectors (record policy ledger)
  "Populate (:OPS . PATH) -> #(USED-OP ...) and :SEEN-SCOPE -> #(SCOPE-OP ...) in POLICY by TALLY
over :SUBTERMS (claim_c_audit.md section 6 Step 2)."
  (multiple-value-bind (sub-space sub-cols paths op-names)
      (unnest-answer-subterms record :dedup-per-fill t :ledger ledger)
    (let ((known (loop for nm being the hash-keys of (kernel-opdefs *kernel*) collect nm)))
      (setf (gethash :seen-scope policy)
            (coerce (remove-duplicates (append *grammar* *library* known op-names) :test #'eq)
                    'simple-vector)))
    (let ((prob-col (column-named 'problem sub-cols))
          (path-col (column-named 'path sub-cols))
          (fill-col (column-named 'fill sub-cols))
          (head-col (column-named 'head sub-cols))
          (path-probs (make-hash-table :test 'eql)))
      (dotimes (i (space-n sub-space))
        (when (svref fill-col i)
          (pushnew (svref prob-col i) (gethash (svref path-col i) path-probs))))
      (let ((apps (nth-value 1 (subspace sub-space
                                         (map 'simple-vector (lambda (h) (>= h 0)) head-col)
                                         :name :policy-apps))))
        (when (plusp (length apps))
          (multiple-value-bind (table tcols)
              (tally (list (cons (var 'path :int) (reindex apps path-col))
                           (cons (var 'head :int) (reindex apps head-col)))
                     '() (length apps))
            (declare (ignore table))
            (let ((by-p (make-hash-table :test 'eql))
                  (tp (column-named 'path tcols))
                  (th (column-named 'head tcols))
                  (tc (column-named 'count tcols)))
              (dotimes (g (length tp))
                (push (cons (nth (svref th g) op-names) (svref tc g))
                      (gethash (svref tp g) by-p)))
              (maphash (lambda (pid ops-alist)
                         (when (>= (length (gethash pid path-probs)) 3)
                           (let ((sorted (mapcar #'car (sort ops-alist #'> :key #'cdr))))
                             (setf (gethash (cons :ops (nth pid paths)) policy)
                                   (coerce sorted 'simple-vector)))))
                       by-p))))))))

(defun record-aggregate-policy-stats (np parent-col construct-col path-col spent-col on-p paths-vec
                                      seen-keys wins rspent pred)
  "Tally per-function (:AGGREGATE F) wins and spent cells from :PROBLEMS CONSTRUCT rows."
  (dotimes (p np)
    (let ((par (svref parent-col p))
          (akey (aggregate-key-of-construct (svref construct-col p))))
      (when (and akey (not (none-p par)))
        (let* ((path (semantic-path-chain (aref paths-vec (svref path-col par))))
               (key (cons path akey))
               (sp (svref spent-col p)))
          (pushnew akey (gethash path seen-keys) :test #'equal)
          (incf (gethash key rspent 0) sp)
          (incf (gethash key pred 0) (max 1 sp))
          (when (svref on-p p) (incf (gethash key wins 0))))))))

(defun reflect-policy (record &key (prior-cells 50000) (max-mult 24) (ledger (make-ledger)))
  "Compute one store-derived table for choices inside a bank (claim_c_audit.md §6 Step 2; second
audit §8.1, §10 D4): Simon-Kadane route multipliers across ALL routes at each semantic PATH (keying
individual (:AGGREGATE F) library routes separately) plus (:OPS . PATH) pass-1 operator scope vectors.
A multiplier is stored for every route seen. POLICY-ROUTE-MULTIPLIER reads it for target-less routes
only, and every other route runs at 1."
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (let* ((np (space-n problems)) (ns (space-n steps))
           (parent-col (column-named 'parent pcols))
           (construct-col (column-named 'construct pcols))
           (path-col (column-named 'path pcols))
           (pspent-col (column-named 'spent pcols))
           (win-col (column-named 'winner pcols))
           (sprob (column-named 'problem scols))
           (sroute (column-named 'route scols))
           (spred (column-named 'predicted scols))
           (sspent (column-named 'spent scols))
           (paths-vec (record-paths record))
           (on-p (on-answer-path problems pcols))
           (path-wins (make-hash-table :test 'equal))
           (seen-keys (make-hash-table :test 'equal))
           (wins (make-hash-table :test 'equal))
           (rspent (make-hash-table :test 'equal))
           (pred (make-hash-table :test 'equal))
           (policy (make-hash-table :test 'equal)))
      (charge ledger :reflect (+ np ns))
      (flet ((projected-side-p (pid)
               (and (none-p (svref parent-col pid)) (not (none-p (svref construct-col pid))))))
        (dotimes (p np)
          (when (and (svref on-p p) (not (none-p (svref win-col p))) (not (projected-side-p p)))
            (let ((path (semantic-path-chain (aref paths-vec (svref path-col p))))
                  (rkey (nth (svref win-col p) *route-names*)))
              (incf (gethash path path-wins 0))
              (pushnew rkey (gethash path seen-keys) :test #'equal)
              (incf (gethash (cons path rkey) wins 0)))))
        (dotimes (s ns)
          (let ((r (svref sroute s)) (pid (svref sprob s)))
            (unless (or (none-p r) (projected-side-p pid))
              (let* ((path (semantic-path-chain (aref paths-vec (svref path-col pid))))
                     (rkey (nth r *route-names*))
                     (key (cons path rkey))
                     (pr (svref spred s)))
                (pushnew rkey (gethash path seen-keys) :test #'equal)
                (incf (gethash key rspent 0) (svref sspent s))
                (unless (none-p pr) (incf (gethash key pred 0) (min pr 100000000)))))))
        (record-aggregate-policy-stats np parent-col construct-col path-col pspent-col on-p
                                       paths-vec seen-keys wins rspent pred))
      (maphash (lambda (path total-w)
                 (when (>= total-w 2)
                   (let ((rkeys (remove-duplicates (append '(:fold :aggregate :select)
                                                           (gethash path seen-keys))
                                                   :test #'equal))
                         (best-eff 0d0))
                     (dolist (rk rkeys)
                       (when (plusp (gethash (cons path rk) wins 0))
                         (setf best-eff (max best-eff
                                             (simon-kadane-efficiency (cons path rk) wins rspent
                                                                      pred total-w prior-cells)))))
                     (when (plusp best-eff)
                       (let ((cap-m (if (null path) (min 12 max-mult) max-mult)))
                         (dolist (rk rkeys)
                           (let* ((key (cons path rk))
                                  (eff (simon-kadane-efficiency key wins rspent pred total-w prior-cells))
                                  (mult (min cap-m (max 1 (round (/ best-eff (max 1d-9 eff)))))))
                             (when (or (> mult 1) (targetless-route-key-p rk))
                               (setf (gethash key policy) mult)))))))))
               path-wins)
      (reflect-scope-vectors record policy ledger)
      (setf (gethash :name-counts policy) (names-used record :ledger ledger))
      (values policy ledger))))

(defun reflect-replay (record &key (min-tasks 1) (max-per-type 32)
                                (ledger (make-ledger)) (probe-cache (make-hash-table :test 'equal)))
  "Harvest canonicalized past root solutions from RECORD's (:TERM T) :SUBTERMS space, grouped by
return type for Step-1 solution replay (docs/plan_v2c.md §7.2 step 1, §7.4 #1, §11.2 X7)."
  (multiple-value-bind (sub-space sub-cols)
      (unnest-answer-subterms record :roots-only t :dedup-per-fill t :ledger ledger)
    (let ((prob-col (column-named 'problem sub-cols))
          (root-col (column-named 'root sub-cols))
          (fill-col (column-named 'fill sub-cols))
          (anon-col (column-named 'anon sub-cols))
          (raw '())
          (replay-ht (make-hash-table :test 'equal)))
      (dotimes (i (space-n sub-space))
        (let ((anon (svref anon-col i)))
          (when (and (svref fill-col i)
                     (= (svref prob-col i) (svref root-col i))
                     (term-p anon))
            (push (list anon (place-specs-of-anon anon) (svref root-col i)) raw))))
      (dolist (it (probe-canonicalize (nreverse raw) ledger probe-cache :require-non-constant nil))
        (when (>= (getf it :support) min-tasks)
          (push (list :sexp (getf it :sexp) :type (getf it :type)
                      :places (getf it :places) :support (getf it :support)
                      :size (float (term-size (getf it :term)) 1d0))
                (gethash (getf it :type) replay-ht))))
      (maphash (lambda (tp items)
                 (let ((sorted (sort items
                                     (lambda (a b)
                                       (cond ((/= (getf a :support) (getf b :support))
                                              (> (getf a :support) (getf b :support)))
                                             ((/= (getf a :size) (getf b :size))
                                              (< (getf a :size) (getf b :size)))
                                             (t (string< (prin1-to-string (getf a :sexp))
                                                         (prin1-to-string (getf b :sexp)))))))))
                   (setf (gethash tp replay-ht)
                         (subseq sorted 0 (min max-per-type (length sorted))))))
               replay-ht)
      (values replay-ht ledger))))

(defun clear-reflection (&optional (kernel *kernel*))
  "Reset all cross-task reflection and X7 memo/utility tables on KERNEL (isolated per kernel; kernel.lisp)."
  (clrhash (kernel-chart-readings kernel))
  (clrhash (kernel-route-policy kernel))
  (clrhash (kernel-replay-programs kernel))
  (clrhash (kernel-problem-memo kernel))
  (clrhash (kernel-item-utility kernel))
  (setf (kernel-learned-skeletons kernel) '())
  nil)

(defun reflect-record (record &key (min-tasks 2) (max-per-path 12) (max-landmarks 12)
                                (max-skeletons 12) (replay-min-tasks 1) (max-replay 32)
                                (prior-cells 50000) (install t))
  "Run offline store reflection (readings, skeletons, route/scope policy, and Step-1 replay programs)
over RECORD on one unified learning ledger, optionally installing into *KERNEL*'s reflection tables.
Returns (VALUES READINGS SKELETONS POLICY LEARNING-CELLS REPLAY)."
  (let* ((ledger (make-ledger))
         (probe-cache (make-hash-table :test 'equal))
         (readings (reflect-readings record :min-tasks min-tasks :max-per-path max-per-path
                                            :max-landmarks max-landmarks :ledger ledger :probe-cache probe-cache))
         (skeletons (reflect-skeletons record :min-tasks min-tasks :max-skeletons max-skeletons
                                              :ledger ledger :probe-cache probe-cache))
         (policy (reflect-policy record :prior-cells prior-cells :ledger ledger))
         (replay (reflect-replay record :min-tasks replay-min-tasks :max-per-type max-replay
                                        :ledger ledger :probe-cache probe-cache)))
    (when install
      (clear-reflection)
      (maphash (lambda (k v) (setf (gethash k (kernel-chart-readings *kernel*)) v)) readings)
      (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
      (maphash (lambda (k v) (setf (gethash k (kernel-replay-programs *kernel*)) v)) replay)
      (setf (kernel-learned-skeletons *kernel*) skeletons))
    (values readings skeletons policy (+ (record-work record) (ledger-total ledger)) replay)))
