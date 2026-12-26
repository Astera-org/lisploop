(in-package #:lisploop2)

;;; The record of a search, as spaces of the store (plan section 7.4; claim_c_reflection_plan.md
;;; section 5 Phase 1.1; claim_c_audit.md section 6 Step 0 & section 9.5).
;;;
;;; While *RECORD* holds a RECORD, MAKE-PROBLEM adds each problem as it is posed and STEP-PROBLEM
;;; adds each step as it ends. DERIVATION gives what was written as two spaces.
;;;
;;; The problems: one row for each problem posed, in the order they were posed. This is the
;;; derivation space of the plan. Its columns:
;;;   parent       (:row problems)  the problem in whose step this one was posed. A root has none.
;;;   construct    (:term :bool)    how it was posed: the parent's requirement with the construct
;;;                                 chosen there in its hole. A root has none.
;;;   requirement  (:term :bool)    what it must make true: a term with holes
;;;   rows         :int             the rows of its space
;;;   context      :int             the size of its context: the number of its leaves
;;;   spent        :int             the work spent under it
;;;   classes      :int             the classes that were stored during its steps: the sum of
;;;                                 CLASSES over them, gathered along the map PROBLEM
;;;   outcome      :int             0 the search ended with it still open, 1 solved, 2 every route
;;;                                 came to an end, 3 closed as not determined by its rows
;;;   answer       (:term :bool)    the requirement with the accepted term in its hole. An
;;;                                 unsolved problem has none.
;;;   bits         :int             the bits of the best description of its wanted column: the
;;;                                 best one found without an answer, less the evidence of the
;;;                                 answer once there is one. A problem without a wanted column
;;;                                 has none.
;;;   path         :int             its coded parent (construct . hole) chain in RECORD-PATHS (0 at root)
;;;   sig          :int             universal type/arity and *VOCABULARY* word-invariant bitmask
;;;   reason       :int             why it closed, as its number in *REASON-NAMES*
;;;   winner       :int             the route that gave a solved problem its answer (*ROUTE-NAMES*), or NONE
;;;
;;; The steps: one row for each step of the scheduler, in the order the steps ended. The step of
;;; a problem contains the steps of the sub-problem that its route advanced, so the work of a
;;; search is the sum of SPENT over the steps of its root problem (and equally the sum of OWN over
;;; all steps). Its columns:
;;;   problem      (:row problems)  the problem it was a step of
;;;   route        :int             the route that was stepped, as its number in *ROUTE-NAMES*.
;;;                                 There is none where making the routes closed the problem.
;;;   predicted    :int             what the route said the step would cost. As for ROUTE.
;;;   spent        :int             what it cost (including any child steps inside it)
;;;   classes      :int             the classes stored during it
;;;   ended        :bool            true when the route had nothing left to try after it
;;;   own          :int             its step-exclusive cells: SPENT less direct child steps (Step 0)
;;;
;;; PARENT and PROBLEM are maps (store.lisp). PARENT is an endomap, and it is not total. A cell
;;; that has nothing to hold is NONE (values.lisp). It is not a fault: nothing failed there.

(defparameter *route-names*
  '(:leaf :tabulate :scan :fold :aggregate :aligned :select :where :index :tuple :project :law :skeleton :pullback :memo :hof :object :sample :scatter)
  "The names of the routes, in the order of their numbers in the record of a search. A new route
is added at the end, so that the others keep their numbers.")

(defparameter *reason-names*
  '(:solved :empty-fiber :word-refuted :underdetermined :cutoff)
  "Why a problem in :PROBLEMS closed or ended, in the order of its numbers in REASON.")

(defstruct record
  "What searches have written. LIVE and FRESH are the problems and the steps of the search in
hand, most recent first. SETTLE-RECORD turns them into rows of cells and adds those to PROBLEMS
and STEPS, after which the record no longer holds a problem or its banks."
  (live '()) (fresh '())
  (problems (make-array 0 :adjustable t :fill-pointer 0))
  (steps (make-array 0 :adjustable t :fill-pointer 0))
  (paths (make-array 1 :adjustable t :fill-pointer 1 :initial-element '()))
  (path-ids (let ((table (make-hash-table :test 'equal))) (setf (gethash '() table) 0) table))
  (roots (make-hash-table :test 'eql))
  ;; Per-root Hora near-misses and solved deterministic child coordinates persisted on unsolved
  ;; (:CUTOFF / exhausted) roots so inter-pass reflection and scope-guard learning harvest partial
  ;; stepping stones instead of discarding 100% of search work (IRAE.md §12.1 #3, §12.2 #1).
  (stepping (make-hash-table :test 'eql))
  (work 0))

(defun record-problem (p) (push p (record-live *record*)))

(defun record-step (p route predicted spent classes ended)
  (push (list p route predicted spent classes ended) (record-fresh *record*)))

(defun route-number (route)
  (let ((name (if (route-p route) (route-name route) route)))
    (or (position (if (consp name) (first name) name) *route-names*)
        (error "The route ~s has no number in *ROUTE-NAMES*" name))))

(defun intern-problem-path (p record)
  (let* ((chain (problem-path-chain p))
         (table (record-path-ids record)))
    (or (gethash chain table)
        (let ((id (length (record-paths record))))
          (vector-push-extend chain (record-paths record))
          (setf (gethash chain table) id)))))

(defun problem-reason-code (p)
  (position (cond ((problem-solution p) :solved)
                  ((problem-undetermined p) :underdetermined)
                  ((member (problem-reason p) '(:word-refuted :empty-fiber)) (problem-reason p))
                  ((and (problem-exhausted p) (zerop (problem-tries p))) :empty-fiber)
                  (t :cutoff))
            *reason-names*))

(defun problem-winner-code (p)
  (if (and (problem-solution p) (problem-winner p))
      (route-number (problem-winner p))
      *none*))

(defun pack-flags (flags &optional (offset 0))
  (let ((bits 0))
    (loop for flag in flags for k from offset when flag do (setf bits (logior bits (ash 1 k))))
    bits))

(defun word-invariant-bits (tsig lsig n j)
  "Universal word-homogeneity, non-zero-bucket, and IO-conservation bits for word J across N rows."
  (let* ((start (* j n)) (end (+ start n)))
    (when (find +other+ tsig :start start :end end) (return-from word-invariant-bits 0))
    (pack-flags (list (and (>= n 2) (= n (count (svref tsig start) tsig :start start :end end)))
                      (not (find 0 tsig :start start :end end))
                      (and lsig (not (mismatch tsig lsig :start1 start :end1 end :start2 start :end2 end))))
                (+ 12 (* 3 j)))))

(defun metered-col-sig (col type record)
  (multiple-value-bind (sig work) (column-signature *vocabulary* col type)
    (cond (record (incf (record-work record) work))
          (*search* (charge (search-ledger *search*) :label work)))
    sig))

(defun vocab-signature-bits (p target type n record)
  (unless (and *vocabulary* (plusp n) (member type (list :int (seq-of :int)) :test #'equal))
    (return-from vocab-signature-bits 0))
  (let* ((tsig (metered-col-sig target type record))
         (leaf (find-if (lambda (l)
                          (and (values-only-p (cdr l))
                               (member (term-type (car l)) (list type (seq-of :int)) :test #'equal)))
                        (problem-leaves p)))
         (lsig (and leaf (metered-col-sig (cdr leaf) (term-type (car leaf)) record)))
         (bits 0))
    (dotimes (j (min 6 (length (vocabulary-words *vocabulary*))) bits)
      (setf bits (logior bits (word-invariant-bits tsig lsig n j))))))

(defun problem-signature (p &optional record)
  "Universal type/arity and *VOCABULARY* word-invariant bitmask of (leaves, target); hand-picked
structural IO relation flags are omitted (claim_c_audit.md section 9.5)."
  (let* ((type (problem-type p)) (target (problem-target p))
         (has-target (and target (values-only-p target)))
         (seqs (mapcar #'cdr (sequence-leaves p)))
         (has-int (some (lambda (l) (and (values-only-p (cdr l)) (eq :int (term-type (car l)))))
                        (problem-leaves p)))
         (base (pack-flags (list has-target (eq type :int) (eq type :bool) (seq-type-p type)
                                 seqs (rest seqs) has-int))))
    (if has-target (logior base (vocab-signature-bits p target type (problem-n p) record)) base)))

(defun problem-cells (p &optional (record *record*))
  "The row of the problem P: its cells, in the order of the columns of the problems, without the
one that is computed from the steps."
  (let ((baseline (problem-baseline p)) (evidence (problem-evidence p)) (parent (problem-parent p)))
    (vector (or (and parent (problem-row parent)) *none*)
            (or (problem-construct p) *none*)
            (problem-requirement p)
            (problem-n p)
            (length (problem-leaves p))
            (problem-spent p)
            (cond ((problem-solution p) 1) ((problem-undetermined p) 3) ((problem-exhausted p) 2) (t 0))
            (if (problem-solution p) (solved-requirement p) *none*)
            (cond ((null baseline) *none*)
                  ((and (problem-solution p) evidence) (ceiling (- baseline evidence)))
                  (t (ceiling baseline)))
            (if record (intern-problem-path p record) 0)
            (problem-signature p record)
            (problem-reason-code p)
            (problem-winner-code p))))

(defun step-own-cells (step-problem step-spent parent-col)
  "For each step in :STEPS, its own cells: SPENT less the SPENT of direct child-problem steps
that completed inside it (claim_c_audit.md section 2, section 6 Step 0)."
  (let* ((ns (length step-spent))
         (own (make-array ns :initial-element 0))
         (unclaimed '()))
    (dotimes (s ns own)
      (let ((p (svref step-problem s)) (sub-sum 0) (rest '()))
        (dolist (u unclaimed)
          (if (eql p (svref parent-col (svref step-problem u)))
              (incf sub-sum (svref step-spent u))
              (push u rest)))
        (setf unclaimed (if (none-p (svref parent-col p))
                            (nreverse rest)
                            (cons s (nreverse rest)))
              (svref own s) (- (svref step-spent s) sub-sum))))))

(defun score-lifted-hora-stone (root rtm vcols leaf-cols base-bits record)
  (let ((target (problem-target root)) (rtype (problem-type root)))
    (multiple-value-bind (rcol outs-fk spents work)
        (run-experiment rtm (problem-space root) vcols :fuel 4000 :persist nil)
      (declare (ignore outs-fk spents))
      (cond (record (incf (record-work record) work))
            (*search* (charge (search-ledger *search*) :experiment work)))
      (when (and (values-only-p rcol) (non-constant-col-p rcol)
                 (not (col= target rcol))
                 (notany (lambda (lc) (col= rcol lc)) leaf-cols))
        (let* ((nbits (let ((*names-in-scope* (scope-names))) (name-bits root rtm)))
               (cbits (hora-correction-bits target rcol rtype t))
               (gain (- base-bits (+ nbits cbits))))
          (when (>= gain (max *min-hora-gain-bits* (* 0.20d0 base-bits)))
            gain))))))

(defun root-hora-context (root)
  (values (root-leaf-hora-baseline root)
          (loop for (v . col) in (context-variables root) collect (cons (term-head v) col))
          (loop for (tm . col) in (problem-leaves root)
                when (equal (problem-type root) (term-type tm)) collect col)))

(defun valid-lifted-hora-term-p (root rvars r rtm)
  (and (eq r root) rtm (null (term-holes rtm)) (<= 4 (term-size rtm) 28)
       (equal (term-type rtm) (problem-type root))
       (subsetp (term-variables rtm) rvars :test #'eq)))

(defun count-hora-cell-diffs (want have)
  (cond ((and (simple-vector-p want) (simple-vector-p have) (= (length want) (length have)))
         (let ((d 0) (tot 0))
           (loop for w across want for h across have do
             (multiple-value-bind (sd st) (count-hora-cell-diffs w h)
               (incf d sd) (incf tot st)))
           (values d tot)))
        ((and (consp want) (consp have) (= (length want) (length have)))
         (let ((d 0) (tot 0))
           (loop for w in want for h in have do
             (multiple-value-bind (sd st) (count-hora-cell-diffs w h)
               (incf d sd) (incf tot st)))
           (values d tot)))
        (t (values (if (cell= want have) 0 1) 1))))

(defun harvest-identity-hora-stone (root)
  "Fallback sparse-edit identity baseline M_1(X) = X_i when no non-identity near-miss compressed
better: requires >= 8 total cells, 2 <= diffs <= tot/3, and >= 20% Kraft gain over raw target bits
(docs/information_routing_and_experimentation.md §14.7)."
  (let* ((target (problem-target root)) (rtype (problem-type root))
         (raw-bits (column-bits target rtype))
         (best nil) (best-gain 0d0))
    (dolist (lf (problem-leaves root) best)
      (let ((tm (car lf)) (col (cdr lf)))
        (when (and (eq :var (term-kind tm)) (equal rtype (term-type tm))
                   (not (member tm (problem-hora-tried root) :test #'eq))
                   (values-only-p col) (not (col= target col)))
          (multiple-value-bind (diffs tot) (count-hora-cell-diffs target col)
            (when (and (>= tot 8) (>= diffs 2) (<= (* 3 diffs) tot))
              (let* ((nbits (let ((*names-in-scope* (scope-names))) (name-bits root tm)))
                     (cbits (hora-correction-bits target col rtype t))
                     (gain (- raw-bits (+ nbits cbits))))
                (when (and (>= gain (max *min-hora-gain-bits* (* 0.20d0 raw-bits)))
                           (> gain best-gain))
                  (setf best-gain gain
                        best (list :kind :hora :term tm :gain (round gain))))))))))))

(defun harvest-root-hora-stone (root live-problems record)
  "Lift the sharpest root or single-hole child Hora near-miss under unsolved ROOT and verify ambient
Kraft compression against ROOT-LEAF-HORA-BASELINE, falling back to a sparse-edit identity leaf M_1 = X_i
when appropriate (docs/plan_v2c.md §§2.7-2.8, 6.3; IRAE.md §12.2 #1, §14.7)."
  (when (and *use-hora-residuals* (problem-target root) (values-only-p (problem-target root)))
    (multiple-value-bind (base-bits vcols leaf-cols) (root-hora-context root)
      (let ((rvars (loop for (tm) in (problem-leaves root) when (eq :var (term-kind tm)) collect tm))
            (best nil) (best-gain 0d0))
        (dolist (p live-problems (or best (harvest-identity-hora-stone root)))
          (when (and (eq root (problem-root p)) (problem-best-hora p))
            (multiple-value-bind (r rtm) (lift-approx-to-root p (first (problem-best-hora p)))
              (let ((gain (and (not (member rtm (problem-hora-tried root) :test #'eq))
                               (valid-lifted-hora-term-p root rvars r rtm)
                               (score-lifted-hora-stone root rtm vcols leaf-cols base-bits record))))
                (when (and gain (> gain best-gain))
                  (setf best-gain gain
                        best (list :kind :hora :term rtm :gain (round gain))))))))))))

(defun ready-child-coord-stone (p root)
  (when (and (not (eq p root)) (eq root (problem-root p)))
    (cond ((problem-solution p)
           (values (problem-solution p) (or (problem-evidence p) 0)))
          ((and (problem-held p) (not (fit-strict (problem-held p))))
           (values (held-term p) (or (fit-evidence (problem-held p)) 0))))))

(defun harvest-root-coord-stones (root live-problems)
  "Collect up to 4 verified solved or confirmed non-strict held child coordinate terms (e.g. tuple
slots or tabulate lengths) under an unsolved ROOT so reflection preserves partial coordinate progress
even on :CUTOFF before parent finalization (IRAE.md §14.3 Defect 12, §14.6)."
  (let ((rvars (loop for (tm) in (problem-leaves root) when (eq :var (term-kind tm)) collect tm))
        (seen (make-hash-table :test 'eq))
        (stones '()))
    (dolist (p live-problems (subseq (sort stones #'> :key (lambda (s) (getf s :gain)))
                                     0 (min 4 (length stones))))
      (multiple-value-bind (sol ev) (ready-child-coord-stone p root)
        (when (and sol (not (gethash sol seen))
                   (> ev 4)
                   (<= 4 (term-size sol) 24)
                   (null (term-holes sol))
                   (let ((fvs (term-variables sol)))
                     (and fvs (subsetp fvs rvars :test #'eq))))
          (setf (gethash sol seen) t)
          (push (list :kind :coord :term sol :gain (round ev)) stones))))))

(defun settle-root-record-entry (p live record)
  (setf (gethash (problem-row p) (record-roots record))
        (%make-problem :space (problem-space p) :leaves (problem-leaves p)
                       :type (problem-type p) :target (problem-target p)
                       :dataset (problem-dataset p)))
  (when (null (problem-solution p))
    (let* ((hora (harvest-root-hora-stone p live record))
           (coords (harvest-root-coord-stones p live))
           (all (if hora (cons hora coords) coords)))
      (if all
          (setf (gethash (problem-row p) (record-stepping record)) all)
          (remhash (problem-row p) (record-stepping record))))))

(defun settle-record (record)
  "Turn the problems and the steps of the search in hand into rows of cells. A problem that an
earlier search wrote and this one stepped again has its row written again. On unsolved roots, also
lifts and persists verified Hora near-misses and solved child coordinate slots (IRAE.md §12.2 #1)."
  (let ((rows (record-problems record))
        (live (record-live record)))
    (dolist (p (reverse live))
      (setf (problem-row p) (length rows))
      (vector-push-extend nil rows))
    (dolist (step (reverse (record-fresh record)))
      (destructuring-bind (p route predicted spent classes ended) step
        (pushnew p live)
        (vector-push-extend (vector (problem-row p)
                                    (if route (route-number route) *none*)
                                    (if route predicted *none*)
                                    spent classes ended)
                            (record-steps record))))
    (dolist (p live)
      (setf (aref rows (problem-row p)) (problem-cells p record))
      (if (null (problem-parent p)) (settle-root-record-entry p live record)))
    (setf (record-live record) '() (record-fresh record) '())
    record))

(defun problem-dataset-column (record parent-col)
  "Build an opaque (:ROW :DATASETS) foreign-key column on :PROBLEMS linking every root problem
(and its descendants along PARENT-COL) to its coincidence/dataset group, or *NONE* when unlabelled
(docs/information_routing_and_experimentation.md §14.7)."
  (let* ((n (length parent-col))
         (tags (make-array n :initial-element nil))
         (non-nil '()))
    (dotimes (r n)
      (let* ((par (svref parent-col r))
             (tag (if (none-p par)
                      (let ((rp (gethash r (record-roots record))))
                        (and rp (problem-dataset rp)))
                      (svref tags par))))
        (setf (svref tags r) tag)
        (when tag (push tag non-nil))))
    (multiple-value-bind (codes names) (coded (nreverse non-nil))
      (declare (ignore codes))
      (let ((dspace (make-space (length names) :name :datasets))
            (dcol (make-array n :initial-element *none*)))
        (dotimes (r n (values dspace dcol names))
          (let ((tag (svref tags r)))
            (when tag (setf (svref dcol r) (position tag names :test #'equal)))))))))

(defun derivation (record)
  "The record as relational spaces (see the head of this file). Returns the space of the problems,
its columns (including the opaque (:ROW :DATASETS) foreign-key column DATASET), the space of the
steps, its columns, and (as 5th/6th values) the :DATASETS space and coincidence tag table."
  (settle-record record)
  (let ((problems (make-space (length (record-problems record)) :name :problems))
        (steps (make-space (length (record-steps record)) :name :steps)))
    (flet ((columns (rows names types)
             (loop for name in names for type in types for k from 0
                   collect (cons (var name type)
                                 (map 'simple-vector (lambda (row) (svref row k)) rows)))))
      (let* ((of-steps (columns (record-steps record)
                                '(problem route predicted spent classes ended)
                                (list (row-of problems) :int :int :int :int :bool)))
             (of-problems (columns (record-problems record)
                                   '(parent construct requirement rows context spent outcome answer bits path sig reason winner)
                                   (list (row-of problems) (term-of :bool) (term-of :bool) :int :int :int :int
                                         (term-of :bool) :int :int :int :int :int)))
             (own (step-own-cells (cdr (first of-steps)) (cdr (fourth of-steps)) (cdr (first of-problems))))
             ;; each problem gathers the classes of its steps along the map, and they are added up
             (classes (collect (cdr (first of-steps)) (space-n problems) (cdr (fifth of-steps)) :init 0 :fold #'+)))
        (multiple-value-bind (datasets dcol ds-names)
            (problem-dataset-column record (cdr (first of-problems)))
          (values problems
                  (append (subseq of-problems 0 6) (list (cons (var 'classes :int) classes))
                          (subseq of-problems 6)
                          (list (cons (var 'dataset (row-of datasets)) dcol)))
                  steps
                  (append of-steps (list (cons (var 'own :int) own)))
                  datasets
                  ds-names))))))
