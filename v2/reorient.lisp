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
  grade                         ; :certified, :tested, :observed or :refuted
  certificate                   ; set by CERTIFY-SOLVER and TEST-SOLVER, for SOLVER-STATEMENT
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
                           (min-share 0) (ledger (make-ledger)) (budget 5000000) (reading-budget 0))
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
              (cond ((zerop share) (push "the unknown is determined on no row" notes))
                    ((< share min-share) (push "the unknown is determined below min-share" notes))
                    (t (multiple-value-bind (determined to-table) (if (= share 1) table (subspace table mask))
                         (let* ((pull2 (if to-table (lambda (column) (reindex to-table column)) #'identity))
                                (bank (fresh-bank determined pull2 nil))
                                (class (find-column bank (funcall pull2 (cdr (assoc (term-head unknown) leaves)))
                                                    (term-type unknown) max-size ledger (left))))
                           (incf (solver-candidates solver) (bank-candidates bank))
                           (if class
                               (setf (solver-answer solver) (cls-term class)
                                     (solver-guard solver) (replay-guard term unknown (cls-term class) result)
                                     (solver-grade solver) :observed)
                               (push "no term found for the unknown" notes))))))
              ;; the uniqueness guard: a Boolean term for the mask, on the whole table
              (cond ((= share 1) (setf (solver-unique-guard solver) (true)))
                    ((and (solver-answer solver) (plusp share) (>= share min-share))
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

;;; The evidence of a solver (weekend-second-audit.md section 9.2 on branch weekend-astra). A
;;; solver makes a claim about six terms together: on the rows where GUARD holds, ANSWER is a
;;; value of UNKNOWN with TERM = RESULT, and where UNIQUE-GUARD holds as well it is the only one.
;;; Three rules keep a grade honest. The certificate names all six, so changing which variable
;;; is solved for changes the claim (SOLVER-STATEMENT). A claim that is not well formed is not
;;; checked at all (SOLVER-CONTEXT-P). And a case whose evaluation ran out of fuel is undecided:
;;; a guard that was cut off is not a false guard, a candidate that was cut off is not a
;;; non-solution, so such a case can neither support the claim nor refute it.

(defun solver-statement (s)
  "The terms a certificate of the solver S is a statement about: the term, the variable solved
for, the variable standing for the result, the answer and the guards. The reading is a search
heuristic and no part of the claim."
  (remove nil (list (solver-term s) (solver-unknown s) (solver-result s)
                    (solver-answer s) (solver-guard s) (solver-unique-guard s))))

(defun solver-context-p (s)
  "True when S states a well-formed claim: the unknown is a variable of the term, the result is
a variable of the term's type that the term does not use, the answer has the unknown's type, the
guards are Boolean, and answer and guards are closed terms over the known variables and the result."
  (let* ((term (solver-term s)) (u (solver-unknown s)) (c (solver-result s))
         (answer (solver-answer s)) (guard (solver-guard s)) (unique (solver-unique-guard s))
         (inputs (term-variables term)) (known (cons c (remove u inputs))))
    (and (member u inputs) (eq (term-kind c) :var)
         (not (find (term-head c) inputs :key #'term-head))
         (equal (term-type c) (term-type term)) (equation-context-p term term inputs)
         answer (equal (term-type answer) (term-type u))
         guard (eq :bool (term-type guard)) (or (not unique) (eq :bool (term-type unique)))
         (loop for body in (list answer guard unique)
               always (or (not body) (and (not (term-holes body))
                                          (subsetp (term-variables body) known)))))))

(defun solver-case-failures (solver term unknown unknown-values known-env env fuel)
  "The claims of SOLVER that fail on the case ENV, as a list of keywords, and whether the guard
held there. :UNDECIDED instead of the list when an evaluation ran out of FUEL."
  (flet ((value (expr row)
           (let ((v (run-term expr row :fuel fuel)))
             (when (fuel-out-p v) (return-from solver-case-failures :undecided))
             v)))
    (let* ((guard (eq t (value (solver-guard solver) env)))
           (unique (and guard (solver-unique-guard solver) (eq t (value (solver-unique-guard solver) env))))
           (c (cdr (first env)))
           (sols (loop for u in unknown-values
                       when (cell= c (value term (acons (term-head unknown) u known-env))) collect u))
           (ans (and guard (value (solver-answer solver) env))))
      (values (remove nil
                      (list (and guard (not (member ans sols :test #'cell=)) :unsound)
                            (and sols (not guard) :incomplete)
                            (and unique (/= 1 (length sols)) :not-unique)
                            (and (not (eq unique (= 1 (length sols)))) :not-exact)))
              guard))))

(defun check-solver (solver ranges result-values &key (fuel 1000000))
  "Check SOLVER on every combination of values of its known variables and of RESULT-VALUES.
Returns a property list: :SOUND, :COMPLETE, :UNIQUE and :EXACT, each true when no case refuted
it and no case was cut off; :UNDECIDED, true when a case ran out of FUEL or the claim is not
well formed; :ROWS-GUARDED, the cases on which the guard held; and :COUNTEREXAMPLES, which only
completed cases supply."
  (unless (solver-context-p solver)
    (return-from check-solver (list :undecided t :rows-guarded 0)))
  (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
         (variables (term-variables term)) (knowns (remove unknown variables))
         (known-ranges (loop for v in variables for range in ranges unless (eq v unknown) collect range))
         (unknown-values (nth (position unknown variables) ranges))
         (result-name (term-head (solver-result solver)))
         (counterexamples '()) (guarded 0) (undecided nil))
    (loop for known-values in (cartesian-product known-ranges)
          for known-env = (pairlis (mapcar #'term-head knowns) known-values) do
            (loop for c in result-values for env = (acons result-name c known-env) do
              (multiple-value-bind (failures applies)
                  (solver-case-failures solver term unknown unknown-values known-env env fuel)
                (if applies (incf guarded))
                (if (eq failures :undecided)
                    (setf undecided t)
                    (loop for fail in failures unless (assoc fail counterexamples)
                          do (push (list fail env) counterexamples))))))
    (flet ((passed (kind) (not (or undecided (assoc kind counterexamples)))))
      (list :sound (passed :unsound) :complete (passed :incomplete)
            :unique (passed :not-unique) :exact (passed :not-exact)
            :undecided undecided :rows-guarded guarded :counterexamples (nreverse counterexamples)))))

(defun certify-solver (solver &key (fuel 1000000))
  "Check SOLVER on its whole domain, which must be finite, and grade it :CERTIFIED when every
claim it makes holds there: wherever the guard holds the answer is a solution, and, when it has
a uniqueness guard, wherever both guards hold the answer is the only one. The guard must hold on
at least one case, or nothing was shown. The certificate S held before is dropped first, so a
check that fails or is cut off leaves no proof behind; a counterexample grades the solver
:REFUTED. Returns the property list of CHECK-SOLVER."
  (let* ((term (solver-term solver)) (vars (term-variables term))
         (finite (and (finite-domain-size (term-type term))
                      (every (lambda (v) (finite-domain-size (term-type v))) vars)))
         (report (if finite
                     (check-solver solver (mapcar (lambda (v) (type-values (term-type v))) vars)
                                   (type-values (term-type term)) :fuel fuel)
                     (list :undecided t :rows-guarded 0))))
    (setf (solver-certificate solver) nil
          (solver-grade solver) (when (or (assoc :unsound (getf report :counterexamples))
                                          (assoc :not-unique (getf report :counterexamples)))
                                  :refuted))
    (when (and (getf report :sound) (plusp (getf report :rows-guarded))
               (or (null (solver-unique-guard solver)) (getf report :unique)))
      (setf (solver-grade solver) :certified
            (solver-certificate solver) (apply #'attest :certified :exhaustive (solver-statement solver))))
    report))

;;; --- Sequence quotient solvers & dual charts (claim_c_reflection_plan.md §5 Phase 2.3; claim_c_audit.md §3.1) ---

(defstruct qsolver kind op arg-types res-type pos answer)
(defstruct dual-chart phi psi)

(defvar *dual-charts* :auto
  "When :AUTO, dual charts (Phi, Psi) are audited from *LIBRARY* probe tables; otherwise a list of DUAL-CHARTs.")
(defvar *kernel-reorient-cache* (make-hash-table :test 'eq :weakness :key))
(defvar *grammar*)
(defvar *use-symmetry* t
  "Master switch for the unified store-native symmetry, Krohn-Rhodes & conservation catalog.")
(defvar *active-sym-catalog* nil
  "Per-search cached SYM-CATALOG bound once by SOLVE-TASK / NEW-SHARED-BANK to avoid inner-loop lookups.")

(defstruct sym-catalog
  comm-ops       ; hash-table of concrete strict binary OP -> T where op(a, b) = op(b, a)
  idem-ops       ; hash-table of concrete strict binary OP -> T where op(a, a) = a
  diag-ops       ; hash-table of concrete strict binary OP -> (res-type . const-val) where op(a, a) = const-val
  kr-classes     ; hash-table of operator symbol -> :group | :prefix-quotient | :reset
  law-solvers    ; list of SOLVER (share >= 9/10): base integer + Krohn-Rhodes :group library solvers
  qsolvers       ; list of QSOLVER (:exact and :prefix sequence quotient solvers)
  dual-charts    ; list of DUAL-CHART (non-local bijective sequence transforms Phi, Psi)
  analogies)     ; list of verified unary sequence->scalar operator homomorphisms
(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))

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
  "TM with REPL put for the free variable named VAR-NAME, without capture (SUBSTITUTE-FREE)."
  (substitute-free tm (list (cons (var var-name (term-type repl)) repl))))

(defun qsolver-length-spec (sub ucol kcol ccol kvar cvar ledger)
  "Determine on probe space SUB whether |u| is an exact function of (|k|, |c|) (:EXACT) or
determined on prefixes 0..|c|-1 where |u| >= |c| (:PREFIX) (claim_c_audit.md section 3.1)."
  (let* ((n (space-n sub)) (lu (map 'simple-vector #'length ucol))
         (lk (map 'simple-vector #'length kcol)) (lc (map 'simple-vector #'length ccol)))
    (charge ledger :dependency n)
    (when (= 1 (nth-value 1 (dependency lu (list lk lc) n)))
      (let ((ltm (synth-one-col sub '(+ - / mod) (list (cons (var 'lk :int) lk) (cons (var 'lc :int) lc))
                                lu :int 3 ledger)))
        (return-from qsolver-length-spec
          (when ltm
            (values :exact
                    (subst-var-by-name (subst-var-by-name ltm 'lk (app 'length kvar)) 'lc (app 'length cvar))
                    sub ucol kcol ccol lu)))))
    (let ((pmask (map 'simple-vector (lambda (u-l k-l c-l) (and (plusp c-l) (>= u-l c-l) (>= k-l c-l) t))
                      lu lk lc)))
      (when (>= (count t pmask) 12)
        (multiple-value-bind (psub back) (subspace sub pmask)
          (values :prefix (app 'length cvar) psub
                  (reindex back ucol) (reindex back kcol) (reindex back ccol) (reindex back lc)))))))

(defun non-replay-library-names ()
  (remove-if (lambda (nm)
               (let ((e (gethash nm (kernel-library-entries *kernel*))))
                 (and e (member (entry-origin e) '(:replay :hof)))))
             *library*))

(defun synth-qsolver-elem (name pos-sp leaves ue ledger)
  (let ((core '(+ - / mod length at)))
    (or (synth-one-col pos-sp core leaves ue :int 7 ledger 400000)
        (let ((lib-ops (remove-if-not
                        (lambda (nm)
                          (some (lambda (d)
                                  (and (in-scope-p d) (<= (length (opdef-args d)) 2)
                                       (member (type-kind (opdef-res d)) '(:int :bool))))
                                (gethash nm (kernel-opdefs *kernel*))))
                        (non-replay-library-names))))
          (and lib-ops
               (synth-one-col pos-sp (append core lib-ops) leaves ue :int 7 ledger
                              (if (op-reflected-p name) 60000 800000)))))))

(defun exploded-pos-qsolver (name arg-types res-type pos sub us ks cs k c iv ledger)
  (multiple-value-bind (kind len-tm rsub ru rk rc counts) (qsolver-length-spec sub us ks cs k c ledger)
    (unless kind (return-from exploded-pos-qsolver nil))
    (multiple-value-bind (pos-sp home idx) (explode rsub counts)
      (when (< (space-n pos-sp) 16) (return-from exploded-pos-qsolver nil))
      (let ((ue (element-column (reindex home ru) idx))
            (kp (reindex home rk)) (cp (reindex home rc)))
        (charge ledger :dependency (space-n pos-sp))
        (when (= 1 (nth-value 1 (dependency ue (list kp cp idx) (space-n pos-sp))))
          (let ((etm (synth-qsolver-elem name pos-sp (list (cons k kp) (cons c cp) (cons iv idx))
                                         ue ledger)))
            (and etm (make-qsolver :kind kind :op name :arg-types arg-types :res-type res-type :pos pos
                                   :answer (app 'tabulate len-tm (lam (list iv) etm))))))))))

(defun exploded-qsolver (name arg-types res-type pos seqs ops ledger)
  "Audit c = NAME(u, k) (or NAME(k, u) at POS = 1) by unnesting over the determined positions of u,
checking DEPENDENCY of u[i] on (k, c, i), and synthesizing a TABULATE quotient solver."
  (let* ((u (var 'u (seq-of :int))) (k (var 'k (seq-of :int))) (c (var 'c (seq-of :int)))
         (iv (var 'i :int)) (term (if (= pos 0) (app name u k) (app name k u))))
    (multiple-value-bind (sp leaves val) (term-table term (list u k) (list seqs seqs))
      (charge ledger :reorient (space-n sp))
      (let ((vmask (map 'simple-vector #'simple-vector-p val)))
        (when (< (count t vmask) 16) (return-from exploded-qsolver nil))
        (multiple-value-bind (sub back) (subspace sp vmask)
          (let ((us (reindex back (cdr (assoc 'u leaves))))
                (ks (reindex back (cdr (assoc 'k leaves))))
                (cs (reindex back val)))
            (or (exploded-pos-qsolver name arg-types res-type pos sub us ks cs k c iv ledger)
                (progn (charge ledger :dependency (space-n sub))
                       (when (= 1 (nth-value 1 (dependency us (list ks cs) (space-n sub))))
                         (let ((ans (synth-one-col sub ops (list (cons k ks) (cons c cs))
                                                   us (seq-of :int) 3 ledger 80000)))
                           (and ans (make-qsolver :kind :exact :op name :arg-types arg-types
                                                  :res-type res-type :pos pos :answer ans))))))))))))

(defun audit-binary-op (name seqs ops ledger)
  (let ((op (find-op name (list (seq-of :int) (seq-of :int)) nil)))
    (unless (and op (in-scope-p (op-def op)) (equal (op-res op) (seq-of :int)))
      (return-from audit-binary-op nil))
    (loop for pos below 2
          for qs = (exploded-qsolver name (op-args op) (op-res op) pos seqs ops ledger)
          when qs collect qs)))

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
        when op when (equal (op-res op) (seq-of :int)) collect name))

(defun verify-chart-psi-p (psi sp out ucol ledger)
  (multiple-value-bind (got w) (term-column psi sp (list (cons 'c out)) (make-hash-table :test 'eq))
    (charge ledger :reorient w)
    (col= got ucol)))

(defun audit-one-dual-chart (name sp ucol n cvar uops scope ledger &optional known-psi)
  (let ((op (find-op name (list (seq-of :int)) nil)) (out (make-array n)))
    (unless (and op (equal (op-res op) (seq-of :int))) (return-from audit-one-dual-chart nil))
    (multiple-value-bind (h any ex) (apply-op-column op (list ucol) out n)
      (declare (ignore h))
      (charge ledger :reorient (+ n ex))
      (when (and any (non-local-bijection-p sp ucol out n ledger))
        (let ((psi (or (and known-psi (verify-chart-psi-p known-psi sp out ucol ledger) known-psi)
                       (synth-one-col sp uops (list (cons cvar (copy-seq out))) ucol (seq-of :int) 3 ledger)
                       (and (not (op-reflected-p name))
                            (synth-one-col sp scope (list (cons cvar (copy-seq out)))
                                           ucol (seq-of :int) 4 ledger 400000)))))
          (and psi (make-dual-chart :phi name :psi psi)))))))

(defun op-reflected-p (name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (eq :reflected (entry-note e)))))

(defun op-audit-scope (name names)
  (if (op-reflected-p name) names (remove-if #'op-reflected-p names)))

(defun version-alist (names)
  (loop for n in names collect (cons n (gethash n (kernel-versions *kernel*) 0))))

(defun cached-kernel-memo (key fn &optional zero-work-p)
  (let* ((ktable (or (gethash *kernel* *kernel-reorient-cache*)
                     (setf (gethash *kernel* *kernel-reorient-cache*) (make-hash-table :test 'equal))))
         (hit (gethash key ktable)))
    (if hit
        (car hit)
        (let* ((ledger (make-ledger)) (val (funcall fn ledger)))
          (setf (gethash key ktable) (cons val (if zero-work-p 0 (ledger-total ledger))))
          val))))

(defun cached-op-memo (tag name scope thunk)
  (cached-kernel-memo (list tag name (gethash name (kernel-versions *kernel*) 0) (version-alist scope))
                      (lambda (l) (declare (ignore l)) (funcall thunk)) t))

(defun audit-dual-charts (names ledger &optional lib-solvers)
  (let* ((ucol (coerce (probe-seq-pool 20 20261208 4) 'simple-vector))
         (n (length ucol)) (sp (make-space n :name :chart-audit)) (cvar (var 'c (seq-of :int))))
    (loop for name in (unary-seq-ops names)
          for scope = (op-audit-scope name names)
          for known = (find-if (lambda (s)
                                 (and (= 1 (solver-share s))
                                      (eq name (op-name (term-head (solver-term s))))
                                      (= 1 (length (term-args (solver-term s))))))
                               lib-solvers)
          for dc = (cached-op-memo :op-dc name scope
                                   (lambda ()
                                     (let ((*library* scope))
                                       (audit-one-dual-chart name sp ucol n cvar (unary-seq-ops scope)
                                                             scope ledger (and known (solver-answer known))))))
          when dc collect dc)))

(defun audit-qsolvers (ledger)
  (let ((seqs (probe-seq-pool 8 20261208))
        (names (copy-list *library*)))
    (loop for name in names
          for def = (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
          when (and def (= 2 (length (opdef-args def))))
            append (let ((scope (op-audit-scope name names)))
                     (cached-op-memo :op-qs name scope
                                     (lambda ()
                                       (let ((*library* scope))
                                         (audit-binary-op name seqs (append '(+ - * / mod) scope) ledger))))))))

(defun ensure-scope-kind (kind)
  (when *library*
    (cached-kernel-memo (cons kind (version-alist *library*))
                        (lambda (l) (if (eq kind :qsolvers) (audit-qsolvers l) (audit-dual-charts *library* l))))))

(defun scope-qsolvers ()
  (if *use-symmetry* (sym-catalog-qsolvers (scope-sym-catalog)) (ensure-scope-kind :qsolvers)))

(defun scope-dual-charts ()
  (cond ((not (eq *dual-charts* :auto)) *dual-charts*)
        (*use-symmetry* (sym-catalog-dual-charts (scope-sym-catalog)))
        (t (ensure-scope-kind :dual-charts))))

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
  (let* ((raw-n (length a-col)) (raw-c (make-array raw-n)))
    (multiple-value-bind (hash any extra) (apply-op-column op1-inst (list a-col b-col) raw-c raw-n)
      (declare (ignore hash any))
      (charge ledger :analogy (+ raw-n extra)))
    (let ((keep (loop for i below raw-n
                      unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                        collect i)))
      (unless keep (return-from analogy-probe-maps nil))
      (let* ((n (length keep))
             (all (concatenate 'simple-vector
                               (map 'simple-vector (lambda (i) (svref a-col i)) keep)
                               (map 'simple-vector (lambda (i) (svref b-col i)) keep)
                               (map 'simple-vector (lambda (i) (svref raw-c i)) keep))))
        (charge ledger :analogy (* 3 n))
        (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
          (let ((base-col (make-array nbase :initial-element *none*)))
            (dotimes (k (* 3 n))
              (if (none-p (svref base-col (svref groups k)))
                  (setf (svref base-col (svref groups k)) (svref all k))))
            (values (make-space nbase :name :analogy-base) base-col
                    (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n)) n)))))))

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
  (loop for a across fresh-a for b across fresh-b
        for ab = (let ((*spent* 0) (*fuel* *cell-fuel*))
                   (prog1 (funcall (op-fn op1-inst) a b) (charge ledger :analogy (1+ *spent*))))
        unless (status-p ab) do
          (multiple-value-bind (fa wa) (run-term f-term (list (cons 'x a)))
            (multiple-value-bind (fb wb) (run-term f-term (list (cons 'x b)))
              (multiple-value-bind (fab wab) (run-term f-term (list (cons 'x ab)))
                (charge ledger :analogy (+ wa wb wab 1))
                (when (some #'status-p (list fa fb fab)) (return-from verify-homomorphism-fresh-p nil))
                (let* ((*spent* 0) (*fuel* *cell-fuel*) (rhs (funcall (op-fn op2-inst) fa fb)))
                  (charge ledger :analogy *spent*)
                  (when (or (status-p rhs) (not (cell= fab rhs)))
                    (return-from verify-homomorphism-fresh-p nil)))))))
  t)

(defun check-analogy-pair (ftm xvar op1 op1-inst domain-type codomain-type pair fa fb fz order fresh-cols ledger)
  (let ((o2 (car pair)) (o2-inst (cdr pair)))
    (when (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
      (return-from check-analogy-pair nil))
    (multiple-value-bind (holds checked)
        (homomorphism-holds-on-order-p (op-fn o2-inst) fa fb fz order ledger)
      (when (and holds (or (null fresh-cols)
                           (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                        (car fresh-cols) (cdr fresh-cols) ledger)))
        (list :term ftm :sexp (term->sexp ftm) :op1 op1 :op2 o2 :verified-p t :rows-checked checked)))))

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
                               :types (remove-duplicates (list domain-type codomain-type :int :bool) :test #'equal)))
             (order (shuffled-row-order n 20261210))
             (op2-insts (loop for o2 in ops2 for inst = (find-op o2 (list codomain-type codomain-type) nil)
                              when inst collect (cons o2 inst)))
             (found '()))
        (add-leaf fbank xvar base-col)
        (dolist (c constants) (add-constant fbank c :int))
        (enumerate fbank max-size ledger budget)
        (loop for fc across (bank-all fbank) for fcol = (cls-col fc) and ftm = (cls-term fc)
              when (equal (cls-type fc) codomain-type) when (notany #'status-p fcol)
              unless (every (lambda (v) (cell= v (svref fcol 0))) fcol)
                do (let ((fa (reindex map-a fcol)) (fb (reindex map-b fcol)) (fz (reindex map-c fcol)))
                     (charge ledger :analogy (* 3 n))
                     (dolist (pair op2-insts)
                       (let ((hit (check-analogy-pair ftm xvar op1 op1-inst domain-type codomain-type
                                                      pair fa fb fz order fresh-cols ledger)))
                         (if hit (push hit found))))))
        (nreverse found)))))

;;; --- Unified Store-Native Symmetry, Krohn-Rhodes & Conservation Catalog ---

(defun probe-grid-pool (count seed)
  (let ((state (sb-ext:seed-random-state seed)))
    (loop repeat count
          for h = (1+ (random 4 state)) and w = (1+ (random 4 state))
          collect (coerce (loop repeat h collect (random-int-vec w 5 state)) 'simple-vector))))

(defun sym-probe-values (type)
  (case (type-kind type)
    (:int '(-7 -3 -2 -1 0 1 2 3 5 8))
    (:bool '(nil t))
    (:seq (if (seq-type-p (second type)) (probe-grid-pool 8 20261215) (probe-seq-pool 10 20261215)))
    (t (and (finite-domain-size type) (type-values type)))))

(defun eval-binary-probe (op a b ledger)
  (let* ((*spent* 0) (*fuel* *cell-fuel*)
         (res (if (and (op-strict op) (or (status-p a) (status-p b)))
                  (if (status-p a) a b)
                  (funcall (op-fn op) a b))))
    (charge ledger :reorient (1+ *spent*))
    res))

(defun audit-op-diagonal (op vals idem-ops diag-ops ledger)
  (let ((outs (mapcar (lambda (x) (eval-binary-probe op x x ledger)) vals)))
    (unless (and outs (notany #'status-p outs)) (return-from audit-op-diagonal nil))
    (cond ((every #'cell= outs vals) (setf (gethash op idem-ops) t))
          ((every (lambda (v) (cell= v (first outs))) (rest outs))
           (setf (gethash op diag-ops) (cons (op-res op) (first outs)))))))

(defun audit-op-commutativity (op vals comm-ops ledger)
  (let ((vec (coerce vals 'simple-vector)) (any-val nil))
    (dotimes (i (length vec) (when any-val (setf (gethash op comm-ops) t)))
      (loop for j from (1+ i) below (length vec)
            for ab = (eval-binary-probe op (svref vec i) (svref vec j) ledger)
            for ba = (eval-binary-probe op (svref vec j) (svref vec i) ledger) do
              (unless (status-p ab) (setf any-val t))
              (unless (cell= ab ba) (return-from audit-op-commutativity nil))))))

(defun audit-binary-symmetries (names ledger)
  (let ((comm-ops (make-hash-table :test 'eq))
        (idem-ops (make-hash-table :test 'eq))
        (diag-ops (make-hash-table :test 'eq))
        (seen (make-hash-table :test 'eq)))
    (dolist (type '(:int :bool (:seq :int) (:seq (:seq :int))))
      (let ((vals (sym-probe-values type)))
        (loop for name in names for op = (find-op name (list type type) nil)
              when op when (op-strict op) when (= 2 (op-arity op)) unless (gethash op seen) do
                (setf (gethash op seen) t)
                (audit-op-diagonal op vals idem-ops diag-ops ledger)
                (audit-op-commutativity op vals comm-ops ledger))))
    (values comm-ops idem-ops diag-ops)))

(defun ensure-base-int-solvers ()
  (let ((ops '(+ - * / mod < = if)))
    (cached-kernel-memo
     (cons :base-int-solvers (version-alist ops))
     (lambda (ledger)
       (let* ((inner (loop for v from -6 to 6 collect v))
              (wide (loop for v from -12 to 12 collect v))
              (u (var 'u :int))
              (arith (loop for name in '(+ - *)
                           append (loop for pos below 2
                                        for s = (reorient name '(:int :int) pos
                                                          :ranges (if (= pos 0) (list wide inner) (list inner wide))
                                                          :inner inner :op-names ops :constants '((:int 0 1))
                                                          :max-size 7 :min-share 9/10 :ledger ledger :budget 2000000)
                                        when (solver-answer s) collect s)))
              (dbl (reorient-term (app '+ u u) u :ranges (list wide) :op-names '(+ - * / mod)
                                  :constants '((:int 0 1)) :max-size 7 :min-share 9/10
                                  :ledger ledger :budget 2000000)))
         (if (solver-answer dbl) (append arith (list dbl)) arith))))))

(defun ensure-decode-solvers (type)
  "Cached pos=1 algebraic solvers for + (and * on scalars or finite fields) over TYPE."
  (let* ((seq-p (seq-type-p type)) (st (if seq-p (second type) type)))
    (cond ((eq st :int)
           (loop for s in (ensure-base-int-solvers) for tm = (solver-term s)
                 when (and (member (op-name (term-head tm)) (if seq-p '(+) '(+ *)))
                           (eq (solver-unknown s) (second (term-args tm))))
                   collect s))
          ((gf-type-p st)
           (let ((ops '(+ - * / = if)) (vals (loop for v below (second st) collect v)))
             (cached-kernel-memo
              (list :gf-decode-solvers st (version-alist ops))
              (lambda (ledger)
                (loop for nm in '(+ *)
                      for s = (reorient nm (list st st) 1 :ranges (list vals vals)
                                        :op-names ops :constants (list (list st 0 1))
                                        :max-size 5 :min-share 1/2 :ledger ledger :budget 200000)
                      when (solver-answer s) collect s))))))))

(defun concrete-audit-arg-types (name def allowed-types)
  "Concrete argument-type tuple at which to audit polymorphic or ground DEF over ALLOWED-TYPES."
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (loop for at in (list (cdr (and e (entry-seed-types e))) (mapcar #'default-vocab-type (opdef-args def)))
          for op = (and (<= 1 (length at) 2) (every #'ground-type-p at) (find-op name at nil))
          when (and op (eq def (op-def op)) (subsetp (cons (op-res op) at) allowed-types :test #'equal))
            return at)))

(defun sym-reorient-ranges (arg-types)
  (let ((unary (null (rest arg-types))))
    (mapcar (lambda (tp)
              (case (type-kind tp)
                (:int (if unary (loop for v from -12 to 12 collect v) '(0 1 -1 2 -2 3 -3 5 -5 7)))
                (t (if (seq-type-p (second tp))
                       (probe-grid-pool (if unary 24 8) 20261203)
                       (probe-seq-pool (if unary 40 10) 20261203)))))
            arg-types)))

(defun audit-one-lib-law-op (name scope ledger)
  (let* ((*library* scope)
         (def (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*)))))
         (atypes (and def (concrete-audit-arg-types name def '(:int (:seq :int) (:seq (:seq :int)))))))
    (unless atypes (return-from audit-one-lib-law-op nil))
    (let* ((unary-base-p (and (null (cdr atypes)) (not (op-reflected-p name))))
           (ranges (sym-reorient-ranges atypes))
           (op-names (append '(+ - * / mod) scope))
           (msz (if unary-base-p 4 3))
           (bud (cond ((op-reflected-p name) 60000) (unary-base-p 5000000) (t 600000)))
           (sols '()) (group-p nil))
      (dotimes (pos (length atypes) (cons (if group-p :group :reset) (nreverse sols)))
        (let ((s (reorient name atypes pos :ranges ranges :op-names op-names
                           :constants '((:int 0 1)) :max-size msz :min-share 9/10
                           :ledger ledger :budget bud)))
          (when (solver-answer s) (setf group-p t) (push s sols)))))))

(defun audit-library-law-solvers (lib-names kr-classes ledger)
  (let ((solvers '()))
    (dolist (name lib-names solvers)
      (let* ((scope (op-audit-scope name lib-names))
             (entry (cached-op-memo :op-law name scope
                                    (lambda () (audit-one-lib-law-op name scope ledger)))))
        (when entry
          (setf (gethash name kr-classes) (car entry)
                solvers (nconc solvers (copy-list (cdr entry)))))))))

(defun audit-seq-homomorphisms (lib-names ledger)
  (let ((b-seq (loop for nm in lib-names
                     for op = (find-op nm (list (seq-of :int) (seq-of :int)) nil)
                     when (and op (equal (seq-of :int) (op-res op))) collect nm)))
    (when b-seq
      (let* ((p0 (coerce (probe-seq-pool 18 20261211) 'simple-vector))
             (p1 (coerce (probe-seq-pool 18 20261212) 'simple-vector))
             (f0 (coerce (probe-seq-pool 12 20261213) 'simple-vector))
             (f1 (coerce (probe-seq-pool 12 20261214) 'simple-vector)))
        (loop for op1 in b-seq
              for scope = (op-audit-scope op1 lib-names)
              append (cached-op-memo
                      :op-hom op1 scope
                      (lambda ()
                        (let* ((*library* scope)
                               (b-int (loop for nm in scope for op = (find-op nm '(:int :int) nil)
                                            when (and op (eq :int (op-res op))) collect nm)))
                          (discover-operator-analogies op1 (remove-duplicates (append '(+ - *) b-int))
                                                       (seq-of :int) :int (cons p0 p1)
                                                       :grammar '(length) :constants '() :max-size 2
                                                       :fresh-cols (cons f0 f1) :ledger ledger :budget 25000)))))))))

(defun build-sym-catalog (ledger)
  (let* ((lib-names (non-replay-library-names))
         (kr-classes (make-hash-table :test 'eq))
         (base-solvers (ensure-base-int-solvers))
         (lib-solvers (and lib-names (audit-library-law-solvers lib-names kr-classes ledger)))
         (qsolvers (and lib-names (let ((*library* lib-names)) (audit-qsolvers ledger))))
         (dcharts (and lib-names (audit-dual-charts lib-names ledger lib-solvers)))
         (analogies (and lib-names (audit-seq-homomorphisms lib-names ledger))))
    (dolist (qs qsolvers)
      (unless (eq :group (gethash (qsolver-op qs) kr-classes))
        (setf (gethash (qsolver-op qs) kr-classes) :prefix-quotient)))
    (dolist (nm '(+ - *)) (setf (gethash nm kr-classes) :group))
    (multiple-value-bind (comm-ops idem-ops diag-ops)
        (audit-binary-symmetries (remove-duplicates (append *grammar* lib-names)) ledger)
      (make-sym-catalog :comm-ops comm-ops :idem-ops idem-ops :diag-ops diag-ops
                        :kr-classes kr-classes
                        :law-solvers (append base-solvers lib-solvers)
                        :qsolvers qsolvers :dual-charts dcharts :analogies analogies))))

(defun scope-sym-catalog ()
  (or *active-sym-catalog*
      (cached-kernel-memo (list :sym-catalog (version-alist *grammar*) (version-alist (non-replay-library-names)))
                          #'build-sym-catalog)))
