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
              ;; the uniqueness guard and optional reading on the whole table
              (cond ((= share 1) (setf (solver-unique-guard solver) (true)))
                    ((and (solver-answer solver) (plusp share) (>= share min-share))
                     (let ((bank (fresh-bank table #'identity '(:bool))))
                       (add-constant bank t :bool) (add-constant bank nil :bool)
                       (let ((class (find-column bank mask :bool max-size ledger (left))))
                         (incf (solver-candidates solver) (bank-candidates bank))
                         (if class
                             (setf (solver-unique-guard solver) (cls-term class))
                             (push "no term found for the uniqueness mask" notes))))))
              (if (and (solver-answer solver) (< share 1) (plusp reading-budget))
                  (fit-solver-reading solver table unknown result value leaves max-size reading-budget
                                      #'fresh-bank ledger))
              (setf (solver-work solver) (- (ledger-total ledger) start)
                    (solver-notes solver) (nreverse notes))
              solver)))))))

(defun fit-solver-reading (solver table unknown result value leaves max-size reading-budget fresh-bank ledger)
  (let ((bank (funcall fresh-bank table #'identity nil (list unknown))))
    (multiple-value-bind (wanted work)
        (term-column (solver-answer solver) table (acons (term-head result) value leaves))
      (charge ledger :reading work)
      (let ((class (find-column bank wanted (term-type unknown) max-size ledger reading-budget)))
        (incf (solver-candidates solver) (bank-candidates bank))
        (when (and class (member unknown (term-variables (cls-term class))))
          (setf (solver-reading solver) (cls-term class)))))))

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

;;; --- Experiment-backed solver testing & relational :INSTANCES catalog (§4.2, §6.2 P2, §6.4) ---

(defstruct qsolver kind op arg-types res-type pos answer)
(defstruct dual-chart phi psi)

(defvar *dual-charts* :auto
  "When :AUTO, dual charts (Phi, Psi) are queried from :INSTANCES; otherwise a list of DUAL-CHARTs.")
(defvar *grammar*)
(defvar *use-symmetry* t
  "Master switch for the store-native :INSTANCES symmetry, Krohn-Rhodes & conservation catalog.")
(defvar *active-sym-catalog* nil
  "Per-search cached SYM-CATALOG view assembled from :INSTANCES.")

(defstruct sym-catalog
  comm-ops idem-ops diag-ops kr-classes law-solvers qsolvers dual-charts analogies)

(defun ensure-instance (trait name sig thunk &key op)
  (let ((hit (lookup-instance trait name sig)))
    (if hit
        (instance-row-data hit)
        (let* ((ledger (make-ledger))
               (vals (multiple-value-list (funcall thunk ledger))))
          (incf (kernel-instance-work *kernel*) (ledger-total ledger))
          (record-instance trait name sig (first vals)
                           :op op :terms (second vals) :trial-id (or (third vals) *none*))
          (first vals)))))

(defun scope-reorient-work () (kernel-instance-work *kernel*))

(defun op-reflected-p (name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (eq :reflected (entry-note e)))))

(defun first-order-library-names ()
  (remove-if (lambda (nm)
               (let ((e (gethash nm (kernel-library-entries *kernel*))))
                 (and e (eq :hof (entry-origin e)))))
             *library*))

(defun op-audit-scope (name names)
  (if (op-reflected-p name) names (remove-if #'op-reflected-p names)))

(defun exp-seq-pool (count seed &optional fixed-len)
  (let ((state (sb-ext:seed-random-state seed)))
    (if fixed-len
        (loop repeat count collect (coerce (loop repeat fixed-len collect (- (random 9 state) 4)) 'simple-vector))
        (append (list #() #(0) #(1 -1) #(2 -2 3))
                (loop repeat (max 0 (- count 4)) collect (made-up-value (seq-of :int) state nil 5))))))

(defun synth-one-col (space ops leaves target type max-size ledger &optional (budget 400000))
  (let ((bank (make-bank space ops :types (list (seq-of :int) :int))))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

(defun subst-var-by-name (tm var-name repl)
  (substitute-free tm (list (cons (var var-name (term-type repl)) repl))))

(defun qsolver-length-spec (sub ucol kcol ccol kvar cvar ledger)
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

(defun synth-qsolver-elem (name pos-sp leaves ue ledger)
  (let ((core '(+ - / mod length at)))
    (or (synth-one-col pos-sp core leaves ue :int 7 ledger 400000)
        (let ((lib-ops (remove-if-not
                        (lambda (nm)
                          (some (lambda (d)
                                  (and (in-scope-p d) (<= (length (opdef-args d)) 2)
                                       (member (type-kind (opdef-res d)) '(:int :bool))))
                                (gethash nm (kernel-opdefs *kernel*))))
                        (first-order-library-names))))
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
  (let* ((u (var 'u (seq-of :int))) (k (var 'k (seq-of :int))) (c (var 'c (seq-of :int)))
         (iv (var 'i :int)) (term (if (= pos 0) (app name u k) (app name k u))))
    (multiple-value-bind (sp leaves) (term-table term (list u k) (list seqs seqs))
      (multiple-value-bind (val fks spents w tid)
          (run-experiment term sp leaves :ledger ledger :charge-tag :reorient)
        (declare (ignore fks spents w))
        (let ((vmask (map 'simple-vector #'simple-vector-p val)))
          (when (< (count t vmask) 16) (return-from exploded-qsolver nil))
          (multiple-value-bind (sub back) (subspace sp vmask)
            (let ((us (reindex back (cdr (assoc 'u leaves))))
                  (ks (reindex back (cdr (assoc 'k leaves))))
                  (cs (reindex back val))
                  (hit nil))
              (setf hit (or (exploded-pos-qsolver name arg-types res-type pos sub us ks cs k c iv ledger)
                            (progn (charge ledger :dependency (space-n sub))
                                   (when (= 1 (nth-value 1 (dependency us (list ks cs) (space-n sub))))
                                     (let ((ans (synth-one-col sub ops (list (cons k ks) (cons c cs))
                                                               us (seq-of :int) 3 ledger 80000)))
                                       (and ans (make-qsolver :kind :exact :op name :arg-types arg-types
                                                              :res-type res-type :pos pos :answer ans)))))))
              (values hit tid))))))))

(defun non-local-bijection-p (sp ucol out n ledger)
  (and (>= n 12)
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

(defun audit-one-dual-chart (name sp ucol cvar scope ledger &optional known-psi)
  (let ((op (find-op name (list (seq-of :int)) nil)))
    (unless (and op (equal (op-res op) (seq-of :int))) (return-from audit-one-dual-chart nil))
    (multiple-value-bind (raw fks spents w tid)
        (run-experiment op sp (list (cons 'u ucol)) :ledger ledger :charge-tag :reorient)
      (declare (ignore fks spents w))
      (let ((vmask (map 'simple-vector (lambda (u y) (and (simple-vector-p y) (= (length u) (length y))))
                        ucol raw)))
        (when (>= (count t vmask) 12)
          (multiple-value-bind (sub back) (subspace sp vmask)
            (let ((us (reindex back ucol)) (ys (reindex back raw)) (uops (unary-seq-ops scope)))
              (when (non-local-bijection-p sub us ys (space-n sub) ledger)
                (let ((psi (or (and known-psi
                                    (multiple-value-bind (got gw) (term-column known-psi sub (list (cons 'c ys)))
                                      (charge ledger :reorient gw) (and (col= got us) known-psi)))
                               (synth-one-col sub uops (list (cons cvar ys)) us (seq-of :int) 3 ledger)
                               (and (not (op-reflected-p name))
                                    (synth-one-col sub scope (list (cons cvar ys)) us (seq-of :int) 4 ledger 400000)))))
                  (when psi
                    (values (make-dual-chart :phi name :psi psi) (list psi) tid)))))))))))

;;; --- Operator-table analogies / homomorphisms via RUN-EXPERIMENT (Gate X9; §4.2 #2) ---

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  (let* ((raw-n (length a-col)) (sp (make-space raw-n :name :analogy-exp))
         (raw-c (run-experiment op1-inst sp (list (cons 'a a-col) (cons 'b b-col))
                                :ledger ledger :charge-tag :analogy))
         (keep (loop for i below raw-n
                     unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                       collect i)))
    (when keep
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

(defun verify-homomorphism-fresh-p (f-term op1-inst op2-inst fresh-a fresh-b ledger)
  (let* ((sp (make-space (length fresh-a) :name :analogy-fresh))
         (ab (run-experiment op1-inst sp (list (cons 'a fresh-a) (cons 'b fresh-b)) :ledger ledger :charge-tag :analogy))
         (fa (run-experiment f-term sp (list (cons 'x fresh-a)) :ledger ledger :charge-tag :analogy))
         (fb (run-experiment f-term sp (list (cons 'x fresh-b)) :ledger ledger :charge-tag :analogy))
         (fab (run-experiment f-term sp (list (cons 'x ab)) :ledger ledger :charge-tag :analogy))
         (rhs (run-experiment op2-inst sp (list (cons 'a fa) (cons 'b fb)) :ledger ledger :charge-tag :analogy)))
    (loop for z across ab for fz across fab for r across rhs
          always (or (status-p z) (and (not (status-p fz)) (not (status-p r)) (cell= fz r))))))

(defun check-analogy-pair (ftm xvar op1 op1-inst domain-type codomain-type pair fa fb fz fresh-cols ledger)
  (let ((o2 (car pair)) (o2-inst (cdr pair)) (n (length fa)))
    (unless (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
      (let ((rhs (run-experiment o2-inst (make-space n :name :analogy-chk)
                                 (list (cons 'a fa) (cons 'b fb))
                                 :ledger ledger :charge-tag :analogy :persist nil)))
        (when (and (values-only-p rhs) (col= fz rhs)
                   (or (null fresh-cols)
                       (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                    (car fresh-cols) (cdr fresh-cols) ledger)))
          (list :term ftm :sexp (term->sexp ftm) :op1 op1 :op2 o2 :verified-p t :rows-checked n))))))

(defun discover-operator-analogies (op1 ops2 domain-type codomain-type pair-cols
                                    &key (grammar '(+ - * < = if length at fold tabulate))
                                      (constants '(0 1 2)) (max-size 4)
                                      fresh-cols (ledger (make-ledger)) (budget 500000))
  (let ((op1-inst (find-op op1 (list domain-type domain-type) nil)))
    (unless op1-inst (return-from discover-operator-analogies nil))
    (multiple-value-bind (base-space base-col map-a map-b map-c n)
        (analogy-probe-maps op1-inst (car pair-cols) (cdr pair-cols) ledger)
      (unless (and base-space (plusp n)) (return-from discover-operator-analogies nil))
      (let* ((xvar (var 'x domain-type))
             (fbank (make-bank base-space (append grammar *library*)
                               :types (remove-duplicates (list domain-type codomain-type :int :bool) :test #'equal)))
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
                                                      pair fa fb fz fresh-cols ledger)))
                         (if hit (push hit found))))))
        (nreverse found)))))

;;; --- Populating & querying :INSTANCES via interventional experiments (§4.2, §6.4 #4) ---

(defun ensure-binary-sym-instance (op)
  (let ((tp (first (op-args op))) (nm (op-name op)))
    (ensure-instance
     :binary-sym nm (op-args op)
     (lambda (ledger)
       (multiple-value-bind (sp leaves swap-map diag-mask)
           (design-experiment-space (list (var 'a tp) (var 'b tp)) 10 :mode :symmetry :seed 20261215)
         (multiple-value-bind (out fks spents w tid)
             (run-experiment op sp leaves :ledger ledger :charge-tag :reorient)
           (declare (ignore fks spents w))
           (multiple-value-bind (dsp back) (subspace sp diag-mask)
             (declare (ignore dsp))
             (let* ((dout (reindex back out)) (din (reindex back (cdar leaves)))
                    (comm (and (some (lambda (v) (not (status-p v))) out) (col= out (reindex swap-map out))))
                    (idem (and (plusp (length dout)) (values-only-p dout) (col= dout din)))
                    (diag (and (not idem) (plusp (length dout)) (values-only-p dout)
                               (every (lambda (v) (cell= v (svref dout 0))) dout)
                               (cons (op-res op) (svref dout 0)))))
               (values (list comm idem diag) nil tid))))))
     :op op)))

(defun reorient-numeric-pair (st ops r0 r1 inner max-size share budget ledger)
  (loop for nm in '(+ - *)
        append (loop for pos below 2
                     for s = (reorient nm (list st st) pos :ranges (if (= pos 0) r0 r1) :inner inner
                                       :op-names ops :constants (list (list st 0 1))
                                       :max-size max-size :min-share share :ledger ledger :budget budget)
                     when (solver-answer s) collect s)))

(defun ensure-numeric-solvers (st)
  (ensure-instance
   :numeric-solvers :numeric st
   (lambda (ledger)
     (if (gf-type-p st)
         (let ((vals (type-values st)))
           (values (reorient-numeric-pair st '(+ - * / = if) (list vals vals) (list vals vals)
                                          nil 5 1/2 200000 ledger)
                   nil))
         (let* ((inner (loop for v from -6 to 6 collect v))
                (wide (loop for v from -12 to 12 collect v))
                (u (var 'u :int))
                (sols (reorient-numeric-pair :int '(+ - * / mod < = if) (list wide inner) (list inner wide)
                                             inner 7 9/10 2000000 ledger))
                (dbl (reorient-term (app '+ u u) u :ranges (list wide) :op-names '(+ - * / mod)
                                    :constants '((:int 0 1)) :max-size 7 :min-share 9/10
                                    :ledger ledger :budget 2000000)))
           (values (if (solver-answer dbl) (append sols (list dbl)) sols) nil))))))

(defun ensure-decode-solvers (type)
  "Query pos=1 algebraic solvers for + (and * on scalars or finite fields) over TYPE from :INSTANCES."
  (let* ((seq-p (seq-type-p type)) (st (if seq-p (second type) type)))
    (when (numeric-type-p st)
      (loop for s in (ensure-numeric-solvers st) for tm = (solver-term s)
            when (and (member (op-name (term-head tm)) (if (and seq-p (eq st :int)) '(+) '(+ *)))
                      (eq (solver-unknown s) (second (term-args tm))))
              collect s))))

(defun concrete-audit-arg-types (name def allowed-types)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (loop for at in (list (cdr (and e (entry-seed-types e))) (mapcar #'default-vocab-type (opdef-args def)))
          for op = (and (<= 1 (length at) 2) (every #'ground-type-p at) (find-op name at nil))
          when (and op (eq def (op-def op)) (subsetp (cons (op-res op) at) allowed-types :test #'equal))
            return at)))

(defun instance-reorient-ranges (arg-types)
  (let ((unary (null (rest arg-types))) (state (sb-ext:seed-random-state 20261203)))
    (mapcar (lambda (tp)
              (case (type-kind tp)
                (:int (if unary (loop for v from -12 to 12 collect v) '(0 1 -1 2 -2 3 -3 5 -5 7)))
                (t (if (seq-type-p (second tp))
                       (loop repeat (if unary 24 8) collect (made-up-value tp state nil 4))
                       (exp-seq-pool (if unary 40 10) 20261203)))))
            arg-types)))

(defun ensure-op-law-instance (name scope)
  (ensure-instance
   :op-law name scope
   (lambda (ledger)
     (let* ((*library* scope)
            (def (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*)))))
            (atypes (and def (concrete-audit-arg-types name def '(:int (:seq :int) (:seq (:seq :int)))))))
       (when atypes
         (let* ((unary-base-p (and (null (cdr atypes)) (not (op-reflected-p name))))
                (ranges (instance-reorient-ranges atypes))
                (op-names (append '(+ - * / mod) scope))
                (msz (if unary-base-p 4 3))
                (bud (cond ((op-reflected-p name) 60000) (unary-base-p 5000000) (t 600000)))
                (sols '()))
           (dotimes (pos (length atypes))
             (let ((s (reorient name atypes pos :ranges ranges :op-names op-names
                                :constants '((:int 0 1)) :max-size msz :min-share 9/10
                                :ledger ledger :budget bud)))
               (when (solver-answer s) (push s sols))))
           (setf sols (nreverse sols))
           (values (cons (if sols :group :reset) sols)
                   (mapcan (lambda (s) (list (solver-term s) (solver-answer s))) sols))))))))

(defun ensure-op-qsolvers (name scope)
  (ensure-instance
   :op-qsolver name scope
   (lambda (ledger)
     (let* ((*library* scope)
            (op (find-op name (list (seq-of :int) (seq-of :int)) nil)))
       (when (and op (in-scope-p (op-def op)) (equal (op-res op) (seq-of :int)))
         (let ((seqs (exp-seq-pool 8 20261208)) (qlist '()) (tid *none*))
           (dotimes (pos 2 (values (nreverse qlist) (mapcar #'qsolver-answer qlist) tid))
             (multiple-value-bind (qs qtid)
                 (exploded-qsolver name (op-args op) (op-res op) pos seqs (append '(+ - * / mod) scope) ledger)
               (when qs (push qs qlist) (setf tid qtid))))))))))

(defun ensure-op-dual-chart (name scope &optional known-psi)
  (ensure-instance
   :op-dual-chart name scope
   (lambda (ledger)
     (let* ((*library* scope)
            (ucol (coerce (append (exp-seq-pool 16 20261208 4) (exp-seq-pool 8 20261209)) 'simple-vector))
            (sp (make-space (length ucol) :name :chart-exp)))
       (audit-one-dual-chart name sp ucol (var 'c (seq-of :int)) scope ledger known-psi)))))

(defun ensure-op-homomorphisms (op1 scope)
  (ensure-instance
   :op-homomorphism op1 scope
   (lambda (ledger)
     (let* ((*library* scope)
            (op (find-op op1 (list (seq-of :int) (seq-of :int)) nil)))
       (when (and op (equal (seq-of :int) (op-res op)))
         (let ((p0 (coerce (exp-seq-pool 18 20261211) 'simple-vector))
               (p1 (coerce (exp-seq-pool 18 20261212) 'simple-vector))
               (f0 (coerce (exp-seq-pool 12 20261213) 'simple-vector))
               (f1 (coerce (exp-seq-pool 12 20261214) 'simple-vector))
               (b-int (loop for nm in scope for io = (find-op nm '(:int :int) nil)
                            when (and io (eq :int (op-res io))) collect nm)))
           (let ((hits (discover-operator-analogies op1 (remove-duplicates (append '(+ - *) b-int))
                                                    (seq-of :int) :int (cons p0 p1)
                                                    :grammar '(length) :constants '() :max-size 2
                                                    :fresh-cols (cons f0 f1) :ledger ledger :budget 25000)))
             (values hits (mapcar (lambda (h) (getf h :term)) hits)))))))))

(defun scope-qsolvers ()
  (loop for nm in (first-order-library-names)
        for def = (first (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*))))
        when (and def (= 2 (length (opdef-args def))))
          append (ensure-op-qsolvers nm (op-audit-scope nm (first-order-library-names)))))

(defun scope-dual-charts (&optional lib-solvers)
  (if (not (eq *dual-charts* :auto))
      *dual-charts*
      (let ((names (first-order-library-names)))
        (loop for nm in (unary-seq-ops names)
              for scope = (op-audit-scope nm names)
              for known = (find-if (lambda (s)
                                     (and (= 1 (solver-share s))
                                          (eq nm (op-name (term-head (solver-term s))))
                                          (= 1 (length (term-args (solver-term s))))))
                                   lib-solvers)
              for dc = (ensure-op-dual-chart nm scope (and known (solver-answer known)))
              when dc collect dc))))

(defun record-op-sym (op comm idem diag)
  (when (and op (op-strict op) (= 2 (op-arity op)))
    (destructuring-bind (c-p i-p d-c) (ensure-binary-sym-instance op)
      (if c-p (setf (gethash op comm) t))
      (if i-p (setf (gethash op idem) t))
      (if d-c (setf (gethash op diag) d-c)))))

(defun populate-sym-binary-ops (names comm idem diag)
  (dolist (tp '(:int :bool (:seq :int) (:seq (:seq :int))))
    (dolist (nm names) (record-op-sym (find-op nm (list tp tp) nil) comm idem diag))))

(defun scope-sym-catalog ()
  "Assemble the active SYM-CATALOG view by querying version-certified :INSTANCES rows."
  (or *active-sym-catalog*
      (let* ((lib-names (first-order-library-names))
             (kr (make-hash-table :test 'eq)) (comm (make-hash-table :test 'eq))
             (idem (make-hash-table :test 'eq)) (diag (make-hash-table :test 'eq))
             (base-sols (ensure-numeric-solvers :int)) (lib-sols '()))
        (dolist (nm '(+ - *)) (setf (gethash nm kr) :group))
        (dolist (nm lib-names)
          (let ((entry (ensure-op-law-instance nm (op-audit-scope nm lib-names))))
            (when entry
              (setf (gethash nm kr) (car entry)
                    lib-sols (nconc lib-sols (copy-list (cdr entry)))))))
        (let ((qsols (scope-qsolvers))
              (dcharts (scope-dual-charts lib-sols))
              (analogs (loop for nm in lib-names
                             append (ensure-op-homomorphisms nm (op-audit-scope nm lib-names)))))
          (dolist (qs qsols)
            (unless (eq :group (gethash (qsolver-op qs) kr))
              (setf (gethash (qsolver-op qs) kr) :prefix-quotient)))
          (populate-sym-binary-ops (remove-duplicates (append *grammar* lib-names)) comm idem diag)
          (make-sym-catalog :comm-ops comm :idem-ops idem :diag-ops diag :kr-classes kr
                            :law-solvers (append base-sols lib-sols)
                            :qsolvers qsols :dual-charts dcharts :analogies analogs)))))

(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))
