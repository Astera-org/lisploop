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

(defun lens-hole-requirement-p (req)
  (let ((h (and (term-p req) (first (term-holes req)))))
    (and h (member (term-head h) '(?fib ?cpix) :test #'eq) t)))

(defun quotient-fiber-type-p (tp)
  "True when TP is a topological quotient-fiber sequence (:SEQ (:TUPLE (:SEQ :INT) ?E))."
  (and (seq-type-p tp)
       (let ((pt (second tp)))
         (and (consp pt) (eq :tuple (first pt)) (= 3 (length pt))
              (equal '(:seq :int) (second pt))))))

(defun entry-quotient-fiber-param-p (entry)
  (or (some #'quotient-fiber-type-p (cdr (entry-seed-types entry)))
      (some (lambda (sp)
              (let ((tp (second sp)))
                (and (seq-type-p tp)
                     (consp (second tp))
                     (eq :tuple (first (second tp)))
                     (not (eq :fail (match-type tp '(:seq (:tuple (:seq :int) :int)) nil))))))
            (entry-params entry))))

(defun on-answer-path (problems problem-columns)
  "Boolean vector over :PROBLEMS marking the problems whose accepted answer is a subterm of their
root's accepted program, lifted into their parent's answer via the generic LIFTED protocol, or a
solved multi-stage fiber/chart subproblem of an :OBJECT winner (claim_c_audit.md §2, §6 Step 0)."
  (let* ((np (space-n problems))
         (parent (column-named 'parent problem-columns))
         (outcome (column-named 'outcome problem-columns))
         (req (column-named 'requirement problem-columns))
         (ans (column-named 'answer problem-columns))
         (winner (column-named 'winner problem-columns))
         (lifted (cdr (assoc 'lifted problem-columns :key #'term-head :test #'eq)))
         (obj-code (route-number :object))
         (root-subs (make-array np :initial-element nil))
         (on (make-array np :initial-element nil)))
    (dotimes (p np on)
      (let* ((par (svref parent p))
             (fill (and (= 1 (svref outcome p)) (not (none-p (svref ans p)))
                        (hole-fill-term (svref req p) (svref ans p)))))
        (cond ((and fill (none-p par))
               (setf (svref on p) t (svref root-subs p) (collect-subterms fill)))
              ((and fill (svref on par)
                    (or (gethash fill (svref root-subs par))
                        (and lifted (svref lifted p))
                        (and winner (eql (svref winner par) obj-code)
                             (lens-hole-requirement-p (svref req p)))))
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

(defun canonicalize-lam-binders (tm &optional (depth 0))
  "Alpha-normalize nested (:LAM ...) binders of TM to standard V0, V1, ... starting from DEPTH
so inner row/slice container abstractions canonicalize and anti-unify identically with top-level
terms (IRAE.md §14.6, Appendix A.3-A.4)."
  (case (term-kind tm)
    (:lam (let* ((old (term-head tm))
                 (new (loop for v in old for k from depth collect (bound-var k (term-type v))))
                 (body (canonicalize-lam-binders (term-body tm) (+ depth (length old)))))
            (lam new (substitute-free body (mapcar #'cons old new)))))
    (:app (app-op (term-head tm) (mapcar (lambda (a) (canonicalize-lam-binders a depth)) (term-args tm))))
    (t tm)))

(defun unnest-exploded-elem-body (p ebody rid rv v0-var rows-box)
  "Abstract pure element projections (AT XS V0) -> %ER_K inside an outer (TABULATE _ (LAMBDA (V0) EBODY))
so rank-1 polymorphic container subterms over (AT XS V0) reflect alongside top-level 1D programs
(IRAE.md §14.6, Appendix A.4)."
  (let ((esubst (loop for v in rv for k from 0
                      when (seq-type-p (term-type v))
                        collect (cons (app 'at v v0-var)
                                      (var (intern (format nil "%ER~d" k) '#:lisploop2)
                                           (second (term-type v)))))))
    (when esubst
      (let ((lifted (reduce (lambda (tm kv) (substitute-term tm (list kv)))
                            esubst :initial-value ebody)))
        (when (and (not (eq lifted ebody))
                   (not (member v0-var (term-variables lifted) :test #'eq)))
          (emit-subterm-node (canonicalize-lam-binders lifted) t (make-hash-table :test 'eq)
                             p rid '((tabulate . ?e))
                             (append (mapcar #'cdr esubst) rv) t rows-box))))))

(defun unfold-small-fiber-lets (tm &optional (depth 0))
  "Beta-unfold small single-argument CBV-LETs (CALL (LAMBDA (LV) BODY) LVAL) inside a quotient-fiber
lambda body without pushing top-level :PAINT/:SHIFT expressions underneath inner scatter lambdas."
  (when (> depth 12) (return-from unfold-small-fiber-lets tm))
  (case (term-kind tm)
    (:app (let ((args (mapcar (lambda (a) (unfold-small-fiber-lets a (1+ depth))) (term-args tm))))
            (if (and (eq 'call (op-name (term-head tm)))
                     (= 2 (length args))
                     (eq :lam (term-kind (first args)))
                     (= 1 (length (term-head (first args))))
                     (not (quotient-fiber-type-p (term-type (first (term-head (first args))))))
                     (or (binder-free-p (term-body (first args)))
                         (<= (term-size (second args)) 4d0))
                     (<= (term-size (second args)) 16d0))
                (unfold-small-fiber-lets
                 (substitute-free (term-body (first args))
                                  (list (cons (first (term-head (first args))) (second args))))
                 (1+ depth))
                (app-op (term-head tm) args))))
    (:lam (lam (term-head tm) (unfold-small-fiber-lets (term-body tm) (1+ depth))))
    (t tm)))

(defun unnest-quotient-fiber-bodies (p tm rid rv seen-lams rows-box)
  "Extract quotient-fiber lambda bodies over (:SEQ (:TUPLE (:SEQ :INT) ?E)) binders inside pure-FP
lens programs (both in-memory and across serialized worker records), feeding *LIBRARY* unary fiber
operators into LENSES.LISP's CANDIDATE-FIBER-FEATURE-POOL."
  (case (term-kind tm)
    (:lam
     (let ((qvars (remove-if-not (lambda (v) (quotient-fiber-type-p (term-type v))) (term-head tm))))
       (when (and (= 1 (length qvars)) (not (gethash tm seen-lams)))
         (setf (gethash tm seen-lams) t)
         (let* ((qv (first qvars))
                (qroot (var '%qf_root (term-type qv)))
                (unfolded (unfold-small-fiber-lets
                           (substitute-free (term-body tm) (list (cons qv qroot))))))
           (emit-subterm-node (canonicalize-lam-binders unfolded) nil (make-hash-table :test 'eq)
                              p rid '((:object . ?fib)) (cons qroot rv) t rows-box))))
     (unnest-quotient-fiber-bodies p (term-body tm) rid rv seen-lams rows-box))
    (:app
     (dolist (a (term-args tm))
       (when (term-p a)
         (unnest-quotient-fiber-bodies p a rid rv seen-lams rows-box))))))

(defun unnest-one-problem-fill (p fill sem rid rv roots-only dedup-per-fill rows-box)
  (when fill
    (emit-subterm-node fill t (if dedup-per-fill (make-hash-table :test 'eq)) p rid sem rv dedup-per-fill rows-box)
    (when (not roots-only)
      (when (null sem)
        (unnest-quotient-fiber-bodies p fill rid rv (make-hash-table :test 'eq) rows-box))
      (when (and (null sem) (eq :app (term-kind fill)) (eq 'tabulate (op-name (term-head fill))))
        (emit-subterm-node (first (term-args fill)) t (make-hash-table :test 'eq) p rid '((tabulate . ?n)) rv t rows-box)
        (let ((fn (second (term-args fill))))
          (when (and (eq :lam (term-kind fn)) (null (cdr (term-head fn))) (eq 'v0 (term-head (first (term-head fn)))))
            (emit-subterm-node (term-body fn) t (make-hash-table :test 'eq) p rid '((tabulate . ?e)) rv t rows-box)
            (unnest-exploded-elem-body p (term-body fn) rid rv (first (term-head fn)) rows-box)))))))

(defun record-root-solved-p (record rid)
  (let ((prows (and record (record-problems record))))
    (and prows (< -1 rid (length prows)) (= 1 (svref (aref prows rid) 6)))))

(defun real-task-rid (r)
  (if (minusp r) (- -1 r) r))

(defun root-input-vars (record rid fallback-tm)
  (let ((rp (and record (gethash rid (record-roots record)))))
    (or (and rp (loop for (tm) in (problem-leaves rp) when (eq :var (term-kind tm)) collect tm))
        (and fallback-tm (term-variables fallback-tm)))))

(defun unnest-stepping-stones (record np roots-only dedup-per-fill rows-box)
  "Unnest persisted Hora near-misses and solved child coordinate slots on strictly UNSOLVED roots
into :SUBTERMS so reflection, anti-unification, and HOF extraction harvest partial stepping stones
without double-counting upgraded tasks (IRAE.md §14.3 Defect 6, §14.6; plan_v2c.md §8.7)."
  (dolist (rid (sort (loop for k being the hash-keys of (record-stepping record) collect k) #'<))
    (when (and (< rid np) (not (record-root-solved-p record rid)))
      (dolist (stone (gethash rid (record-stepping record)))
        (let* ((tm (getf stone :term))
               (rvars (and tm (root-input-vars record rid tm)))
               (vrid (- -1 rid)))
          (when (and tm rvars)
            (unnest-one-problem-fill vrid tm '() vrid rvars roots-only dedup-per-fill rows-box)))))))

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
                  ((and (eq name 'v0) (eq type :int)) (mod (* r 7) 5))
                  ((and (eq name 'v1) (eq type :int)) (floor (mod (* r 7) 25) 5))
                  ((and (eq name 'v2) (eq type :int)) (mod (+ (* r 3) 2) 5))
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
       (some (lambda (a)
               (or (and (eq :app (term-kind a)) (term-variables a))
                   (and (eq :lam (term-kind a)) (eq :app (term-kind (term-body a))))))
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

(defun canonical-item-support (it min-tasks)
  "Return (VALUES ALL-RIDS WORK-RIDS) for canonicalized item IT: require >= MIN-TASKS solved roots,
or substantive (SIZE >= 8) subassemblies when corroborated by unsolved Hora/coord stepping stones,
capping unsolved-only :WORK attribution at 3 tasks to prevent failed-task guard flooding (IRAE.md §14.6)."
  (let* ((roots (getf it :roots))
         (solved (remove-duplicates (remove-if #'minusp roots) :test #'eql))
         (all (remove-duplicates (mapcar #'real-task-rid roots) :test #'eql))
         (sz (float (term-size (getf it :term)) 1d0))
         (nsol (length solved))
         (nall (length all)))
    (when (and (>= nall (max min-tasks (1+ (length (getf it :places)))))
               (or (>= nsol min-tasks) (>= sz 8d0)))
      (values all (or solved (subseq all 0 (min 3 nall)))))))

(defun rank-canonical-entries (canon-items min-tasks cap prefix seen-sexps &optional stepping-rids)
  "Rank canonicalized arity-<=2 (:TERM T) items by two-part MDL gain over distinct real source tasks
(decoding negative stepping-stone IDs via CANONICAL-ITEM-SUPPORT so :WORK retains bounded positive
source task IDs and 1-task items never self-duplicate; IRAE.md §14.3 Defects 6 & 7, §14.6)."
  (let ((scored (loop for it in canon-items
                      for (real-rids work-rids) = (multiple-value-list (canonical-item-support it min-tasks))
                      for sup = (length real-rids) and pl = (getf it :places) and sexp = (getf it :sexp)
                      for sz = (float (term-size (getf it :term)) 1d0)
                      for hdr = (if (and (= 1 (length pl)) (>= sz 8d0)
                                         (some (lambda (r) (or (minusp r) (and stepping-rids (gethash r stepping-rids))))
                                               (getf it :roots)))
                                    2d0 4d0)
                      for gain = (- (* sup (- sz (+ 1d0 (length pl)))) (+ sz hdr))
                      when real-rids when (<= 1 (length pl) 2) when (> gain 0d0)
                      unless (gethash sexp seen-sexps)
                        collect (list (- gain (* 1d-4 sz)) it real-rids work-rids)))
        (ctr 0))
    (loop for (nil it real-rids work-rids) in (subseq (sort scored #'> :key #'first) 0 (min cap (length scored)))
          for tm = (getf it :term) and places = (getf it :places) and sexp = (getf it :sexp)
          do (setf (gethash sexp seen-sexps) t)
          collect (multiple-value-bind (nm next-c) (fresh-reflected-name prefix ctr)
                    (setf ctr next-c)
                    (make-entry :name nm :params places :returns (getf it :type) :program sexp
                                :origin (if (positional-landmark-term-p tm places) :landmark :found)
                                :work work-rids
                                :evidence (float (length real-rids) 1d0)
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

(defun au-walk-app (op xa ya bound pairs-box ctr-box)
  (let* ((p1 (list (copy-list (car pairs-box)))) (c1 (list (car ctr-box)))
         (d1 (catch 'au-fail (app-op op (mapcar (lambda (x y) (au-walk x y bound p1 c1)) xa ya))))
         (p2 (and (commutative-au-op-p op) (list (copy-list (car pairs-box)))))
         (c2 (and p2 (list (car ctr-box))))
         (d2 (and p2 (catch 'au-fail
                       (app-op op (list (au-walk (first xa) (second ya) bound p2 c2)
                                        (au-walk (second xa) (first ya) bound p2 c2)))))))
    (cond ((and d1 (or (null d2) (>= (au-template-score d1) (au-template-score d2))))
           (setf (car pairs-box) (car p1) (car ctr-box) (car c1)) d1)
          (d2 (setf (car pairs-box) (car p2) (car ctr-box) (car c2)) d2)
          (t (throw 'au-fail nil)))))

(defun au-walk (a b bound pairs-box ctr-box)
  (cond ((eq a b) a)
        ((and (eq :app (term-kind a)) (eq :app (term-kind b))
              (eq (op-def (term-head a)) (op-def (term-head b)))
              (equal (term-type a) (term-type b))
              (not (sentinel-only-au-p (term-head a) (term-args a) (term-args b))))
         (au-walk-app (term-head a) (term-args a) (term-args b) bound pairs-box ctr-box))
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
        (unless (eql (real-task-rid (third a)) (real-task-rid (third b)))
          (dolist (pp (anti-unify-terms (first a) (first b)))
            (setf (gethash (car pp) pats) (cdr pp))))))))

(defun non-int-carrier-p (tp)
  (cond ((eq tp :int) nil)
        ((atom tp) t)
        ((eq :gf (first tp)) t)
        ((> (type-depth tp) 1) t)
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
  "Project polymorphic carriers and canonicalize ASTs via REFLECT-SIMP-NORMALIZE before AU reflection."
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

;;; --- Layer 4a/4b: Cross-Table Constant Anti-Unification & L2 Probationary Hygiene
;;;     (docs/multilevel_library_audit.md §3.2-3.3; docs/v2_kernel_assessment_and_experiments.md §5, §6.2, §7.2) ---

(defun term-has-magic-int-const-p (tm)
  "True when TM contains an :INT constant literal outside {-1, 0, 1}."
  (cond ((eq :const (term-kind tm))
         (and (eq :int (term-type tm)) (integerp (term-head tm)) (not (<= -1 (term-head tm) 1))))
        ((eq :app (term-kind tm)) (some #'term-has-magic-int-const-p (term-args tm)))
        ((eq :lam (term-kind tm)) (term-has-magic-int-const-p (term-body tm)))
        (t nil)))

(defun term-has-baked-dim-const-p (tm &optional in-coord-p)
  "True when TM bakes a fixed dimension/offset integer literal (|k| >= 3) inside a TABULATE length
or AT coordinate index expression (quarantined in L2 Probation until Cross-Table AU abstracts it)."
  (cond ((eq :const (term-kind tm))
         (and in-coord-p (eq :int (term-type tm)) (integerp (term-head tm)) (>= (abs (term-head tm)) 3)))
        ((eq :lam (term-kind tm))
         (term-has-baked-dim-const-p (term-body tm) in-coord-p))
        ((eq :app (term-kind tm))
         (let ((nm (op-name (term-head tm))) (args (term-args tm)))
           (cond ((eq nm 'tabulate)
                  (or (term-has-baked-dim-const-p (first args) t)
                      (some (lambda (a) (term-has-baked-dim-const-p a in-coord-p)) (rest args))))
                 ((eq nm 'at)
                  (or (term-has-baked-dim-const-p (first args) in-coord-p)
                      (term-has-baked-dim-const-p (second args) t)))
                 (t (some (lambda (a) (term-has-baked-dim-const-p a in-coord-p)) args)))))
        (t nil)))

(defun maybe-quarantine-l2-entry (entry)
  "Mark reflected :FOUND / :HOF ENTRY as :TIER :L2 (:PROBATION, delta-b_fwd = 0) when its body still
bakes unabstracted container dimension/index constants >= 3."
  (when (and (eq :reflected (entry-note entry))
             (member (entry-origin entry) '(:found :hof) :test #'eq))
    (let ((tm (parse-entry-program entry t)))
      (when (and tm (term-has-baked-dim-const-p tm))
        (setf (entry-tier entry) :l2))))
  entry)

(defun align-modulo-int-consts (t1 t2 holes-box ctr-box)
  "Structurally align T1 and T2 modulo :INT constant disagreements, recording ((C1 . C2) . ?CK)
in HOLES-BOX; throws 'ALIGN-FAIL on non-constant structural mismatch."
  (cond
    ((eq t1 t2) t1)
    ((and (eq :const (term-kind t1)) (eq :const (term-kind t2))
          (eq :int (term-type t1)) (eq :int (term-type t2))
          (integerp (term-head t1)) (integerp (term-head t2)))
     (let* ((pair (cons (term-head t1) (term-head t2)))
            (hit (assoc pair (car holes-box) :test #'equal)))
       (if hit
           (cdr hit)
           (let ((hv (var (intern (format nil "%XTC~d" (incf (car ctr-box))) '#:lisploop2) :int)))
             (push (cons pair hv) (car holes-box))
             hv))))
    ((and (eq :app (term-kind t1)) (eq :app (term-kind t2))
          (eq (op-name (term-head t1)) (op-name (term-head t2)))
          (equal (term-type t1) (term-type t2))
          (= (length (term-args t1)) (length (term-args t2))))
     (app-op-retyped (term-head t1)
                     (mapcar (lambda (a b) (align-modulo-int-consts a b holes-box ctr-box))
                             (term-args t1) (term-args t2))))
    ((and (eq :lam (term-kind t1)) (eq :lam (term-kind t2))
          (equal (term-head t1) (term-head t2)))
     (lam (term-head t1) (align-modulo-int-consts (term-body t1) (term-body t2) holes-box ctr-box)))
    (t (throw 'align-fail nil))))

(defun root-data-param-cols (rp d-specs)
  "Extract positional variable leaf columns on root problem RP matching D-SPECS = ((SYM TYPE) ...)."
  (let ((vleaves (and rp (remove :var (problem-leaves rp) :test-not #'eq
                                 :key (lambda (lf) (term-kind (car lf)))))))
    (when (and vleaves (= (length vleaves) (length d-specs))
               (every (lambda (ds lf)
                        (and (equal (second ds) (term-type (car lf)))
                             (values-only-p (cdr lf))))
                      d-specs vleaves))
      (mapcar (lambda (ds lf) (cons (var (first ds) (second ds)) (cdr lf)))
              d-specs vleaves))))

(defun synth-cross-table-invariant (pcols1 pcols2 c1 c2 ledger &key (max-size 8) (budget 200000))
  "Stack root input tables PCOLS1 and PCOLS2 into joint witness space (S_1 u S_2) and synthesize
the smallest fault-free binder-free :INT expression over $0..$k taking value C1 on S_1 and C2 on S_2."
  (let* ((n1 (length (cdar pcols1)))
         (n2 (length (cdar pcols2)))
         (ntot (+ n1 n2))
         (sp (make-space ntot :name :cross-table-au))
         (target (make-array ntot))
         (bank (make-bank sp '(+ - * / mod length at) :types '(:int))))
    (dotimes (i n1) (setf (svref target i) c1))
    (dotimes (j n2) (setf (svref target (+ n1 j)) c2))
    (loop for (pv . col1) in pcols1
          for (nil . col2) in pcols2
          do (add-leaf bank pv (concatenate 'simple-vector col1 col2)))
    (add-constant bank 0 :int)
    (add-constant bank 1 :int)
    (add-constant bank 2 :int)
    (let ((sub-l (make-ledger)))
      (enumerate bank max-size sub-l budget)
      (if ledger (charge ledger :reflect (ledger-total sub-l))))
    (let ((cls (lookup bank target :int)))
      (and cls (cls-term cls)))))

(defun cross-table-au-generalize (tm1 rid1 tm2 rid2 d-specs rec-roots ledger)
  "Generalize differing magic :INT constants between (TM1, RID1) and (TM2, RID2) into closed input
scale invariants over D-SPECS on their stacked root spaces (S_1 u S_2)."
  (when (and rec-roots d-specs (/= rid1 rid2)
             (or (term-has-magic-int-const-p tm1) (term-has-magic-int-const-p tm2)))
    (let ((pcols1 (root-data-param-cols (gethash rid1 rec-roots) d-specs))
          (pcols2 (root-data-param-cols (gethash rid2 rec-roots) d-specs)))
      (when (and pcols1 pcols2)
        (let* ((holes-box (list '()))
               (ctr-box (list 0))
               (skel (catch 'align-fail (align-modulo-int-consts tm1 tm2 holes-box ctr-box)))
               (holes (nreverse (car holes-box))))
          (when (and skel (<= 1 (length holes) 2)
                     (some (lambda (h) (/= (caar h) (cdar h))) holes))
            (let ((subst '()) (ok t))
              (dolist (entry holes)
                (destructuring-bind ((c1 . c2) . hvar) entry
                  (if (= c1 c2)
                      (push (cons hvar (const c1 :int)) subst)
                      (let ((inv (synth-cross-table-invariant pcols1 pcols2 c1 c2 ledger)))
                        (if inv
                            (push (cons hvar inv) subst)
                            (setf ok nil))))))
              (when ok
                (reflect-simp-normalize (substitute-term skel subst))))))))))

(defun extract-cross-table-au-bucket (items rec-roots ledger out-box)
  "Run Cross-Table Constant AU over magic-constant AST pairs in one (TYPE . HEAD) bucket."
  (when rec-roots
    (let* ((magic (remove-if-not (lambda (it) (term-has-magic-int-const-p (first it))) items))
           (dedup (remove-duplicates (reverse magic) :key #'first :test #'eq :from-end t))
           (uniq (subseq dedup 0 (min 12 (length dedup))))
           (attempts 0))
      (loop for (a . rest) on uniq while (< attempts 16) do
        (dolist (b rest)
          (when (>= attempts 16) (return))
          (let ((r1 (real-task-rid (third a)))
                (r2 (real-task-rid (third b))))
            (when (and (/= r1 r2) (equal (second a) (second b)))
              (incf attempts)
              (let ((gen (cross-table-au-generalize (first a) r1 (first b) r2
                                                    (second a) rec-roots ledger)))
                (when (and gen (equal (place-specs-of-anon gen) (second a)))
                  (push (list gen (second a) r1) (car out-box))
                  (push (list gen (second a) r2) (car out-box)))))))))))

(defun extract-au-items (pool min-au-tasks &optional rec-roots ledger)
  "Anti-unify same-(type, head) AST pairs across distinct real tasks in POOL = ((ANON PLACES RID) ...),
projecting polymorphic non-:INT carriers and synthesizing Cross-Table Constant AU scale invariants
when REC-ROOTS is available (IRAE.md §10.3 #3; multilevel_library_audit.md §3.2-3.3)."
  (let ((buckets (make-hash-table :test 'equal)) (pats (make-hash-table :test 'eq))
        (norm-pool (mapcar #'normalize-pool-item pool)) (out '()) (xtau-box (list '())))
    (dolist (nit norm-pool)
      (let ((tm (first nit)))
        (if (eq :app (term-kind tm))
            (push nit (gethash (cons (term-type tm) (op-name (term-head tm))) buckets)))))
    (maphash (lambda (k items)
               (declare (ignore k))
               (record-au-bucket-pairs items pats)
               (extract-cross-table-au-bucket items rec-roots ledger xtau-box))
             buckets)
    (maphash (lambda (pat places)
               (let ((rids (remove-duplicates
                            (mapcar (lambda (it) (real-task-rid (third it)))
                                    (remove-if-not (lambda (it)
                                                     (and (equal (term-type pat) (term-type (first it)))
                                                          (pattern-matches-term-p pat (first it))))
                                                   norm-pool)))))
                 (when (>= (length rids) min-au-tasks)
                   (dolist (rid rids) (push (list pat places rid) out)))))
             pats)
    (nconc (car xtau-box) out)))

(defun hof-coord-access-p (tm body)
  (and (not (eq tm body)) (eq :app (term-kind tm))
       (not (fn-type-p (term-type tm))) (<= (term-size tm) 10d0)
       (some #'place-var-p (term-variables tm))
       (let ((nm (op-name (term-head tm))) (args (term-args tm)))
         (or (member nm '(at length) :test #'eq)
             (and (eq nm 'try) (eq :const (term-kind (second args)))
                  (eq :app (term-kind (first args))) (eq 'at (op-name (term-head (first args)))))
             (and (= 1 (length args)) (gethash nm (kernel-library-entries *kernel*)))))))

(defun split-hof-lam-arg (larg)
  "Recurse into single-binder container lambdas (up to 2 nested functor axes) so nested container
spines like (:SEQ (:SEQ ?A)) discover rank-2 polymorphic HOFs while keeping 2-arg SCAN distinct
(IRAE.md §14.6, Appendix A.3-A.4)."
  (let ((h (term-head larg)) (b (term-body larg)))
    (multiple-value-bind (ibvars ibody itag isub)
        (if (null (cdr h)) (split-hof-spine b) (values nil nil nil nil))
      (if (and ibvars (null (cdr ibvars)) (not (member 'scan itag :test #'eq)))
          (values (append h ibvars) ibody itag (lambda (nb) (lam h (funcall isub nb))))
          (values h b '() (lambda (nb) (lam h nb)))))))

(defun split-hof-spine (tm)
  "Locate a unique inner (:LAM BVARS BODY) along TM's outer container/combinator spine
(TABULATE, WHERE, GATHER+WHERE, SCAN, nested functors, or composed *LIBRARY* calls; §4.3 Stage 2)."
  (unless (and (eq :app (term-kind tm))
               (not (member (op-name (term-head tm)) '(if try fold) :test #'eq)))
    (return-from split-hof-spine nil))
  (let ((largs (remove-if #'binder-free-p (term-args tm))))
    (unless (= 1 (length largs)) (return-from split-hof-spine nil))
    (let* ((larg (first largs)) (pos (position larg (term-args tm) :test #'eq)))
      (multiple-value-bind (bvars body tag sub-b)
          (if (eq :lam (term-kind larg))
              (split-hof-lam-arg larg)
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

(defun hof-basis-uses-binder-p (bvars basis)
  "True when at least one coordinate in BASIS varies with a bound container index in BVARS,
rejecting degenerate constant-fill loop HOFs (IRAE.md §14.6)."
  (some (lambda (g) (intersection bvars (term-variables g) :test #'eq)) basis))

(defun extract-hof-basis (bvars body &optional tag)
  "Extract 1..3 coordinate arguments for (CALL F ...) inside BODY across 1..2 curried container
binders or a 2-argument SCAN step (IRAE.md §14.6, Appendix A.3)."
  (unless (and bvars (binder-free-p body) (not (fn-type-p (term-type body))))
    (return-from extract-hof-basis nil))
  (cond ((and (= 2 (length bvars)) (member 'scan tag :test #'eq))
         (let ((all (remove-duplicates (append bvars (term-variables body)) :test #'eq :from-end t)))
           (if (and (<= (length all) 3) (not (member body bvars :test #'eq))
                    (every (lambda (v) (or (member v bvars :test #'eq)
                                           (not (fn-type-p (term-type v)))))
                           all))
               (values all nil))))
        ((<= 1 (length bvars) 2)
         (let* ((box (list '()))
                (ok (catch 'bad-hof-basis (collect-unary-hof-basis body body box) t))
                (basis (nreverse (car box))))
           (if (and ok (<= 1 (length basis) 3) (not (member body basis :test #'eq))
                    (hof-basis-uses-binder-p bvars basis))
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
                (rrid (real-task-rid rid))
                (savings (+ (max 1d0 (- (term-size orig) (term-size body)))
                            (reduce #'+ cbasis :key (lambda (g) (max 0d0 (- (term-size g) 1d0)))))))
            (if cur
                (pushnew rrid (getf cur :roots) :test #'eql)
                (setf (gethash sexp groups)
                      (list :term htm :sexp sexp :type (term-type htm)
                            :params (cons (list 'f ftype) places)
                            :min-sup min-tasks :roots (list rrid) :savings savings)))))))))

(defun merge-cross-table-hof-groups (groups seen-sexps min-tasks rec-roots ledger)
  "Pair constant-baked HOF skeleton groups of matching (:PARAMS, :TYPE) across distinct tasks and
promote generalized scale-invariant HOFs via CROSS-TABLE-AU-GENERALIZE
(docs/v2_kernel_assessment_and_experiments.md §5 #1, §6.2, §7.2)."
  (when rec-roots
    (let ((by-sig (make-hash-table :test 'equal))
          (attempts 0))
      (maphash (lambda (sx info)
                 (declare (ignore sx))
                 (when (term-has-magic-int-const-p (getf info :term))
                   (push info (gethash (cons (getf info :type) (getf info :params)) by-sig))))
               groups)
      (maphash
       (lambda (sig infos)
         (declare (ignore sig))
         (let ((sub (subseq infos 0 (min 10 (length infos)))))
           (loop for (i1 . rest) on sub while (< attempts 16) do
             (dolist (i2 rest)
               (when (>= attempts 16) (return))
               (let* ((r1 (first (getf i1 :roots)))
                      (r2 (find-if (lambda (r) (/= r r1)) (getf i2 :roots)))
                      (d-specs (remove-if #'fn-type-p (getf i1 :params) :key #'second)))
                 (when (and r1 r2 d-specs)
                   (incf attempts)
                   (let* ((gen (cross-table-au-generalize (getf i1 :term) r1 (getf i2 :term) r2
                                                          d-specs rec-roots ledger))
                          (gsexp (and gen (term->sexp gen))))
                     (when (and gen gsexp (not (gethash gsexp seen-sexps)))
                       (let ((cur (gethash gsexp groups))
                             (u-roots (remove-duplicates (append (getf i1 :roots) (getf i2 :roots))
                                                         :test #'eql)))
                         (if cur
                             (dolist (r u-roots) (pushnew r (getf cur :roots) :test #'eql))
                             (setf (gethash gsexp groups)
                                   (list :term gen :sexp gsexp :type (getf i1 :type)
                                         :params (getf i1 :params) :min-sup min-tasks
                                         :roots u-roots
                                         :savings (max (getf i1 :savings) (getf i2 :savings))))))))))))))
       by-sig))))

(defun extract-hof-entries (roots min-tasks cap ledger probe-cache seen-sexps &optional rec-roots)
  "Discover 1-hole higher-order (:FN ...) container/combinator abstractions across solved ROOT items,
canonicalizing coordinate accesses via PROBE-CANONICALIZE, promoting scale-invariant HOFs via
Cross-Table Constant AU, and installing them as *LIBRARY* ENTRY structs
(docs/coarsening_physics_and_biology.md §4.3 Stage 2; docs/v2_kernel_assessment_and_experiments.md §7.2)."
  (let ((raw '()) (coord-items '()))
    (loop for (anon places rid) in roots do
      (multiple-value-bind (bvars body tag build) (split-hof-spine anon)
        (multiple-value-bind (basis sortable-p) (extract-hof-basis bvars body tag)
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
      (merge-cross-table-hof-groups groups seen-sexps min-tasks rec-roots ledger)
      (let ((cands (loop for info being the hash-values of groups
                         for sup = (length (getf info :roots))
                         when (>= sup (getf info :min-sup))
                           collect (cons (* sup (getf info :savings)) info))))
        (loop for (nil . info) in (subseq (sort cands #'> :key #'car) 0 (min cap (length cands)))
              do (setf (gethash (getf info :sexp) seen-sexps) t)
              collect (multiple-value-bind (nm next-c) (fresh-reflected-name "HOF_" ctr)
                        (setf ctr next-c)
                        (maybe-quarantine-l2-entry
                         (make-entry :name nm :params (getf info :params) :returns (getf info :type)
                                     :program (getf info :sexp) :origin :hof :work (getf info :roots)
                                     :evidence (float (length (getf info :roots)) 1d0) :note :reflected))))))))

(defun record-subterm-pool-item (anon places rid root-p ok-path boxes)
  (let ((sz (term-size anon)) (item (list anon places rid)))
    (if (and root-p (>= sz 3d0)) (push item (third boxes)))
    (when (and ok-path (<= (+ 4d0 (length places)) sz 26d0))
      (push item (second boxes))
      (if (and (compound-place-reading-p anon)
               (or root-p
                   (and (not (top-conditional-p anon))
                        (or (scalar-reading-type-p (term-type anon))
                            (and (seq-type-p (term-type anon)) (<= sz 18d0))))))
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
        (let* ((rec-roots (and (plusp (hash-table-count (record-roots record)))
                               (record-roots record)))
               (norm-shared (mapcar #'normalize-pool-item shared))
               (norm-roots (mapcar #'normalize-pool-item roots))
               (eff-au-min (max min-tasks au-min-tasks))
               (all-shared (append norm-shared
                                   (extract-au-items au-pool eff-au-min rec-roots ledger)))
               (multi (mapcar #'maybe-quarantine-l2-entry
                              (rank-canonical-entries (probe-canonicalize all-shared ledger probe-cache)
                                                      min-tasks max-entries "REF_" seen-sexps
                                                      (and (plusp (hash-table-count (record-stepping record)))
                                                           (record-stepping record)))))
               (hofs (if (plusp max-hof)
                         (extract-hof-entries norm-roots min-tasks max-hof ledger probe-cache seen-sexps rec-roots))))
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
  (clrhash (kernel-reflect-rules kernel))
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
                       :dataset (problem-dataset rp) :type alt-type :target alt-tgt)))))

(defun entry-guard-tariff (entry)
  "Return (VALUES GAIN TAX) for ENTRY's two-part Kraft/Minton admission tariff (IRAE.md §5.3 #2, §14.3 Defect 7)."
  (let* ((arity (length (remove-if #'fn-type-p (entry-params entry) :key #'second)))
         (ast (or (entry-specialized-ast entry) (parse-entry-program entry t)))
         (sz (if ast (float (term-size ast) 1d0) 5d0))
         (ev (float (max 1d0 (or (entry-evidence entry) 1d0)) 1d0)))
    (values (+ 4d0 (* 2d0 (max 1d0 (- sz (1+ arity)))) (log (1+ ev) 2d0))
            (cond ((eq :hof (entry-origin entry)) 0.5d0) ((<= arity 1) 1.0d0) (t 2.5d0)))))

(defun entry-guard-bucket-positive-p (entry w cnt)
  "Two-part Kraft/Minton tariff odds for admitting ENTRY on a feature bucket with W wins out of CNT
observations: weighs per-win AST compression gain against arity-dependent false-positive branching
tax so quadratic O(|B|^2) binary macros sleep in noisy buckets (IRAE.md §5.3 #2, §14.3 Defect 7)."
  (when (plusp w)
    (multiple-value-bind (gain tax) (entry-guard-tariff entry)
      (and (>= (* w gain) (* (- cnt w) tax)) t))))

(defun guard-feature-slice (count)
  (values (loop for k below count collect k) (subseq *guard-feature-names* 0 count)))

(defun quotient-guard-observations (entry obs ledger
                                    &optional (idxs (loop for k below (length *guard-feature-names*) collect k)))
  "Quotient OBS over feature indices IDXS by TALLY under two-part Kraft/Minton odds, returning
(VALUES MROWS RISK POS-KILLED) so tiered guard synthesis can measure whether DOMAIN_LAWS or
SAME_DATASET genuinely resolve residual bucket collisions without shortcutting (§5.3 #2, §14.7)."
  (let ((n (length obs)))
    (when (< n 8) (return-from quotient-guard-observations (values nil 0d0 0)))
    (multiple-value-bind (gain tax) (entry-guard-tariff entry)
      (let* ((names (mapcar (lambda (k) (nth k *guard-feature-names*)) idxs))
             (kcols (loop for k in idxs for nm in names
                          collect (cons (var nm :bool)
                                        (map 'simple-vector (lambda (r) (and (nth k (car r)) t)) obs))))
             (wcol (map 'simple-vector #'cdr obs)))
        (multiple-value-bind (table tcols) (tally kcols (list (cons (var 'wins :int) wcol)) n)
          (charge ledger :reflect (+ n (space-n table)))
          (let ((ccol (column-named 'count tcols)) (wsum (column-named 'wins tcols))
                (fcols (mapcar (lambda (nm) (column-named nm tcols)) names))
                (mrows '()) (risk 0d0) (killed 0))
            (dotimes (g (space-n table) (values mrows risk killed))
              (let* ((cnt (svref ccol g)) (w (svref wsum g))
                     (pos-p (and (plusp w) (>= (* w gain) (* (- cnt w) tax)) t))
                     (row (cons (mapcar (lambda (fc) (svref fc g)) fcols) pos-p)))
                (incf risk (if pos-p (* (- cnt w) tax) (* w gain)))
                (unless pos-p (incf killed w))
                (setf mrows (nconc mrows (make-list cnt :initial-element row)))))))))))

(defun install-entry-guard (entry gsexp)
  (setf (entry-guard entry) gsexp
        (entry-guard-fn entry) (compile-entry-guard-sexp gsexp))
  gsexp)

(defun run-guard-meta-task (entry mrows active-names meta-budget ledger)
  "Call SOLVE-TASK self-referentially with meta-grammar (= BOTH EITHER NOT_B) on MROWS restricted
strictly to ACTIVE-NAMES (§5.3 #3, §12.2 #1 & #4, §14.7)."
  (when (and (>= (length mrows) 8) (cdr (remove-duplicates (mapcar #'cdr mrows))))
    (let* ((varying (loop for nm in active-names for k from 0
                          when (cdr (remove-duplicates (mapcar (lambda (r) (nth k (car r))) mrows)))
                            collect (cons k nm)))
           (mtask (and varying
                       (make-task :name (entry-name entry)
                                  :params (mapcar (lambda (kn) (var (cdr kn) :bool)) varying)
                                  :returns :bool
                                  :rows (loop for (ins . out) in mrows
                                              collect (cons (loop for (k) in varying collect (nth k ins)) out))))))
      (when mtask
        (let ((prog (bb-ask-self *blackboard* mtask
                                 :budget meta-budget :ledger ledger :charge-kind :reflect
                                 :grammar '(= both either not_b)
                                 :constants '((:bool nil t))
                                 :library '() :vocabulary nil
                                 :use-evidence t :use-hora nil :use-hof nil :use-guards nil
                                 :inherit-parent nil)))
          (and prog (term->sexp prog)))))))

(defun guard-feat (feats sym)
  (nth (position sym *guard-feature-names* :test #'eq) feats))

(defun eval-guard-tier (entry obs ledger count)
  (multiple-value-bind (idxs names) (guard-feature-slice count)
    (multiple-value-bind (mrows risk killed) (quotient-guard-observations entry obs ledger idxs)
      (list :idxs idxs :names names :mrows mrows :risk risk :killed killed))))

(defun synthesize-within-dataset-guard (entry obs active-idxs active-names meta-budget ledger)
  "Synthesize a per-task (+ optional DOMAIN_LAWS) guard on the SAME_DATASET = T slice of OBS so
coincidence fallback never shortcuts within-dataset per-task guard learning (IRAE.md §14.7)."
  (let ((in-obs (remove-if-not (lambda (r) (guard-feat (car r) 'same_dataset)) obs)))
    (multiple-value-bind (m-in) (quotient-guard-observations entry in-obs ledger active-idxs)
      (run-guard-meta-task entry m-in active-names meta-budget ledger))))

(defun guard-positives-always-have-p (obs sym)
  "True when OBS has >= 1 positive row and every positive row satisfies Boolean feature SYM."
  (let ((pos (remove-if-not (lambda (r) (plusp (cdr r))) obs)))
    (and pos (every (lambda (r) (guard-feat (car r) sym)) pos))))

(defun collect-exp-guard-probe-roots (entry labeled-roots)
  "Resolve concrete (RP POS-P OP ACOLS) tuples matching ENTRY's dominant positive concrete signature."
  (let ((resolved '()))
    (dolist (item labeled-roots)
      (let* ((rp (car item))
             (pos-p (and (cdr item) t))
             (n (and rp (problem-n rp))))
        (when (and n (plusp n))
          (multiple-value-bind (op acols) (resolve-entry-probe-call rp entry n)
            (when (and op (<= 1 (op-arity op) 2))
              (push (list rp pos-p op acols) resolved))))))
    (let* ((pos-hit (find-if #'second resolved))
           (atypes (and pos-hit (op-args (third pos-hit))))
           (rtype (and pos-hit (op-res (third pos-hit)))))
      (when (and atypes rtype)
        (let ((same (remove-if-not (lambda (r)
                                     (and (equal atypes (op-args (third r)))
                                          (equal rtype (op-res (third r)))))
                                   (nreverse resolved))))
          (when (and (some #'second same) (some (complement #'second) same))
            (values same atypes rtype)))))))

(defun synthesize-experiment-guard (entry labeled-roots meta-budget ledger)
  "Self-referential :SELF guard synthesis over DEFOP EXPERIMENT: when the 18 fixed Booleans
cannot separate ENTRY's positive vs. negative roots, synthesize an executable behavioral probe
(:EXP-GUARD ((OP_FN ...) (PROBE_X0 ...) (FUEL :INT)) BODY) that invokes (EXPERIMENT OP_FN ...)
under metered sub-fuel and inspects its (OUTCOME (STATUS-CODE SPENT)) result (§4.1, §5.3)."
  (when (or (not (<= 1 (length (entry-params entry)) 2))
            (some (lambda (sp) (fn-type-p (second sp))) (entry-params entry))
            (< meta-budget 8000))
    (return-from synthesize-experiment-guard nil))
  (multiple-value-bind (matched atypes rtype) (collect-exp-guard-probe-roots entry labeled-roots)
    (unless matched (return-from synthesize-experiment-guard nil))
    (let* ((op-ftype (fn-type atypes rtype))
           (params (append (list (var 'op_fn op-ftype))
                           (loop for tp in atypes for k from 0
                                 collect (var (intern (format nil "PROBE_X~d" k) '#:lisploop2) tp))
                           (list (var 'fuel :int))))
           (rows '()))
      (dolist (item matched)
        (destructuring-bind (rp pos-p op acols) item
          (let ((fnv (make-fnval (op-name op) (op-arity op) (op-fn op)))
                (take (min 2 (problem-n rp))))
            (dotimes (r take)
              (let ((args (mapcar (lambda (c) (svref c r)) acols)))
                (unless (some #'status-p args)
                  (push (cons (append (list fnv) args (list 400)) pos-p) rows)))))))
      (setf rows (nreverse rows))
      (when (> (length rows) 12) (setf rows (subseq rows 0 12)))
      (when (and (>= (length rows) 4)
                 (some #'cdr rows) (some (complement #'cdr) rows))
        (let* ((etask (make-task :name (intern (format nil "EXP_GUARD_~a" (entry-name entry)) '#:lisploop2)
                                 :params params :returns :bool :rows rows))
               (g-ops (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*)))
                                     '(experiment left right = < length try both either not_b)))
               (prog (bb-ask-self *blackboard* etask
                                  :budget (min 35000 meta-budget) :ledger ledger :charge-kind :reflect
                                  :grammar g-ops
                                  :constants '((:int 0 1 2) (:bool nil t))
                                  :library '() :vocabulary nil
                                  :max-size 9 :use-evidence nil :use-hora nil
                                  :use-hof nil :use-guards nil :inherit-parent nil
                                  :tags '(:why :self-experiment))))
          (when (and prog (member 'experiment (term-operators prog) :test #'eq))
            (let* ((pspecs (mapcar (lambda (v) (list (term-head v) (term-type v))) params))
                   (gsexp (list :exp-guard pspecs (term->sexp prog)))
                   (gfn (compile-entry-guard-sexp gsexp)))
              (when (and gfn
                         (every (lambda (item)
                                  (let ((*spent* 0) (*fuel* 10000))
                                    (eq (second item)
                                        (eval-exp-guard-on-root (first item) entry gsexp gfn))))
                                matched))
                gsexp))))))))

(defun synthesize-guard-for-entry (entry obs meta-budget ledger &optional allow-sleep-p labeled-roots)
  "3-tier non-shortcutting guard synthesis on multiplicity-quotiented :PROBLEMS rows (IRAE.md §5.3 #3,
§14.7; docs/v2_kernel_assessment_and_experiments.md §7.2):
   1. Try 16 per-task structural/behavioral features first;
   2. Add downstream laws.lisp DOMAIN_LAWS only when it strictly resolves a Tier-1 bucket collision;
   3. Add SAME_DATASET when Tier 1+2 leave unseparated cross-dataset Minton drag;
   4. DEFOP EXPERIMENT :SELF Fallback: when the 18 fixed Booleans collide positive & negative roots
      (yielding FALSE or NIL), synthesize an executable (:EXP-GUARD ...) probe over DEFOP EXPERIMENT;
   5. Minton Fallback Gate: install conservative SAME_DATASET guard or quarantine in :L2."
  (let* ((n1 (length *task-guard-feature-names*))
         (t1 (eval-guard-tier entry obs ledger n1)))
    (when (< (length (getf t1 :mrows)) 8)
      (let ((eg (and labeled-roots (synthesize-experiment-guard entry labeled-roots meta-budget ledger))))
        (return-from synthesize-guard-for-entry (and eg (install-entry-guard entry eg)))))
    (multiple-value-bind (gain tax) (entry-guard-tariff entry)
      (let* ((t2 (eval-guard-tier entry obs ledger (1+ n1)))
             (use-laws-p (or (< (getf t2 :killed) (getf t1 :killed))
                             (>= (- (getf t1 :risk) (getf t2 :risk)) (* 2d0 tax))))
             (cur (if use-laws-p t2 t1))
             (t3 (eval-guard-tier entry obs ledger (length *guard-feature-names*)))
             (use-ds-p (or (< (getf t3 :killed) (getf cur :killed))
                           (>= (- (getf cur :risk) (getf t3 :risk)) gain)))
             (eff-m (getf (if use-ds-p t3 cur) :mrows)))
        (when (and allow-sleep-p (notany #'cdr eff-m))
          (let ((eg (and labeled-roots
                         (synthesize-experiment-guard entry labeled-roots (min 35000 meta-budget) ledger))))
            (return-from synthesize-guard-for-entry
              (install-entry-guard entry (or eg 'false)))))
        (let ((gsexp
                (if (not use-ds-p)
                    (run-guard-meta-task entry (getf cur :mrows) (getf cur :names) meta-budget ledger)
                    (let ((gw (synthesize-within-dataset-guard
                               entry obs (getf cur :idxs) (getf cur :names) meta-budget ledger)))
                      (if gw
                          (list 'both 'same_dataset gw)
                          (run-guard-meta-task entry (getf t3 :mrows) (getf t3 :names) meta-budget ledger))))))
          (when (and (null gsexp) labeled-roots)
            (setf gsexp (synthesize-experiment-guard entry labeled-roots (min 35000 meta-budget) ledger)))
          (cond (gsexp (install-entry-guard entry gsexp))
                ((and use-ds-p (entry-dataset entry))
                 (install-entry-guard entry
                                      (if (guard-positives-always-have-p obs 'exp_defined)
                                          '(both same_dataset exp_defined)
                                          'same_dataset)))
                ((>= (getf cur :risk) (* 2d0 gain))
                 (setf (entry-tier entry) :l2)
                 nil)))))))

(defun entry-type-active-on-root-p (e rp)
  "True when first-order ENTRY E's parameter types can instantiate over RP's carrier subtypes in OP-INSTANCES."
  (let ((carriers (list :int :bool)))
    (dolist (rt (cons (problem-type rp) (mapcar (lambda (lf) (term-type (car lf))) (problem-leaves rp))))
      (setf carriers (collect-type-parts rt carriers)))
    (every (lambda (sp)
             (let ((pt (second sp)))
               (and (not (fn-type-p pt))
                    (some (lambda (ct) (not (eq :fail (match-type pt ct nil)))) carriers))))
           (entry-params e))))

(defun entry-referenced-by-other-library-entry-p (name)
  (let ((used nil))
    (maphash (lambda (nm other)
               (when (and (not (eq nm name))
                          (member nm *library* :test #'eq)
                          (member name (entry-deps other) :test #'eq))
                 (setf used t)))
             (kernel-library-entries *kernel*))
    used))

(defun mark-entry-simp-keys-retired! (e)
  (let ((prog (parse-entry-program e t)))
    (when prog
      (let ((pnames (mapcar #'first (entry-params e)))
            (ptypes (mapcar #'second (entry-params e))))
        (setf (gethash (entry-simp-key prog pnames ptypes) (kernel-simp-bodies *kernel*)) :retired
              (gethash (entry-unfolded-simp-key prog pnames ptypes) (kernel-simp-bodies *kernel*)) :retired)))))

(defun ratify-entries-minton-on-record (entries record &key (grace 4000000))
  "Meter online Minton (saved - spent) utility across RECORD's derivation roots for prior-pass
reflected ENTRIES and stall-triggered WHY-PID mechanisms, reversibly demoting :L3 -> :L2 (with a
fresh :L2 probation meter) and retiring chronically negative :L2 entries to cold :L1 (when
referenced by dependent callers) or evicting & marking their SIMP keys :RETIRED (docs/multilevel_library_audit.md §3.3-3.4)."
  (when (and record (plusp (hash-table-count (record-roots record))))
    (multiple-value-bind (problems pcols) (derivation record)
      (let* ((np (space-n problems))
             (parent-col (column-named 'parent pcols))
             (ans-col (column-named 'answer pcols))
             (spent-col (column-named 'spent pcols))
             (ref-entries (remove-if-not (lambda (e)
                                           (and (eq :reflected (entry-note e))
                                                (not (eq :l1 (entry-tier e)))
                                                (member (entry-name e) *library* :test #'eq)))
                                         entries))
             (active-l3 (remove-if-not (lambda (e) (eq :l3 (entry-tier e))) ref-entries))
             (n-act (max 1 (length active-l3)))
             (n-roots 0)
             (tot-spent 0))
        (dotimes (rid np)
          (when (none-p (svref parent-col rid))
            (incf n-roots)
            (incf tot-spent (svref spent-col rid))))
        (let* ((mean-spent (floor tot-spent (max 1 n-roots)))
               (eff-grace (max grace (floor mean-spent 2)))
               (node-credit (max 150000 (floor mean-spent 8))))
          (when (or ref-entries (plusp (hash-table-count (record-messages record))))
            (dotimes (rid np)
              (when (none-p (svref parent-col rid))
                (let* ((rp (gethash rid (record-roots record)))
                       (minfo (gethash rid (record-messages record)))
                       (woken-ops (getf minfo :woken-ops))
                       (wake-spent (getf minfo :wake-spent))
                       (why-stages (getf minfo :why-stages))
                       (why-spent (or (getf minfo :why-spent) 0))
                       (ans (svref ans-col rid))
                       (fill (and (not (none-p ans)) (term-p ans) (first (term-args ans))))
                       (used-ops (and fill (term-operators fill)))
                       (rspent (svref spent-col rid)))
                  (when why-stages
                    (let ((per-stage (max 500 (floor (max 0 why-spent) (max 1 (length why-stages))))))
                      (dolist (st why-stages)
                        (unless (eq st :why-chart-scan)
                          (update-kernel-why-utility!
                           st
                           (if fill
                               (round (* (float node-credit 1d0)
                                         (max 2d0 (min 20d0 (base-term-size fill)))))
                               (- per-stage)))))))
                  (when rp
                    (dolist (e ref-entries)
                      (let* ((nm (entry-name e))
                             (woken-p (member nm woken-ops :test #'eq))
                             (awake-l3-p (and (eq :l3 (entry-tier e))
                                              (not woken-p)
                                              (or (not *use-scope-guards*)
                                                  (entry-admitted-on-root-p rp nm)))))
                        (cond ((member nm used-ops :test #'eq)
                               (let ((delta (max 1d0 (- (base-term-size fill) (term-size fill)))))
                                 (incf (entry-minton-utility e) (round (* (float node-credit 1d0) delta)))
                                 (when (and (eq :l2 (entry-tier e)) (>= (entry-minton-utility e) 0))
                                   (setf (entry-tier e) :l3))))
                              ((and woken-p (not (eq :hof (entry-origin e)))
                                    (entry-type-active-on-root-p e rp))
                               (let ((post-drag (max 0 (- rspent (or wake-spent 0)))))
                                 (decf (entry-minton-utility e)
                                       (floor post-drag (* 4 (max 1 (length woken-ops)))))))
                              ((and awake-l3-p (not (eq :hof (entry-origin e)))
                                    (entry-type-active-on-root-p e rp))
                               (decf (entry-minton-utility e) (floor rspent (* 4 n-act)))))))))))
            (dolist (e ref-entries)
              (cond ((and (eq :l3 (entry-tier e)) (< (entry-minton-utility e) (- eff-grace)))
                     (setf (entry-tier e) :l2
                           (entry-minton-utility e) 0))
                    ((and (eq :l2 (entry-tier e)) (< (entry-minton-utility e) (- (* 2 eff-grace))))
                     (let ((nm (entry-name e)))
                       (if (entry-referenced-by-other-library-entry-p nm)
                           (setf (entry-tier e) :l1)
                           (progn
                             (mark-entry-simp-keys-retired! e)
                             (setf *library* (remove nm *library* :test #'eq)
                                   entries (remove e entries :test #'eq))
                             (remhash nm (kernel-library-entries *kernel*)))))))))
          ;; Garbage-collect any :L1 cold helper whose last caller was itself retired/evicted.
          (loop with changed = t while changed do
            (setf changed nil)
            (dolist (e (copy-list entries))
              (when (and (eq :l1 (entry-tier e))
                         (not (entry-referenced-by-other-library-entry-p (entry-name e))))
                (let ((nm (entry-name e)))
                  (mark-entry-simp-keys-retired! e)
                  (setf *library* (remove nm *library* :test #'eq)
                        entries (remove e entries :test #'eq)
                        changed t)
                  (remhash nm (kernel-library-entries *kernel*))))))))))
  entries)

(defun probe-behaviorally-active-p (entry rp feats)
  (and (guard-feat feats 'exp_defined) (guard-feat feats 'exp_nonconst) (guard-feat feats 'exp_novel)
       (or (not (eq :hof (entry-origin entry)))
           (not (eq :fail (match-type (entry-returns entry) (problem-type rp) nil))))))

(defun task-root-guard-tag (e tk tag rids positive-fn)
  (and (cond ((not (eq tag :ask)) tag)
             (positive-fn (funcall positive-fn e tk))
             (t (member (task-name tk) rids)))
       t))

(defun real-guard-targets (e rids record rec-roots task-roots positive-fn use-tasks &optional ds-basis-p)
  (when use-tasks
    (return-from real-guard-targets
      (loop for (tk rp tag) in task-roots
            collect (cons rp (task-root-guard-tag e tk tag rids positive-fn)))))
  (when rec-roots
    (loop for rid in (sort (loop for k being the hash-keys of rec-roots collect k) #'<)
          for rp = (gethash rid rec-roots)
          for tag = (cond ((member rid rids) t)
                          ((and ds-basis-p (entry-dataset e)
                                (eq (problem-dataset rp) (entry-dataset e)))
                           :same-dataset-unseen)
                          ((record-root-solved-p record rid) nil)
                          (t :unsolved-other))
          unless (eq tag :same-dataset-unseen)
            collect (cons rp tag))))

(defun record-positive-guard-feats (feats pos-box obs &optional (pos-w 2))
  (push feats (car pos-box))
  (nconc (make-list pos-w :initial-element (cons feats 1)) obs))

(defun collect-real-guard-obs (e rw use-tasks basis-p pos-w ledger pos-box obs)
  "Label real training roots for scope-guard synthesis (IRAE.md §14.3 Defect 7, §14.6):
   - Every 0-positive out-of-domain bucket receives real-corpus negatives.
   - Multi-task corpus macros (POS-W = 6 vs. 1 corpus negative per solved non-winner) stay awake
     in their matching domain sub-buckets while sleeping across noisy/out-of-domain buckets;
     1-root Stage-0 / :LANDMARK basis primitives (BASIS-P = T, POS-W = 24) project complementary
     return shapes."
  (let* ((rp (car rw)) (tag (cdr rw))
         (qfib-p (entry-quotient-fiber-param-p e))
         (feats (problem-guard-features rp e ledger))
         (alt (and (eq tag t) basis-p (not qfib-p) (positive-output-projection-root rp))))
    (cond ((and (eq tag t)
                (or use-tasks basis-p (eq :hof (entry-origin e)) qfib-p
                    (guard-feat feats 'exp_defined)))
           (setf obs (record-positive-guard-feats feats pos-box obs pos-w))
           (if alt
               (record-positive-guard-feats (problem-guard-features alt e ledger) pos-box obs (max 2 (floor pos-w 2)))
               obs))
          ((and (null tag) qfib-p (not (entry-type-active-on-root-p e rp)))
           obs)
          ((or (and use-tasks (null tag))
               (not (and (guard-feat feats 'exp_defined) (guard-feat feats 'exp_nonconst))))
           (list* (cons feats 0) (cons feats 0) obs))
          ((null tag)
           (cons (cons feats 0) obs))
          (t obs))))

(defun collect-entry-guard-obs (e rids record rec-roots task-roots positive-fn ledger &optional ds-scoped-p)
  (let* ((obs '()) (pos-box (list '())) (labeled-roots '())
         (use-tasks (and task-roots (or (null rids) (symbolp (first rids)))))
         (basis-p (and (not use-tasks) (or (= 1 (length rids)) (eq :landmark (entry-origin e)))))
         (ds-basis-p (and basis-p ds-scoped-p))
         (pos-w (cond (use-tasks 2) (basis-p 24) (t 6))))
    (dolist (rw (real-guard-targets e rids record rec-roots task-roots positive-fn use-tasks ds-basis-p))
      (when (member (cdr rw) '(t nil) :test #'eq)
        (push (cons (car rw) (cdr rw)) labeled-roots))
      (setf obs (collect-real-guard-obs e rw use-tasks basis-p pos-w ledger pos-box obs)))
    (let* ((pos (car pos-box))
           (req-quot (and pos (> (* 2 (count-if (lambda (f) (guard-feat f 'leaf_quotient)) pos)) (length pos)))))
      (dolist (rp (make-domain-blind-contrast-roots e) (values (nreverse obs) (nreverse labeled-roots)))
        (let ((feats (problem-guard-features rp e ledger)))
          (cond ((not (and (probe-behaviorally-active-p e rp feats)
                           (or (not req-quot) (guard-feat feats 'leaf_quotient))))
                 (push (cons rp nil) labeled-roots)
                 (setf obs (list* (cons feats 0) (cons feats 0) obs)))
                ((null pos)
                 (push (cons rp t) labeled-roots)
                 (push (cons feats 1) obs))))))))

(defun infer-entry-dataset (entry rids rec-roots task-roots)
  "Infer single-dataset provenance when ENTRY's supporting RIDS all come from one tagged :DATASET;
shed to NIL (universal) whenever corroborated across >= 2 distinct datasets (IRAE.md §14.6)."
  (let ((dsets '()))
    (dolist (rid rids)
      (let* ((rp (if (and rec-roots (integerp rid))
                     (gethash rid rec-roots)
                     (second (find rid task-roots :key (lambda (tr) (task-name (first tr)))))))
             (ds (and rp (problem-dataset rp))))
        (when ds
          (pushnew ds dsets :test #'eq))))
    (cond ((null dsets) (entry-dataset entry))
          ((null (rest dsets)) (first dsets))
          (t nil))))

(defun record-has-multiple-datasets-p (rec-roots)
  "True when REC-ROOTS spans >= 2 distinct non-NIL :DATASET cohorts."
  (when rec-roots
    (let ((seen '()))
      (maphash (lambda (k rp)
                 (declare (ignore k))
                 (let ((ds (and rp (problem-dataset rp))))
                   (when ds (pushnew ds seen :test #'eq))))
               rec-roots)
      (not (null (rest seen))))))

(defun learn-scope-guards (entries &key record tasks positive-fn (meta-budget 150000) (ledger (make-ledger)))
  "Synthesize compiled Stage 4 behavioral & relational scope guards on :PROBLEMS for *LIBRARY* ENTRIES (§5.3, §12.2 #1)."
  (let* ((*search* (make-search-state :ledger ledger))
         (rec-roots (and record (record-roots record)))
         (multi-ds-p (record-has-multiple-datasets-p rec-roots))
         (task-roots (loop for it in tasks for tk = (if (consp it) (car it) it)
                           collect (list tk (root-problem tk (task-rows tk)) (if (consp it) (cdr it) :ask)))))
    (dolist (e entries entries)
      (let ((rids (and (listp (entry-work e)) (shiftf (entry-work e) nil))))
        (setf (entry-dataset e) (infer-entry-dataset e rids rec-roots task-roots))
        (let* ((ds-scoped-p (and multi-ds-p (not (null (entry-dataset e)))))
               (allow-sleep (and rec-roots (null task-roots)
                                 (or ds-scoped-p
                                     (and (not (= 1 (length rids)))
                                          (not (eq :landmark (entry-origin e))))))))
          (multiple-value-bind (obs labeled-roots)
              (collect-entry-guard-obs e rids record rec-roots task-roots positive-fn ledger ds-scoped-p)
            (synthesize-guard-for-entry e obs meta-budget ledger allow-sleep labeled-roots)))))))

(defun eval-task-batch-cost (tasks lib budget ledger)
  (let ((cells 0) (*library* lib) (*record* nil))
    (values (count :solved (mapcar (lambda (tk)
                                     (let ((out (solve-task tk :budget budget)))
                                       (charge ledger :reflect (outcome-work out))
                                       (incf cells (outcome-work out))
                                       (outcome-status out)))
                                   tasks))
            cells)))

(defun vet-entries-counterfactually (entries tasks &key (budget 1000000) (ledger (make-ledger)))
  (let* ((cand-names (mapcar #'entry-name entries))
         (base-lib (remove-if (lambda (nm) (member nm cand-names :test #'eq)) *library*))
         (active (copy-list entries)))
    (multiple-value-bind (cur-solved cur-cells)
        (eval-task-batch-cost tasks (append base-lib (mapcar #'entry-name active)) budget ledger)
      (dolist (e entries (values active ledger))
        (let ((without (remove e active :test #'eq)))
          (multiple-value-bind (wo-solved wo-cells)
              (eval-task-batch-cost tasks (append base-lib (mapcar #'entry-name without)) budget ledger)
            (when (and (>= wo-solved cur-solved) (<= wo-cells cur-cells))
              (setf active without cur-solved wo-solved cur-cells wo-cells
                    *library* (remove (entry-name e) *library* :test #'eq)))))))))

(defvar *vet-entries-fn* #'vet-entries-counterfactually)

(defun install-reflected-state (entries policy clear synthesize-guards guard-tasks vtasks vbudget ledger)
  (if clear (clear-reflection))
  (maphash (lambda (k v) (setf (gethash k (kernel-route-policy *kernel*)) v)) policy)
  (mapc #'define-entry entries)
  (when synthesize-guards
    (learn-scope-guards entries :record (car guard-tasks) :tasks (cdr guard-tasks) :ledger ledger))
  (when (car guard-tasks)
    (ratify-entries-minton-on-record entries (car guard-tasks)))
  (mapc (lambda (e) (setf (entry-work e) nil)) entries)
  (if (and vtasks *vet-entries-fn*)
      (funcall *vet-entries-fn* entries vtasks :budget vbudget :ledger ledger)
      entries))

;;; --- Stage 3: Active X5 Inter-Pass Hora Subspace & Delta Residual Synthesis
;;;     (docs/plan_v2c.md §§2.8, 7.5 X5; IRAE.md §14.3 Defects 3-6, §14.4, §14.6) ---

(defun keep-hora-subspace-param-p (v scol)
  (not (and (char= #\% (char (symbol-name (term-head v)) 0))
            (member (type-kind (term-type v)) '(:int :bool :gf))
            (not (non-constant-col-p scol)))))

(defun filter-hora-subspace-inputs (params scols)
  (let ((kparams '()) (kcols '()))
    (loop for v in params for sc in scols
          when (keep-hora-subspace-param-p v sc)
            do (push v kparams) (push sc kcols))
    (if kparams
        (values (nreverse kparams) (nreverse kcols))
        (values params scols))))

(defun solve-hora-subspace-task (name params cols rtype y-col mask sub-budget ledger)
  "Restrict (COLS -> Y-COL) strictly to (SUBSPACE S MASK) and solve on the shrunk rows; full-table
Kraft MDL and rival disambiguation are enforced on the assembled program by VERIFY-AND-UPGRADE-HORA-ROOT."
  (when (and y-col (plusp sub-budget))
    (multiple-value-bind (sub-sp sub-map)
        (subspace (make-space (length y-col) :name :hora-full) mask :name :hora-sub)
      (when (plusp (space-n sub-sp))
        (multiple-value-bind (kparams scols)
            (filter-hora-subspace-inputs params (mapcar (lambda (c) (reindex sub-map c)) cols))
          (let* ((sy (reindex sub-map y-col))
                 (in-rows (loop for r below (space-n sub-sp)
                                collect (mapcar (lambda (c) (svref c r)) scols)))
                 (tk (make-task :name name :params kparams :returns rtype
                                :rows (map 'list #'cons in-rows sy))))
            (values (bb-ask-self *blackboard* tk
                                 :budget sub-budget :ledger ledger :charge-kind :reflect
                                 :library *library* :vocabulary *vocabulary*
                                 :use-evidence nil :use-hora nil
                                 :use-hof *use-hof-routes* :use-guards *use-scope-guards*
                                 :use-erlangen *use-erlangen-sorts*
                                 :use-object-spaces *use-object-spaces*
                                 :check-rivals nil :probes 0))))))))

(defun build-hora-care-mask (diff-mask y-col patch-col)
  "Build the care-mask for Boolean guard synthesis: DIFF-MASK rows require T; non-DIFF rows where
PATCH-COL != Y-COL require NIL; rows where PATCH-COL == Z-COL == Y-COL are omitted as don't-cares."
  (when (and patch-col (= (length patch-col) (length y-col)))
    (let* ((n (length y-col)) (care (make-array n :initial-element nil)) (need-false nil))
      (dotimes (i n (values t care need-false))
        (let ((same-p (cell= (svref patch-col i) (svref y-col i))))
          (cond ((svref diff-mask i)
                 (unless same-p (return nil))
                 (setf (svref care i) t))
                ((not same-p)
                 (setf (svref care i) t need-false t))))))))

(defun synthesize-hora-subspace-if (params cols rtype y-col z-col zvar budget ledger)
  "Synthesize a sparse repair (IF GUARD PATCH ZVAR) by solving PATCH strictly on the disagreeing
SUBSPACE (2 <= |S_diff| <= |S|/2, rejecting 1-point memorization; IRAE.md §12.4 Hole 5, §14.6)
and solving Boolean DIP separator GUARD on the care-mask SUBSPACE."
  (let* ((n (length y-col))
         (diff (map 'simple-vector (lambda (y z) (not (cell= y z))) y-col z-col))
         (ndiff (count t diff)))
    (when (and (>= ndiff 2) (<= (* 2 ndiff) n) (plusp budget))
      (let* ((patch (solve-hora-subspace-task 'hora_patch params cols rtype y-col diff
                                              (floor budget 2) ledger))
             (pcol (and patch
                        (bb-ask-experiment *blackboard* patch (make-space n :name :hora-eval)
                                           (mapcar (lambda (v c) (cons (term-head v) c)) params cols)
                                           :fuel 4000 :ledger ledger :persist nil))))
        (multiple-value-bind (ok care need-g) (build-hora-care-mask diff y-col pcol)
          (cond ((not ok) nil)
                ((not need-g) patch)
                (t (let ((guard (solve-hora-subspace-task 'hora_guard params cols :bool diff care
                                                          (floor budget 2) ledger)))
                     (and guard (app 'if guard patch zvar))))))))))

(defun hora-seq-elem-reading (tm ivar)
  (if (and (eq :app (term-kind tm)) (eq 'tabulate (op-name (term-head tm)))
           (eq :lam (term-kind (second (term-args tm)))))
      (let ((fn (second (term-args tm))))
        (values (first (term-args tm))
                (substitute-free (term-body fn) (list (cons (first (term-head fn)) ivar)))))
      (values (app 'length tm) (app 'at tm ivar))))

(defun fresh-hora-zvar (prefix type params)
  "Return a fresh Hora parameter (VAR SYM TYPE) named PREFIX, PREFIX_1, ... disjoint from PARAMS."
  (let ((taken (mapcar #'term-head params)))
    (loop for k from 0
          for sym = (intern (if (zerop k) prefix (format nil "~a_~d" prefix k)) '#:lisploop2)
          unless (member sym taken :test #'eq)
            return (var sym type))))

(defun hora-axis-elem-params (base-params base-cols lengths home idx-col ivar depth esubst)
  "Reindex BASE-PARAMS/BASE-COLS along HOME and append element projection leaves %XE_D_K = (AT XS IVAR)
for any sequence parameter matching LENGTHS at explosion axis DEPTH, cutting inner patch/guard AST
depth by 2 levels per container rank (IRAE.md §14.6, Appendix A.3)."
  (let ((nparams '()) (ncols '()) (nsubst esubst))
    (loop for v in base-params for c in base-cols for k from 0
          for pc = (reindex home c) do
      (push v nparams) (push pc ncols)
      (when (and (seq-type-p (term-type v))
                 (every (lambda (s l) (= (length s) l)) c lengths))
        (let* ((ev (fresh-hora-zvar (format nil "%XE~d_~d" depth k)
                                    (second (term-type v))
                                    (append base-params nparams)))
               (v-ast (or (cdr (assoc v esubst :test #'eq)) v)))
          (push ev nparams)
          (push (element-column pc idx-col) ncols)
          (push (cons ev (app 'at v-ast ivar)) nsubst))))
    (values (nreverse nparams) (nreverse ncols) nsubst)))

(defun hora-finish-axis-subspace (nparams ncols nsubst len-tm m1-elem ivar etp y-elem z-elem budget ledger)
  (let* ((zvar (fresh-hora-zvar "%ZH" etp nparams))
         (epatch (synthesize-hora-subspace-if (append nparams (list zvar))
                                              (append ncols (list z-elem))
                                              etp y-elem z-elem zvar budget ledger)))
    (when epatch
      (let ((clean-ep (substitute-free epatch nsubst)))
        (values clean-ep
                (reflect-simp-normalize
                 (app 'tabulate len-tm
                      (lam (list ivar)
                           (substitute-free clean-ep (list (cons zvar m1-elem)))))))))))

(defun try-hora-exploded-subspace (cur-sp base-params base-cols esubst m1 target zcol rtype
                                   reserved budget ledger depth)
  "Recursively explode equal-length (:SEQ ...) axes (up to 2 axes) down to element subspaces,
attempting deeper cell-level sparse SUBSPACE + DIP guard repair first and falling back to outer
row subspace repair (IRAE.md §14.3 Defects 3 & 5, §14.6, Appendix A.3)."
  (when (and (seq-type-p rtype) (plusp budget) (<= depth 1)
             (every (lambda (y z) (= (length y) (length z))) target zcol))
    (let* ((lengths (map 'simple-vector #'length target))
           (etp (second rtype))
           (ivar (first (fresh-binders '(:int) depth reserved))))
      (multiple-value-bind (pos-sp home idx-col) (explode cur-sp lengths :name :hora-pos)
        (when (plusp (space-n pos-sp))
          (multiple-value-bind (ax-params ax-cols nsubst)
              (hora-axis-elem-params base-params base-cols lengths home idx-col ivar depth esubst)
            (multiple-value-bind (len-tm m1-elem) (hora-seq-elem-reading m1 ivar)
              (let ((y-elem (element-column (reindex home target) idx-col))
                    (z-elem (element-column (reindex home zcol) idx-col))
                    (nparams (append ax-params (list ivar)))
                    (ncols (append ax-cols (list idx-col))))
                (multiple-value-bind (raw-ep composed-inner)
                    (try-hora-exploded-subspace pos-sp nparams ncols nsubst m1-elem y-elem z-elem
                                                etp (cons (term-head ivar) reserved) budget ledger (1+ depth))
                  (if composed-inner
                      (values raw-ep (reflect-simp-normalize (app 'tabulate len-tm (lam (list ivar) composed-inner))))
                      (hora-finish-axis-subspace nparams ncols nsubst len-tm m1-elem ivar
                                                 etp y-elem z-elem budget ledger)))))))))))

(defun try-hora-pos-subspace (rp pvars m1 target zcol rtype budget ledger)
  "Explode equal-length sequence Hora near-misses across 1..2 container axes, synthesize sparse
SUBSPACE repair + DIP guard, and fuse under standard binders V0, V1 (IRAE.md §14.3 Defects 3 & 5, §14.6)."
  (try-hora-exploded-subspace (problem-space rp) pvars
                              (mapcar (lambda (v) (cdr (assoc v (problem-leaves rp) :test #'eq))) pvars)
                              '() m1 target zcol rtype (mapcar #'term-head pvars) budget ledger 0))

(defun compute-hora-delta-col (target zcol rtype)
  (cond ((eq rtype :int)
         (map 'simple-vector #'- target zcol))
        ((and (equal rtype '(:seq :int))
              (every (lambda (y z) (= (length y) (length z))) target zcol))
         (map 'simple-vector (lambda (y z) (map 'simple-vector #'- y z)) target zcol))))

(defun compose-hora-delta-solution (m1 rprog zvar pvars rtype)
  (let ((rtm (substitute-free rprog (list (cons zvar m1)))))
    (cond ((eq rtype :int)
           (reflect-simp-normalize (app '+ m1 rtm)))
          ((equal rtype '(:seq :int))
           (let ((ivar (first (fresh-binders '(:int) 0 (mapcar #'term-head pvars)))))
             (multiple-value-bind (len-tm m1-elem) (hora-seq-elem-reading m1 ivar)
               (multiple-value-bind (rlen r-elem) (hora-seq-elem-reading rtm ivar)
                 (declare (ignore rlen))
                 (reflect-simp-normalize
                  (app 'tabulate len-tm (lam (list ivar) (app '+ m1-elem r-elem)))))))))))

(defun hora-probe-defined-enough-p (composed probes ledger)
  "Require <= 10% probe faults across PROBES, rejecting hardcoded out-of-bounds dimension indices
on small boundary grids without magic integer-constant thresholds while allowing occasional random
zero-divisor probes on arithmetic tasks (IRAE.md §14.7)."
  (let ((faults (loop for env in probes
                      count (multiple-value-bind (val spent) (run-term composed env :fuel 100000)
                              (when ledger (charge ledger :reflect spent))
                              (status-p val)))))
    (<= (* 10 faults) (max 1 (length probes)))))

(defun hora-candidate-sound-on-probes-p (composed rtask &optional ledger)
  (let* ((eff-ledger (or ledger (ledger-in-hand) (make-ledger)))
         (*search* (make-search-state :ledger eff-ledger
                                      :alternates (and *search* (search-alternates *search*))))
         (probes (task-probe-rows rtask 120)))
    (and (hora-probe-defined-enough-p composed (subseq probes 0 (min 64 (length probes))) eff-ledger)
         (null (find-rival composed rtask probes :rows (task-rows rtask))))))

(defun mark-record-hora-upgrade (record rid composed rtype)
  (when record
    (remhash rid (record-stepping record))
    (let ((prows (record-problems record)))
      (when (< -1 rid (length prows))
        (let ((prow (aref prows rid)))
          (setf (svref prow 6) 1
                (svref prow 7) (app '= composed (wanted rtype))
                (svref prow 12) 0))))))

(defun verify-and-upgrade-hora-root (record rid rp pvars in-base rtype target m1 rprog composed &optional ledger)
  "Verify exact row fit, ambient Kraft gain strictly beating ROOT-LEAF-HORA-BASELINE, metered probe
definedness (rejecting out-of-bounds hardcoded dimension constants), and rival disambiguation before
upgrading RID in RECORD (IRAE.md §14.3 Defects 4 & 6, §14.7)."
  (when (and composed rprog (null (term-holes composed))
             (subsetp (term-variables composed) pvars :test #'eq))
    (let* ((id-p (eq :var (term-kind m1)))
           (ds-nm (problem-dataset rp))
           (rtask (make-task :name 'hora_verify :params pvars :returns rtype
                             :dataset ds-nm :rows (map 'list #'cons in-base target)))
           (nbits (let ((*names-in-scope* (scope-names)))
                     (min (name-bits rp composed)
                          (+ (if id-p 4d0 2d0) (name-bits rp m1) (name-bits rp rprog)))))
           (margin (if id-p 6d0 2d0)))
      (when (and (< nbits (- (root-leaf-hora-baseline rp) margin))
                 (fits-rows-p composed rtask (task-rows rtask))
                 (hora-candidate-sound-on-probes-p composed rtask ledger))
        (mark-record-hora-upgrade record rid composed rtype)
        composed))))

(defun eval-hora-stone-zcol (rp m1 pvars ledger)
  (when (and m1 (problem-target rp) pvars (values-only-p (problem-target rp)))
    (let* ((vcols (loop for (tm . col) in (problem-leaves rp)
                        when (eq :var (term-kind tm)) collect (cons (term-head tm) col)))
           (zcol (bb-ask-experiment *blackboard* m1 (problem-space rp) vcols
                                    :subkind :experiment :fuel 8000 :ledger ledger :persist nil)))
      (and (values-only-p zcol) (not (col= (problem-target rp) zcol)) zcol))))

(defun try-hora-row-or-delta (record rid rp pvars in-base rtype target m1 zcol budget ledger)
  (let* ((zvar (fresh-hora-zvar "%Z_HORA" rtype pvars))
         (params (append pvars (list zvar)))
         (cols (append (mapcar (lambda (v) (cdr (assoc v (problem-leaves rp) :test #'eq))) pvars)
                       (list zcol)))
         (dcol (compute-hora-delta-col target zcol rtype))
         (rbud (if dcol (floor (* 2 budget) 3) budget))
         (rpatch (synthesize-hora-subspace-if params cols rtype target zcol zvar rbud ledger))
         (rcomp (and rpatch (reflect-simp-normalize (substitute-free rpatch (list (cons zvar m1)))))))
    (or (verify-and-upgrade-hora-root record rid rp pvars in-base rtype target m1 rpatch rcomp ledger)
        (when dcol
          (let* ((all-t (make-array (length dcol) :initial-element t))
                 (dprog (solve-hora-subspace-task 'hora_delta params cols rtype dcol all-t
                                                  (- budget rbud) ledger))
                 (dcomp (and dprog (compose-hora-delta-solution m1 dprog zvar pvars rtype))))
            (verify-and-upgrade-hora-root record rid rp pvars in-base rtype target m1 dprog dcomp ledger))))))

(defun run-hora-root-repair (record rid rp m1 budget ledger)
  (let* ((*blackboard* (or *blackboard* (make-blackboard :depth 0)))
         (pvars (and rp (loop for (tm) in (problem-leaves rp) when (eq :var (term-kind tm)) collect tm)))
         (zcol (and m1 (plusp budget) (eval-hora-stone-zcol rp m1 pvars ledger))))
    (when rp (bb-publish-problem-scale-nouns! *blackboard* rp))
    (when zcol
      (let* ((target (problem-target rp)) (rtype (problem-type rp))
             (in-base (loop for r below (problem-n rp)
                            collect (mapcar (lambda (v)
                                              (svref (cdr (assoc v (problem-leaves rp) :test #'eq)) r))
                                            pvars)))
             (pbud (if (seq-type-p rtype) (floor (* 2 budget) 3) 0)))
        (or (multiple-value-bind (epatch ecomp)
                (try-hora-pos-subspace rp pvars m1 target zcol rtype pbud ledger)
              (verify-and-upgrade-hora-root record rid rp pvars in-base rtype target m1 epatch ecomp ledger))
            (try-hora-row-or-delta record rid rp pvars in-base rtype target m1 zcol
                                   (- budget pbud) ledger))))))

(defun attempt-live-hora-root-repair (rp m1 budget ledger)
  "Attempt live intra-task SUBSPACE + DIP-guard Hora repair on unsolved root RP within RP's own
search budget LEDGER (IRAE.md §14.4, §14.5 PC-2/PC-4, §14.6, Appendix A.3)."
  (run-hora-root-repair nil -1 rp m1 budget ledger))

(defun attempt-one-hora-root-residual (record rid stone budget ledger)
  (let ((rp (gethash rid (record-roots record))))
    (when (and rp (not (record-root-solved-p record rid)))
      (run-hora-root-repair record rid rp (getf stone :term) budget ledger))))

(defun solve-hora-residual-tasks (record &key (budget 300000) (max-tasks 20) (ledger (make-ledger)))
  "Turn persisted unsolved :HORA near-misses Z = M_1(X) in RECORD into active SUBSPACE + DIP-guard
and fused-delta residual synthesis tasks, upgrading verified rival-checked whole-task compositions
in RECORD so reflection bootstraps deeper multi-stage abstractions (plan_v2c.md §7.5 X5;
docs/information_routing_and_experimentation.md §14.3 Defects 3-6, §14.4, §14.6)."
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

(defun reflect-message-policy (record &key (budget 20000) (ledger (make-ledger)))
  "Self-referential reflection directly over (RECORD-MESSAGES-SPACE RECORD): synthesize an executable
pre-call Boolean classifier over (SUBKIND ROWS BITS) predicting productive diagnostic :QUESTIONs
and install it on (KERNEL-MESSAGE-POLICY *KERNEL*) to govern future WHY-PID episodes."
  (when (and record (plusp (hash-table-count (record-messages record))))
    (multiple-value-bind (msp mcols) (record-messages-space record)
      (let* ((n (space-n msp))
             (diag-codes (mapcar #'subkind-code '(:self :cegis :near-chart-hora :why-fiber-sep :why-obs)))
             (kc (column-named 'kind mcols))
             (sc (column-named 'subkind mcols))
             (rc (column-named 'rows mcols))
             (bc (column-named 'bits mcols))
             (oc (column-named 'outcome mcols))
             (solc (column-named 'root_solved mcols))
             (keep (loop for i below n
                         when (and (zerop (svref kc i))
                                   (member (svref sc i) diag-codes :test #'=))
                           collect i)))
        (when (>= (length keep) 6)
          (let* ((m (length keep))
                 (idx (coerce keep 'simple-vector))
                 (sub-sp (make-space m :name :diag-messages))
                 (sub-cols (list (cons (var 'subkind :int) (reindex idx sc))
                                 (cons (var 'rows :int) (reindex idx rc))
                                 (cons (var 'bits :int) (reindex idx bc))))
                 (outs (loop for i in keep collect (and (= 1 (svref oc i)) (svref solc i) t)))
                 (npos (count t outs))
                 (nneg (- m npos)))
            (when (and (>= npos 2) (>= nneg 2))
              (let ((tm (synthesize-message-space-classifier
                         sub-sp sub-cols '(subkind rows bits) outs
                         :budget budget :ledger ledger)))
                (when (and tm (not (eq :const (term-kind tm))))
                  (let ((fn (ignore-errors (compile-term-fn tm '(subkind rows bits)))))
                    (when fn
                      (setf (kernel-message-policy *kernel*)
                            (list :term tm :sexp (term->sexp tm) :fn fn
                                  :features '(subkind rows bits))))))))))))))

(defun reflect-record (record &key (min-tasks 2) (au-min-tasks 3) (max-landmarks 16)
                                (max-skeletons 12) (prior-cells 50000) (synthesize-guards t) guard-tasks
                                validation-tasks (validation-budget 1000000)
                                solve-residuals (residual-budget 300000) (max-residuals 20)
                                (discover-laws t) (discover-datasets t) (install t) (clear t))
  "Run offline store reflection over RECORD on one unified learning ledger: discover dataset
conservation laws from DERIVATION's :PROBLEMS space, discover pre-reflection X6 laws over existing
*LIBRARY* ops, optionally solve X5 Hora SUBSPACE residual subproblems, extract and install learned
first-order and higher-order entries, synthesize 3-tier non-shortcutting scope guards, synthesize
a self-referential :MESSAGES admission policy, and discover X6 laws over newly installed entries."
  (let ((ledger (make-ledger))
        (probe-cache (make-hash-table :test 'equal))
        (pre-ref (remove-if-not #'op-reflected-p *library*)))
    (when discover-datasets
      (discover-dataset-laws record ledger))
    (when (and discover-laws pre-ref)
      (discover-x6-laws :scope (append *grammar* pre-ref) :ledger ledger))
    (when solve-residuals
      (solve-hora-residual-tasks record :budget residual-budget :max-tasks max-residuals :ledger ledger))
    (let ((policy (reflect-policy record :prior-cells prior-cells :ledger ledger))
          (entries (reflect-library-entries record :min-tasks min-tasks :au-min-tasks au-min-tasks
                                                   :max-entries max-landmarks :max-hof max-skeletons
                                                   :ledger ledger :probe-cache probe-cache)))
      (when install
        (setf entries (install-reflected-state entries policy clear synthesize-guards
                                               (cons record guard-tasks) validation-tasks
                                               validation-budget ledger))
        (reflect-message-policy record :ledger ledger)
        (when (and discover-laws entries)
          (discover-x6-laws :scope (append *grammar* (remove-if-not #'op-reflected-p *library*))
                            :ledger ledger)))
      (values entries (remove :hof entries :key #'entry-origin :test-not #'eq)
              policy (+ (record-work record) (ledger-total ledger))))))
