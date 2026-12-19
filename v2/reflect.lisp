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

(defun tally (keys sums n)
  "Group N rows by the columns KEYS and add up each of the columns SUMS within a group. Returns
(VALUES TABLE-SPACE COLUMNS GROUPS)."
  (multiple-value-bind (groups count) (group-rows (mapcar #'cdr keys) n)
    (let ((reps (group-first-rows groups count))
          (counts (make-array count :initial-element 0)))
      (dotimes (r n) (incf (svref counts (svref groups r))))
      (values (make-space count :name :groups)
              (append (mapcar (lambda (kc) (cons (car kc) (reindex reps (cdr kc)))) keys)
                      (list (cons (var 'count :int) counts))
                      (mapcar (lambda (sc) (cons (car sc) (collect groups count (cdr sc) :init 0 :fold #'+))) sums))
              groups))))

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
      (let* ((par (svref parent p))
             (fill (and (= 1 (svref outcome p)) (not (none-p (svref ans p)))
                        (hole-fill-term (svref req p) (svref ans p)))))
        (cond ((and fill (none-p par))
               (setf (svref on p) t (svref root-subs p) (collect-subterms fill)))
              ((and fill (svref on par) (gethash fill (svref root-subs par)))
               (setf (svref on p) t (svref root-subs p) (svref root-subs par))))))))

(defun problem-roots-and-vars (np parent req ans on-p)
  "Compute (VALUES ROOT-OF ROOT-VARS TOTAL-SOLVED-ROOTS) across settled :PROBLEMS rows."
  (let ((root-of (make-array np :initial-element 0))
        (root-vars (make-array np :initial-element '()))
        (solved-roots 0))
    (dotimes (p np (values root-of root-vars solved-roots))
      (let ((par (svref parent p)))
        (if (not (none-p par))
            (setf (svref root-of p) (svref root-of par) (svref root-vars p) (svref root-vars par))
            (let ((fill (and (svref on-p p) (hole-fill-term (svref req p) (svref ans p)))))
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
    (when (> (length rvars) max-places) (return-from joint-anonymize-terms nil))
    (let* ((places (loop for rv in rvars for k from 0 collect (place-var k (term-type rv))))
           (subst (mapcar #'cons rvars places)))
      (values (if subst (mapcar (lambda (tm) (substitute-free tm subst)) terms) terms)
              (mapcar (lambda (pv) (list (term-head pv) (term-type pv))) places)))))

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
              (and (eq :app (term-kind sub)) (op-name (term-head sub)))
              sub (or (and dedup-p (anonymize-term sub rvars)) *none*))
        (car rows-box))
  (dolist (a (remove-if-not #'term-p (term-args sub)))
    (emit-subterm-node a nil seen pid rid sem-path rvars dedup-p rows-box)))

(defun unnest-one-problem-fill (p fill sem rid rv roots-only dedup-per-fill rows-box)
  (when fill
    (emit-subterm-node fill t (if dedup-per-fill (make-hash-table :test 'eq)) p rid sem rv dedup-per-fill rows-box)
    (when (and (not roots-only) (null sem) (eq :app (term-kind fill)) (eq 'tabulate (op-name (term-head fill))))
      (emit-subterm-node (first (term-args fill)) t (make-hash-table :test 'eq) p rid '((tabulate . ?n)) rv t rows-box)
      (let ((fn (second (term-args fill))))
        (if (and (eq :lam (term-kind fn)) (null (cdr (term-head fn))) (eq 'v0 (term-head (first (term-head fn)))))
            (emit-subterm-node (term-body fn) t (make-hash-table :test 'eq) p rid '((tabulate . ?e)) rv t rows-box))))))

(defun root-input-vars (record rid fallback-tm)
  (let ((rp (and record (gethash rid (record-roots record)))))
    (or (and rp (loop for (tm) in (problem-leaves rp) when (eq :var (term-kind tm)) collect tm))
        (and fallback-tm (term-variables fallback-tm)))))

(defun unnest-stepping-stones (record np roots-only dedup-per-fill rows-box)
  "Unnest persisted Hora near-misses and solved child coordinate slots on unsolved roots into
:SUBTERMS so reflection, anti-unification, and HOF extraction harvest partial stepping stones
under joint multi-task MDL (IRAE.md §12.1 #3, §12.2 #1; plan_v2c.md §8.7)."
  (dolist (rid (sort (loop for k being the hash-keys of (record-stepping record) collect k) #'<))
    (when (< rid np)
      (dolist (stone (gethash rid (record-stepping record)))
        (let* ((tm (getf stone :term))
               (rvars (and tm (root-input-vars record rid tm))))
          (when (and tm rvars)
            (unnest-one-problem-fill rid tm '() rid rvars roots-only dedup-per-fill rows-box)))))))

(defun unnest-answer-subterms (record &key roots-only (dedup-per-fill t) include-stepping (ledger (make-ledger)))
  "Unnest ON-ANSWER-PATH hole-fill (:TERM T) cells of RECORD (plus persisted Hora/coordinate
stepping stones when INCLUDE-STEPPING is true) into a flat :SUBTERMS store space.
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
        (loop for p below np
              when (svref on-p p) when (or (not roots-only) (none-p (svref parent p))) do
                (unnest-one-problem-fill p (hole-fill-term (svref req p) (svref ans p))
                                         (semantic-path-chain (aref paths-vec (svref path-col p)))
                                         (svref root-of p) (svref root-vars p)
                                         roots-only dedup-per-fill rows-box))
        (when include-stepping
          (unnest-stepping-stones record np roots-only dedup-per-fill rows-box))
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
                              (cons (var 'term (term-of '?a)) (map 'simple-vector #'sixth rows))
                              (cons (var 'anon (term-of '?a)) (map 'simple-vector #'seventh rows)))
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

(defun canonical-var-column (var &optional (nrows 24))
  "Deterministic NROWS probe column for variable VAR (4 universal boundary cells + MADE-UP-VALUE),
shared across all candidates so GROUP-ROWS canonicalization is order-independent (claim_c_audit.md §10.1)."
  (let* ((name (term-head var)) (type (term-type var))
         (seed (logand #x7fffffff (+ 20261209 (* 131 (sxhash (list (symbol-name name) type))))))
         (state (sb-ext:seed-random-state (max 1 seed)))
         (col (make-array nrows)))
    (dotimes (r nrows col)
      (setf (svref col r)
            (cond ((< r 4) (boundary-probe-cell name type r))
                  ((and (member name '(v0 v1)) (eq type :int)) (mod (+ (* r 5) 1) 9))
                  (t (made-up-value type state)))))))

(defun eval-probe-vector (term col-cache ledger &key (nrows 24) (require-non-constant t))
  "Evaluate anonymized (:TERM T) cell TERM on the NROWS probe space via fuel-bounded RUN-EXPERIMENT."
  (let* ((vcols (loop for v in (term-variables term) for key = (cons (term-head v) (term-type v))
                      collect (cons (term-head v)
                                    (or (gethash key col-cache)
                                        (setf (gethash key col-cache) (canonical-var-column v nrows))))))
         (col (run-experiment term (make-space nrows :name :probe) vcols
                              :fuel 2000 :ledger ledger :charge-tag :reflect :persist nil))
         (v0 (find-if-not #'status-p col)))
    (and (not (status-p v0))
         (or (not require-non-constant)
             (some (lambda (v) (and (not (status-p v)) (not (cell= v v0)))) col))
         col)))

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
    (or (< cs bs) (and (= cs bs) (term< cand-tm best-tm)))))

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
  "True when unary sequence->scalar TERM computes a positional index/count coordinate via WHERE
without GATHER, so it should not spawn unobserved (:AGGREGATE F) routes (§4.2 Stage 1, Exp 3B)."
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

(defun rank-canonical-entries (canon-items min-tasks cap prefix seen-sexps &optional stepping-rids)
  "Rank canonicalized arity-<=2 (:TERM T) items by two-part MDL gain and wrap as *LIBRARY* ENTRY structs,
granting a 2-node header credit when backed by verified ambient Hora/coordinate stepping stones."
  (let ((scored (loop for it in canon-items
                      for sup = (getf it :support) and pl = (getf it :places) and sexp = (getf it :sexp)
                      for sz = (float (term-size (getf it :term)) 1d0)
                      for hdr = (if (and stepping-rids
                                         (some (lambda (r) (gethash r stepping-rids)) (getf it :roots)))
                                    2d0 4d0)
                      for gain = (- (* sup (- sz (+ 1d0 (length pl)))) (+ sz hdr))
                      when (>= sup (max min-tasks (1+ (length pl)))) when (<= 1 (length pl) 2) when (> gain 0d0)
                      unless (gethash sexp seen-sexps)
                        collect (cons (- gain (* 1d-4 sz)) it)))
        (ctr 0))
    (loop for (nil . it) in (subseq (sort scored #'> :key #'car) 0 (min cap (length scored)))
          for tm = (getf it :term) and places = (getf it :places) and sexp = (getf it :sexp)
          do (setf (gethash sexp seen-sexps) t)
          collect (multiple-value-bind (nm next-c) (fresh-reflected-name prefix ctr)
                    (setf ctr next-c)
                    (make-entry :name nm :params places :returns (getf it :type) :program sexp
                                :origin (if (positional-landmark-term-p tm places) :landmark :found)
                                :work (remove-if #'minusp (getf it :roots))
                                :evidence (float (getf it :support) 1d0)
                                :note :reflected)))))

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

(defun commutative-au-op-p (op)
  (and (member (op-name op) '(+ * = both either) :test #'eq) (= 2 (op-arity op))))

(defun au-template-score (tm)
  (if tm (- (float (term-size tm) 1d0) (* 1.5d0 (length (term-variables tm)))) -1d9))

(defun au-walk (a b bound pairs-box ctr-box)
  (cond ((eq a b) a)
        ((and (eq :app (term-kind a)) (eq :app (term-kind b))
              (eq (op-def (term-head a)) (op-def (term-head b)))
              (equal (term-type a) (term-type b))
              (not (sentinel-only-au-p (term-head a) (term-args a) (term-args b))))
         (let* ((op (term-head a)) (xa (term-args a)) (ya (term-args b))
                (p1 (list (copy-list (car pairs-box)))) (c1 (list (car ctr-box)))
                (d1 (catch 'au-fail
                      (app-op op (mapcar (lambda (x y) (au-walk x y bound p1 c1)) xa ya)))))
           (if (not (commutative-au-op-p op))
               (if d1
                   (progn (setf (car pairs-box) (car p1) (car ctr-box) (car c1)) d1)
                   (throw 'au-fail nil))
               (let* ((p2 (list (copy-list (car pairs-box)))) (c2 (list (car ctr-box)))
                      (d2 (catch 'au-fail
                            (app-op op (list (au-walk (first xa) (second ya) bound p2 c2)
                                             (au-walk (second xa) (first ya) bound p2 c2))))))
                 (cond ((and d1 (or (null d2) (>= (au-template-score d1) (au-template-score d2))))
                        (setf (car pairs-box) (car p1) (car ctr-box) (car c1)) d1)
                       (d2 (setf (car pairs-box) (car p2) (car ctr-box) (car c2)) d2)
                       (t (throw 'au-fail nil)))))))
        ((and (eq :lam (term-kind a)) (eq :lam (term-kind b)) (equal (term-head a) (term-head b)))
         (lam (term-head a)
              (au-walk (term-body a) (term-body b) (append (term-head a) bound) pairs-box ctr-box)))
        (t (au-disagreement-var a b bound pairs-box ctr-box))))

(defun curriable-au-subterm-p (tm)
  (or (eq :const (term-kind tm))
      (and (binder-free-p tm) (<= (term-size tm) 3d0)
           (eq :app (term-kind tm)) (member (op-name (term-head tm)) '(at length) :test #'eq))))

(defun anti-unify-terms (t1 t2)
  "Law-modulo & commutative-aligned anti-unification over hash-consed (:TERM T) cells T1 and T2
(docs/coarsening_physics_and_biology.md §4.3 Stage 2; IRAE.md §10.3 #3, §12.2 #1): merges identical
(SUB1 . SUB2) disagreements into shared variables, aligns commutative binary arguments, rejects inner
binder capture, curries 3-hole patterns via constants or ground coordinate reads, and caps arity <= 2."
  (unless (and (equal (term-type t1) (term-type t2))
               (eq :app (term-kind t1)) (eq :app (term-kind t2))
               (eq (op-def (term-head t1)) (op-def (term-head t2))))
    (return-from anti-unify-terms nil))
  (let* ((pairs-box (list '())) (ctr-box (list 0))
         (raw (catch 'au-fail (au-walk t1 t2 '() pairs-box ctr-box)))
         (nvars (if raw (length (term-variables raw)) 0))
         (cands (cond ((<= 1 nvars 2) (list raw))
                      ((= nvars 3)
                       (loop for ((a . b) . v) in (car pairs-box)
                             append (mapcar (lambda (s) (substitute-term raw (list (cons v s))))
                                            (remove-if-not #'curriable-au-subterm-p (list a b))))))))
    (loop for cand in cands for pat = (anonymize-term cand (term-variables cand))
          for specs = (and pat (place-specs-of-anon pat))
          when (and specs (<= (length specs) 2)
                    (>= (term-size pat) (+ 4d0 (length specs))) (compound-place-reading-p pat))
            collect (cons pat specs))))

(defun pattern-matches-term-p (pat tm)
  "True when PAT (over $0, $1) matches TM consistently with zero inner binder capture."
  (let ((b (match-pattern pat tm nil))
        (fvs (term-variables tm)))
    (and (not (eq b :fail))
         (loop for (v . sub) in b always (or (not (place-var-p v)) (subsetp (term-variables sub) fvs :test #'eq))))))

(defun record-au-bucket-pairs (items pats)
  (let* ((dedup (remove-duplicates (reverse items) :key #'first :test #'eq :from-end t))
         (uniq (subseq dedup 0 (min 20 (length dedup)))))
    (loop for (a . rest) on uniq do
      (dolist (b rest)
        (unless (eql (third a) (third b))
          (dolist (pp (anti-unify-terms (first a) (first b)))
            (setf (gethash (car pp) pats) (cdr pp))))))))

(defun non-int-carrier-p (tp)
  (cond ((eq tp :int) nil)
        ((atom tp) t)
        ((eq :gf (first tp)) t)
        (t (some #'non-int-carrier-p (rest tp)))))

(defun normalize-au-carrier-term (tm)
  "Project polymorphic carrier types of TM (e.g. (:SEQ :BOOL), (:GF P)) onto canonical :INT via HM
inference so cross-type solutions bucket together and anti-unify into one polymorphic entry (IRAE.md §10.3 #3)."
  (let* ((fvs (and (eq :app (term-kind tm)) (term-variables tm)))
         (orig (mapcar #'term-type fvs)))
    (if (or (null fvs) (not (some #'non-int-carrier-p (cons (term-type tm) orig))))
        tm
        (multiple-value-bind (ptypes pret) (infer-principal-from-term tm fvs orig (term-type tm))
          (let ((tvs (type-variables (cons pret ptypes))))
            (if (null tvs)
                tm
                (handler-case
                    (let* ((*rigid-type-vars* tvs)
                           (schem (parse-term (term->sexp tm)
                                              (mapcar (lambda (v tp) (cons (term-head v) tp)) fvs ptypes)
                                              pret)))
                      (instantiate-term-types schem (mapcar (lambda (tv) (cons tv (default-vocab-type tv))) tvs)))
                  (error () tm))))))))

(defun normalize-pool-item (it)
  "Project polymorphic carriers and canonicalize ASTs via REFLECT-SIMP-NORMALIZE before AU & 1-WL DAG reflection."
  (let* ((raw (first it))
         (c0 (if (eq :app (term-kind raw))
                 (reflect-simp-normalize (normalize-au-carrier-term raw))
                 raw))
         (fvs (term-variables c0))
         (tm (cond ((eq c0 raw) raw)
                   ((and (<= 1 (length fvs) 2) (eq :app (term-kind c0)))
                    (or (anonymize-term c0 fvs) raw))
                   (t raw))))
    (if (eq tm raw) it (list tm (place-specs-of-anon tm) (third it)))))

;;; --- Stage 2: 1-WL + Injective FIND-SPACE-MAP Sub-DAG Anti-Unification & Multi-Stage Butterfly Extraction
;;;     (docs/information_routing_and_experimentation.md §11.2 #1-2, §12.2 #1, §12.4 #1 & #4) ---

(defun ast-node-dag-label (u)
  "Encode AST vertex U's kind, head, and type as an integer-/cell-tuple for WL-REFINE / GROUP-ROWS."
  (let ((th (logand (sxhash (term-type u)) #xFFFFFFF)))
    (ecase (term-kind u)
      ((:var :hole) (list 0 th))
      (:const (list 1 (term-head u) th))
      (:lam (list 2 (length (term-head u)) th))
      (:app (list 3 (logand (sxhash (op-name (term-head u))) #xFFFFFFF) th)))))

(defun ast->dag-space (tm)
  "Convert hash-consed AST TM into a deduplicated dataflow DAG SPACE with vertex labels, 3 positional
argument relations, node vector, and in-degree counts so shared sub-DAGs appear as fanout >= 2 vertices."
  (let ((ids (make-hash-table :test 'eq))
        (nodes (make-array 16 :adjustable t :fill-pointer 0))
        (indeg (make-array 16 :adjustable t :fill-pointer 0))
        (edges (vector '() '() '())))
    (labels ((visit (u)
               (or (gethash u ids)
                   (let ((children (case (term-kind u)
                                     (:app (mapcar #'visit (term-args u)))
                                     (:lam (list (visit (term-body u))))))
                         (uid (length nodes)))
                     (setf (gethash u ids) uid)
                     (vector-push-extend u nodes)
                     (vector-push-extend 0 indeg)
                     (loop for cid in children for slot from 0 below 3 do
                       (incf (aref indeg cid))
                       (push (cons uid cid) (svref edges slot)))
                     uid))))
      (visit tm))
    (let* ((m (length nodes))
           (nvec (coerce nodes 'simple-vector))
           (dvec (coerce indeg 'simple-vector))
           (lcol (map 'simple-vector #'ast-node-dag-label nvec))
           (rels (loop for slot below 3
                       for pairs = (nreverse (svref edges slot))
                       collect (cons (map 'simple-vector #'car pairs)
                                     (map 'simple-vector #'cdr pairs)))))
      (values (make-space m :name :ast-dag) (list lcol) rels nvec dvec))))

(defun proper-subterm-of-any-p (u others)
  (labels ((inside (w)
             (and (not (eq u w))
                  (or (and (eq :app (term-kind w)) (some #'contains (term-args w)))
                      (and (eq :lam (term-kind w)) (contains (term-body w))))))
           (contains (w) (or (eq u w) (inside w))))
    (some #'inside others)))

(defun mux-spine-slot-count (tm idx expected-j)
  "When TM is an unrolled slot multiplexer (IF (= IDX 0) S0 (IF (= IDX 1) S1 ... S_{K-1})), return K."
  (if (and (eq :app (term-kind tm)) (eq 'if (op-name (term-head tm))))
      (let* ((args (term-args tm)) (cond-tm (first args)) (cargs (and (eq :app (term-kind cond-tm)) (term-args cond-tm))))
        (if (and cargs (eq '= (op-name (term-head cond-tm)))
                 (or (and (eq (first cargs) idx) (equal (second cargs) (const expected-j :int)))
                     (and (eq (second cargs) idx) (equal (first cargs) (const expected-j :int)))))
            (mux-spine-slot-count (third args) idx (1+ expected-j))
            (and (> expected-j 0) (1+ expected-j))))
      (and (> expected-j 0) (1+ expected-j))))

(defun dag-shared-stage-nodes (nodes indeg etp p0)
  (let ((shared (loop for u across nodes for d across indeg
                      when (and (>= d 2) (eq :app (term-kind u))
                                (not (eq 'at (op-name (term-head u))))
                                (equal etp (term-type u)) (>= (term-size u) 5d0)
                                (binder-free-p u) (equal (term-variables u) (list p0)))
                        collect u)))
    (sort (remove-if (lambda (u) (proper-subterm-of-any-p u shared)) shared)
          (lambda (a b)
            (let ((oa (op-name (term-head a))) (ob (op-name (term-head b))))
              (if (eq oa ob) (term< a b) (canonical-cell< oa ob)))))))

(defun parse-tabulate-mux-spine (anon places)
  (let* ((args (and (= 1 (length places)) (seq-type-p (term-type anon))
                    (eq :app (term-kind anon)) (eq 'tabulate (op-name (term-head anon)))
                    (term-args anon)))
         (ktm (first args)) (ltm (second args))
         (idx (and ltm (eq :lam (term-kind ltm)) (first (term-head ltm))))
         (mux (and idx (term-body ltm)))
         (k (or (and ktm (eq :const (term-kind ktm)) (integerp (term-head ktm)) (term-head ktm))
                (and mux (mux-spine-slot-count mux idx 0)))))
    (when (and k (<= 2 k 8) mux) (values ktm idx mux k))))

(defun extract-one-stage-butterfly (anon places rid ledger)
  (multiple-value-bind (ktm idx mux k) (parse-tabulate-mux-spine anon places)
    (when k
      (multiple-value-bind (sp init rels nodes indeg) (ast->dag-space mux)
        (wl-refine sp init rels :ledger ledger)
        (let ((maximal (dag-shared-stage-nodes nodes indeg (second (term-type anon))
                                               (place-var 0 (second (first places))))))
          (when (= (length maximal) k)
            (multiple-value-bind (dsp dinit drels) (ast->dag-space (first maximal))
              (when (eq :injective
                        (getf (find-space-map dsp sp dinit init drels rels
                                              :mode :injective :max-backtracks 64 :ledger ledger)
                              :status))
                (let ((stage-tm (app 'tabulate ktm (lam (list idx) (build-slot-mux idx 0 maximal)))))
                  (unless (eq stage-tm anon)
                    (list (list stage-tm places rid)
                          (list stage-tm places (- -1000 rid)))))))))))))

(defun extract-dag-stage-butterflies (norm-roots ledger)
  "Extract multi-use intermediate stage transforms (e.g. Pease's WHT butterfly from cold WHT4) across
fixed-slot root DAGs via WL-REFINE fanout >= 2 analysis and FIND-SPACE-MAP :MODE :INJECTIVE."
  (mapcan (lambda (it)
            (copy-list (extract-one-stage-butterfly (first it) (second it) (third it) ledger)))
          norm-roots))

(defun dag-non-open-label-set (lcol)
  (remove-duplicates (loop for lb across lcol unless (eql 0 (first lb)) collect lb) :test #'equal))

(defun wl-dag-embeds-in-p (dom cod matched ledger)
  (and (< (getf dom :n) (getf cod :n) 22)
       (set-difference (getf cod :rids) matched)
       (subsetp (getf dom :labs) (getf cod :labs) :test #'equal)
       (eq :injective
           (getf (find-space-map (getf dom :sp) (getf cod :sp)
                                 (getf dom :init) (getf cod :init)
                                 (getf dom :rels) (getf cod :rels)
                                 :mode :injective :max-backtracks 32 :ledger ledger)
                 :status))))

(defun embed-wl-dag-motifs (cands min-tasks ledger out)
  (dolist (dom cands out)
    (when (and (<= 5 (getf dom :n) 12) (< (length (getf dom :rids)) min-tasks))
      (let ((matched (copy-list (getf dom :rids))))
        (dolist (cod cands)
          (when (wl-dag-embeds-in-p dom cod matched ledger)
            (setf matched (union matched (getf cod :rids)))))
        (when (>= (length matched) min-tasks)
          (dolist (rid matched) (push (list (getf dom :tm) (getf dom :places) rid) out)))))))

(defun extract-wl-dag-items (norm-pool min-tasks ledger)
  "Discover shared multi-task AST dataflow sub-DAGs via 1-WL canonical signatures and injective
subgraph monomorphism (WL-REFINE + FIND-SPACE-MAP :MODE :INJECTIVE; IRAE.md §12.2 #1)."
  (let ((cands '()) (seen (make-hash-table :test 'eq))
        (by-sig (make-hash-table :test 'equal)) (out '()))
    (dolist (it norm-pool)
      (let ((tm (first it)) (pl (second it)) (rid (third it)))
        (when (and (eq :app (term-kind tm)) (binder-free-p tm) (<= 1 (length pl) 2)
                   (<= 6d0 (term-size tm) 22d0) (compound-place-reading-p tm))
          (let ((hit (gethash tm seen)))
            (cond (hit (pushnew rid (getf hit :rids) :test #'eql))
                  ((< (length cands) 48)
                   (multiple-value-bind (sp init rels) (ast->dag-space tm)
                     (let* ((sig (nth-value 2 (wl-refine sp init rels :ledger ledger)))
                            (rec (list :tm tm :places pl :rids (list rid) :sp sp :init init
                                       :rels rels :n (space-n sp) :labs (dag-non-open-label-set (first init)))))
                       (setf (gethash tm seen) rec)
                       (push rec cands)
                       (push rec (gethash (cons (term-type tm) sig) by-sig))))))))))
    (maphash (lambda (k recs)
               (declare (ignore k))
               (let ((rids (remove-duplicates (mapcan (lambda (r) (copy-list (getf r :rids))) recs))))
                 (when (and (cdr recs) (>= (length rids) min-tasks))
                   (let ((rep (first (sort (copy-list recs) #'term< :key (lambda (r) (getf r :tm))))))
                     (dolist (rid rids) (push (list (getf rep :tm) (getf rep :places) rid) out))))))
             by-sig)
    (embed-wl-dag-motifs (nreverse cands) min-tasks ledger out)))

(defun extract-au-items (pool min-au-tasks)
  "Anti-unify same-(type, head) AST pairs across distinct tasks in POOL = ((ANON PLACES RID) ...),
projecting polymorphic non-:INT carriers so cross-domain solutions anti-unify cleanly (IRAE.md §10.3 #3)."
  (let ((buckets (make-hash-table :test 'equal)) (pats (make-hash-table :test 'eq))
        (norm-pool (mapcar #'normalize-pool-item pool)) (out '()))
    (dolist (nit norm-pool)
      (let ((tm (first nit)))
        (if (eq :app (term-kind tm))
            (push nit (gethash (cons (term-type tm) (op-name (term-head tm))) buckets)))))
    (maphash (lambda (k items) (declare (ignore k)) (record-au-bucket-pairs items pats)) buckets)
    (maphash (lambda (pat places)
               (let ((rids (remove-duplicates
                            (mapcar #'third
                                    (remove-if-not (lambda (it)
                                                     (and (equal (term-type pat) (term-type (first it)))
                                                          (pattern-matches-term-p pat (first it))))
                                                   norm-pool)))))
                 (when (>= (length rids) min-au-tasks)
                   (dolist (rid rids) (push (list pat places rid) out)))))
             pats)
    out))

(defun hof-coord-access-p (tm body)
  (and (not (eq tm body)) (eq :app (term-kind tm))
       (not (fn-type-p (term-type tm))) (<= (term-size tm) 10d0)
       (some #'place-var-p (term-variables tm))
       (let ((nm (op-name (term-head tm))) (args (term-args tm)))
         (or (member nm '(at length) :test #'eq)
             (and (eq nm 'try) (eq :const (term-kind (second args)))
                  (eq :app (term-kind (first args))) (eq 'at (op-name (term-head (first args)))))
             (and (= 1 (length args)) (gethash nm (kernel-library-entries *kernel*)))))))

(defun split-hof-spine (tm)
  "Locate a unique inner (:LAM BVARS BODY) along TM's outer container/combinator spine
(TABULATE, WHERE, GATHER+WHERE, SCAN, or composed *LIBRARY* calls; §4.3 Stage 2)."
  (unless (and (eq :app (term-kind tm))
               (not (member (op-name (term-head tm)) '(if try fold) :test #'eq)))
    (return-from split-hof-spine nil))
  (let ((largs (remove-if #'binder-free-p (term-args tm))))
    (unless (= 1 (length largs)) (return-from split-hof-spine nil))
    (let* ((larg (first largs)) (pos (position larg (term-args tm) :test #'eq)))
      (multiple-value-bind (bvars body tag sub-b)
          (if (eq :lam (term-kind larg))
              (values (term-head larg) (term-body larg) '() (lambda (nb) (lam (term-head larg) nb)))
              (split-hof-spine larg))
        (when bvars
          (values bvars body (cons (op-name (term-head tm)) tag)
                  (lambda (nbody)
                    (let ((nargs (copy-list (term-args tm))))
                      (setf (nth pos nargs) (funcall sub-b nbody))
                      (app-op-retyped (term-head tm) nargs)))))))))

(defun collect-unary-hof-basis (sub body basis-box)
  (cond ((hof-coord-access-p sub body) (pushnew sub (car basis-box) :test #'eq))
        ((eq :var (term-kind sub))
         (if (typep (type-kind (term-type sub)) '(member :int :bool :gf :tuple))
             (pushnew sub (car basis-box) :test #'eq)
             (throw 'bad-hof-basis nil)))
        ((member (term-kind sub) '(:lam :hole)) (throw 'bad-hof-basis nil))
        ((eq :app (term-kind sub))
         (dolist (a (term-args sub)) (collect-unary-hof-basis a body basis-box)))))

(defun extract-hof-basis (bvars body)
  "Extract 1..3 coordinate arguments for (CALL F ...) inside BODY."
  (unless (and bvars (binder-free-p body) (not (fn-type-p (term-type body))))
    (return-from extract-hof-basis nil))
  (cond ((= 2 (length bvars))
         (let ((all (remove-duplicates (append bvars (term-variables body)) :test #'eq :from-end t)))
           (if (and (<= (length all) 3) (not (member body bvars :test #'eq))
                    (every (lambda (v) (or (member v bvars :test #'eq)
                                           (not (fn-type-p (term-type v)))))
                           all))
               (values all nil))))
        ((= 1 (length bvars))
         (let* ((box (list '()))
                (ok (catch 'bad-hof-basis (collect-unary-hof-basis body body box) t))
                (basis (nreverse (car box))))
           (if (and ok (<= 1 (length basis) 3) (not (member body basis :test #'eq)))
               (values basis t))))))

(defun register-hof-candidate (row g-map seen-sexps min-tasks groups)
  (destructuring-bind (rid body basis sortable-p tag build orig) row
    (let* ((cbasis (if sortable-p
                       (sort (remove-duplicates (mapcar (lambda (g) (gethash g g-map g)) basis) :test #'eq) #'term<)
                       basis))
           (ftype (fn-type (mapcar #'term-type cbasis) (term-type body)))
           (fvar (var 'f ftype))
           (built (ignore-errors (funcall build (apply #'app 'call fvar cbasis))))
           (dvars (if built (remove fvar (term-variables built) :test #'eq))))
      (unless (and built (<= 1 (length dvars) 2)) (return-from register-hof-candidate nil))
      (multiple-value-bind (anons places) (joint-anonymize-terms (list built) dvars)
        (let* ((htm (first anons)) (sexp (and htm (term->sexp htm)))
               (deep-c (count 2d0 cbasis :key #'term-size :test #'<)))
          (when (or (null htm) (gethash sexp seen-sexps)
                    (and (equal tag '(tabulate)) (<= (term-size (first (term-args htm))) 2.1d0) (< deep-c 2))
                    (and (equal tag '(gather where)) (null (cdr places)) (zerop deep-c)))
            (return-from register-hof-candidate nil))
          (let ((cur (gethash sexp groups))
                (savings (+ (max 1d0 (- (term-size orig) (term-size body)))
                            (reduce #'+ cbasis :key (lambda (g) (max 0d0 (- (term-size g) 1d0)))))))
            (if cur
                (pushnew rid (getf cur :roots) :test #'eql)
                (setf (gethash sexp groups)
                      (list :term htm :sexp sexp :type (term-type htm)
                            :params (cons (list 'f ftype) places)
                            :min-sup min-tasks :roots (list rid) :savings savings)))))))))

(defun extract-hof-entries (roots min-tasks cap ledger probe-cache seen-sexps)
  "Discover 1-hole higher-order (:FN ...) container/combinator abstractions across solved ROOT items,
canonicalizing coordinate accesses via PROBE-CANONICALIZE and installing them as ordinary *LIBRARY*
ENTRY structs (retiring REFLECT-SKELETONS; docs/coarsening_physics_and_biology.md §4.3 Stage 2)."
  (let ((raw '()) (coord-items '()))
    (loop for (anon places rid) in roots do
      (multiple-value-bind (bvars body tag build) (split-hof-spine anon)
        (multiple-value-bind (basis sortable-p) (extract-hof-basis bvars body)
          (when basis
            (dolist (g (and sortable-p basis)) (push (list g places rid) coord-items))
            (push (list rid body basis sortable-p tag build anon) raw)))))
    (unless raw (return-from extract-hof-entries '()))
    (let ((g-map (make-hash-table :test 'eq))
          (groups (make-hash-table :test 'equal))
          (ctr 0))
      (dolist (c (probe-canonicalize coord-items ledger probe-cache :require-non-constant t))
        (dolist (m (getf c :members)) (setf (gethash m g-map) (getf c :term))))
      (dolist (row (nreverse raw)) (register-hof-candidate row g-map seen-sexps min-tasks groups))
      (let ((cands (loop for info being the hash-values of groups
                         for sup = (length (getf info :roots))
                         when (>= sup (getf info :min-sup))
                           collect (cons (* sup (getf info :savings)) info))))
        (loop for (nil . info) in (subseq (sort cands #'> :key #'car) 0 (min cap (length cands)))
              do (setf (gethash (getf info :sexp) seen-sexps) t)
              collect (multiple-value-bind (nm next-c) (fresh-reflected-name "HOF_" ctr)
                        (setf ctr next-c)
                        (make-entry :name nm :params (getf info :params) :returns (getf info :type)
                                    :program (getf info :sexp) :origin :hof :work (getf info :roots)
                                    :evidence (float (length (getf info :roots)) 1d0) :note :reflected)))))))

(defun record-subterm-pool-item (anon places rid root-p ok-path boxes)
  (let ((sz (term-size anon)) (item (list anon places rid)))
    (if (and root-p (>= sz 3d0)) (push item (third boxes)))
    (when (and ok-path (<= (+ 4d0 (length places)) sz 26d0))
      (push item (second boxes))
      (if (and (compound-place-reading-p anon)
               (or root-p (and (scalar-reading-type-p (term-type anon)) (not (top-conditional-p anon)))))
          (push item (first boxes))))))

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

(defun reflect-library-entries (record &key (min-tasks 2) (au-min-tasks 3) (max-entries 16)
                                         (max-hof 12) (ledger (make-ledger))
                                         (probe-cache (make-hash-table :test 'equal)))
  "Extract canonicalized multi-task subterms/landmarks, arity-<=2 anti-unified operators, and 1-hole
higher-order (:FN ...) abstractions directly as *LIBRARY* ENTRY structs across accepted answers and
persisted Hora/coordinate stepping stones (docs/coarsening_physics_and_biology.md §4.2-§4.3;
docs/information_routing_and_experimentation.md §12.2 #1)."
  (multiple-value-bind (sub-space sub-cols paths)
      (unnest-answer-subterms record :include-stepping t :ledger ledger)
    (multiple-value-bind (shared au-pool roots) (collect-subterm-pools sub-space sub-cols paths)
      (let ((seen-sexps (make-hash-table :test 'equal)))
        (dolist (nm *library*)
          (let ((e (gethash nm (kernel-library-entries *kernel*))))
            (if (and e (entry-program e)) (setf (gethash (entry-program e) seen-sexps) t)))
          (loop for def in (gethash nm (kernel-opdefs *kernel*))
                for ar = (length (opdef-args def))
                when (in-scope-p def) when (<= 1 ar 2)
                  do (setf (gethash (cons nm (loop for i below ar collect (place-name i))) seen-sexps) t)))
        (let* ((norm-shared (mapcar #'normalize-pool-item shared))
               (norm-roots (mapcar #'normalize-pool-item roots))
               (eff-au-min (max min-tasks au-min-tasks))
               (all-shared (append norm-shared
                                   (extract-au-items au-pool eff-au-min)
                                   (extract-dag-stage-butterflies norm-roots ledger)
                                   (extract-wl-dag-items (append norm-shared norm-roots) eff-au-min ledger)))
               (multi (rank-canonical-entries (probe-canonicalize all-shared ledger probe-cache)
                                              min-tasks max-entries "REF_" seen-sexps
                                              (and (plusp (hash-table-count (record-stepping record)))
                                                   (record-stepping record))))
               (hofs (if (plusp max-hof)
                         (extract-hof-entries norm-roots min-tasks max-hof ledger probe-cache seen-sexps))))
          (values (remove-if #'simp-redundant-entry-p (append multi hofs)) ledger))))))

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
  (loop for path being the hash-keys of path-wins using (hash-value total-w)
        when (>= total-w 2) do
          (let ((cap-m (if (null path) (min 12 max-mult) max-mult)))
            (loop for rk in (remove-duplicates (append '(:fold :aggregate :select) (gethash path seen-keys))
                                               :test #'equal)
                  when (targetless-route-key-p rk) do
                    (let* ((key (cons path rk)) (w (gethash key wins 0)) (sp (gethash key rspent 0)))
                      (setf (gethash key policy)
                            (if (plusp w)
                                (max 1 (min cap-m (round (* *targetless-route-prior* total-w) (* 4 w))))
                                (min cap-m (* *targetless-route-prior* (1+ (floor sp (max 1 prior-cells))))))))))))

(defun reflect-policy (record &key (prior-cells 50000) (max-mult 24) (ledger (make-ledger)))
  "Compute empirical target-less route multipliers and (:OPS . PATH) pass-1 operator scope vectors
from RECORD's :PROBLEMS, :STEPS, and :SUBTERMS store spaces (retiring SIMON-KADANE-EFFICIENCY; §4.2)."
  (multiple-value-bind (problems pcols steps scols) (derivation record)
    (let* ((np (space-n problems)) (ns (space-n steps))
           (parent-col (column-named 'parent pcols)) (construct-col (column-named 'construct pcols))
           (path-col (column-named 'path pcols)) (pspent-col (column-named 'spent pcols))
           (win-col (column-named 'winner pcols))
           (sprob (column-named 'problem scols)) (sroute (column-named 'route scols)) (sspent (column-named 'spent scols))
           (paths-vec (record-paths record)) (on-p (on-answer-path problems pcols))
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
  (setf (kernel-conflict-motifs kernel) '())
  nil)

;;; --- Stage 4: Behavioral RUN-EXPERIMENT + corpus-negative scope guards on :PROBLEMS (§5.3) ---

(defun stratum-like-samples (tp stratum)
  (cond ((equal tp (seq-of :int))
         (case stratum
           (:pos '(#(1 3) #(2 5 4) #(7)))
           (:neg '(#(-3 -1) #(-5 -2 -4) #(-7)))
           (:const '(#(-2 -2 -2 -2) #(-5 -5 -5) #(0 0 0)))))
        ((eq tp :int)
         (if (eq stratum :pos) '(1 9) '(-9 -1)))))

(defun make-contrast-root (vars ret seed &optional stratum)
  (let ((like (and stratum
                   (mapcar (lambda (v) (cons (term-head v) (stratum-like-samples (term-type v) stratum)))
                           vars))))
    (multiple-value-bind (sp leaves) (design-experiment-space vars 6 :mode :domain :seed seed :like like)
      (let ((st (sb-ext:seed-random-state (1+ seed))))
        (%make-problem :space sp :type ret
                       :leaves (mapcar (lambda (v lf) (cons v (cdr lf))) vars leaves)
                       :target (if (equal ret (term-type (first vars)))
                                   (cdar leaves)
                                   (coerce (loop repeat 6 collect (made-up-value ret st)) 'simple-vector)))))))

(defun make-domain-blind-contrast-roots (entry)
  "Construct domain-blind interventional contrast root problems via DESIGN-EXPERIMENT-SPACE
across mixed, signed, and constant-fiber boundary strata (§5.3 #1-2)."
  (let* ((stypes (cdr (entry-seed-types entry)))
         (pvars (or (loop for (nm tp) in (remove-if #'fn-type-p (entry-params entry) :key #'second) for k from 0
                          for gtp = (if (ground-type-p tp) tp (or (nth k stypes) (default-vocab-type tp)))
                          collect (var nm (if (fn-type-p gtp) :int gtp)))
                    (list (var 'x0 :int))))
         (sret (or (car (entry-seed-types entry)) (default-vocab-type (entry-returns entry))))
         (aret (if (seq-type-p sret) :int (seq-of :int))))
    (append (mapcan (lambda (spec)
                      (list (make-contrast-root pvars sret (car spec) (cdr spec))
                            (make-contrast-root pvars aret (+ (car spec) 10) (cdr spec))))
                    '((20261217 . nil) (20261218 . :pos) (20261219 . :neg) (20261220 . :const)))
            (list (make-contrast-root (list (var 'n :int)) :int 20261230)
                  (make-contrast-root (list (var 'xs (seq-of :int))) (seq-of :int) 20261231 :pos)))))

(defun positive-output-projection-root (rp)
  "Project positive root RP's real input space onto the complementary return shape (:INT <-> (:SEQ ?A))
so first-order landmark guards do not overfit to the Stage-1 task's root return type (§5.3)."
  (let ((s0 (first (sequence-leaves rp))))
    (when s0
      (let* ((seq-ret-p (seq-type-p (problem-type rp)))
             (alt-type (if seq-ret-p :int (term-type (car s0))))
             (alt-tgt (if seq-ret-p (map 'simple-vector #'length (cdr s0)) (cdr s0))))
        (%make-problem :space (problem-space rp) :leaves (problem-leaves rp)
                       :type alt-type :target alt-tgt)))))

(defun entry-guard-bucket-positive-p (entry w cnt)
  "Two-part Kraft/Minton tariff odds for admitting ENTRY on a feature bucket with W wins out of CNT
observations: weighs per-win AST compression gain against arity-dependent false-positive branching tax (§5.3 #2)."
  (unless (plusp w) (return-from entry-guard-bucket-positive-p nil))
  (let* ((arity (length (remove-if #'fn-type-p (entry-params entry) :key #'second)))
         (ast (entry-specialized-ast entry))
         (sz (if ast (float (term-size ast) 1d0) 5d0))
         (ev (float (max 1d0 (or (entry-evidence entry) 1d0)) 1d0))
         (gain (+ 4d0 (* 2d0 (max 1d0 (- sz (1+ arity)))) (log (1+ ev) 2d0)))
         (tax (cond ((eq :hof (entry-origin entry)) 0.35d0) ((<= arity 1) 0.5d0) (t 1.25d0))))
    (and (>= (* w gain) (* (- cnt w) tax)) t)))

(defun quotient-guard-observations (entry obs ledger)
  "Quotient OBS = ((12-BOOL-LIST . WIN-0-OR-1) ...) by TALLY under two-part Kraft/Minton odds (§5.3 #2)."
  (let ((n (length obs)))
    (when (< n 8) (return-from quotient-guard-observations nil))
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
                                (entry-guard-bucket-positive-p entry w cnt))
                append (make-list cnt :initial-element row)))))))

(defun synthesize-guard-for-entry (entry obs meta-budget ledger &optional allow-sleep-p)
  "Call SOLVE-TASK self-referentially with meta-grammar (= BOTH EITHER NOT_B) and (:BOOL NIL T) on
the multiplicity-quotiented :PROBLEMS rows for ENTRY, compiling the resulting guard tree (§5.3 #3,
§12.2 #1 & #4)."
  (let ((mrows (quotient-guard-observations entry obs ledger)))
    (when (< (length mrows) 8)
      (return-from synthesize-guard-for-entry nil))
    (when (and allow-sleep-p (notany #'cdr mrows))
      (setf (entry-guard entry) 'false
            (entry-guard-fn entry) (compile-entry-guard-sexp 'false))
      (return-from synthesize-guard-for-entry 'false))
    (unless (cdr (remove-duplicates (mapcar #'cdr mrows)))
      (return-from synthesize-guard-for-entry nil))
    (let* ((varying (loop for nm in *guard-feature-names* for k from 0
                          when (cdr (remove-duplicates (mapcar (lambda (r) (nth k (car r))) mrows)))
                            collect (cons k nm)))
           (mtask (and varying
                       (make-task :name (entry-name entry)
                                  :params (mapcar (lambda (kn) (var (cdr kn) :bool)) varying)
                                  :returns :bool
                                  :rows (loop for (ins . out) in mrows
                                              collect (cons (loop for (k) in varying collect (nth k ins)) out)))))
           (mout (and mtask
                      (let ((*grammar* '(= both either not_b)) (*constants* '((:bool nil t)))
                            (*library* '()) (*vocabulary* nil) (*use-problem-memo* nil)
                            (*use-hof-routes* nil) (*use-scope-guards* nil) (*record* nil))
                        (solve-task mtask :budget meta-budget)))))
      (when mout
        (charge ledger :reflect (outcome-work mout))
        (when (outcome-program mout)
          (let ((gsexp (term->sexp (outcome-program mout))))
            (setf (entry-guard entry) gsexp
                  (entry-guard-fn entry) (compile-entry-guard-sexp gsexp))
            gsexp))))))

(defun guard-feat (feats sym)
  (nth (position sym *guard-feature-names* :test #'eq) feats))

(defun probe-behaviorally-active-p (entry rp feats)
  (and (guard-feat feats 'exp_defined) (guard-feat feats 'exp_nonconst) (guard-feat feats 'exp_novel)
       (or (not (eq :hof (entry-origin entry)))
           (not (eq :fail (match-type (entry-returns entry) (problem-type rp) nil))))))

(defun entry-matches-stepping-stone-p (entry tm rvars)
  (let* ((raw-ep (and (not (eq :hof (entry-origin entry))) (parse-entry-program entry t)))
         (ep (and raw-ep (anonymize-term raw-ep (term-variables raw-ep))))
         (hit nil))
    (when (and ep tm rvars)
      (labels ((walk (sub)
                 (unless hit
                   (when (or (and (eq :app (term-kind sub)) (eq (entry-name entry) (op-name (term-head sub))))
                             (eq ep (anonymize-term sub rvars)))
                     (setf hit t))
                   (case (term-kind sub)
                     (:app (mapc #'walk (term-args sub)))
                     (:lam (walk (term-body sub)))))))
        (walk tm)))
    hit))

(defun entry-helped-on-record-root-p (entry rid rids record)
  (or (member rid rids)
      (and record
           (some (lambda (stone)
                   (let ((tm (getf stone :term)))
                     (entry-matches-stepping-stone-p entry tm (root-input-vars record rid tm))))
                 (gethash rid (record-stepping record))))))

(defun record-root-solved-p (record rid)
  (let ((prows (and record (record-problems record))))
    (and prows (< -1 rid (length prows)) (= 1 (svref (aref prows rid) 6)))))

(defun task-root-guard-tag (e tk tag rids positive-fn)
  (and (cond ((not (eq tag :ask)) tag)
             (positive-fn (funcall positive-fn e tk))
             (t (member (task-name tk) rids)))
       t))

(defun real-guard-targets (e rids record rec-roots task-roots positive-fn use-tasks)
  (when use-tasks
    (return-from real-guard-targets
      (loop for (tk rp tag) in task-roots
            collect (cons rp (task-root-guard-tag e tk tag rids positive-fn)))))
  (when rec-roots
    (loop for rid in (sort (loop for k being the hash-keys of rec-roots collect k) #'<)
          for rp = (gethash rid rec-roots)
          collect (cons rp (cond ((entry-helped-on-record-root-p e rid rids record) t)
                                 ((record-root-solved-p record rid) nil)
                                 (t :unsolved-other))))))

(defun record-positive-guard-feats (feats pos-box obs &optional (pos-w 2))
  (push feats (car pos-box))
  (nconc (make-list pos-w :initial-element (cons feats 1)) obs))

(defun collect-real-guard-obs (e rw basis-p pos-w ledger pos-box obs)
  "Label real training roots for scope-guard synthesis (IRAE.md §12.1 #2, §12.2 #1):
   - Every 0-positive out-of-domain bucket receives real-corpus negatives (fixing :OFF-WINNER drops).
   - Multi-task corpus-reflected macros (POS-W = 2) sleep in primary search when corpus Minton
     utility is negative; 1-root Stage-0 and :LANDMARK basis primitives (BASIS-P = T, POS-W = 24)
     project complementary return shapes and stay awake in their positive feature buckets."
  (let* ((rp (car rw)) (tag (cdr rw))
         (want-align (and (not (eq tag t)) (not (null tag))))
         (alt (and (eq tag t) basis-p (positive-output-projection-root rp))))
    (multiple-value-bind (feats aligned-p) (problem-guard-features rp e ledger want-align)
      (cond ((eq tag t)
             (setf obs (record-positive-guard-feats feats pos-box obs pos-w))
             (if alt
                 (record-positive-guard-feats (problem-guard-features alt e ledger) pos-box obs (max 2 (floor pos-w 2)))
                 obs))
            ((or (null tag) (not (and (guard-feat feats 'exp_defined) (guard-feat feats 'exp_nonconst))))
             (list* (cons feats 0) (cons feats 0) obs))
            ((and aligned-p (guard-feat feats 'exp_novel))
             (push feats (car pos-box))
             (cons (cons feats 1) obs))
            (t (cons (cons feats 0) obs))))))

(defun collect-entry-guard-obs (e rids record rec-roots task-roots positive-fn ledger)
  (let* ((obs '()) (pos-box (list '()))
         (use-tasks (and task-roots (or (null rids) (symbolp (first rids)))))
         (basis-p (and (not use-tasks) (or (<= (length rids) 1) (eq :landmark (entry-origin e)))))
         (pos-w (if basis-p 24 2)))
    (dolist (rw (real-guard-targets e rids record rec-roots task-roots positive-fn use-tasks))
      (setf obs (collect-real-guard-obs e rw basis-p pos-w ledger pos-box obs)))
    (let* ((pos (car pos-box))
           (req-quot (and pos (> (* 2 (count-if (lambda (f) (guard-feat f 'leaf_quotient)) pos)) (length pos)))))
      (dolist (rp (make-domain-blind-contrast-roots e) (nreverse obs))
        (let ((feats (problem-guard-features rp e ledger)))
          (cond ((not (and (probe-behaviorally-active-p e rp feats)
                           (or (not req-quot) (guard-feat feats 'leaf_quotient))))
                 (setf obs (list* (cons feats 0) (cons feats 0) obs)))
                ((null pos)
                 (push (cons feats 1) obs))))))))

(defun learn-scope-guards (entries &key record tasks positive-fn (meta-budget 150000) (ledger (make-ledger)))
  "Synthesize compiled Stage 4 behavioral & relational scope guards on :PROBLEMS for *LIBRARY* ENTRIES (§5.3, §12.2 #1)."
  (let* ((*search* (make-search-state :ledger ledger))
         (rec-roots (and record (record-roots record)))
         (task-roots (loop for it in tasks for tk = (if (consp it) (car it) it)
                           collect (list tk (root-problem tk (task-rows tk)) (if (consp it) (cdr it) :ask)))))
    (dolist (e entries entries)
      (let* ((rids (and (listp (entry-work e)) (shiftf (entry-work e) nil)))
             (allow-sleep (and (>= (length rids) 2) (not (eq :landmark (entry-origin e))))))
        (synthesize-guard-for-entry
         e (collect-entry-guard-obs e rids record rec-roots task-roots positive-fn ledger)
         meta-budget ledger allow-sleep)))))

(defvar *vet-entries-fn* nil)

(defun install-reflected-state (entries policy clear synthesize-guards guard-tasks vtasks vbudget ledger)
  (if clear (clear-reflection))
  (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
  (mapc #'define-entry entries)
  (if synthesize-guards (learn-scope-guards entries :record (car guard-tasks) :tasks (cdr guard-tasks) :ledger ledger))
  (mapc (lambda (e) (setf (entry-work e) nil)) entries)
  (if (and vtasks *vet-entries-fn*)
      (funcall *vet-entries-fn* entries vtasks :budget vbudget :ledger ledger)
      entries))

;;; --- Stage 3: Active X5 Inter-Pass Hora Residual Synthesis Tasks (X, Z -> Y)
;;;     (docs/plan_v2c.md §§2.8, 7.5 X5; IRAE.md §12.2 #1, §12.4 #1) ---

(defun compute-hora-delta-col (target zcol rtype)
  (cond ((eq rtype :int)
         (map 'simple-vector #'- target zcol))
        ((and (equal rtype '(:seq :int))
              (every (lambda (y z) (= (length y) (length z))) target zcol))
         (map 'simple-vector (lambda (y z) (map 'simple-vector #'- y z)) target zcol))))

(defun compose-hora-delta-solution (m1 rprog zvar rtype)
  (let ((rtm (substitute-free rprog (list (cons zvar m1)))))
    (cond ((eq rtype :int)
           (reflect-simp-normalize (app '+ m1 rtm)))
          ((equal rtype '(:seq :int))
           (let ((idx (var (intern "%HI" '#:lisploop2) :int)))
             (reflect-simp-normalize
              (app 'tabulate (app 'length m1)
                   (lam (list idx) (app '+ (app 'at m1 idx) (app 'at rtm idx))))))))))

(defun try-solve-one-residual-subtask (name params rtype in-rows tcol sub-budget ledger)
  (when (and tcol (plusp sub-budget))
    (let* ((tk (make-task :name name :params params :returns rtype
                          :rows (map 'list #'cons in-rows tcol)))
           (out (let ((*record* nil) (*use-hora-residuals* nil))
                  (solve-task tk :budget sub-budget :check-rivals nil :probes 0))))
      (charge ledger :reflect (outcome-work out))
      (outcome-program out))))

(defun verify-and-upgrade-hora-root (record rid rp pvars in-base rtype target m1 rprog composed)
  (when (and composed (null (term-holes composed))
             (subsetp (term-variables composed) pvars :test #'eq))
    (let* ((rtask (make-task :name 'hora_verify :params pvars :returns rtype
                             :rows (map 'list #'cons in-base target)))
           (nbits (let ((*names-in-scope* (scope-names)))
                    (min (name-bits rp composed)
                         (+ (name-bits rp m1) (name-bits rp rprog))))))
      (when (and (< nbits (- (column-bits target rtype) 2d0))
                 (fits-rows-p composed rtask (task-rows rtask)))
        (let ((prows (record-problems record)))
          (when (< -1 rid (length prows))
            (let ((prow (aref prows rid)))
              (setf (svref prow 6) 1
                    (svref prow 7) (app '= composed (wanted rtype))
                    (svref prow 12) 0))))
        composed))))

(defun attempt-one-hora-root-residual (record rid stone budget ledger)
  (let* ((rp (gethash rid (record-roots record)))
         (m1 (and rp (not (record-root-solved-p record rid)) (getf stone :term)))
         (target (and m1 (problem-target rp)))
         (rtype (and rp (problem-type rp)))
         (pvars (and rp (loop for (tm) in (problem-leaves rp) when (eq :var (term-kind tm)) collect tm))))
    (unless (and m1 target pvars (values-only-p target))
      (return-from attempt-one-hora-root-residual nil))
    (let* ((vcols (loop for (tm . col) in (problem-leaves rp)
                        when (eq :var (term-kind tm)) collect (cons (term-head tm) col)))
           (zcol (run-experiment m1 (problem-space rp) vcols :fuel 8000 :ledger ledger :persist nil)))
      (unless (and (values-only-p zcol) (not (col= target zcol)))
        (return-from attempt-one-hora-root-residual nil))
      (let* ((zvar (var '%z_hora rtype))
             (params (append pvars (list zvar)))
             (in-base (loop for r below (problem-n rp)
                            collect (mapcar (lambda (v) (svref (cdr (assoc v (problem-leaves rp) :test #'eq)) r)) pvars)))
             (in-rows (map 'list (lambda (base z) (append base (list z))) in-base zcol))
             (dcol (compute-hora-delta-col target zcol rtype))
             (dbud (if dcol (floor budget 2) 0))
             (dprog (try-solve-one-residual-subtask 'hora_delta params rtype in-rows dcol dbud ledger))
             (composed (and dprog (compose-hora-delta-solution m1 dprog zvar rtype)))
             (verified (and composed (verify-and-upgrade-hora-root
                                      record rid rp pvars in-base rtype target m1 dprog composed))))
        (or verified
            (let* ((pprog (try-solve-one-residual-subtask 'hora_patch params rtype in-rows target
                                                          (- budget dbud) ledger))
                   (pcomp (and pprog (reflect-simp-normalize (substitute-free pprog (list (cons zvar m1)))))))
              (verify-and-upgrade-hora-root record rid rp pvars in-base rtype target m1 pprog pcomp)))))))

(defun solve-hora-residual-tasks (record &key (budget 300000) (max-tasks 20) (ledger (make-ledger)))
  "Turn persisted unsolved :HORA near-misses Z = M_1(X) in RECORD into active inter-pass residual
synthesis tasks (X, Z -> Y - Z) and (X, Z -> Y), upgrading verified exact whole-task compositions
in RECORD so reflection bootstraps deeper multi-stage abstractions (plan_v2c.md §7.5 X5; IRAE.md §12.4 #1)."
  (let ((cands '()) (upgraded '()))
    (maphash (lambda (rid stones)
               (let ((hs (find :hora stones :key (lambda (s) (getf s :kind)))))
                 (when (and hs (not (record-root-solved-p record rid)))
                   (push (cons rid hs) cands))))
             (record-stepping record))
    (setf cands (sort cands #'> :key (lambda (p) (or (getf (cdr p) :gain) 0))))
    (loop for (rid . stone) in (subseq cands 0 (min max-tasks (length cands)))
          for prog = (attempt-one-hora-root-residual record rid stone budget ledger)
          when prog do (push (list :root rid :program prog) upgraded))
    (nreverse upgraded)))

(defun reflect-record (record &key (min-tasks 2) (au-min-tasks 3) (max-landmarks 16)
                                (max-skeletons 12) (prior-cells 50000) (synthesize-guards t) guard-tasks
                                validation-tasks (validation-budget 1000000)
                                solve-residuals (residual-budget 300000) (max-residuals 20)
                                (install t) (clear t))
  "Run offline store reflection over RECORD on one unified learning ledger, optionally solving X5
Hora residual subproblems first, installing all learned first-order and higher-order entries into
*LIBRARY* via DEFINE-ENTRY, synthesizing Stage 3 compiled scope guards, and optionally vetting (§4.2-§4.4)."
  (let ((ledger (make-ledger))
        (probe-cache (make-hash-table :test 'equal)))
    (when solve-residuals
      (solve-hora-residual-tasks record :budget residual-budget :max-tasks max-residuals :ledger ledger))
    (let ((policy (reflect-policy record :prior-cells prior-cells :ledger ledger))
          (entries (reflect-library-entries record :min-tasks min-tasks :au-min-tasks au-min-tasks
                                                   :max-entries max-landmarks :max-hof max-skeletons
                                                   :ledger ledger :probe-cache probe-cache)))
      (if install
          (setf entries (install-reflected-state entries policy clear synthesize-guards
                                                 (cons record guard-tasks) validation-tasks
                                                 validation-budget ledger)))
      (values entries (remove :hof entries :key #'entry-origin :test-not #'eq)
              policy (+ (record-work record) (ledger-total ledger))))))
