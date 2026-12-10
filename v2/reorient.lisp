(in-package #:lisploop2)

;;; Table-based operator/term inversion (one-step ends-means reorientation):
;;; finding inverses and their guards from a forward table.
;;;
;;; Take c = t(u, k), a term in an unknown u and known variables k, and ask for u given k and c
;;; (plan sections 5.3, 7.2, 8.2). The simplest t is one operator, c = op(u, k).
;;; (Conservation/symmetry-to-generator reorientation and multi-step ends-means propagation are
;;; not implemented here.)
;;;
;;;   1. The table. A space with one row for each combination of values on which t is defined,
;;;      and a column for each variable and for the result.
;;;   2. The dependency test. One group-by on the known columns and the result says on which
;;;      rows the unknown is determined. That is uniqueness, and it is read off the table.
;;;   3. The answer. On the sub-space of the rows where the unknown is determined, a term over
;;;      the known columns and the result that denotes the unknown. This is ordinary enumeration
;;;      by class with an exact target, over the operators in scope. No language of answers is
;;;      supplied.
;;;   4. The guard needs no search. The answer is a solution exactly where, replayed forward
;;;      through t, it gives the result back. That replay is the solver's guard.
;;;   5. The uniqueness guard. On the whole table, a Boolean term that denotes the mask of
;;;      step 2. Where it holds as well, the answer is the only solution.
;;;   6. The reading, when the unknown is not determined on every row. Something of it is still
;;;      fixed there: a term over the unknown and the result that the answer equals on every row
;;;      of the table. It is found as the answer is, by enumeration. With one, the solver serves
;;;      for any value of the unknown that reads as the answer does; that value is then checked
;;;      forward through t, so a reading narrows a search and claims nothing.
;;;
;;; A finite table creates false dependencies at its boundary: a value of the unknown can look
;;; unique only because its rivals lie outside the range. So the range of the unknown used to
;;; judge uniqueness may be wider than the range of the rows that are solved on.

(defstruct solver
  term unknown                  ; c = TERM, to be solved for the variable UNKNOWN
  result                        ; the variable that stands for c
  share                         ; the share of table rows on which the unknown is determined
  answer                        ; a term over the known variables and the result, or nil
  reading                       ; a term over the unknown and the result that ANSWER equals on
                                ; every row, when the unknown is not determined on all, or nil
  guard                         ; the replay guard: where it holds, ANSWER is a solution
  unique-guard                  ; a term for the mask of the dependency test, TRUE when it holds
                                ; on every row, or nil when no term was found
  grade                         ; :certified, :tested or :observed
  certificate                   ; set by CERTIFY-SOLVER when the solver is sound on its whole domain
  rows work candidates notes)

(defun cartesian-product (lists)
  (if (null lists)
      (list '())
      (loop for v in (first lists)
            append (mapcar (lambda (rest) (cons v rest)) (cartesian-product (rest lists))))))

(defun term-table (term variables ranges)
  "The table of TERM: one row for each combination of values of VARIABLES, drawn from RANGES,
on which TERM has a value. Returns the space, an alist from variable name to column, and the
column of the result."
  (let* ((rows (cartesian-product ranges))
         (all (make-space (length rows)))
         (leaves (loop for v in variables for k from 0
                       collect (cons (term-head v)
                                     (map 'simple-vector (lambda (row) (nth k row)) rows))))
         (value (term-column term all leaves)))
    (multiple-value-bind (defined back)
        (subspace all (map 'simple-vector (lambda (c) (not (status-p c))) value)
                  :name (list :table term))
      (values defined
              (loop for (name . column) in leaves collect (cons name (reindex back column)))
              (reindex back value)))))

(defun find-column (bank target type max-size ledger budget)
  "Enumerate BANK until a class of TYPE has the column TARGET. Returns the class or nil. The
check is one hash probe per new class."
  (let ((hash (col-hash target)))
    (flet ((hit (c) (and (equal type (cls-type c)) (col= (cls-col c) target) c)))
      (or (lookup bank target type hash)
          (progn
            (setf (bank-on-new bank) #'hit)
            (let ((result (enumerate bank max-size ledger budget)))
              (setf (bank-on-new bank) nil)
              (and (cls-p result) result)))))))

(defun replay-guard (term unknown answer result)
  "The guard of a solver: ANSWER, put in place of UNKNOWN in TERM, gives RESULT. A replay that
fails counts as false."
  (app 'try (app '= (substitute-term term (list (cons unknown answer))) result) (false)))

(defun reorient-term (term unknown
                      &key ranges inner op-names constants (result-name 'c) (max-size 9)
                           (ledger (make-ledger)) (budget 5000000) (reading-budget 0))
  "Solve c = TERM for its variable UNKNOWN.

RANGES gives one list of values for each variable of TERM, in the order of TERM-VARIABLES; for
a finite type it defaults to every value. INNER, when given, lists the values of the unknown
that the rows solved on may have; RANGES then gives the wider range used to judge uniqueness.
OP-NAMES are the operators in scope for the answer and the uniqueness guard, and CONSTANTS is
an alist from type to constant values. READING-BUDGET is the work allowed for the search for a
reading, beyond BUDGET; none is looked for when it is 0. Returns a SOLVER; its ANSWER is nil when
none was found within MAX-SIZE and BUDGET."
  (let* ((variables (term-variables term))
         (ranges (or ranges (mapcar (lambda (v) (type-values (term-type v))) variables)))
         (result (var result-name (term-type term)))
         (knowns (remove unknown variables))
         (start (ledger-total ledger))
         (notes '()))
    (assert (member unknown variables))
    (assert (not (member result variables)))
    (multiple-value-bind (wide leaves value) (term-table term variables ranges)
      (let ((wide-mask (dependency (cdr (assoc (term-head unknown) leaves))
                                   (append (mapcar (lambda (v) (cdr (assoc (term-head v) leaves)))
                                                   knowns)
                                           (list value))
                                   (space-n wide))))
        (charge ledger :dependency (space-n wide))
        ;; the rows that are solved on: all of them, or those whose unknown lies in INNER
        (multiple-value-bind (table to-wide)
            (if inner
                (subspace wide (map 'simple-vector
                                    (lambda (u) (and (member u inner :test #'cell=) t))
                                    (cdr (assoc (term-head unknown) leaves)))
                          :name (list :table term))
                wide)
          (let* ((pull (lambda (column) (if to-wide (reindex to-wide column) column)))
                 (leaves (loop for (name . column) in leaves collect (cons name (funcall pull column))))
                 (value (funcall pull value))
                 (mask (funcall pull wide-mask))
                 (share (if (zerop (space-n table)) 0 (/ (count t mask) (space-n table))))
                 (solver (make-solver :term term :unknown unknown :result result :share share
                                      :rows (space-n table) :candidates 0)))
            (labels ((left () (max 0 (- budget (- (ledger-total ledger) start))))
                     (fresh-bank (space pull types &optional (over knowns))
                       ;; a bank over the variables OVER, the result, and the constants
                       (let ((bank (make-bank space op-names :types types)))
                         (dolist (v over)
                           (add-leaf bank v (funcall pull (cdr (assoc (term-head v) leaves)))))
                         (add-leaf bank result (funcall pull value))
                         (loop for (type . values) in constants
                               do (dolist (c values) (add-constant bank c type)))
                         bank)))
              ;; the answer: a term for the unknown, on the rows where it is determined
              (if (zerop share)
                  (push "the unknown is determined on no row" notes)
                  (multiple-value-bind (determined to-table) (if (= share 1) table (subspace table mask))
                    (let* ((pull2 (if to-table (lambda (column) (reindex to-table column)) #'identity))
                           (bank (fresh-bank determined pull2 nil))
                           (class (find-column bank (funcall pull2 (cdr (assoc (term-head unknown) leaves)))
                                               (term-type unknown) max-size ledger (left))))
                      (incf (solver-candidates solver) (bank-candidates bank))
                      (if class
                          (setf (solver-answer solver) (cls-term class)
                                (solver-guard solver) (replay-guard term unknown (cls-term class) result)
                                (solver-grade solver) :observed)
                          (push "no term found for the unknown" notes)))))
              ;; the uniqueness guard: a Boolean term for the mask, on the whole table
              (cond ((= share 1) (setf (solver-unique-guard solver) (true)))
                    ((plusp share)
                     (let ((bank (fresh-bank table #'identity '(:bool))))
                       (add-constant bank t :bool) (add-constant bank nil :bool)
                       (let ((class (find-column bank mask :bool max-size ledger (left))))
                         (incf (solver-candidates solver) (bank-candidates bank))
                         (if class
                             (setf (solver-unique-guard solver) (cls-term class))
                             (push "no term found for the uniqueness mask" notes))))))
              ;; the reading: a term over the unknown and the result for the answer's column, on
              ;; the whole table
              (when (and (solver-answer solver) (< share 1) (plusp reading-budget))
                (let ((bank (fresh-bank table #'identity nil (list unknown))))
                  (multiple-value-bind (wanted work)
                      (term-column (solver-answer solver) table (acons (term-head result) value leaves))
                    (charge ledger :reading work)
                    (let ((class (find-column bank wanted (term-type unknown) max-size ledger
                                              reading-budget)))
                      (incf (solver-candidates solver) (bank-candidates bank))
                      (when (and class (member unknown (term-variables (cls-term class))))
                        (setf (solver-reading solver) (cls-term class)))))))
              (setf (solver-work solver) (- (ledger-total ledger) start)
                    (solver-notes solver) (nreverse notes))
              solver)))))))

(defun reorient (name arg-types position &rest keys &key ranges &allow-other-keys)
  "Solve c = NAME(...) for the argument at POSITION. The unknown is called U and the known
arguments K, or K0, K1, ... when there are several. RANGES, when given, lists the values of
each argument in order. The other keys are those of REORIENT-TERM."
  (declare (ignorable ranges))
  (let* ((known-count (1- (length arg-types)))
         (names (let ((k -1))
                  (loop for i below (length arg-types)
                        collect (cond ((= i position) 'u)
                                      ((= known-count 1) 'k)
                                      (t (intern (format nil "K~d" (incf k)) '#:lisploop2))))))
         (variables (mapcar #'var names arg-types)))
    (apply #'reorient-term (apply #'app name variables) (nth position variables) keys)))

(defun check-solver (solver ranges result-values)
  "Check SOLVER on every combination of values of its known variables and of RESULT-VALUES,
against a search for every value of the unknown that gives the result. RANGES lists the values
of each variable of the solver's term, in the order of TERM-VARIABLES; the range of the unknown
is the one searched. Returns a property list:
  :SOUND     wherever the guard holds, the answer gives the result back
  :COMPLETE  the guard holds wherever some value of the unknown gives the result
  :UNIQUE    wherever the guard and the uniqueness guard both hold, one value only does
  :EXACT     the two guards both hold exactly where one value only gives the result
  :COUNTEREXAMPLES  the first failure of each kind, as (kind environment)"
  (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
         (variables (term-variables term))
         (knowns (remove unknown variables))
         (known-ranges (loop for v in variables for range in ranges
                             unless (eq v unknown) collect range))
         (unknown-values (nth (position unknown variables) ranges))
         (result-name (term-head (solver-result solver)))
         (sound t) (complete t) (unique t) (exact t) (counterexamples '()))
    (flet ((note (kind env)
             (unless (assoc kind counterexamples) (push (list kind env) counterexamples))))
      (dolist (known-values (cartesian-product known-ranges))
        (let ((known-env (pairlis (mapcar #'term-head knowns) known-values)))
          (dolist (c result-values)
            (let* ((env (acons result-name c known-env))
                   (guard (eq t (run-term (solver-guard solver) env)))
                   (unique-guard (and (solver-unique-guard solver)
                                      (eq t (run-term (solver-unique-guard solver) env))))
                   (solutions (loop for u in unknown-values
                                    when (cell= c (run-term term (acons (term-head unknown) u known-env)))
                                      collect u))
                   (answer (and guard (run-term (solver-answer solver) env))))
              (when (and guard (not (member answer solutions :test #'cell=)))
                (setf sound nil) (note :unsound env))
              (when (and solutions (not guard))
                (setf complete nil) (note :incomplete env))
              (when (and guard unique-guard (/= 1 (length solutions)))
                (setf unique nil) (note :not-unique env))
              (unless (eq (and guard unique-guard) (= 1 (length solutions)))
                (setf exact nil) (note :not-exact env)))))))
    (list :sound sound :complete complete :unique unique :exact exact
          :counterexamples (nreverse counterexamples))))

(defun certify-solver (solver)
  "Check SOLVER on its whole domain, which must be finite, and grade it :CERTIFIED when every
claim it makes holds there: wherever the guard holds the answer is a solution, and, when it has
a uniqueness guard, wherever both guards hold the answer is the only one. Returns the property
list of CHECK-SOLVER."
  (let* ((term (solver-term solver))
         (report (check-solver solver
                               (mapcar (lambda (v) (type-values (term-type v))) (term-variables term))
                               (type-values (term-type term)))))
    (when (and (getf report :sound) (or (null (solver-unique-guard solver)) (getf report :unique)))
      (setf (solver-grade solver) :certified
            (solver-certificate solver)
            (apply #'attest :certified :exhaustive
                   (remove nil (list term (solver-answer solver) (solver-guard solver)
                                     (solver-unique-guard solver))))))
    report))

;;; --- Sequence quotient solvers & dual charts (claim_c_reflection_plan.md §5 Phase 2.3; claim_c_audit.md §3.1) ---

(defstruct qsolver kind op arg-types res-type pos answer)
(defstruct dual-chart phi psi)

(defvar *dual-charts* :auto
  "When :AUTO, dual charts (Phi, Psi) are audited from *LIBRARY* probe tables; otherwise a list of DUAL-CHARTs.")
(defvar *kernel-reorient-cache* (make-hash-table :test 'eq :weakness :key))

(defun random-int-vec (len span state)
  (coerce (loop repeat len collect (- (random (1+ (* 2 span)) state) span)) 'simple-vector))

(defun probe-seq-pool (count seed &optional fixed-len)
  (let ((state (sb-ext:seed-random-state seed)))
    (if fixed-len
        (loop repeat count collect (random-int-vec fixed-len 4 state))
        (append (list #() #(0) #(1 -1) #(2 -2 3))
                (loop repeat (max 0 (- count 4))
                      collect (random-int-vec (1+ (random 5 state)) 7 state))))))

(defun synth-one-col (space ops leaves target type max-size ledger &optional (budget 400000))
  (let ((bank (make-bank space ops :types (list (seq-of :int) :int))))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

(defun subst-var-by-name (tm var-name repl)
  "Substitute REPL for free variable VAR-NAME by symbol name (robust across COMPACT-TERMS)."
  (ecase (term-kind tm)
    (:var (if (eq (term-head tm) var-name) repl (var (term-head tm) (term-type tm))))
    (:const (const (term-head tm) (term-type tm)))
    (:app (app-op (term-head tm)
                  (mapcar (lambda (a) (subst-var-by-name a var-name repl)) (term-args tm))))
    (:lam (lam (term-head tm) (subst-var-by-name (term-body tm) var-name repl)))))

(defun qsolver-length-spec (sub ucol kcol ccol kvar cvar ledger)
  "Determine on probe space SUB whether |u| is an exact function of (|k|, |c|) (:EXACT) or
determined on prefixes 0..|c|-1 where |u| >= |c| (:PREFIX) (claim_c_audit.md section 3.1)."
  (let* ((n (space-n sub))
         (lu (map 'simple-vector #'length ucol))
         (lk (map 'simple-vector #'length kcol))
         (lc (map 'simple-vector #'length ccol))
         (lk-v (var 'lk :int)) (lc-v (var 'lc :int)))
    (charge ledger :dependency n)
    (if (= 1 (nth-value 1 (dependency lu (list lk lc) n)))
        (let ((ltm (synth-one-col sub '(+ - / mod) (list (cons lk-v lk) (cons lc-v lc)) lu :int 3 ledger)))
          (when ltm
            (values :exact
                    (subst-var-by-name (subst-var-by-name ltm 'lk (app 'length kvar)) 'lc (app 'length cvar))
                    sub ucol kcol ccol lu)))
        (let ((pmask (map 'simple-vector (lambda (u-l k-l c-l) (and (plusp c-l) (>= u-l c-l) (>= k-l c-l) t))
                          lu lk lc)))
          (when (>= (count t pmask) 12)
            (multiple-value-bind (psub back) (subspace sub pmask)
              (values :prefix (app 'length cvar) psub
                      (reindex back ucol) (reindex back kcol) (reindex back ccol) (reindex back lc))))))))

(defun exploded-qsolver (name arg-types res-type pos seqs ops ledger)
  "Audit c = NAME(u, k) (or NAME(k, u) at POS = 1) by unnesting over the determined positions of u,
checking DEPENDENCY of u[i] on (k, c, i), and synthesizing a TABULATE quotient solver."
  (let* ((u (var 'u (seq-of :int))) (k (var 'k (seq-of :int))) (c (var 'c (seq-of :int)))
         (iv (var 'i :int))
         (term (if (= pos 0) (app name u k) (app name k u))))
    (multiple-value-bind (sp leaves val) (term-table term (list u k) (list seqs seqs))
      (charge ledger :reorient (space-n sp))
      (let ((vmask (map 'simple-vector #'simple-vector-p val)))
        (when (>= (count t vmask) 16)
          (multiple-value-bind (sub back) (subspace sp vmask)
            (let ((us (reindex back (cdr (assoc 'u leaves))))
                  (ks (reindex back (cdr (assoc 'k leaves))))
                  (cs (reindex back val)))
              (or (multiple-value-bind (kind len-tm rsub ru rk rc counts)
                      (qsolver-length-spec sub us ks cs k c ledger)
                    (when kind
                      (multiple-value-bind (pos-sp home idx) (explode rsub counts)
                        (when (>= (space-n pos-sp) 16)
                          (let ((ue (element-column (reindex home ru) idx))
                                (kp (reindex home rk)) (cp (reindex home rc)))
                            (charge ledger :dependency (space-n pos-sp))
                            (when (= 1 (nth-value 1 (dependency ue (list kp cp idx) (space-n pos-sp))))
                              (let ((etm (synth-one-col pos-sp '(+ - / mod length at)
                                                        (list (cons k kp) (cons c cp) (cons iv idx))
                                                        ue :int 7 ledger 800000)))
                                (and etm (make-qsolver :kind kind :op name :arg-types arg-types
                                                       :res-type res-type :pos pos
                                                       :answer (app 'tabulate len-tm
                                                                    (lam (list iv) etm)))))))))))
                  (and (progn (charge ledger :dependency (space-n sub))
                              (= 1 (nth-value 1 (dependency us (list ks cs) (space-n sub)))))
                       (let ((ans (synth-one-col sub ops (list (cons k ks) (cons c cs)) us (seq-of :int) 3 ledger)))
                         (and ans (make-qsolver :kind :exact :op name :arg-types arg-types
                                                :res-type res-type :pos pos :answer ans))))))))))))

(defun audit-binary-op (name def seqs ops ledger)
  (let ((args (opdef-args def)) (res (opdef-res def)))
    (when (and (equal res (seq-of :int)) (equal args (list (seq-of :int) (seq-of :int))))
      (loop for pos below 2
            for qs = (exploded-qsolver name args res pos seqs ops ledger)
            when qs collect qs))))

(defun non-local-bijection-p (sp ucol out n ledger)
  (and (every (lambda (u y) (and (simple-vector-p y) (= (length u) (length y)))) ucol out)
       (progn (charge ledger :dependency n) (= 1 (nth-value 1 (dependency ucol (list out) n))))
       (some (lambda (u y) (not (equalp (sort (copy-seq u) #'<) (sort (copy-seq y) #'<)))) ucol out)
       (multiple-value-bind (pos home idx) (explode sp (map 'simple-vector #'length ucol))
         (charge ledger :dependency (space-n pos))
         (< (nth-value 1 (dependency (element-column (reindex home out) idx)
                                     (list (element-column (reindex home ucol) idx))
                                     (space-n pos)))
            1))))

(defun unary-seq-ops (names)
  (loop for name in names
        for op = (find-op name (list (seq-of :int)) nil)
        when (and op (equal (op-res op) (seq-of :int))) collect name))

(defun audit-one-dual-chart (name sp ucol n cvar uops ledger)
  (let ((op (find-op name (list (seq-of :int)) nil)) (out (make-array n)))
    (when (and op (equal (op-res op) (seq-of :int)))
      (multiple-value-bind (h any ex) (apply-op-column op (list ucol) out n)
        (declare (ignore h))
        (charge ledger :reorient (+ n ex))
        (when (and any (non-local-bijection-p sp ucol out n ledger))
          (let ((psi (synth-one-col sp uops (list (cons cvar (copy-seq out))) ucol (seq-of :int) 3 ledger)))
            (and psi (make-dual-chart :phi name :psi psi))))))))

(defun audit-dual-charts (names ledger)
  (let* ((ucol (coerce (probe-seq-pool 20 20261208 4) 'simple-vector))
         (uops (unary-seq-ops names))
         (n (length ucol)) (sp (make-space n :name :chart-audit)) (cvar (var 'c (seq-of :int))))
    (loop for name in uops
          for dc = (audit-one-dual-chart name sp ucol n cvar uops ledger)
          when dc collect dc)))

(defun audit-qsolvers (ledger)
  (let ((seqs (probe-seq-pool 8 20261208))
        (ops (append '(+ - * / mod) *library*)))
    (loop for name in *library*
          for def = (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
          when (and def (= 2 (length (opdef-args def))))
            append (audit-binary-op name def seqs ops ledger))))

(defun ensure-scope-kind (kind)
  (if (null *library*)
      '(nil . 0)
      (let* ((ktable (or (gethash *kernel* *kernel-reorient-cache*)
                         (setf (gethash *kernel* *kernel-reorient-cache*) (make-hash-table :test 'equal))))
             (key (cons kind (loop for n in *library*
                                   collect (cons n (gethash n (kernel-versions *kernel*) 0))))))
        (or (gethash key ktable)
            (let* ((probe-ledger (make-ledger))
                   (val (ecase kind
                          (:qsolvers (audit-qsolvers probe-ledger))
                          (:dual-charts (audit-dual-charts *library* probe-ledger)))))
              (setf (gethash key ktable) (cons val (ledger-total probe-ledger))))))))

(defun scope-qsolvers () (car (ensure-scope-kind :qsolvers)))

(defun scope-dual-charts ()
  (if (eq *dual-charts* :auto) (car (ensure-scope-kind :dual-charts)) *dual-charts*))

(defun scope-reorient-work ()
  (let ((ktable (gethash *kernel* *kernel-reorient-cache*)) (total 0))
    (when ktable
      (maphash (lambda (k v) (declare (ignore k)) (incf total (cdr v))) ktable))
    total))

;;; --- Operator-table analogies / homomorphisms (docs/plan_v2c.md §11.1 Gate X9; docs/research/cross-space.md §M2) ---
;;;
;;; A homomorphism f : (T1, op1) -> (T2, op2) satisfies f(op1(a, b)) = op2(f(a), f(b)).
;;; Deduplicating {a_i} U {b_i} U {op1(a_i, b_i)} with GROUP-ROWS builds one probe base SPACE with
;;; three (:row base) maps (MAP-A, MAP-B, MAP-C), so every unary class f enumerated in FBANK is
;;; evaluated once and pulled via REINDEX across all operator pairs, rejecting non-homomorphisms
;;; by 1-row early counterexample exit without unsound flag pre-filters (cross-space.md §M2).

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  "Evaluate C = OP1(A, B), keep value-only rows, and build (VALUES BASE-SPACE BASE-COL MAP-A MAP-B MAP-C N)."
  (let* ((raw-n (length a-col))
         (raw-c (make-array raw-n)))
    (multiple-value-bind (hash any extra) (apply-op-column op1-inst (list a-col b-col) raw-c raw-n)
      (declare (ignore hash any))
      (charge ledger :analogy (+ raw-n extra)))
    (let ((keep (loop for i below raw-n
                      unless (or (status-p (svref a-col i))
                                 (status-p (svref b-col i))
                                 (status-p (svref raw-c i)))
                        collect i)))
      (when keep
        (let* ((n (length keep))
               (va (map 'simple-vector (lambda (i) (svref a-col i)) keep))
               (vb (map 'simple-vector (lambda (i) (svref b-col i)) keep))
               (vc (map 'simple-vector (lambda (i) (svref raw-c i)) keep))
               (all (concatenate 'simple-vector va vb vc)))
          (charge ledger :analogy (* 3 n))
          (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
            (let ((base-col (make-array nbase :initial-element *none*)))
              (dotimes (k (* 3 n))
                (let ((g (svref groups k)))
                  (when (none-p (svref base-col g)) (setf (svref base-col g) (svref all k)))))
              (values (make-space nbase :name :analogy-base) base-col
                      (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n))
                      n))))))))

(defun shuffled-row-order (n seed)
  (let ((rs (sb-ext:seed-random-state seed))
        (order (make-array n)))
    (dotimes (i n) (setf (svref order i) i))
    (loop for i from (1- n) downto 1
          do (rotatef (svref order i) (svref order (random (1+ i) rs))))
    order))

(defun homomorphism-holds-on-order-p (op2-fn fa fb fz order ledger)
  "Test FZ[i] = OP2(FA[i], FB[i]) along shuffled ORDER with 1-row early counterexample exit."
  (let ((checked 0))
    (loop for idx across order do
      (incf checked)
      (let* ((*spent* 0) (*fuel* *cell-fuel*)
             (rhs (funcall op2-fn (svref fa idx) (svref fb idx))))
        (charge ledger :analogy (1+ *spent*))
        (when (or (status-p rhs) (not (cell= (svref fz idx) rhs)))
          (return-from homomorphism-holds-on-order-p (values nil checked)))))
    (values t checked)))

(defun verify-homomorphism-fresh-p (f-term op1-inst op2-inst fresh-a fresh-b ledger)
  "Verify f(op1(a, b)) = op2(f(a), f(b)) on FRESH-A, FRESH-B via RUN-TERM."
  (let ((m (length fresh-a))
        (op1-fn (op-fn op1-inst))
        (op2-fn (op-fn op2-inst)))
    (dotimes (i m t)
      (let* ((a (svref fresh-a i)) (b (svref fresh-b i))
             (*spent* 0) (*fuel* *cell-fuel*)
             (ab (funcall op1-fn a b)))
        (charge ledger :analogy (1+ *spent*))
        (unless (status-p ab)
          (multiple-value-bind (fa wa) (run-term f-term (list (cons 'x a)))
            (multiple-value-bind (fb wb) (run-term f-term (list (cons 'x b)))
              (multiple-value-bind (fab wab) (run-term f-term (list (cons 'x ab)))
                (charge ledger :analogy (+ wa wb wab 1))
                (when (or (status-p fa) (status-p fb) (status-p fab)) (return nil))
                (let* ((*spent* 0) (*fuel* *cell-fuel*)
                       (rhs (funcall op2-fn fa fb)))
                  (charge ledger :analogy *spent*)
                  (unless (and (not (status-p rhs)) (cell= fab rhs))
                    (return nil)))))))))))

(defun discover-operator-analogies (op1 ops2 domain-type codomain-type pair-cols
                                    &key (grammar '(+ - * < = if length at fold tabulate))
                                      (constants '(0 1 2)) (max-size 4)
                                      fresh-cols (ledger (make-ledger)) (budget 500000))
  "Discover non-constant unary VM terms f : DOMAIN-TYPE -> CODOMAIN-TYPE satisfying
f(OP1(a, b)) = OP2(f(a), f(b)) for OP2 in OPS2 via store REINDEX and 1-row early exit
(docs/plan_v2c.md section 11.1 Gate X9; docs/research/cross-space.md section M2)."
  (let ((op1-inst (find-op op1 (list domain-type domain-type) nil)))
    (unless op1-inst (return-from discover-operator-analogies nil))
    (multiple-value-bind (base-space base-col map-a map-b map-c n)
        (analogy-probe-maps op1-inst (car pair-cols) (cdr pair-cols) ledger)
      (unless (and base-space (plusp n)) (return-from discover-operator-analogies nil))
      (let* ((xvar (var 'x domain-type))
             (fbank (make-bank base-space (append grammar *library*)
                               :types (remove-duplicates (list domain-type codomain-type :int :bool)
                                                         :test #'equal)))
             (order (shuffled-row-order n 20261210))
             (op2-insts (loop for o2 in ops2
                              for inst = (find-op o2 (list codomain-type codomain-type) nil)
                              when inst collect (cons o2 inst)))
             (found '()))
        (add-leaf fbank xvar base-col)
        (dolist (c constants) (add-constant fbank c :int))
        (enumerate fbank max-size ledger budget)
        (loop for fc across (bank-all fbank)
              for fcol = (cls-col fc)
              for ftm = (cls-term fc)
              when (and (equal (cls-type fc) codomain-type)
                        (values-only-p fcol)
                        (not (every (lambda (v) (cell= v (svref fcol 0))) fcol)))
                do (let ((fa (reindex map-a fcol))
                         (fb (reindex map-b fcol))
                         (fz (reindex map-c fcol)))
                     (charge ledger :analogy (* 3 n))
                     (dolist (pair op2-insts)
                       (let ((o2 (car pair)) (o2-inst (cdr pair)))
                         (unless (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
                           (multiple-value-bind (holds checked)
                               (homomorphism-holds-on-order-p (op-fn o2-inst) fa fb fz order ledger)
                             (when holds
                               (let ((ver (or (null fresh-cols)
                                              (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                                           (car fresh-cols) (cdr fresh-cols)
                                                                           ledger))))
                                 (when ver
                                   (push (list :term ftm :sexp (term->sexp ftm)
                                               :op1 op1 :op2 o2 :verified-p ver :rows-checked checked)
                                         found))))))))))
        (nreverse found)))))
