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
    (flet ((gathered (column fn) (map 'simple-vector fn (collect groups count column))))
      (values (make-space count :name :groups)
              (append (mapcar (lambda (kc) (cons (car kc) (gathered (cdr kc) (lambda (cs) (svref cs 0))))) keys)
                      (list (cons (var 'count :int)
                                  (let ((counts (make-array count :initial-element 0)))
                                    (dotimes (r n counts) (incf (svref counts (svref groups r)))))))
                      (mapcar (lambda (sc) (cons (car sc) (gathered (cdr sc) (lambda (cs) (reduce #'+ cs))))) sums))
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

(defun on-answer-path (problems problem-columns &optional accepted)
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
      (let* ((par (svref parent p))
             (fill (if (and accepted (none-p par))
                       (gethash p accepted)
                       (and (= 1 (svref outcome p)) (not (none-p (svref ans p)))
                            (hole-fill-term (svref req p) (svref ans p))))))
        (cond ((and fill (none-p par))
               (setf (svref on p) t (svref root-subs p) (collect-subterms fill)))
              ((and fill (svref on par) (gethash fill (svref root-subs par)))
               (setf (svref on p) t (svref root-subs p) (svref root-subs par))))))))

(defun problem-roots-and-vars (np parent req ans on-p &optional accepted)
  "Compute (VALUES ROOT-OF ROOT-VARS TOTAL-SOLVED-ROOTS) across settled :PROBLEMS rows."
  (let ((root-of (make-array np :initial-element 0))
        (root-vars (make-array np :initial-element '()))
        (solved-roots 0))
    (dotimes (p np (values root-of root-vars solved-roots))
      (let ((par (svref parent p)))
        (if (not (none-p par))
            (setf (svref root-of p) (svref root-of par) (svref root-vars p) (svref root-vars par))
            (let ((fill (and (svref on-p p)
                             (if accepted (gethash p accepted)
                                 (hole-fill-term (svref req p) (svref ans p))))))
              (setf (svref root-of p) p)
              (when fill (incf solved-roots) (setf (svref root-vars p) (term-variables fill)))))))))

(defun joint-anonymize-terms (terms root-vars &key (max-places 2))
  "Replace free variables of TERMS that belong to ROOT-VARS with positional placeholders $0, $1 in
order of first appearance (docs/claim_c_phase3/README.md §4.3, §5 Module 3A/3C). Returns
(VALUES ANON-TERMS PLACE-SPECS), or NIL if any term contains holes or > MAX-PLACES root variables."
  (when (some #'term-holes terms) (return-from joint-anonymize-terms nil))
  (let* ((fvars (remove-duplicates (mapcan (lambda (tm) (copy-list (term-variables tm))) terms)
                                   :test #'eq :from-end t))
         (rvars (remove-if-not (lambda (v) (member v root-vars :test #'eq)) fvars)))
    (when (<= (length rvars) max-places)
      (let* ((places (loop for rv in rvars for k from 0 collect (place-var k (term-type rv))))
             (subst (mapcar #'cons rvars places)))
        (values (if subst (mapcar (lambda (tm) (substitute-free tm subst)) terms) terms)
                (mapcar (lambda (pv) (list (term-head pv) (term-type pv))) places))))))

(defun anonymize-term (term root-vars)
  "Anonymize a single candidate TERM against ROOT-VARS into (VALUES ANON-TERM PLACE-SPECS)."
  (multiple-value-bind (anon places) (joint-anonymize-terms (list term) root-vars)
    (when anon (values (first anon) places))))

(defun place-specs-of-anon (anon-tm)
  "Recover sorted ($k type) place specifications directly from an anonymized (:TERM T) cell."
  (sort (remove-duplicates
         (mapcar (lambda (v) (list (term-head v) (term-type v)))
                 (remove-if-not #'place-var-p (term-variables anon-tm)))
         :key #'first)
        #'string< :key (lambda (s) (symbol-name (first s)))))

;;; --- Unnested (:TERM T) answer space (plan_v2c.md §5.4; claim_c_audit.md §4 "Of answers") ---
;;;
;;; Recorded ANSWER and REQUIREMENT cells in :PROBLEMS have store type (:TERM :BOOL), and VALUES.LISP
;;; hashes and compares hash-consed TERM objects natively as cells. UNNEST-ANSWER-SUBTERMS unnests
;;; solved hole-fill terms once into a store space :SUBTERMS with (:ROW PROBLEMS) maps and (:TERM T)
;;; spine columns (TERM, ANON, ARG0, ARG1), so NAMES-USED, REFLECT-READINGS, and REFLECT-SKELETONS
;;; all read one flat store table via SUBSPACE, GROUP-ROWS, and TALLY.

(defun emit-subterm-node (sub top-p seen pid rid sem-path rvars dedup-p rows-box)
  (when (and seen (gethash sub seen)) (return-from emit-subterm-node nil))
  (if seen (setf (gethash sub seen) t))
  (push (list pid rid sem-path top-p
              (if (eq :app (term-kind sub)) (op-name (term-head sub)))
              sub (or (and dedup-p (anonymize-term sub rvars)) *none*))
        (car rows-box))
  (case (term-kind sub)
    (:app (dolist (a (term-args sub))
            (emit-subterm-node a nil seen pid rid sem-path rvars dedup-p rows-box)))
    (:lam (emit-subterm-node (term-body sub) nil seen pid rid sem-path rvars dedup-p rows-box))))

(defun unnest-subterm-tree (fill sem-path pid rid rvars dedup-p rows-box)
  (emit-subterm-node fill t (if dedup-p (make-hash-table :test 'eq))
                     pid rid sem-path rvars dedup-p rows-box))

(defun unnest-one-problem-fill (p fill sem rid rv roots-only dedup-per-fill rows-box)
  (unless fill (return-from unnest-one-problem-fill nil))
  (unnest-subterm-tree fill sem p rid rv dedup-per-fill rows-box)
  (when (and (not roots-only) (null sem) (eq :app (term-kind fill))
             (eq 'tabulate (op-name (term-head fill))))
    (unnest-subterm-tree (first (term-args fill)) '((tabulate . ?n)) p rid rv t rows-box)
    (let ((fn (second (term-args fill))))
      (if (and (eq :lam (term-kind fn)) (= 1 (length (term-head fn)))
               (eq 'v0 (term-head (first (term-head fn)))))
          (unnest-subterm-tree (term-body fn) '((tabulate . ?e)) p rid rv t rows-box)))))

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
           (accepted (record-accepted record))
           (on-p (on-answer-path problems pcols accepted))
           (rows-box (list '())))
      (multiple-value-bind (root-of root-vars solved-roots)
          (problem-roots-and-vars np parent req ans on-p accepted)
        (loop for p below np
              when (svref on-p p) when (or (not roots-only) (none-p (svref parent p))) do
                (unnest-one-problem-fill p (or (gethash p accepted)
                                               (hole-fill-term (svref req p) (svref ans p)))
                                         (semantic-path-chain (aref paths-vec (svref path-col p)))
                                         (svref root-of p) (svref root-vars p)
                                         roots-only dedup-per-fill rows-box))
        (let* ((rows (nreverse (car rows-box))) (m (length rows))
               (raw-ops (mapcar #'fifth rows)) (present-ops (remove nil raw-ops)))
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
                              (cons (var 'head :int) head-col)
                              (cons (var 'term '(:term t)) (map 'simple-vector #'sixth rows))
                              (cons (var 'anon '(:term t)) (map 'simple-vector #'seventh rows)))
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
      (when (zerop (length apps)) (return-from names-used '()))
      (multiple-value-bind (table tcols)
          (tally (list (cons (var 'head :int) (reindex apps head))) '() (length apps))
        (declare (ignore table))
        (let ((codes (column-named 'head tcols)) (counts (column-named 'count tcols)))
          (sort (loop for code across codes for cnt across counts
                      collect (cons (nth code op-names) cnt))
                (lambda (a b)
                  (or (> (cdr a) (cdr b))
                      (and (= (cdr a) (cdr b))
                           (string< (symbol-name (car a)) (symbol-name (car b))))))))))))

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
                             for p = (svref sp s) and r = (svref sr s)
                             when (svref on-p p) when (or (none-p r) (eql r (svref winner p)))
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
  (let ((vals (remove-if #'status-p vec)))
    (and (plusp (length vals))
         (or (not require-non-constant)
             (some (lambda (v) (not (cell= v (svref vals 0)))) vals)))))

(defun eval-probe-vector (term col-cache ledger &key (nrows 24) (require-non-constant t))
  "Evaluate anonymized (:TERM T) cell TERM on the NROWS probe space, charging LEDGER (:REFLECT)."
  (multiple-value-bind (col work)
      (term-column term (make-space nrows :name :probe)
                   (probe-var-columns (term-variables term) col-cache nrows)
                   (make-hash-table :test 'eq) t)
    (charge ledger :reflect (max 1 work))
    (and (informative-probe-vec-p col require-non-constant) col)))

(defun group-identical-term-items (items ledger)
  "Deduplicate ITEMS = ((TERM PLACES ROOT-ID) ...) in the store by GROUP-ROWS on their (:TERM T)
column before probe evaluation (values.lisp hashes hash-consed TERM cells directly)."
  (let ((n (length items)))
    (when (zerop n) (return-from group-identical-term-items nil))
    (multiple-value-bind (groups ngroups) (group-rows (list (map 'simple-vector #'first items)) n)
      (charge ledger :reflect n)
      (let ((rep-tm (make-array ngroups :initial-element nil))
            (rep-pl (make-array ngroups :initial-element nil))
            (roots (make-array ngroups :initial-element '())))
        (loop for (tm pl rid) in items for i from 0 for g = (svref groups i) do
          (unless (svref rep-tm g) (setf (svref rep-tm g) tm (svref rep-pl g) pl))
          (pushnew rid (svref roots g)))
        (loop for g below ngroups collect (list (svref rep-tm g) (svref rep-pl g) (svref roots g)))))))

(defun better-rep-term-p (cand-tm best-tm)
  (let ((cs (term-size cand-tm)) (bs (term-size best-tm)))
    (or (< cs bs)
        (and (= cs bs)
             (string< (prin1-to-string (term->sexp cand-tm))
                      (prin1-to-string (term->sexp best-tm)))))))

(defun probe-canonicalize-same-type (items ledger col-cache &key (nrows 24) (require-non-constant t))
  "Quotient (:TERM T) ITEMS of one type first by exact (:TERM T) GROUP-ROWS and then by extensional
GROUP-ROWS on NROWS probe columns, keeping the smallest deterministic AST representative."
  (let ((evaled (loop for entry in (group-identical-term-items items ledger)
                      for vec = (eval-probe-vector (first entry) col-cache ledger
                                                   :nrows nrows :require-non-constant require-non-constant)
                      when vec collect (cons vec entry))))
    (unless evaled (return-from probe-canonicalize-same-type nil))
    (let* ((m (length evaled))
           (arr (coerce evaled 'simple-vector))
           (obs-cols (loop for r below nrows
                           collect (map 'simple-vector (lambda (e) (svref (car e) r)) arr))))
      (multiple-value-bind (groups ngroups) (group-rows obs-cols m)
        (charge ledger :reflect (* nrows m))
        (let ((best-tm (make-array ngroups :initial-element nil))
              (best-pl (make-array ngroups :initial-element nil))
              (roots (make-array ngroups :initial-element '()))
              (members (make-array ngroups :initial-element '())))
          (loop for (nil tm places rids) across arr for i from 0 for g = (svref groups i) do
            (push tm (svref members g))
            (setf (svref roots g) (union rids (svref roots g)))
            (if (or (null (svref best-tm g)) (better-rep-term-p tm (svref best-tm g)))
                (setf (svref best-tm g) tm (svref best-pl g) places)))
          (loop for g below ngroups for tm = (svref best-tm g)
                collect (list :term tm :sexp (term->sexp tm) :type (term-type tm)
                              :places (svref best-pl g) :roots (svref roots g)
                              :members (svref members g)
                              :support (length (svref roots g)) :group-id g)))))))

(defun probe-canonicalize (items ledger col-cache &key (nrows 24) (require-non-constant t))
  "Partition ITEMS by TERM-TYPE and canonicalize each type bucket via store GROUP-ROWS."
  (loop for tp in (remove-duplicates (mapcar (lambda (it) (term-type (first it))) items)
                                     :test #'equal :from-end t)
        append (probe-canonicalize-same-type
                (remove-if-not (lambda (it) (equal (term-type (first it)) tp)) items)
                ledger col-cache :nrows nrows :require-non-constant require-non-constant)))

;;; --- Stage 1: Unified *LIBRARY* extraction over :SUBTERMS (docs/coarsening_physics_and_biology.md §4.2) ---

(declaim (ftype function define-entry))

(defun scalar-reading-type-p (type)
  (typep (type-kind type) '(member :int :bool :gf)))

(defun compound-place-reading-p (anon-tm)
  "True when anonymized (:TERM T) cell ANON-TM references >= 1 place variable ($0, $1), does not use
a bare free integer parameter as an outer TABULATE/WHERE count, and contracts >= 2 AST levels."
  (and (some #'place-var-p (term-variables anon-tm))
       (eq :app (term-kind anon-tm))
       (not (and (member (op-name (term-head anon-tm)) '(tabulate where))
                 (place-var-p (first (term-args anon-tm)))))
       (some (lambda (a) (and (member (term-kind a) '(:app :lam)) (term-variables a)))
             (term-args anon-tm))))

(defun positional-landmark-term-p (tm places)
  "Report unary sequence-to-scalar coordinates separately in the inventory."
  (and (= 1 (length places))
       (seq-type-p (second (first places)))
       (scalar-reading-type-p (term-type tm))
       (let ((ops (term-operators tm)))
         (and (member 'where ops :test #'eq) (not (member 'gather ops :test #'eq))))))

(defun fresh-reflected-name (prefix counter)
  (loop for k from counter
        for sym = (intern (format nil "~a~d" prefix k) '#:lisploop2)
        unless (gethash sym (kernel-opdefs *kernel*))
          return (values sym (1+ k))))

(defun entry-mdl-gain (support size arity)
  "Two-part MDL net node savings across SUPPORT tasks: K * (S - (1 + A)) - (S + 4)
(docs/coarsening_physics_and_biology.md §3.1 & §4.2-4.3)."
  (- (* support (- size (+ 1d0 arity))) (+ size 4d0)))

(defun ranked-proposals (items cap &optional (better #'>))
  ;; STABLE-SORT relinks cons cells. The original head may now point to
  ;; a one-element tail, so take the prefix from the returned list only.
  (loop for item in (stable-sort items better :key #'car) repeat cap collect item))

(defun preferable-score-p (a b)
  (or (> (car a) (car b)) (and (= (car a) (car b)) (< (cdr a) (cdr b)))))

(defun rank-canonical-entries (canon-items min-tasks cap prefix replay-p seen-sexps)
  "Rank modules by two-part gain and replay by support. Use shorter
programs to break ties in either ordering."
  (let ((scored (loop for it in canon-items
                      for sup = (getf it :support) and pl = (getf it :places) and sexp = (getf it :sexp)
                      for sz = (term-size (getf it :term))
                      for gain = (if replay-p sup (entry-mdl-gain sup sz (length pl)))
                      for req-sup = (if replay-p min-tasks (max min-tasks (1+ (length pl))))
                      when (>= sup req-sup) when (<= 1 (length pl) 2) when (> gain 0d0)
                      unless (gethash sexp seen-sexps)
                        collect (cons (cons gain sz) it)))
        (ctr 0))
    (loop for (nil . it) in (ranked-proposals scored cap #'preferable-score-p)
          for tm = (getf it :term) and places = (getf it :places) and sexp = (getf it :sexp)
          do (setf (gethash sexp seen-sexps) t)
          collect (multiple-value-bind (nm next-c) (fresh-reflected-name prefix ctr)
                    (setf ctr next-c)
                    (make-entry :name nm :params places :returns (getf it :type) :program sexp
                                :origin (cond (replay-p :replay)
                                              ((positional-landmark-term-p tm places) :landmark)
                                              (t :found))
                                :work (getf it :roots) :evidence (float (getf it :support) 1d0)
                                :note :reflected)))))

(defun contains-lam-p (tm)
  (and (term-p tm)
       (or (eq :lam (term-kind tm))
           (and (eq :app (term-kind tm)) (some #'contains-lam-p (term-args tm))))))

(defun au-disagreement-var (a b bound pairs-box ctr-box)
  (unless (and (equal (term-type a) (term-type b))
               (not (member :lam (list (term-kind a) (term-kind b))))
               (not (eq :fn (type-kind (term-type a))))
               (null (intersection (append (term-variables a) (term-variables b)) bound :test #'eq)))
    (throw 'au-fail nil))
  (or (cdr (assoc (cons a b) (car pairs-box) :test #'equal))
      (cdar (push (cons (cons a b)
                        (var (intern (format nil "%AU~d" (incf (car ctr-box))) '#:lisploop2) (term-type a)))
                  (car pairs-box)))))

(defun sentinel-only-au-p (op xa ya)
  "True when OP is TRY or FOLD and (XA, YA) differ on an OOB/empty-only sentinel default (§4.3.1)."
  (let ((nm (op-name op)))
    (or (and (eq nm 'try) (eq (first xa) (first ya)))
        (and (eq nm 'fold) (not (eq (first xa) (first ya))) (eq :lam (term-kind (second xa)))
             (not (member (first (term-head (second xa)))
                          (term-variables (term-body (second xa))) :test #'eq))))))

(defun au-walk (a b bound pairs-box ctr-box)
  (cond ((eq a b) a)
        ((and (eq :app (term-kind a)) (eq :app (term-kind b)) (eq (term-head a) (term-head b))
              (not (sentinel-only-au-p (term-head a) (term-args a) (term-args b))))
         (app-op (term-head a)
                 (mapcar (lambda (x y) (au-walk x y bound pairs-box ctr-box))
                         (term-args a) (term-args b))))
        ((and (eq :lam (term-kind a)) (eq :lam (term-kind b)) (equal (term-head a) (term-head b)))
         (lam (term-head a)
              (au-walk (term-body a) (term-body b) (append (term-head a) bound) pairs-box ctr-box)))
        (t (au-disagreement-var a b bound pairs-box ctr-box))))

(defun curry-ternary-au (raw pairs)
  (loop for ((a . b) . v) in pairs
        append (mapcar (lambda (s) (substitute-term raw (list (cons v s))))
                       (remove :const (list a b) :key #'term-kind :test-not #'eq))))

(defun anti-unify-terms (t1 t2)
  "Plotkin (1970) first-order anti-unification over hash-consed (:TERM T) cells T1 and T2
(docs/coarsening_physics_and_biology.md §4.3 Stage 2): merges identical (SUB1 . SUB2) disagreements
into shared variables, rejects inner binder capture, curries 3-hole patterns when one hole is a
constant, and caps free arity at <= 2."
  (unless (and (equal (term-type t1) (term-type t2))
               (eq :app (term-kind t1)) (eq :app (term-kind t2))
               (eq (term-head t1) (term-head t2)))
    (return-from anti-unify-terms nil))
  (let* ((pairs-box (list '())) (ctr-box (list 0))
         (raw (catch 'au-fail (au-walk t1 t2 '() pairs-box ctr-box)))
         (nvars (if raw (length (term-variables raw)) 0))
         (cands (cond ((<= 1 nvars 2) (list raw))
                      ((= nvars 3) (curry-ternary-au raw (car pairs-box))))))
    (loop for cand in cands
          for pat = (anonymize-term cand (term-variables cand))
          when pat when (>= (term-size pat) 5d0) when (compound-place-reading-p pat)
            collect (cons pat (place-specs-of-anon pat)))))

(defun pattern-matches-term-p (pat tm &optional bound (sbox (list '())))
  "True when PAT (over $0, $1) matches TM consistently with zero inner binder capture."
  (cond ((place-var-p pat)
         (and (null (intersection (term-variables tm) bound :test #'eq))
              (let ((hit (assoc pat (car sbox) :test #'eq)))
                (if hit (eq (cdr hit) tm) (progn (push (cons pat tm) (car sbox)) t)))))
        ((eq :app (term-kind pat))
         (and (eq :app (term-kind tm)) (eq (term-head pat) (term-head tm))
              (every (lambda (pa xa) (pattern-matches-term-p pa xa bound sbox))
                     (term-args pat) (term-args tm))))
        ((eq :lam (term-kind pat))
         (and (eq :lam (term-kind tm)) (equal (term-head pat) (term-head tm))
              (pattern-matches-term-p (term-body pat) (term-body tm) (append (term-head pat) bound) sbox)))
        (t (eq pat tm))))

(declaim (ftype function augment-au-support accepted-instances))
(defun extract-au-items (pool min-au-tasks &optional instances ledger)
  "Anti-unify same-(type, head) AST pairs across distinct tasks in POOL = ((ANON PLACES RID) ...),
returning ((PAT PLACES RID) ...) for patterns supported across >= MIN-AU-TASKS tasks (§4.3 Stage 2)."
  (let ((buckets (make-hash-table :test 'equal))
        (pats (make-hash-table :test 'eq))
        (out '()) (probes (make-hash-table :test 'eq))
        (start (if ledger (ledger-total ledger) 0)))
    (loop for it in pool for tm = (first it)
          when (eq :app (term-kind tm))
            do (push it (gethash (cons (term-type tm) (op-name (term-head tm))) buckets)))
    (maphash (lambda (k items)
               (declare (ignore k))
               (let* ((dedup (remove-duplicates (reverse items) :key #'first :test #'eq :from-end t))
                      (uniq (subseq dedup 0 (min 20 (length dedup)))))
                 (loop for (a . rest) on uniq do
                   (loop for b in rest unless (eql (third a) (third b)) do
                     (dolist (pp (anti-unify-terms (first a) (first b)))
                       (setf (gethash (car pp) pats) (cdr pp)))))))
             buckets)
    (maphash (lambda (pat places)
               (let ((rids (remove-duplicates
                            (loop for (tm nil rid) in pool
                                  when (equal (term-type pat) (term-type tm))
                                  when (pattern-matches-term-p pat tm)
                                    collect rid))))
                 ;; Near threshold, try filling missing sites with actual
                 ;; arguments on the instance space. The structural result
                 ;; survives exhaustion of this separate evidence account.
                 (when (and instances (<= 2 (length rids)) (< (length rids) min-au-tasks))
                   (with-work-limit (ledger (- 100000 (- (ledger-total ledger) start)) nil)
                     (setf rids (augment-au-support pat rids instances probes ledger min-au-tasks))))
                 (when (>= (length rids) min-au-tasks)
                   (dolist (rid rids) (push (list pat places rid) out)))))
             pats)
    out))

(defun typed-frontiers (body ledger &optional (limit 24))
  "Cuts whose values determine BODY by substitution. Each crosses all
paths to free variables. A closed argument needs no crossing. The CALL
overloads support one to three arguments. Limit the number of proposals,
never infer the absence of a decomposition from exhausting this search."
  (let ((cache (make-hash-table :test 'eq)))
    (labels ((combine (left right)
               (let ((out nil))
                 (dolist (a left (nreverse out))
                   (dolist (b right)
                     (charge ledger :instance)
                     (let ((cut (remove-duplicates (append a b) :from-end t)))
                       (when (<= (length cut) 3)
                         (pushnew cut out :test #'equal)
                         (when (>= (length out) limit) (return-from combine (nreverse out)))))))))
             (cuts (tm)
               (or (gethash tm cache)
                   (setf (gethash tm cache)
                         (cond ((null (term-variables tm)) (list nil))
                               ((eq (term-kind tm) :app)
                                (let ((lower (reduce #'combine (mapcar #'cuts (term-args tm))
                                                     :initial-value (list nil))))
                                  (if (eq tm body) lower (cons (list tm) lower))))
                               ((eq (term-kind tm) :var) (list (list tm))))))))
      (when (and (eq (term-kind body) :app) (binder-free-p body)
                 (probeable-vocab-type-p (term-type body))
                 (every (lambda (v) (probeable-vocab-type-p (term-type v))) (term-variables body)))
        (loop for cut in (cuts body)
              when (and cut (every (lambda (v) (probeable-vocab-type-p (term-type v))) cut))
                collect cut)))))

(defun abstract-lambda-sites (root id ledger)
  "Visit every distinct binder, including sites with sibling lambdas.
Leave the surrounding context intact. Identical nodes of the term DAG
supply one shared hole. A call must reconstruct the whole instance."
  (let ((seen nil) (out nil))
    (labels ((walk (tm)
               (unless (member tm seen)
                 (push tm seen)
                 (when (eq :lam (term-kind tm))
                   (let* ((body (term-body tm))
                          (build (lambda (new)
                                   (substitute-term root (list (cons tm (lam (term-head tm) new)))))))
                     (dolist (basis (typed-frontiers body ledger))
                       (push (list id body basis build root) out))))
                 (mapc #'walk (term-args tm)))))
      (walk root))
    (nreverse out)))

(defun register-hof-candidate (row g-map seen-sexps min-tasks groups)
  (destructuring-bind (rid body basis build orig) row
    (let* ((cbasis (sort (remove-duplicates (mapcar (lambda (g) (gethash g g-map g)) basis))
                         #'string< :key (lambda (g) (prin1-to-string (term->sexp g)))))
           (ftype (fn-type (mapcar #'term-type cbasis) (term-type body)))
           (fvar (var 'f ftype))
           (built (ignore-errors (funcall build (apply #'app 'call fvar cbasis))))
           (dvars (if built (remove fvar (term-variables built) :test #'eq))))
      (unless (and built dvars) (return-from register-hof-candidate nil))
      (multiple-value-bind (anons places) (joint-anonymize-terms (list built) dvars :max-places (length dvars))
        (let* ((htm (first anons)) (sexp (and htm (term->sexp htm))))
          (when (or (null htm) (gethash sexp seen-sexps))
            (return-from register-hof-candidate nil))
          (let ((cur (gethash (list sexp ftype places) groups))
                (savings (+ (max 1d0 (- (term-size orig) (term-size body)))
                            (reduce #'+ cbasis :key (lambda (g) (max 0d0 (- (term-size g) 1d0)))))))
            (unless cur
              (setf cur (list :term htm :sexp sexp :type (term-type htm)
                              :params (cons (list 'f ftype) places)
                              :min-sup min-tasks :roots nil :savings savings :sites nil)
                    (gethash (list sexp ftype places) groups) cur))
            (pushnew rid (getf cur :roots) :test #'eql)
            ;; Reconstitute each original function argument. Canonical
            ;; coordinates are a proposal only. A site that fails to close
            ;; cannot earn description credit.
            (let* ((params (fresh-binders (mapcar #'term-type cbasis) 0
                                          (mapcar #'term-head (term-variables body))))
                   (subst (loop for g in basis for cg = (gethash g g-map g)
                                collect (cons g (nth (position cg cbasis) params))))
                   (arg (canonical-term (lam params (substitute-term body subst)))))
              (unless (term-variables arg)
                (push (list rid orig arg dvars) (getf cur :sites))))))))))

(defun extract-hof-entries (roots min-tasks cap ledger probe-cache seen-sexps &key (canonicalize t))
  "Discover 1-hole higher-order (:FN ...) container/combinator abstractions across solved ROOT items,
canonicalizing coordinate accesses via PROBE-CANONICALIZE and installing them as ordinary *LIBRARY*
ENTRY structs (retiring REFLECT-SKELETONS; docs/coarsening_physics_and_biology.md §4.3 Stage 2)."
  (let ((raw '()) (coord-items '()))
    (loop for (anon places rid) in roots do
      (dolist (site (abstract-lambda-sites anon rid ledger))
        (dolist (g (third site)) (push (list g places rid) coord-items))
        (push site raw)))
    (unless raw (return-from extract-hof-entries '()))
    (let ((g-map (make-hash-table :test 'eq))
          (groups (make-hash-table :test 'equal))
          (ctr 0))
      (dolist (c (when canonicalize
                   (probe-canonicalize coord-items ledger probe-cache :require-non-constant t)))
        (dolist (m (getf c :members)) (setf (gethash m g-map) (getf c :term))))
      (dolist (row (nreverse raw)) (register-hof-candidate row g-map seen-sexps min-tasks groups))
      (let ((cands (loop for info being the hash-values of groups
                         for sup = (length (getf info :roots))
                         when (>= sup (getf info :min-sup))
                           collect (cons (* sup (getf info :savings)) info))))
        (let ((selected (ranked-proposals cands cap)))
          (values
           (loop for (nil . info) in selected
              do (setf (gethash (getf info :sexp) seen-sexps) t)
              collect (multiple-value-bind (nm next-c) (fresh-reflected-name "HOF_" ctr)
                        (setf ctr next-c)
                        (make-entry :name nm :params (getf info :params) :returns (getf info :type)
                                    :program (getf info :sexp) :origin :hof :work (getf info :roots)
                                    :probe (when (getf info :sites)
                                             (term->sexp (third (first (getf info :sites)))))
                                    :evidence (float (length (getf info :roots)) 1d0) :note :reflected)))
           (mapcar #'cdr selected)))))))

(defun record-subterm-pool-item (anon places rid root-p ok-path boxes)
  (let ((sz (term-size anon)) (min-sz (+ 4d0 (length places))) (item (list anon places rid)))
    (if (and root-p (>= sz 3d0)) (push item (third boxes)))
    (if (and ok-path (<= min-sz sz 26d0)) (push item (second boxes)))
    (if (and ok-path (<= min-sz sz 26d0) (compound-place-reading-p anon)
             (or root-p (and (scalar-reading-type-p (term-type anon)) (not (top-conditional-p anon)))))
        (push item (first boxes)))))

(defun collect-subterm-pools (sub-space sub-cols paths)
  (let ((prob-col (column-named 'problem sub-cols))
        (root-col (column-named 'root sub-cols))
        (path-col (column-named 'path sub-cols))
        (fill-col (column-named 'fill sub-cols))
        (anon-col (column-named 'anon sub-cols))
        (boxes (list '() '() '())))
    (loop for i below (space-n sub-space)
          for anon = (svref anon-col i)
          for places = (and (term-p anon) (every #'place-var-p (term-variables anon))
                            (place-specs-of-anon anon))
          when (<= 1 (length places) 2) do
            (record-subterm-pool-item
             anon places (svref root-col i)
             (and (svref fill-col i) (= (svref prob-col i) (svref root-col i)))
             (notany (lambda (seg) (member (car seg) '(scan fold))) (nth (svref path-col i) paths))
             boxes))
    (values (nreverse (first boxes)) (nreverse (second boxes)) (nreverse (third boxes)))))

(declaim (ftype function record-abstractions))

(defun reflect-library-entries (record &key (min-tasks 2) (au-min-tasks 3) (max-entries 16)
                                         (max-hof 12) (replay-min-tasks 1) (max-replay 32)
                                         (ledger (make-ledger)) (probe-cache (make-hash-table :test 'equal)))
  "Extract canonicalized multi-task subterms/landmarks, arity-<=2 anti-unified operators, 1-hole
higher-order (:FN ...) abstractions, and Step-1 replay entries directly as *LIBRARY* ENTRY structs
(docs/coarsening_physics_and_biology.md §4.2 Stage 1 & §4.3 Stage 2)."
  (multiple-value-bind (sub-space sub-cols paths) (unnest-answer-subterms record :ledger ledger)
    (multiple-value-bind (shared au-pool roots) (collect-subterm-pools sub-space sub-cols paths)
      (let ((seen-sexps (make-hash-table :test 'equal)))
        (dolist (nm *library*)
          (let ((e (gethash nm (kernel-library-entries *kernel*))))
            (if (and e (entry-program e)) (setf (gethash (entry-program e) seen-sexps) t)))
          (loop for def in (gethash nm (kernel-opdefs *kernel*))
                for ar = (length (opdef-args def))
                when (in-scope-p def) when (<= 1 ar 2)
                  do (setf (gethash (cons nm (loop for i below ar collect (place-name i))) seen-sexps) t)))
        (let* ((all-shared (append shared (extract-au-items au-pool (max min-tasks au-min-tasks)
                                                         (accepted-instances record) ledger)))
               (multi (rank-canonical-entries (probe-canonicalize all-shared ledger probe-cache)
                                              min-tasks max-entries "REF_" nil seen-sexps))
               (hofs (when (plusp max-hof)
                       (record-abstractions record min-tasks max-hof ledger seen-sexps)))
               (reps (if (and replay-min-tasks (plusp max-replay))
                         (rank-canonical-entries
                          (probe-canonicalize roots ledger probe-cache :require-non-constant nil)
                          replay-min-tasks max-replay "REP_" t seen-sexps))))
          (values (append multi hofs reps) ledger))))))

;;; --- Store-derived count multipliers & per-path operator scope (docs/coarsening_physics_and_biology.md §4.2) ---

(defun targetless-route-key-p (rkey)
  (or (member rkey '(:fold :aggregate :select))
      (and (consp rkey) (eq :aggregate (first rkey)))))

(defun aggregate-key-of-construct (construct)
  "When CONSTRUCT is (= ?h (F (TABULATE ...))) for a library aggregate F, return (:AGGREGATE F)."
  (let* ((inner (if (and (term-p construct) (eq :app (term-kind construct))) (first (term-args construct))))
         (a0 (if (and (term-p inner) (eq :app (term-kind inner))) (first (term-args inner)))))
    (if (and (term-p a0) (eq :app (term-kind a0)) (eq 'tabulate (op-name (term-head a0))))
        (list :aggregate (op-name (term-head inner))))))

(defun reflect-scope-vectors (record policy ledger)
  "Populate (:OPS . PATH) -> #(USED-OP ...) and :SEEN-SCOPE -> #(SCOPE-OP ...) in POLICY by TALLY
over :SUBTERMS (claim_c_audit.md section 6 Step 2)."
  (multiple-value-bind (sub-space sub-cols paths op-names)
      (unnest-answer-subterms record :dedup-per-fill t :ledger ledger)
    (let ((known (loop for nm being the hash-keys of (kernel-opdefs *kernel*) using (hash-value defs)
                       when (some #'in-scope-p defs) collect nm))
          (prob-col (column-named 'problem sub-cols))
          (path-col (column-named 'path sub-cols))
          (fill-col (column-named 'fill sub-cols))
          (head-col (column-named 'head sub-cols))
          (path-probs (make-hash-table :test 'eql)))
      (setf (gethash :seen-scope policy)
            (coerce (remove-duplicates (append *grammar* *library* known op-names) :test #'eq) 'simple-vector))
      (loop for i below (space-n sub-space) when (svref fill-col i)
            do (pushnew (svref prob-col i) (gethash (svref path-col i) path-probs)))
      (let ((apps (nth-value 1 (subspace sub-space (map 'simple-vector (lambda (h) (>= h 0)) head-col)
                                         :name :policy-apps))))
        (when (zerop (length apps)) (return-from reflect-scope-vectors nil))
        (multiple-value-bind (table tcols)
            (tally (list (cons (var 'path :int) (reindex apps path-col))
                         (cons (var 'head :int) (reindex apps head-col)))
                   '() (length apps))
          (declare (ignore table))
          (let ((by-p (make-hash-table :test 'eql))
                (tp (column-named 'path tcols)) (th (column-named 'head tcols)) (tc (column-named 'count tcols)))
            (dotimes (g (length tp))
              (push (cons (nth (svref th g) op-names) (svref tc g)) (gethash (svref tp g) by-p)))
            (maphash (lambda (pid ops-alist)
                       (if (>= (length (gethash pid path-probs)) 3)
                           (setf (gethash (cons :ops (nth pid paths)) policy)
                                 (coerce (mapcar #'car (sort ops-alist #'> :key #'cdr)) 'simple-vector))))
                     by-p)))))))

(defun store-policy-multipliers (path-wins seen-keys wins rspent prior-cells max-mult policy)
  (maphash (lambda (path total-w)
             (block row
               (when (< total-w 2) (return-from row))
               (let ((cap-m (if (null path) (min 12 max-mult) max-mult)))
                 (loop for rk in (remove-duplicates (append '(:fold :aggregate :select) (gethash path seen-keys))
                                                    :test #'equal)
                       when (targetless-route-key-p rk) do
                         (let* ((key (cons path rk)) (w (gethash key wins 0)) (sp (gethash key rspent 0)))
                           (setf (gethash key policy)
                                 (if (plusp w)
                                     (max 1 (min cap-m (round (* *targetless-route-prior* total-w) (* 4 w))))
                                     (min cap-m (* *targetless-route-prior* (1+ (floor sp (max 1 prior-cells))))))))))))
           path-wins))

(defun reflect-policy (record &key (prior-cells 50000) (max-mult 24) (ledger (make-ledger)))
  "Compute empirical target-less route multipliers and (:OPS . PATH) pass-1 operator scope vectors
from RECORD's :PROBLEMS, :STEPS, and :SUBTERMS store spaces (retiring SIMON-KADANE-EFFICIENCY; §4.2)."
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (let* ((np (space-n problems)) (ns (space-n steps))
           (parent-col (column-named 'parent pcols)) (construct-col (column-named 'construct pcols))
           (path-col (column-named 'path pcols)) (pspent-col (column-named 'spent pcols))
           (win-col (column-named 'winner pcols))
           (sprob (column-named 'problem scols)) (sroute (column-named 'route scols)) (sspent (column-named 'spent scols))
           (paths-vec (record-paths record)) (on-p (on-answer-path problems pcols (record-accepted record)))
           (proj-p (map 'simple-vector (lambda (pa co) (and (none-p pa) (not (none-p co))))
                        parent-col construct-col))
           (p-paths (map 'simple-vector (lambda (idx) (semantic-path-chain (aref paths-vec idx))) path-col))
           (path-wins (make-hash-table :test 'equal)) (seen-keys (make-hash-table :test 'equal))
           (wins (make-hash-table :test 'equal)) (rspent (make-hash-table :test 'equal))
           (policy (make-hash-table :test 'equal)))
      (charge ledger :reflect (+ np ns))
      (loop for p below np unless (svref proj-p p) do
        (when (and (svref on-p p) (not (none-p (svref win-col p))))
          (let ((path (svref p-paths p)) (rkey (nth (svref win-col p) *route-names*)))
            (incf (gethash path path-wins 0))
            (pushnew rkey (gethash path seen-keys) :test #'equal)
            (incf (gethash (cons path rkey) wins 0))))
        (let ((par (svref parent-col p)) (akey (aggregate-key-of-construct (svref construct-col p))))
          (when (and akey (not (none-p par)))
            (let* ((path (svref p-paths par)) (key (cons path akey)))
              (pushnew akey (gethash path seen-keys) :test #'equal)
              (incf (gethash key rspent 0) (svref pspent-col p))
              (if (svref on-p p) (incf (gethash key wins 0)))))))
      (loop for s below ns for r = (svref sroute s) and pid = (svref sprob s)
            unless (or (none-p r) (svref proj-p pid)) do
              (let ((path (svref p-paths pid)) (rkey (nth r *route-names*)))
                (pushnew rkey (gethash path seen-keys) :test #'equal)
                (incf (gethash (cons path rkey) rspent 0) (svref sspent s))))
      (store-policy-multipliers path-wins seen-keys wins rspent prior-cells max-mult policy)
      (reflect-scope-vectors record policy ledger)
      (setf (gethash :name-counts policy) (names-used record :ledger ledger))
      (values policy ledger))))

(defun clear-reflection (&optional (kernel *kernel*))
  "Reset cross-task reflection tables on KERNEL and remove prior :REFLECTED entries from *LIBRARY*."
  (maphash (lambda (nm e)
             (when (eq :reflected (entry-note e))
               (remhash nm (kernel-library-entries kernel))
               (if (eq kernel *kernel*) (setf *library* (remove nm *library* :test #'eq)))))
           (kernel-library-entries kernel))
  (clrhash (kernel-route-policy kernel))
  (clrhash (kernel-problem-memo kernel))
  nil)

;;; --- Stage 3: Self-referential scope guards on :PROBLEMS & counterfactual vetting (§4.4) ---

(defun flatten-guard (expr)
  (if (atom expr) (list expr) (mapcan #'flatten-guard expr)))

(defun install-guard (entry sexp source)
  (setf (entry-guard entry) sexp
        (entry-guard-source entry) source
        (entry-guard-words entry)
        (when (intersection *guard-word-names* (flatten-guard sexp)) (word-dictionary *vocabulary*))
        (entry-guard-fn entry) (compile-entry-guard-sexp sexp))
  sexp)

(defun quotient-guard-observations (obs ledger &key signed)
  "Group comparable tasks and use the sign of total benefit. An unsigned
observation is one vote. A signed observation is measured marginal utility."
  (let ((n (length obs)))
    (when (zerop n) (return-from quotient-guard-observations nil))
    (let ((kcols (loop for nm in *guard-feature-names* for k from 0
                       collect (cons (var nm :bool)
                                     (map 'simple-vector (lambda (r) (and (nth k (car r)) t)) obs))))
          (wcol (map 'simple-vector #'cdr obs)))
      (multiple-value-bind (table tcols) (tally kcols (list (cons (var 'wins :int) wcol)) n)
        (charge ledger :reflect (+ n (space-n table)))
        (let ((ccol (column-named 'count tcols)) (wsum (column-named 'wins tcols))
              (fcols (mapcar (lambda (nm) (column-named nm tcols)) *guard-feature-names*)))
          (loop for g below (space-n table)
                for cnt = (svref ccol g) and w = (svref wsum g)
                for row = (cons (mapcar (lambda (fc) (svref fc g)) fcols)
                                (if signed (plusp w) (> (* 2 w) cnt)))
                append (make-list cnt :initial-element row)))))))

(defun synthesize-guard-for-entry (entry obs meta-budget ledger &key signed)
  "Call SOLVE-TASK self-referentially with meta-grammar (= BOTH EITHER NOT_B) and (:BOOL NIL T) on
the multiplicity-quotiented :PROBLEMS rows for ENTRY, compiling the resulting guard (§4.4.1-4.4.2)."
  (let ((mrows (quotient-guard-observations obs ledger :signed signed)))
    (unless (cdr (remove-duplicates (mapcar #'cdr mrows)))
      (return-from synthesize-guard-for-entry nil))
    (let* ((varying (loop for nm in *guard-feature-names* for k from 0
                          when (cdr (remove-duplicates (mapcar (lambda (r) (nth k (car r))) mrows)))
                            collect (cons k nm)))
           (mtask (make-task :name (entry-name entry)
                             :params (mapcar (lambda (kn) (var (cdr kn) :bool)) varying)
                             :returns :bool
                             :rows (loop for (ins . out) in mrows
                                         collect (cons (loop for (k) in varying collect (nth k ins)) out))))
           (mout (let ((*grammar* '(= both either not_b)) (*constants* '((:bool nil t)))
                       (*library* '()) (*vocabulary* nil) (*use-problem-memo* nil)
                       (*use-hof-routes* nil) (*use-scope-guards* nil) (*record* nil))
                   (solve-task mtask :budget (remaining-work ledger meta-budget) :account ledger))))
      (when (eq :solved (outcome-status mout))
        (install-guard entry (term->sexp (outcome-program mout)) (if signed :savings :fit))))))

(defun supported-input-guard (entry observations)
  "With positives alone, retain only positive input invariants common to
observed uses. This is a one-class support estimate, explicitly distinct
from a prediction of utility. No invented tasks or duplicated labels."
  (let* ((rows (remove-if-not (lambda (r) (plusp (cdr r))) observations))
         (features (loop for name in *guard-feature-names* for k from 0
                         when (member name '(has_seq two_seqs has_int nonneg_seq has_zero m_defined m_nonconst))
                         when (every (lambda (row) (nth k (car row))) rows) collect name)))
    (when (and rows features)
      (install-guard entry (reduce (lambda (a b) (list 'both a b)) features) :support))))

(defun use-observations (entry record tasks positive-fn ledger)
  (let ((ids (or (and (listp (entry-work entry)) (entry-work entry))
                 (list (entry-name entry)))))
    (flet ((row (p win) (cons (problem-guard-features p entry ledger) (if win 1 0))))
      (cond ((and tasks (or positive-fn (symbolp (car ids))))
             (loop for item in tasks for tk = (if (consp item) (car item) item)
                   collect (row (root-problem tk (task-rows tk))
                                (cond ((consp item) (cdr item))
                                      (positive-fn (funcall positive-fn entry tk))
                                      (t (member (task-name tk) ids))))))
            (record (loop for id in (remove-duplicates ids)
                          for p = (gethash id (record-roots record)) when p collect (row p t)))))))

(defun passive-trials (cases names budget ledger &optional incumbent)
  (let ((*use-scope-guards* nil) (*use-wake* nil) (*use-laws* nil)
        (*use-clique-cuts* nil) (*use-dual-charts* nil)
        (*solvers* nil) (*law-solvers* nil) (*function-laws* nil))
    (validation-trials cases names budget ledger incumbent)))

(defun marginal-utilities (entries cases budget ledger)
  "Price a fixed scope and each reverse dependency cone. Save only
verdicts and costs. Features can change independently of these labels."
  (cons (passive-trials cases *library* budget ledger)
        (loop for e in entries for nm = (entry-name e)
              collect (cons nm (passive-trials cases (remove nm *library*) budget ledger)))))

(defun learn-scope-guards (entries &key record tasks positive-fn validation-tasks trials (budget 1000000)
                                    (meta-budget 150000) (ledger (make-ledger)))
  "Prefer paired with/without measurements on separate cases. Otherwise
predict observed uses. Support-only and measured guards remain tentative."
  (let* ((*search* (make-search-state :ledger ledger)) (*record* nil)
         (*use-scope-guards* nil)
         (eligible (remove :replay entries :key #'entry-origin))
         (comparisons (or trials (and validation-tasks
                                      (marginal-utilities eligible validation-tasks budget ledger))))
         (with (car comparisons))
         (stake (1+ (* budget (length with)))))
    (assert (= (length with) (length validation-tasks)))
    (dolist (e eligible entries)
      (let ((obs
              (if with
                  (loop with without = (cdr (assoc (entry-name e) (cdr comparisons)))
                        for c in validation-tasks for tk = (sample-task c)
                        for a in with for b in without
                        initially (assert (= (length without) (length with)))
                        collect (cons (problem-guard-features (root-problem tk (task-rows tk)) e ledger)
                                      (trial-gain a b stake)))
                  (use-observations e record tasks positive-fn ledger))))
        (or (synthesize-guard-for-entry e obs meta-budget ledger :signed with)
            ;; Observing a module in a solution is evidence of where to
            ;; try it. Its absence is not a measurement of wasted work.
            (and (not with) (not positive-fn) (supported-input-guard e obs)))))))

(defun install-reflected-state (entries policy clear synthesize-guards guard-tasks vtasks vbudget ledger)
  (if clear (clear-reflection))
  (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
  (mapc #'define-entry entries)
  (when synthesize-guards
    (learn-scope-guards entries :record (car guard-tasks) :tasks (cdr guard-tasks)
                        :validation-tasks vtasks :budget vbudget :ledger ledger))
  (if vtasks (vet-entries-counterfactually entries vtasks :budget vbudget :ledger ledger) entries))

(defun provisional-scope (record entries ledger &optional learn-language)
  "Bound the interference from a new cohort without an independent
validation panel. Estimate exposure by the fraction of total training
work on roots supporting a structural proposal. Overlap counts once.
Pure root replay has no new productions available to child problems."
  (let ((roots (make-hash-table :test 'eql)) (reuse 0) (total 0))
    (dolist (e entries)
      (when (and (not (eq :replay (entry-origin e))) (listp (entry-work e)))
        (dolist (id (entry-work e))
          (charge ledger :reflect)
          (setf (gethash id roots) t))))
    (when (plusp (hash-table-count roots))
      (maphash (lambda (id work)
                 (charge ledger :reflect)
                 (incf total work)
                 (when (and (gethash id roots) (gethash id (record-accepted record)))
                   (incf reuse work)))
               (record-root-work record))
      (when (plusp total)
        (make-scope-policy :general (copy-list *library*) :provisional (mapcar #'entry-name entries)
                           :language (when learn-language (provisional-language record roots ledger))
                           :share (/ reuse total))))))

(defun reflect-record (record &key (min-tasks 2) (au-min-tasks 3) (max-landmarks 16)
                                (max-skeletons 12) (replay-min-tasks 1) (max-replay 32)
                                (prior-cells 50000) (synthesize-guards t) guard-tasks learn-language
                                validation-tasks (validation-budget 1000000) (install t) (clear t))
  "Run offline store reflection over RECORD on one unified learning ledger, installing all learned
first-order and higher-order entries into *LIBRARY* via DEFINE-ENTRY, synthesizing Stage 3 compiled
scope guards via self-referential SOLVE-TASK, and optionally vetting counterfactually (§4.2-§4.4).
Returns (VALUES ENTRIES HOF-ENTRIES POLICY LEARNING-CELLS SCOPE-POLICY).
Bind *SCOPE-POLICY* to the fifth value to bound unvalidated proposals.
LEARN-LANGUAGE additionally fits a switch from supporting sequence inputs."
  (let* ((ledger (make-ledger))
         (probe-cache (make-hash-table :test 'equal))
         (policy (reflect-policy record :prior-cells prior-cells :ledger ledger))
         (entries (reflect-library-entries record :min-tasks min-tasks :au-min-tasks au-min-tasks
                                                  :max-entries max-landmarks :max-hof max-skeletons
                                                  :replay-min-tasks replay-min-tasks :max-replay max-replay
                                                  :ledger ledger :probe-cache probe-cache)))
    (if install
        (setf entries (install-reflected-state entries policy clear synthesize-guards
                                               (cons record guard-tasks) validation-tasks
                                               validation-budget ledger)))
    (let ((scope (and install (not validation-tasks) (provisional-scope record entries ledger learn-language))))
      (values entries (remove :hof entries :key #'entry-origin :test-not #'eq)
              policy (+ (record-work record) (ledger-total ledger)) scope))))

;;; --- Stage 5: Closed-Loop Active + Passive Renormalization Across X5 Passes (§4.6) ---

(defun reorient-new-entries (entries ledger)
  "Discover unary algebraic inverses on newly admitted *LIBRARY* ENTRIES via REORIENT and register
them in *SOLVERS*, immediately empowering LAW-ROUTE and PULLBACK-AST-FIBER (§4.6 Stage 5)."
  (let* ((state (sb-ext:seed-random-state 20261216))
         (irange '(-12 -9 -7 -5 -4 -3 -2 -1 0 1 2 3 4 5 7 9 12))
         (srange (list* #() #(0) #(1) #(-1) #(2 -2) (loop repeat 27 collect (probe-sequence state)))))
    (loop for e in (remove-if-not #'ground-entry-p entries)
          for ptypes = (mapcar #'second (entry-params e)) and ret = (entry-returns e)
          when (equal ptypes (list ret))
          when (member ret '(:int (:seq :int)) :test #'equal)
          when (member (entry-name e) *library*)
            append (let ((s (reorient (entry-name e) ptypes 0
                                      :ranges (list (if (eq ret :int) irange srange))
                                      :op-names (append '(+ - * / mod) *library*)
                                      :constants '((:int 0 1)) :max-size 3
                                      :ledger ledger :budget 250000)))
                     (when (solver-answer s)
                       (push s *solvers*) (push s *law-solvers*) (list s))))))

(defun maybe-rebuild-curriculum-vocab ()
  (let* ((cand (build-vocabulary *library*)) (vcells (vocabulary-cells cand))
         (c-vb (vocabulary-vbundle cand)) (old-vb (and *vocabulary* (vocabulary-vbundle *vocabulary*)))
         (same-ops (or (null old-vb) (subsetp (vb-library c-vb) (vb-library old-vb))))
         (cmp-vb (if same-ops
                     old-vb
                     (multiple-value-bind (rvb rs)
                         (build-vbundle (vb-words old-vb) '() (svref (vb-pools c-vb) 0)
                                        (svref (vb-pools c-vb) 1) (vb-library c-vb))
                       (incf vcells rs) rvb)))
         (old-h (kw-expected-h cmp-vb)) (new-h (kw-expected-h c-vb)))
    (cond ((or (null cmp-vb) (> new-h old-h) (and (not same-ops) (>= new-h (* 0.95d0 old-h))))
           (setf *vocabulary* cand))
          ((not same-ops) (setf (vocabulary-vbundle *vocabulary*) cmp-vb)))
    vcells))

(defun consolidate-curriculum-pass (record &key solved-entries (min-tasks 2) (au-min-tasks 2)
                                             (synthesize-guards t) guard-tasks
                                             validation-tasks (validation-budget 1000000)
                                             (rebuild-vocab t))
  "Autonomous X5 inter-pass consolidation cycle (docs/coarsening_physics_and_biology.md §4.6):
admit solved & reflected Stages 1-2 entries into *LIBRARY*, synthesize Stage 3 :PROBLEMS scope
guards (with optional counterfactual vetting), discover unary algebraic inverses via REORIENT, and
rebuild Stage 4 *VOCABULARY* / VBUNDLE whenever net expected hyperpath distance E[H] improves."
  (let ((ledger (make-ledger)) (admitted '()))
    (multiple-value-bind (ref-entries hofs policy rcells)
        (reflect-record record :min-tasks min-tasks :au-min-tasks au-min-tasks
                               :max-replay (if solved-entries 0 32)
                               :synthesize-guards synthesize-guards :guard-tasks guard-tasks
                               :validation-tasks nil
                               :clear nil)
      (declare (ignore hofs policy))
      (loop for se in solved-entries
            unless (gethash (entry-name se) (kernel-library-entries *kernel*))
              do (define-entry se) (push se admitted))
      (setf admitted (nconc (nreverse admitted) ref-entries))
      (when synthesize-guards
        (learn-scope-guards (if validation-tasks admitted (remove-if #'entry-guard admitted))
                            :record record :tasks guard-tasks :validation-tasks validation-tasks
                            :budget validation-budget :ledger ledger))
      (when validation-tasks
        (setf admitted (vet-entries-counterfactually admitted validation-tasks
                                                    :budget validation-budget :ledger ledger)))
      (let ((solvers (reorient-new-entries admitted ledger))
            (vcells (if (and rebuild-vocab *library*) (maybe-rebuild-curriculum-vocab) 0)))
        (values admitted solvers *vocabulary* (+ rcells vcells (ledger-total ledger)))))))
