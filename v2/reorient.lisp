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

(defun term-table (term variables ranges &key ledger (persist (not (null ledger))))
  "The table of TERM via metered RUN-EXPERIMENT: one row for each combination of values of
VARIABLES drawn from RANGES on which TERM has a value. Returns (VALUES SPACE LEAVES VALUE TRIAL-ID)."
  (let* ((rows (cartesian-product ranges))
         (all (make-space (length rows)))
         (leaves (loop for v in variables for k from 0
                       collect (cons (term-head v)
                                     (map 'simple-vector (lambda (row) (nth k row)) rows)))))
    (multiple-value-bind (value fks spents w tid)
        (run-experiment term all leaves :ledger ledger :charge-tag :reorient :persist persist)
      (declare (ignore fks spents w))
      (multiple-value-bind (defined back)
          (subspace all (map 'simple-vector (lambda (c) (not (status-p c))) value)
                    :name (list :table term))
        (values defined
                (loop for (name . column) in leaves collect (cons name (reindex back column)))
                (reindex back value)
                tid)))))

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
    (multiple-value-bind (wide leaves value tid) (term-table term variables ranges :ledger ledger)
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
              (values solver tid))))))))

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

(defun ensure-instance (trait name sig thunk &key op ledger)
  (let ((hit (lookup-instance trait name sig)))
    (if hit
        (instance-row-data hit)
        (let* ((use-ledger (or ledger (make-ledger)))
               (before (ledger-total use-ledger))
               (vals (multiple-value-list (funcall thunk use-ledger))))
          (incf (kernel-instance-work *kernel*) (- (ledger-total use-ledger) before))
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

(defun subst-var-by-name (tm var-name repl)
  (substitute-free tm (list (cons (var var-name (term-type repl)) repl))))

(defun unary-seq-ops (names)
  (remove-if-not (lambda (name)
                   (let ((op (find-op name (list (seq-of :int)) nil)))
                     (and op (equal (op-res op) (seq-of :int)))))
                 names))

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
  (let ((sols '()) (last-tid *none*))
    (dolist (nm '(+ - *) (values (nreverse sols) last-tid))
      (dotimes (pos 2)
        (multiple-value-bind (s tid)
            (reorient nm (list st st) pos :ranges (if (= pos 0) r0 r1) :inner inner
                                          :op-names ops :constants (list (list st 0 1))
                                          :max-size max-size :min-share share :ledger ledger :budget budget)
          (when (solver-answer s) (push s sols) (setf last-tid tid)))))))

(defun compute-numeric-solvers (st ledger)
  (if (gf-type-p st)
      (let ((vals (type-values st)))
        (multiple-value-bind (sols tid)
            (reorient-numeric-pair st '(+ - * / = if) (list vals vals) (list vals vals)
                                   nil 5 1/2 200000 ledger)
          (values sols nil tid)))
      (let* ((inner (loop for v from -6 to 6 collect v))
             (wide (loop for v from -12 to 12 collect v))
             (u (var 'u :int)))
        (multiple-value-bind (sols tid0)
            (reorient-numeric-pair :int '(+ - * / mod < = if) (list wide inner) (list inner wide)
                                   inner 7 9/10 2000000 ledger)
          (multiple-value-bind (dbl tid1)
              (reorient-term (app '+ u u) u :ranges (list wide) :op-names '(+ - * / mod)
                             :constants '((:int 0 1)) :max-size 7 :min-share 9/10
                             :ledger ledger :budget 2000000)
            (values (if (solver-answer dbl) (append sols (list dbl)) sols)
                    nil (if (solver-answer dbl) tid1 tid0)))))))

(defun ensure-numeric-solvers (st)
  (ensure-instance :numeric-solvers :numeric st (lambda (ledger) (compute-numeric-solvers st ledger))))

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

(defun reorient-arg-range (tp unary state)
  (let ((n (if unary 24 8)))
    (cond ((eq :int (type-kind tp))
           (if unary (coerce (iota-range-vec -12 12) 'list) '(0 1 -1 2 -2 3 -3 5 -5 7)))
          ((seq-type-p (second tp))
           (loop repeat n collect (made-up-value tp state nil 4)))
          (t (exp-seq-pool (if unary 40 10) 20261203)))))

(defun instance-reorient-ranges (arg-types)
  (let ((unary (null (rest arg-types))) (state (sb-ext:seed-random-state 20261203)))
    (loop for tp in arg-types collect (reorient-arg-range tp unary state))))

(defun compute-op-law-instance (name scope ledger)
  (let* ((*library* scope)
         (def (find-if #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
         (atypes (and def (concrete-audit-arg-types name def '(:int (:seq :int) (:seq (:seq :int)))))))
    (unless atypes (return-from compute-op-law-instance nil))
    (let* ((unary-base-p (and (null (cdr atypes)) (not (op-reflected-p name))))
           (ranges (instance-reorient-ranges atypes))
           (op-names (append '(+ - * / mod) scope))
           (msz (if unary-base-p 4 3))
           (bud (cond ((op-reflected-p name) 60000) (unary-base-p 5000000) (t 600000)))
           (sols '()) (last-tid *none*))
      (dotimes (pos (length atypes))
        (multiple-value-bind (s tid)
            (reorient name atypes pos :ranges ranges :op-names op-names
                      :constants '((:int 0 1)) :max-size msz :min-share 9/10
                      :ledger ledger :budget bud)
          (when (solver-answer s) (push s sols) (setf last-tid tid))))
      (setf sols (nreverse sols))
      (values (cons (if sols :group :reset) sols)
              (loop for s in sols append (list (solver-term s) (solver-answer s)))
              last-tid))))

(defun ensure-op-law-instance (name scope)
  (ensure-instance :op-law name scope (lambda (ledger) (compute-op-law-instance name scope ledger))))

(defvar *op-qsolvers-fn* nil)
(defvar *op-dual-chart-fn* nil)
(defvar *op-homomorphisms-fn* nil)

(defun scope-qsolvers ()
  (when *op-qsolvers-fn*
    (loop for nm in (first-order-library-names)
          for def = (first (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*))))
          when (and def (= 2 (length (opdef-args def))))
            append (funcall *op-qsolvers-fn* nm (op-audit-scope nm (first-order-library-names))))))

(defun scope-dual-charts (&optional lib-solvers)
  (cond ((not (eq *dual-charts* :auto)) *dual-charts*)
        (*op-dual-chart-fn*
         (let ((names (first-order-library-names)))
           (loop for nm in (unary-seq-ops names)
                 for scope = (op-audit-scope nm names)
                 for known = (find-if (lambda (s)
                                        (and (= 1 (solver-share s))
                                             (eq nm (op-name (term-head (solver-term s))))
                                             (= 1 (length (term-args (solver-term s))))))
                                      lib-solvers)
                 for dc = (funcall *op-dual-chart-fn* nm scope (and known (solver-answer known)))
                 when dc collect dc)))))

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
              (analogs (and *op-homomorphisms-fn*
                            (loop for nm in lib-names
                                  append (funcall *op-homomorphisms-fn* nm (op-audit-scope nm lib-names))))))
          (dolist (qs qsols)
            (unless (eq :group (gethash (qsolver-op qs) kr))
              (setf (gethash (qsolver-op qs) kr) :prefix-quotient)))
          (populate-sym-binary-ops (remove-duplicates (append *grammar* lib-names)) comm idem diag)
          (make-sym-catalog :comm-ops comm :idem-ops idem :diag-ops diag :kr-classes kr
                            :law-solvers (append base-sols lib-sols)
                            :qsolvers qsols :dual-charts dcharts :analogies analogs)))))

(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))
