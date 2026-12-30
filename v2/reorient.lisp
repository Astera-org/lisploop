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

(defun solve-reoriented-unknown (solver term unknown result table mask share leaves fresh-bank max-size ledger budget start)
  (multiple-value-bind (determined to-table) (if (= share 1) table (subspace table mask))
    (let* ((pull2 (if to-table (lambda (c) (reindex to-table c)) #'identity))
           (bank (funcall fresh-bank determined pull2 nil))
           (left (max 0 (- budget (- (ledger-total ledger) start))))
           (class (find-column bank (funcall pull2 (cdr (assoc (term-head unknown) leaves)))
                               (term-type unknown) max-size ledger left)))
      (incf (solver-candidates solver) (bank-candidates bank))
      (when class
        (setf (solver-answer solver) (cls-term class)
              (solver-guard solver) (replay-guard term unknown (cls-term class) result)
              (solver-grade solver) :observed)
        t))))

(defun solve-reoriented-unique-guard (solver table mask fresh-bank max-size ledger budget start)
  (let ((bank (funcall fresh-bank table #'identity '(:bool)))
        (left (max 0 (- budget (- (ledger-total ledger) start)))))
    (add-constant bank t :bool) (add-constant bank nil :bool)
    (let ((class (find-column bank mask :bool max-size ledger left)))
      (incf (solver-candidates solver) (bank-candidates bank))
      (when class (setf (solver-unique-guard solver) (cls-term class)) t))))

(defun reorient-term (term unknown
                      &key ranges inner op-names constants (result-name 'c) (max-size 9)
                           (min-share 0) (ledger (make-ledger)) (budget 5000000) (reading-budget 0))
  "Solve c = TERM for its variable UNKNOWN."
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
                                   (append (mapcar (lambda (v) (cdr (assoc (term-head v) leaves))) knowns)
                                           (list value))
                                   (space-n wide))))
        (charge ledger :dependency (space-n wide))
        (multiple-value-bind (table to-wide)
            (if inner
                (subspace wide (map 'simple-vector (lambda (u) (and (member u inner :test #'cell=) t))
                                    (cdr (assoc (term-head unknown) leaves)))
                          :name (list :table term))
                wide)
          (let* ((pull (lambda (c) (if to-wide (reindex to-wide c) c)))
                 (leaves (loop for (name . column) in leaves collect (cons name (funcall pull column))))
                 (value (funcall pull value))
                 (mask (funcall pull wide-mask))
                 (share (if (zerop (space-n table)) 0 (/ (count t mask) (space-n table))))
                 (solver (make-solver :term term :unknown unknown :result result :share share
                                      :rows (space-n table) :candidates 0)))
            (flet ((fresh-bank (space pull2 types &optional (over knowns))
                     (let ((bank (make-bank space op-names :types types)))
                       (dolist (v over) (add-leaf bank v (funcall pull2 (cdr (assoc (term-head v) leaves)))))
                       (add-leaf bank result (funcall pull2 value))
                       (loop for (type . values) in constants do (dolist (c values) (add-constant bank c type)))
                       bank)))
              (cond ((zerop share) (push "the unknown is determined on no row" notes))
                    ((< share min-share) (push "the unknown is determined below min-share" notes))
                    ((not (solve-reoriented-unknown solver term unknown result table mask share leaves
                                                    #'fresh-bank max-size ledger budget start))
                     (push "no term found for the unknown" notes)))
              (cond ((= share 1) (setf (solver-unique-guard solver) (true)))
                    ((and (solver-answer solver)
                          (not (solve-reoriented-unique-guard solver table mask #'fresh-bank
                                                              max-size ledger budget start)))
                     (push "no term found for the uniqueness mask" notes)))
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

(defstruct qsolver kind op arg-types res-type pos answer solver)
(defstruct dual-chart phi psi (type (seq-of :int)))
(defstruct op-fiber
  op arg-types res-type pos unknown knowns result
  cand-terms (solvers '()) nonneg-out-p origin-elems-p (empty-default *none*) (grade :tested))

(defstruct hof-witness
  "Backward relational fiber propagator for a 1-hole HOF learned purely from traced RUN-EXPERIMENT
executions over call-event space T and within-row pair space T^(2) (Generalized X2)."
  name param-names f-arity
  perm-seq-idx subseq-seq-idx len-term
  domain-mode call-count-sexp arg-sexps source-specs
  out-pos-mode exact-laws cand-law order-le-sexp order-lt-sexp
  (grade :tested) (work 0))

(defvar *use-dual-charts* :auto
  "Invertible dual-chart control: T or :AUTO queries (Phi, Psi) from :INSTANCES; NIL disables; or a list of DUAL-CHARTs.")
(defvar *grammar*)
(defvar *use-symmetry* t
  "Master switch for the store-native :INSTANCES symmetry, Krohn-Rhodes & conservation catalog.")
(defvar *active-sym-catalog* nil
  "Per-search cached SYM-CATALOG view assembled from :INSTANCES.")

(defstruct sym-catalog
  comm-ops idem-ops diag-ops inv-ops kr-classes law-solvers qsolvers dual-charts fibers)

(defun positive-instance-data-p (trait data)
  (case trait
    (:op-law (and (consp data) (member (car data) '(:group :section)) (not (null (cdr data)))))
    (:op-dual-chart (dual-chart-p data))
    ((:op-qsolver :op-fiber :hof-witness) (not (null data)))
    (t t)))

(defun row-deps-in-scope-p (row scope)
  (loop for (nm) in (instance-row-deps row)
        always (or (not (gethash nm (kernel-library-entries *kernel*)))
                   (member nm scope :test #'eq))))

(defun ensure-instance (trait name sig thunk &key op ledger (scope nil scope-p))
  "Query or compute (TRAIT NAME SIG) in KERNEL-INSTANCES; when SCOPE is supplied, positive discoveries
reuse across library extensions as long as their referenced operators stay current and in SCOPE (IRAE.md §10.4 #1)."
  (let* ((sdig (and scope-p (sexp-digest scope)))
         (hit (lookup-instance trait name sig)))
    (if (and hit (or (not scope-p)
                     (and (row-deps-in-scope-p hit scope)
                          (or (positive-instance-data-p trait (instance-row-data hit))
                              (eql sdig (instance-row-scope-digest hit))))))
        (instance-row-data hit)
        (let* ((use-ledger (or ledger (make-ledger)))
               (before (ledger-total use-ledger))
               (vals (multiple-value-list (funcall thunk use-ledger))))
          (incf (kernel-instance-work *kernel*) (- (ledger-total use-ledger) before))
          (record-instance trait name sig (first vals)
                           :op op :terms (second vals) :trial-id (or (third vals) *none*)
                           :grade (or (fourth vals) :tested)
                           :scope-digest sdig)
          (first vals)))))

(defun scope-reorient-work () (kernel-instance-work *kernel*))

(defun op-reflected-p (name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (eq :reflected (entry-note e)))))

(defun first-order-library-names (&optional (names *library*))
  (remove-if (lambda (nm)
               (let ((e (gethash nm (kernel-library-entries *kernel*))))
                 (and e (eq :hof (entry-origin e)))))
             names))

(defun op-audit-scope (name names)
  (if (op-reflected-p name) names (remove-if #'op-reflected-p names)))

(defun polymorphic-seq-pool (seq-type count seed &optional fixed-len)
  (if fixed-len
      (let ((etp (second seq-type)) (state (sb-ext:seed-random-state seed)))
        (loop repeat count
              collect (coerce (loop repeat fixed-len collect (made-up-value etp state nil 4)) 'simple-vector)))
      (mapcar #'cdar (made-up-rows (list (var 'u seq-type)) count :seed seed :max-len 5))))

(defun subst-var-by-name (tm var-name repl)
  (substitute-free tm (list (cons (var var-name (term-type repl)) repl))))

(defun unary-seq-ops (names &optional (seq-type (seq-of :int)))
  (remove-if-not (lambda (name)
                   (let ((op (find-op name (list seq-type) nil)))
                     (and op (equal (op-res op) seq-type))))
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
                    (comm (and (notevery #'status-p out) (col= out (reindex swap-map out))))
                    (idem (and (plusp (length dout)) (values-only-p dout) (col= dout din)))
                    (diag (and (not idem) (plusp (length dout)) (values-only-p dout)
                               (not (position (svref dout 0) dout :test-not #'cell=))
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

(defun ensure-numeric-solvers (st)
  (ensure-instance
   :numeric-solvers :numeric st
   (lambda (ledger)
     (if (gf-type-p st)
         (let ((vals (type-values st)))
           (multiple-value-bind (sols tid)
               (reorient-numeric-pair st '(+ - * / = if) (list vals vals) (list vals vals)
                                      nil 5 1/2 200000 ledger)
             (values sols (loop for s in sols append (list (solver-term s) (solver-answer s))) tid)))
         (let* ((inner (coerce (iota-range-vec -6 6) 'list))
                (wide (coerce (iota-range-vec -12 12) 'list))
                (u (var 'u :int)))
           (multiple-value-bind (sols tid0)
               (reorient-numeric-pair :int '(+ - * / mod < = if) (list wide inner) (list inner wide)
                                      inner 7 9/10 2000000 ledger)
             (multiple-value-bind (dbl tid1)
                 (reorient-term (app '+ u u) u :ranges (list wide) :op-names '(+ - * / mod)
                                :constants '((:int 0 1)) :max-size 7 :min-share 9/10
                                :ledger ledger :budget 2000000)
               (let ((all (if (solver-answer dbl) (append sols (list dbl)) sols)))
                 (values all
                         (loop for s in all append (list (solver-term s) (solver-answer s)))
                         (if (solver-answer dbl) tid1 tid0))))))))))

(defun ensure-decode-solvers (type)
  "Query pos=1 algebraic solvers for + (and * on scalars or finite fields) over TYPE from :INSTANCES."
  (let* ((seq-p (seq-type-p type)) (st (if seq-p (second type) type)))
    (unless (numeric-type-p st) (return-from ensure-decode-solvers nil))
    (loop for s in (ensure-numeric-solvers st) for tm = (solver-term s)
          when (and (member (op-name (term-head tm)) (if (and seq-p (eq st :int)) '(+) '(+ *)))
                    (eq (solver-unknown s) (second (term-args tm))))
            collect s)))

(defun name-audit-types (nm)
  (let ((e (gethash nm (kernel-library-entries *kernel*))) (out '()))
    (dolist (tp (and e (entry-seed-types e))) (push tp out))
    (dolist (d (gethash nm (kernel-opdefs *kernel*)) out)
      (when (in-scope-p d)
        (dolist (tp (cons (opdef-res d) (opdef-args d))) (push tp out))))))

(defun active-audit-types (&optional scope)
  (remove-duplicates
   (append '(:int :bool (:seq :int) (:seq :bool) (:seq (:seq :int)))
           (remove-if-not (lambda (tp) (and (ground-type-p tp) (not (fn-type-p tp))))
                          (mapcan #'name-audit-types (append *grammar* scope))))
   :test #'equal :from-end t))

(defun resolve-op-audit-target (name scope &optional arity)
  (let* ((def (find-if #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
         (atypes (and def (or (null arity) (= arity (length (opdef-args def))))
                      (concrete-audit-arg-types name def (active-audit-types scope))))
         (op (and atypes (find-op name atypes nil))))
    (when (and op (in-scope-p (op-def op)))
      (values op atypes))))

(defun concrete-audit-arg-types (name def allowed-types)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (loop for at in (list (cdr (and e (entry-seed-types e))) (mapcar #'default-vocab-type (opdef-args def)))
          for op = (and (<= 1 (length at) 2) (every #'ground-type-p at) (find-op name at nil))
          when (and op (eq def (op-def op)) (subsetp (cons (op-res op) at) allowed-types :test #'equal))
            return at)))

(defun reorient-arg-range (tp unary state)
  (let ((fsize (finite-domain-size tp)) (cap (if unary 32 10)))
    (cond ((and fsize (<= fsize cap)) (type-values tp))
          ((eq :int (type-kind tp))
           (if unary (coerce (iota-range-vec -12 12) 'list) '(0 1 -1 2 -2 3 -3 5 -5 7)))
          ((seq-type-p tp) (polymorphic-seq-pool tp (+ cap 0) (+ 20261200 (random 1000 state))))
          (t (remove-duplicates (loop repeat cap collect (made-up-value tp state nil 4))
                                :test #'cell=)))))

(defun instance-reorient-ranges (arg-types)
  (let ((unary (null (rest arg-types))) (state (sb-ext:seed-random-state 20261203)))
    (loop for tp in arg-types collect (reorient-arg-range tp unary state))))

(defun solver-surjective-on-pool-p (s ledger)
  "True when SOLVER S has forward uniqueness SHARE = 1 and its replay guard holds identically across
an independent codomain x knowns pool (distinguishing Rung-I :GROUP bijections from Rung-II :SECTION
partial injections such as DBL or integer *)."
  (unless (and (solver-answer s) (= 1 (solver-share s)))
    (return-from solver-surjective-on-pool-p nil))
  (let* ((vars (term-variables (solver-term s)))
         (knowns (remove (solver-unknown s) vars :test #'eq))
         (unary (null knowns))
         (state (sb-ext:seed-random-state 20261219))
         (raw-r (reorient-arg-range (term-type (solver-result s)) unary state))
         (rpool (subseq raw-r 0 (min (if unary 25 8) (length raw-r))))
         (kpools (loop for kv in knowns
                       for kp = (reorient-arg-range (term-type kv) nil state)
                       collect (subseq kp 0 (min 8 (length kp))))))
    (multiple-value-bind (sp leaves gcol)
        (term-table (solver-guard s) (cons (solver-result s) knowns) (cons rpool kpools)
                    :ledger ledger :persist nil)
      (declare (ignore leaves))
      (and (plusp (space-n sp)) (not (position t gcol :test-not #'eq))))))

(defun maybe-register-finite-inv-simp (name atypes s)
  (let* ((tp (first atypes)) (fsize (and (null (cdr atypes)) (finite-domain-size tp)))
         (ans (solver-answer s))
         (inv-nm (and fsize (<= fsize 64) (eq :app (term-kind ans)) (= 1 (length (term-args ans)))
                      (eq (solver-result s) (first (term-args ans))) (op-name (term-head ans)))))
    (unless (and fsize (<= fsize 64) (equal tp (term-type (solver-result s))))
      (return-from maybe-register-finite-inv-simp nil))
    (let ((x (var 'x tp)))
      (register-simp-law (make-law (app name (app name x)) x :observed))
      (when (and inv-nm (not (eq name inv-nm)))
        (register-simp-law (make-law (app name (app inv-nm x)) x :observed))
        (register-simp-law (make-law (app inv-nm (app name x)) x :observed))))))

(defun specialize-solver-types (solver tbindings)
  "Instantiate schematic type variables in SOLVER under TBINDINGS, rebuilding its replay guard (IRAE.md §10.3 #2)."
  (if (null tbindings)
      solver
      (let* ((tm (instantiate-term-types (solver-term solver) tbindings))
             (uk (instantiate-term-types (solver-unknown solver) tbindings))
             (res (instantiate-term-types (solver-result solver) tbindings))
             (ans (and (solver-answer solver) (instantiate-term-types (solver-answer solver) tbindings)))
             (rd (and (solver-reading solver) (instantiate-term-types (solver-reading solver) tbindings)))
             (ug (and (solver-unique-guard solver) (instantiate-term-types (solver-unique-guard solver) tbindings)))
             (cp (copy-solver solver)))
        (setf (solver-term cp) tm (solver-unknown cp) uk (solver-result cp) res (solver-answer cp) ans
              (solver-reading cp) rd (solver-unique-guard cp) ug
              (solver-guard cp) (if rd (true) (replay-guard tm uk ans res)))
        cp)))

(defun sentinel-verify-bindings (tvs)
  (mapcar (lambda (tv) (cons tv (if (numeric-type-variable-p tv) (gf 5) :bool))) tvs))

(defun solver-valid-on-sentinel-p (s rung ledger)
  (and (or (not (eq rung :group)) (solver-surjective-on-pool-p s ledger))
       (let* ((vars (term-variables (solver-term s))) (unary (null (cdr vars)))
              (state (sb-ext:seed-random-state 20261223))
              (pools (loop for v in vars
                           for p = (reorient-arg-range (term-type v) unary state)
                           collect (subseq p 0 (min (if unary 20 8) (length p)))))
              (inv-tm (substitute-term (solver-answer s)
                                       (list (cons (solver-result s) (solver-term s)))))
              (chk (app 'try (app '= inv-tm (solver-unknown s)) (false))))
         (multiple-value-bind (sp leaves gcol)
             (term-table chk vars pools :ledger ledger :persist nil)
           (declare (ignore leaves))
           (and (plusp (space-n sp)) (>= (count t gcol) (* 9/10 (space-n sp))))))))

(defun maybe-generalize-op-solver (def rung s ledger)
  "Lift ground-discovered SOLVER S to DEF's principal schematic signature when verified on an independent
carrier (:BOOL for :ANY/:EQ, (:GF 5) for :RING/:FIELD; IRAE.md §10.3 #2)."
  (let* ((tvs (and def (solver-answer s) (null (solver-reading s))
                   (type-variables (cons (opdef-res def) (opdef-args def)))))
         (args (and tvs (term-args (solver-term s))))
         (pos (and args (position (solver-unknown s) args :test #'eq))))
    (unless (and tvs pos (every (lambda (a) (eq :var (term-kind a))) args))
      (return-from maybe-generalize-op-solver s))
    (handler-case
        (let* ((*rigid-type-vars* tvs)
               (env (cons (cons (term-head (solver-result s)) (opdef-res def))
                          (mapcar (lambda (a pat) (cons (term-head a) pat)) args (opdef-args def))))
               (stm (parse-term (term->sexp (solver-term s)) env (opdef-res def)))
               (suk (nth pos (term-args stm)))
               (sres (var (term-head (solver-result s)) (opdef-res def)))
               (sans (parse-term (term->sexp (solver-answer s)) env (nth pos (opdef-args def))))
               (sug (and (solver-unique-guard s) (parse-term (term->sexp (solver-unique-guard s)) env :bool)))
               (cand (make-solver :term stm :unknown suk :result sres :share (solver-share s)
                                  :answer sans :unique-guard sug :guard (true) :grade (solver-grade s)
                                  :rows (solver-rows s) :work (solver-work s) :candidates (solver-candidates s)))
               (test-s (specialize-solver-types cand (sentinel-verify-bindings tvs))))
          (if (solver-valid-on-sentinel-p test-s rung ledger) cand s))
      (error () s))))

(defun compute-op-law-instance (name scope ledger)
  (let ((*library* scope))
    (multiple-value-bind (op atypes) (resolve-op-audit-target name scope)
      (unless op (return-from compute-op-law-instance nil))
      (let* ((unary-base-p (and (null (cdr atypes)) (not (op-reflected-p name))))
             (ranges (instance-reorient-ranges atypes))
             (op-names (append '(+ - * / mod < = if) scope))
             (msz (if unary-base-p 4 3))
             (bud (cond ((op-reflected-p name) 60000) (unary-base-p 5000000) (t 600000)))
             (sols '()) (last-tid *none*))
        (dotimes (pos (length atypes))
          (multiple-value-bind (s tid)
              (reorient name atypes pos :ranges ranges :op-names op-names
                        :constants '((:int 0 1) (:bool nil t)) :max-size msz :min-share 9/10
                        :ledger ledger :budget bud)
            (when (solver-answer s) (push s sols) (setf last-tid tid))))
        (setf sols (nreverse sols))
        (let* ((rung (cond ((null sols) :reset)
                           ((and (= (length sols) (length atypes))
                                 (every (lambda (s) (solver-surjective-on-pool-p s ledger)) sols))
                            (maybe-register-finite-inv-simp name atypes (first sols))
                            :group)
                           (t :section)))
               (gsols (mapcar (lambda (s) (maybe-generalize-op-solver (op-def op) rung s ledger)) sols)))
          (values (cons rung gsols)
                  (loop for s in gsols append (list (solver-term s) (solver-answer s)))
                  last-tid))))))

(defun ensure-op-law-instance (name scope)
  (ensure-instance :op-law name :any (lambda (ledger) (compute-op-law-instance name scope ledger)) :scope scope))

(defun synth-one-col (space ops leaves target type max-size ledger &optional (budget 400000))
  (let* ((ltypes (mapcar (lambda (vc) (term-type (car vc))) leaves))
         (btypes (remove-duplicates (append (list type (seq-of :int) :int :bool) ltypes) :test #'equal))
         (bank (make-bank space ops :types btypes)))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (when (eq :bool type) (add-constant bank nil :bool) (add-constant bank t :bool))
    (when (gf-type-p type) (add-constant bank 0 type) (add-constant bank 1 type))
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

(defun build-qsolver (kind name arg-types res-type pos u k c iv ans)
  (let* ((tm (if (= pos 0) (app name u k) (app name k u)))
         (rd (and (eq kind :prefix)
                  (app 'tabulate (app 'length c) (lam (list iv) (app 'at u iv)))))
         (sol (make-solver :term tm :unknown u :result c :answer ans
                           :guard (if rd (true) (replay-guard tm u ans c))
                           :unique-guard (true) :reading rd :share 1 :grade :tested)))
    (make-qsolver :kind kind :op name :arg-types arg-types :res-type res-type
                  :pos pos :answer ans :solver sol)))

(defun qsolver-length-spec (sub ucol kcol ccol kvar cvar k-seq-p ledger)
  (let* ((n (space-n sub)) (lu (map 'simple-vector #'length ucol))
         (lc (map 'simple-vector #'length ccol))
         (lk (and k-seq-p (map 'simple-vector #'length kcol)))
         (lcols (if lk (list lk lc) (list lc)))
         (lleaves (if lk
                      (list (cons (var 'lk :int) lk) (cons (var 'lc :int) lc))
                      (list (cons (var 'lc :int) lc)))))
    (charge ledger :dependency n)
    (when (= 1 (nth-value 1 (dependency lu lcols n)))
      (let ((ltm (synth-one-col sub '(+ - / mod) lleaves lu :int 3 ledger)))
        (return-from qsolver-length-spec
          (when ltm
            (let ((s1 (subst-var-by-name ltm 'lc (app 'length cvar))))
              (values :exact (if lk (subst-var-by-name s1 'lk (app 'length kvar)) s1)
                      sub ucol kcol ccol lu))))))
    (let ((pmask (map 'simple-vector
                      (lambda (u-l c-l k-v)
                        (and (plusp c-l) (>= u-l c-l) (or (not k-seq-p) (>= (length k-v) c-l)) t))
                      lu lc kcol)))
      (when (>= (count t pmask) 12)
        (multiple-value-bind (psub back) (subspace sub pmask)
          (values :prefix (app 'length cvar) psub
                  (reindex back ucol) (reindex back kcol) (reindex back ccol) (reindex back lc)))))))

(defun synth-qsolver-elem (name pos-sp leaves ue etp ledger)
  (let ((core (if (eq etp :int) '(+ - / mod length at) '(+ - * = if length at))))
    (or (synth-one-col pos-sp core leaves ue etp 7 ledger 400000)
        (let ((lib-ops (remove-if-not
                        (lambda (nm)
                          (some (lambda (d)
                                  (and (in-scope-p d) (<= (length (opdef-args d)) 2)
                                       (not (seq-type-p (opdef-res d)))))
                                (gethash nm (kernel-opdefs *kernel*))))
                        (first-order-library-names))))
          (and lib-ops
               (synth-one-col pos-sp (append core lib-ops) leaves ue etp 7 ledger
                              (if (op-reflected-p name) 60000 800000)))))))

(defun exploded-pos-qsolver (name arg-types res-type pos sub us ks cs u k c iv ledger)
  (let ((k-seq-p (seq-type-p (term-type k))) (etp (second res-type)))
    (multiple-value-bind (kind len-tm rsub ru rk rc counts)
        (qsolver-length-spec sub us ks cs k c k-seq-p ledger)
      (unless kind (return-from exploded-pos-qsolver nil))
      (multiple-value-bind (pos-sp home idx) (explode rsub counts)
        (when (< (space-n pos-sp) 16) (return-from exploded-pos-qsolver nil))
        (let ((ue (element-column (reindex home ru) idx))
              (kp (reindex home rk)) (cp (reindex home rc)))
          (charge ledger :dependency (space-n pos-sp))
          (when (= 1 (nth-value 1 (dependency ue (list kp cp idx) (space-n pos-sp))))
            (let ((etm (synth-qsolver-elem name pos-sp (list (cons k kp) (cons c cp) (cons iv idx))
                                           ue etp ledger)))
              (and etm (build-qsolver kind name arg-types res-type pos u k c iv
                                      (app 'tabulate len-tm (lam (list iv) etm)))))))))))

(defun exploded-qsolver (name arg-types res-type pos pools ops ledger)
  (let* ((utp (nth pos arg-types)) (ktp (nth (- 1 pos) arg-types))
         (u (var 'u utp)) (k (var 'k ktp)) (c (var 'c res-type))
         (iv (var 'i :int)) (term (if (= pos 0) (app name u k) (app name k u)))
         (upool (first pools)) (kpool (second pools)))
    (multiple-value-bind (sp leaves val tid)
        (term-table term (list u k) (list upool kpool) :ledger ledger)
      (when (< (space-n sp) 16) (return-from exploded-qsolver nil))
      (let* ((us (cdr (assoc 'u leaves))) (ks (cdr (assoc 'k leaves)))
             (hit (or (and (seq-type-p utp) (seq-type-p res-type)
                           (exploded-pos-qsolver name arg-types res-type pos sp us ks val u k c iv ledger))
                      (progn (charge ledger :dependency (space-n sp))
                             (when (= 1 (nth-value 1 (dependency us (list ks val) (space-n sp))))
                               (let ((ans (synth-one-col sp ops (list (cons k ks) (cons c val))
                                                         us utp 3 ledger 80000)))
                                 (and ans (build-qsolver :exact name arg-types res-type pos u k c iv ans))))))))
        (values hit tid)))))

(defun non-local-bijection-p (sp ucol out n ledger)
  (and (>= n 12)
       (progn (charge ledger :dependency n) (= 1 (nth-value 1 (dependency ucol (list out) n))))
       (some (lambda (u y)
               (not (equalp (sort (copy-seq u) #'canonical-cell<)
                            (sort (copy-seq y) #'canonical-cell<))))
             ucol out)
       (multiple-value-bind (pos home idx) (explode sp (map 'simple-vector #'length ucol))
         (charge ledger :dependency (space-n pos))
         (< (nth-value 1 (dependency (element-column (reindex home out) idx)
                                     (list (element-column (reindex home ucol) idx))
                                     (space-n pos)))
            1))))

(defun audit-one-dual-chart (name sp ucol cvar scope ledger &optional known-psi (seq-type (seq-of :int)))
  (let ((op (find-op name (list seq-type) nil)))
    (unless (and op (equal (op-res op) seq-type)) (return-from audit-one-dual-chart nil))
    (multiple-value-bind (raw fks spents w tid)
        (run-experiment op sp (list (cons 'u ucol)) :ledger ledger :charge-tag :reorient)
      (declare (ignore fks spents w))
      (let ((vmask (map 'simple-vector (lambda (u y) (and (simple-vector-p y) (= (length u) (length y))))
                        ucol raw)))
        (unless (>= (count t vmask) 12) (return-from audit-one-dual-chart nil))
        (multiple-value-bind (sub back) (subspace sp vmask)
          (let ((us (reindex back ucol)) (ys (reindex back raw)))
            (unless (non-local-bijection-p sub us ys (space-n sub) ledger)
              (return-from audit-one-dual-chart nil))
            (let ((psi (or (and known-psi
                                (multiple-value-bind (got gw) (term-column known-psi sub (list (cons 'c ys)))
                                  (charge ledger :reorient gw) (and (col= got us) known-psi)))
                           (synth-one-col sub (unary-seq-ops scope seq-type) (list (cons cvar ys)) us seq-type 3 ledger)
                           (and (not (op-reflected-p name))
                                (synth-one-col sub scope (list (cons cvar ys)) us seq-type 4 ledger 400000)))))
              (and psi (values (make-dual-chart :phi name :psi psi :type seq-type) (list psi) tid)))))))))

;;; Operator-table homomorphism discovery (DISCOVER-OPERATOR-ANALOGIES / ENSURE-OP-HOMOMORPHISMS)
;;; was retired from the runtime kernel: observational bank equivalence, O(1) qsolver hash-joins,
;;; dual charts, X6 rewrite laws, and task-level projection watchers subsume its synthesis roles
;;; (see v2/notes/retired-mechanisms.md; standalone X9 probe lives in v2/gates/x9.lisp).

(defun compute-op-qsolvers (name scope ledger)
  (let ((*library* scope))
    (multiple-value-bind (op atypes) (resolve-op-audit-target name scope 2)
      (when (and op (seq-type-p (op-res op)))
        (let ((qlist '()) (tid *none*) (ops (append '(+ - * / mod < = if) scope)))
          (dotimes (pos 2 (values (nreverse qlist) (mapcar #'qsolver-answer qlist) tid))
            (let ((pools (list (reorient-arg-range (nth pos atypes) nil (sb-ext:seed-random-state 20261208))
                               (reorient-arg-range (nth (- 1 pos) atypes) nil (sb-ext:seed-random-state 20261209)))))
              (multiple-value-bind (qs qtid)
                  (exploded-qsolver name atypes (op-res op) pos pools ops ledger)
                (when qs (push qs qlist) (setf tid qtid))))))))))

(defun ensure-op-dual-chart (name scope &optional known-psi (seq-type (seq-of :int)))
  (ensure-instance
   :op-dual-chart name seq-type
   (lambda (ledger)
     (let* ((*library* scope)
            (ucol (coerce (append (polymorphic-seq-pool seq-type 16 20261208 4)
                                  (polymorphic-seq-pool seq-type 8 20261209))
                          'simple-vector))
            (sp (make-space (length ucol) :name :chart-exp)))
       (audit-one-dual-chart name sp ucol (var 'c seq-type) scope ledger known-psi seq-type)))
   :scope scope))

(defun verify-cand-terms-cover-p (cands sp ucol vcols ledger)
  (let ((outs (mapcar (lambda (tm)
                        (multiple-value-bind (col w) (term-column tm sp vcols)
                          (charge ledger :reorient w) col))
                      cands)))
    (dotimes (r (space-n sp) t)
      (let ((u (svref ucol r)))
        (unless (some (lambda (oc) (and (not (status-p (svref oc r))) (cell= u (svref oc r)))) outs)
          (return nil))))))

(defun group-fiber-extremes (groups ngroups ucol)
  (let ((sets (make-array ngroups :initial-element '())))
    (loop for g across groups for u across ucol do
      (pushnew u (svref sets g) :test #'cell=))
    (when (and (>= ngroups 3) (some #'cdr sets) (notany #'cddr sets))
      (let ((sorted (map 'simple-vector (lambda (s) (sort (copy-list s) #'canonical-cell<)) sets)))
        (values (map 'simple-vector #'first sorted)
                (map 'simple-vector (lambda (s) (car (last s))) sorted))))))

(defun synth-finite-fiber-cands (term u kvars sp ucol kcols cvar val ops ledger)
  (let ((n (space-n sp)) (utp (term-type u)))
    (when (or (< n 6) (seq-type-p utp)) (return-from synth-finite-fiber-cands nil))
    (multiple-value-bind (groups ngroups) (group-rows (append kcols (list val)) n)
      (charge ledger :dependency n)
      (multiple-value-bind (ulo uhi) (group-fiber-extremes groups ngroups ucol)
        (unless ulo (return-from synth-finite-fiber-cands nil))
        (let* ((reps (group-first-rows groups ngroups))
               (gsp (make-space ngroups :name :fiber-groups))
               (gleaves (cons (cons cvar (reindex reps val))
                              (mapcar (lambda (kv kc) (cons kv (reindex reps kc))) kvars kcols)))
               (tlo (synth-one-col gsp ops gleaves ulo utp 3 ledger 40000))
               (thi (and tlo (synth-one-col gsp ops gleaves uhi utp 3 ledger 40000)))
               (cands (and thi (remove-duplicates (list tlo thi) :test #'eq)))
               (vcols (acons (term-head cvar) val
                             (mapcar (lambda (kv kc) (cons (term-head kv) kc)) kvars kcols))))
          (when (and (cdr cands) (verify-cand-terms-cover-p cands sp ucol vcols ledger))
            (let* ((fvars (cons u kvars)) (st (sb-ext:seed-random-state 20261229))
                   (franges (mapcar (lambda (v) (reorient-arg-range (term-type v) (null kvars) st)) fvars)))
              (multiple-value-bind (fsp fleaves fval)
                  (term-table term fvars franges :ledger ledger :persist nil)
                (when (or (zerop (space-n fsp))
                          (verify-cand-terms-cover-p cands fsp (cdr (assoc (term-head u) fleaves))
                                                     (acons (term-head cvar) fval fleaves) ledger))
                  cands)))))))))

(defun parametric-seq-elem-op-p (def)
  "True when DEF has unary principal signature ((:SEQ TV)) -> TV for a pure :ANY or :EQ type variable TV,
certifying output-in-input element conservation by Reynolds-Wadler parametricity (IRAE.md §10.3 #1)."
  (and def (= 1 (length (opdef-args def)))
       (let ((a (first (opdef-args def))) (r (opdef-res def)))
         (and (seq-type-p a) (eq (second a) r) (member (type-variable-sort r) '(:any :eq)) t))))

(defun probe-seq-origin-fiber (op seq-tp res-tp ledger)
  (unless (and (seq-type-p seq-tp) (equal (second seq-tp) res-tp))
    (return-from probe-seq-origin-fiber nil))
  (when (parametric-seq-elem-op-p (op-def op))
    (let ((outs (run-experiment op (make-space 1 :name :empty-origin) (list (cons 'u (vector #())))
                                :ledger ledger :charge-tag :reorient :persist nil)))
      (return-from probe-seq-origin-fiber (values t (svref outs 0)))))
  (multiple-value-bind (sp leaves)
      (design-experiment-space (list (var 'u seq-tp)) 8 :mode :sentinels)
    (let ((outs (run-experiment op sp leaves :ledger ledger :charge-tag :reorient :persist nil))
          (ucol (cdar leaves)))
      (when (and (>= (space-n sp) 4)
                 (loop for r from 1 below (space-n sp)
                       for u = (svref ucol r) and y = (svref outs r)
                       always (and (not (status-p y)) (find y u :test #'cell=))))
        (values t (svref outs 0))))))

(defun has-neg-int-p (v)
  (or (and (integerp v) (minusp v))
      (and (simple-vector-p v) (some #'has-neg-int-p v))))

(defun nonneg-int-out-p (rtp sp ucol val)
  (and (eq :int rtp) (>= (space-n sp) 8)
       (every #'integerp val) (notany #'minusp val)
       (some #'has-neg-int-p ucol)))

(defun probe-pos-op-fiber (name op atypes rtp pos ranges ops ledger)
  (let* ((utp (nth pos atypes))
         (vars (loop for tp in atypes for i from 0 collect (var (if (= i pos) 'u 'k) tp)))
         (u (nth pos vars)) (kvars (remove u vars :test #'eq))
         (cvar (var 'c rtp)) (term (apply #'app name vars)))
    (unless (or (not (seq-type-p utp)) (eq :int rtp)
                (and (null kvars) (equal (second utp) rtp)))
      (return-from probe-pos-op-fiber nil))
    (multiple-value-bind (sp leaves val tid) (term-table term vars ranges :ledger ledger)
      (let* ((ucol (cdr (assoc 'u leaves)))
             (kcols (mapcar (lambda (kv) (cdr (assoc (term-head kv) leaves))) kvars))
             (cands (and (>= (space-n sp) 4)
                         (synth-finite-fiber-cands term u kvars sp ucol kcols cvar val ops ledger)))
             (nneg (nonneg-int-out-p rtp sp ucol val)))
        (multiple-value-bind (orig-p edef)
            (and (null kvars) (probe-seq-origin-fiber op utp rtp ledger))
          (when (or cands nneg orig-p)
            (let* ((fsize (and (null kvars) (finite-domain-size utp)))
                   (exhaustive-p (and fsize (<= fsize 32)
                                      (= (length (nth pos ranges)) fsize)
                                      (= (space-n sp) fsize)))
                   (grade (if exhaustive-p :certified :tested))
                   (method (if exhaustive-p :exhaustive :sampled))
                   (fsols (mapcar (lambda (ctm)
                                    (let ((s (make-solver :term term :unknown u :result cvar :answer ctm
                                                          :guard (replay-guard term u ctm cvar)
                                                          :unique-guard (false) :share 1/2 :grade grade)))
                                      (setf (solver-certificate s)
                                            (apply #'attest grade method (solver-statement s)))
                                      s))
                                  cands)))
              (values (make-op-fiber :op name :arg-types atypes :res-type rtp :pos pos
                                     :unknown u :knowns kvars :result cvar
                                     :cand-terms cands :solvers fsols :nonneg-out-p nneg
                                     :origin-elems-p orig-p :empty-default edef :grade grade)
                      cands tid))))))))

(defun compute-op-fiber-instance (name scope ledger)
  (let ((*library* scope))
    (multiple-value-bind (op atypes) (resolve-op-audit-target name scope)
      (unless op (return-from compute-op-fiber-instance nil))
      (let ((ranges (instance-reorient-ranges atypes))
            (ops (append '(+ - * / mod < = if) scope))
            (fibs '()) (terms '()) (tid *none*))
        (dotimes (pos (length atypes) (values (nreverse fibs) terms tid))
          (multiple-value-bind (fb fterms ftid)
              (probe-pos-op-fiber name op atypes (op-res op) pos ranges ops ledger)
            (when fb
              (push fb fibs)
              (setf terms (append fterms terms) tid ftid))))))))

(defun ensure-op-qsolvers (nm scope)
  (ensure-instance :op-qsolver nm :any (lambda (ledger) (compute-op-qsolvers nm scope ledger)) :scope scope))

(defun scope-qsolvers ()
  (let ((names (first-order-library-names)))
    (loop for nm in names
          for def = (first (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*))))
          when (and def (= 2 (length (opdef-args def))))
            append (ensure-op-qsolvers nm (op-audit-scope nm names)))))

(defun known-dual-chart-psi (nm stp lib-solvers)
  (loop for s in lib-solvers
        for tb = (and (= 1 (solver-share s)) (eq nm (op-name (term-head (solver-term s))))
                      (= 1 (length (term-args (solver-term s))))
                      (match-type (term-type (solver-result s)) stp nil))
        when (and tb (not (eq tb :fail)))
          return (instantiate-term-types (solver-answer s) tb)))

(defun scope-dual-charts (&optional lib-solvers)
  (when (null *use-dual-charts*) (return-from scope-dual-charts '()))
  (when (consp *use-dual-charts*) (return-from scope-dual-charts *use-dual-charts*))
  (let ((names (first-order-library-names)))
    (remove nil
            (mapcan (lambda (stp)
                      (mapcar (lambda (nm)
                                (ensure-op-dual-chart nm (op-audit-scope nm names)
                                                      (known-dual-chart-psi nm stp lib-solvers) stp))
                              (unary-seq-ops names stp)))
                    (remove-if-not #'seq-type-p (active-audit-types names))))))

(defun record-op-sym (op comm idem diag)
  (unless (and op (op-strict op) (= 2 (op-arity op)))
    (return-from record-op-sym nil))
  (destructuring-bind (c-p i-p d-c) (ensure-binary-sym-instance op)
    (if c-p (setf (gethash op comm) t))
    (if d-c (setf (gethash op diag) d-c))
    (if i-p (setf (gethash op idem) t))
    (let* ((tp (first (op-args op))) (fsize (and i-p (finite-domain-size tp))))
      (when (and fsize (<= fsize 64))
        (let ((x (var 'x tp)))
          (register-simp-law (make-law (app-op op (list x x)) x :observed)))))))

(defun verify-x6-law (law &key (count 64) (seed 20261206) (fuel 50000) ledger)
  "Test LAW across interventional :DOMAIN / :FUNCTIONS experiment rows (including FNVAL closures)
via metered RUN-EXPERIMENT, attaching a :TESTED certificate and indexing reducing rules in
KERNEL-REFLECT-RULES on survival (docs/plan_v2c.md §11.2 X6; IRAE.md §4.1, §12.2 #1)."
  (let* ((a (law-lhs law)) (b (law-rhs law)) (vars (equation-variables a b))
         (compared 0) (clean 0))
    (unless (equation-context-p a b vars) (return-from verify-x6-law :undecided))
    (multiple-value-bind (sp leaves) (design-experiment-space vars count :seed seed)
      (let ((xa (run-experiment a sp leaves :fuel fuel :ledger ledger))
            (xb (run-experiment b sp leaves :fuel fuel :ledger ledger)))
        (loop for u across xa for v across xb
              unless (or (fuel-out-p u) (fuel-out-p v)) do
                (incf compared)
                (unless (status-p u) (incf clean))
                (unless (cell= u v)
                  (setf (law-grade law) :refuted (law-certificate law) nil)
                  (return-from verify-x6-law :refuted)))
        (cond ((and (plusp compared) (>= clean (min 4 count)))
               (setf (law-grade law) :tested
                     (law-certificate law) (apply #'attest :tested :experiment (law-statement law)))
               (register-reflect-law law)
               :tested)
              (t :undecided))))))

(defun maybe-register-tested-inverse-law (a b tp)
  (let ((oa (find-op a (list tp) nil))
        (ob (find-op b (list tp) nil)))
    (when (and oa ob (equal tp (op-res oa)) (equal tp (op-res ob)))
      (let* ((x (var 'x tp))
             (lhs (app a (app b x))))
        (unless (eq x (reflect-simp-normalize lhs))
          (verify-x6-law (make-law lhs x :observed) :count 32 :seed 20261221))))))

(defun note-unary-inverse-pair (a b inv &optional tp)
  (when (and a b)
    (pushnew b (gethash a inv))
    (pushnew a (gethash b inv))
    (when tp
      (maybe-register-tested-inverse-law a b tp)
      (unless (eq a b) (maybe-register-tested-inverse-law b a tp)))))

(defun unary-app-head-on-var (tm)
  (and (eq :app (term-kind tm)) (= 1 (length (term-args tm)))
       (eq :var (term-kind (first (term-args tm))))
       (op-name (term-head tm))))

(defun record-catalog-inverses (lib-names kr dcharts inv)
  (dolist (nm lib-names)
    (let ((entry (and (eq :group (gethash nm kr))
                      (ensure-op-law-instance nm (op-audit-scope nm lib-names)))))
      (when (and entry (null (cddr entry)) (= 1 (length (term-args (solver-term (second entry))))))
        (let ((s (second entry)))
          (note-unary-inverse-pair nm (unary-app-head-on-var (solver-answer s)) inv
                                   (default-vocab-type (term-type (solver-unknown s))))))))
  (dolist (dc dcharts)
    (note-unary-inverse-pair (dual-chart-phi dc) (unary-app-head-on-var (dual-chart-psi dc)) inv
                             (dual-chart-type dc))))

(defun scope-sym-catalog ()
  "Assemble the active 4-rung SYM-CATALOG (:GROUP, :SECTION, :PREFIX-QUOTIENT, :RESET) + :OP-FIBER predictors from :INSTANCES."
  (or *active-sym-catalog*
      (let* ((lib-names (first-order-library-names))
             (kr (make-hash-table :test 'eq)) (comm (make-hash-table :test 'eq))
             (idem (make-hash-table :test 'eq)) (diag (make-hash-table :test 'eq))
             (inv (make-hash-table :test 'eq))
             (base-sols (ensure-numeric-solvers :int)) (lib-sols '()))
        (setf (gethash '+ kr) :group (gethash '- kr) :group (gethash '* kr) :section)
        (dolist (nm lib-names)
          (let ((entry (ensure-op-law-instance nm (op-audit-scope nm lib-names))))
            (when entry
              (setf (gethash nm kr) (car entry)
                    lib-sols (nconc lib-sols (copy-list (cdr entry)))))))
        (let ((qsols (scope-qsolvers))
              (dcharts (scope-dual-charts lib-sols))
              (fibers (loop for nm in lib-names
                            for sc = (op-audit-scope nm lib-names)
                            when (member (gethash nm kr) '(nil :reset :section))
                              append (ensure-instance :op-fiber nm :any
                                                      (lambda (ledger) (compute-op-fiber-instance nm sc ledger))
                                                      :scope sc))))
          (dolist (qs qsols)
            (unless (member (gethash (qsolver-op qs) kr) '(:group :section))
              (setf (gethash (qsolver-op qs) kr) :prefix-quotient)))
          (record-catalog-inverses lib-names kr dcharts inv)
          (dolist (tp (active-audit-types lib-names))
            (dolist (nm (remove-duplicates (append *grammar* lib-names)))
              (record-op-sym (find-op nm (list tp tp) nil) comm idem diag)))
          (make-sym-catalog :comm-ops comm :idem-ops idem :diag-ops diag :inv-ops inv :kr-classes kr
                            :law-solvers (append base-sols lib-sols)
                            :qsolvers qsols :dual-charts dcharts :fibers fibers)))))

(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))

(defun x6-discovery-scope (raw-scope)
  "Filter RAW-SCOPE for X6 law discovery: omit TRY (preventing defined-row (TRY X C) = X coincidences)
and binder/branching/partial primitives so enumeration reaches depth-2 *LIBRARY* functor compositions
up to size 5 within budget (IRAE.md §14.3 Defect 11, §14.6)."
  (remove-if (lambda (nm)
               (member nm '(try if tabulate fold scan where tuple left right call / mod)
                       :test #'eq))
             (remove-duplicates raw-scope :test #'eq)))

(defun collect-x6-law-candidates (ops max-size budget ledger)
  (let* ((vars (list (var 'f '(:fn (:int) :int))
                     (var 'g '(:fn (:int) :int))
                     (var 'p '(:fn (:int) :bool))
                     (var 'xs (seq-of :int))
                     (var 'x :int)))
         (btypes '(:int :bool (:seq :int) (:fn (:int) :int) (:fn (:int) :bool)))
         (cands '()))
    (multiple-value-bind (sp leaves) (design-experiment-space vars 24 :seed 20261207)
      (let ((bank (make-bank sp (cons 'call ops) :types btypes)))
        (loop for v in vars for (nil . col) in leaves do (add-leaf bank v col))
        (add-constant bank 0 :int) (add-constant bank 1 :int)
        (setf (bank-on-collision bank)
              (lambda (cls op args)
                (let* ((new (app-op op (mapcar #'cls-term args)))
                       (rep (cls-term cls))
                       (later (if (term< rep new) new rep))
                       (earlier (if (eq later new) rep new)))
                  (when (and (values-only-p (cls-col cls))
                             (term-variables later)
                             (subsetp (term-variables earlier) (term-variables later) :test #'eq)
                             (< (length cands) 160))
                    (push (cons later earlier) cands)))
                nil))
        (enumerate bank max-size ledger budget)))
    (nreverse cands)))

(defun maybe-verify-x6-pair (pair count ledger)
  (let ((nl (reflect-simp-normalize (car pair)))
        (nr (reflect-simp-normalize (cdr pair))))
    (unless (eq nl nr)
      (let* ((later (if (term< nr nl) nl nr))
             (earlier (if (eq later nl) nr nl))
             (law (and (term-variables later)
                       (subsetp (term-variables earlier) (term-variables later) :test #'eq)
                       (make-law later earlier :observed))))
        (and law (eq :tested (verify-x6-law law :count count :seed 20261299 :ledger ledger)) law)))))

(defun discover-x6-laws (&key (scope (remove-duplicates (append *grammar* *library*)))
                           (max-size 5) (count 64) (budget 150000) (ledger (make-ledger)))
  "Discover and attest reducing higher-order :FUNCTIONS & container/algebraic laws over SCOPE
via collision detection + fresh interventional RUN-EXPERIMENT trials, indexing verified laws in
KERNEL-REFLECT-RULES while excluding defined-only TRY coincidences (docs/plan_v2c.md §11.2 X6;
docs/information_routing_and_experimentation.md §4.1, §14.3 Defect 11, §14.6)."
  (let ((ops (x6-discovery-scope scope))
        (kept '()))
    (when ops
      (dolist (pair (collect-x6-law-candidates ops max-size budget ledger) (nreverse kept))
        (let ((law (maybe-verify-x6-pair pair count ledger)))
          (if law (push law kept)))))))

;;; --- Generalized X2: Traced-HOF Backward Fiber Witness Learning ---

(defun hof-probe-concrete-type (tp)
  "Instantiate every type variable inside TP to :INT (satisfying :ANY, :EQ, and :ORD)."
  (cond ((type-variable-p tp) :int)
        ((atom tp) tp)
        ((eq :fn (first tp))
         (fn-type (mapcar #'hof-probe-concrete-type (second tp))
                  (hof-probe-concrete-type (third tp))))
        (t (cons (first tp) (mapcar #'hof-probe-concrete-type (rest tp))))))

(defun hof-probe-entry-spec (entry)
  "For a 1-hole HOF ENTRY, return (VALUES F-NAME F-TYPE D-SPECS RET-TYPE AST) specialized to
concrete probe types; NIL when ENTRY does not have exactly one :FN parameter."
  (let ((f-specs '()) (d-specs '()))
    (dolist (sp (entry-params entry))
      (let ((ctp (hof-probe-concrete-type (second sp))))
        (if (fn-type-p ctp)
            (push (cons (first sp) ctp) f-specs)
            (push (cons (first sp) ctp) d-specs))))
    (when (= 1 (length f-specs))
      (let* ((fs (first f-specs))
             (ds (nreverse d-specs))
             (ret (hof-probe-concrete-type (entry-returns entry)))
             (env (cons fs ds))
             (ast (ignore-errors (parse-term (entry-program entry) env ret))))
        (when ast (values (car fs) (cdr fs) ds ret ast))))))

(defun make-random-table-fnval (arity ret-tp row-idx seq-len st trace-box)
  "Pure random lookup-table FNVAL over ARITY arguments returning RET-TP, logging every call
(ROW-IDX RET . ARGS) into TRACE-BOX so X2 sees zero spurious algebraic correlations."
  (let ((memo (make-hash-table :test 'equalp))
        (regime (mod row-idx (if (eq :bool ret-tp) 6 4))))
    (make-fnval
     'traced-f arity
     (lambda (&rest args)
       (let ((ret (multiple-value-bind (cached found) (gethash args memo)
                    (if found
                        cached
                        (setf (gethash args memo)
                              (cond ((eq :bool ret-tp)
                                     (case regime
                                       (0 nil)
                                       (1 t)
                                       (2 (zerop (random 4 st)))
                                       (3 (zerop (random 2 st)))
                                       (4 (plusp (random 4 st)))
                                       (5 (zerop (random 2 st)))
                                       (otherwise (zerop (random 2 st)))))
                                    ((eq :int ret-tp)
                                     (case regime
                                       (0 (random 3 st))
                                       (1 (let ((r (random (+ 3 (max 1 seq-len)) st)))
                                            (if (= r (+ 2 (max 1 seq-len))) -1 r)))
                                       (2 (- (random 9 st) 4))
                                       (otherwise (- (random 19 st) 9))))
                                    (t (made-up-value ret-tp st nil 4))))))))
         (push (list* row-idx ret args) (car trace-box))
         ret)))))

(defun hof-probe-data-val (tp row-idx base-len st)
  (cond ((eq :int tp)
         (let ((pool (vector -1 0 1 2 3 base-len 9 (- (random 7 st) 3))))
           (svref pool (mod (+ row-idx (random 3 st)) (length pool)))))
        ((eq :bool tp) (zerop (random 2 st)))
        ((seq-type-p tp)
         (let ((etp (second tp)))
           (coerce (loop for j below base-len
                         collect (if (and (eq :int etp) (zerop (mod row-idx 3)) (plusp j) (zerop (random 3 st)))
                                     (random 3 st)
                                     (if (eq :int etp) (- (random 11 st) 4) (made-up-value etp st nil 4))))
                   'simple-vector)))
        (t (made-up-value tp st nil 4))))

(defstruct hof-trace
  n-rows d-specs ret-type f-arg-types f-ret-type
  d-cols y-col ncalls-col row-calls
  t-n t-row t-step t-args t-ret)

(defun collect-hof-trace (ast f-name f-type d-specs ret-type count seed ledger)
  "Execute AST on COUNT diverse pure random-table closures, returning a HOF-TRACE over defined rows."
  (let* ((st (sb-ext:seed-random-state seed))
         (f-atypes (second f-type)) (f-rtype (third f-type)) (f-arity (length f-atypes))
         (rows '()) (attempts 0) (max-att (* 4 count)))
    (loop while (and (< (length rows) count) (< attempts max-att)) do
      (incf attempts)
      (let* ((r-idx (length rows))
             (base-len (svref #(0 1 2 3 4 5 4 3 5 2) (mod attempts 10)))
             (d-vals (mapcar (lambda (ds) (hof-probe-data-val (cdr ds) attempts base-len st)) d-specs))
             (trace-box (list '()))
             (fnv (make-random-table-fnval f-arity f-rtype attempts base-len st trace-box))
             (env (acons f-name fnv (mapcar (lambda (ds v) (cons (car ds) v)) d-specs d-vals))))
        (multiple-value-bind (y work) (run-term ast env :fuel 20000)
          (charge ledger :reorient (max 1 work))
          (let ((calls (nreverse (car trace-box))))
            (when (and (not (status-p y))
                       (notany (lambda (c) (status-p (second c))) calls))
              (push (list r-idx d-vals y calls) rows))))))
    (setf rows (nreverse rows))
    (let* ((nr (length rows))
           (nd (length d-specs))
           (d-cols (loop for k below nd
                         collect (map 'simple-vector (lambda (r) (nth k (second r))) rows)))
           (y-col (map 'simple-vector #'third rows))
           (rcalls (map 'simple-vector #'fourth rows))
           (ncalls (map 'simple-vector #'length rcalls))
           (tn (reduce #'+ ncalls))
           (t-row (make-array tn))
           (t-step (make-array tn))
           (t-ret (make-array tn))
           (t-args (loop repeat f-arity collect (make-array tn)))
           (pos 0))
      (dotimes (r nr)
        (loop for c in (svref rcalls r) for step from 0 do
          (setf (aref t-row pos) r (aref t-step pos) step (svref t-ret pos) (second c))
          (loop for a in (cddr c) for ac in t-args do (setf (svref ac pos) a))
          (incf pos)))
      (make-hof-trace :n-rows nr :d-specs d-specs :ret-type ret-type
                      :f-arg-types f-atypes :f-ret-type f-rtype
                      :d-cols d-cols :y-col y-col :ncalls-col ncalls :row-calls rcalls
                      :t-n tn :t-row t-row :t-step t-step :t-args t-args :t-ret t-ret))))

(defun hof-trace-eval-sexp (sexp env-types sp cols ledger)
  (let ((tm (ignore-errors (parse-term sexp env-types))))
    (when tm
      (multiple-value-bind (col w) (term-column tm sp cols)
        (charge ledger :reorient w)
        col))))

(defun hof-synth-col (sp ops leaves target type max-size ledger &optional (budget 40000))
  (let* ((ltypes (mapcar (lambda (vc) (term-type (car vc))) leaves))
         (btypes (remove-duplicates (append (list type (seq-of :int) :int :bool) ltypes) :test #'equal))
         (bank (make-bank sp ops :types btypes)))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank -1 :int) (add-constant bank 0 :int) (add-constant bank 1 :int)
    (when (eq :bool type) (add-constant bank nil :bool) (add-constant bank t :bool))
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

(defun hof-synth-col-or-step0 (sp ops leaves step-col target type max-size ledger)
  "Synthesize TARGET on SP over LEAVES directly, or via a 1-branch (if (= %step 0) T0 T1) split."
  (or (hof-synth-col sp ops leaves target type max-size ledger 120000)
      (when (and step-col (some #'zerop step-col) (some #'plusp step-col))
        (let ((m0 (map 'simple-vector #'zerop step-col))
              (m1 (map 'simple-vector #'plusp step-col)))
          (multiple-value-bind (sp0 b0) (subspace sp m0 :name :step0)
            (multiple-value-bind (sp1 b1) (subspace sp m1 :name :step1)
              (let* ((l0 (mapcar (lambda (vc) (cons (car vc) (reindex b0 (cdr vc)))) leaves))
                     (l1 (mapcar (lambda (vc) (cons (car vc) (reindex b1 (cdr vc)))) leaves))
                     (t0 (hof-synth-col sp0 ops l0 (reindex b0 target) type (min max-size 4) ledger 40000))
                     (t1 (and t0 (hof-synth-col sp1 ops l1 (reindex b1 target) type (max max-size 5) ledger 160000))))
                (when (and t0 t1)
                  (app 'if (app '= (var '%step :int) (const 0 :int)) t0 t1)))))))))

(defun hof-row-leaves (tr &optional include-y)
  (append (mapcar (lambda (ds col) (cons (var (car ds) (cdr ds)) col))
                  (hof-trace-d-specs tr) (hof-trace-d-cols tr))
          (and include-y (list (cons (var '%y (hof-trace-ret-type tr)) (hof-trace-y-col tr))))))

(defun hof-row-env-types (tr &optional include-y)
  (append (hof-trace-d-specs tr)
          (and include-y (list (cons '%y (hof-trace-ret-type tr))))))

(defun hof-row-env-cols (tr &optional include-y)
  (append (mapcar (lambda (ds col) (cons (car ds) col))
                  (hof-trace-d-specs tr) (hof-trace-d-cols tr))
          (and include-y (list (cons '%y (hof-trace-y-col tr))))))

(defun hof-trace-verify-row-sexp (sexp tr target include-y ledger)
  (let* ((sp (make-space (hof-trace-n-rows tr) :name :hof-rval))
         (col (hof-trace-eval-sexp sexp (hof-row-env-types tr include-y) sp
                                   (hof-row-env-cols tr include-y) ledger)))
    (and col (col= col target))))

(defun hof-learn-row-guards (tr tr-val ledger)
  "Learn row-level multiset-permutation, sub-multiset, and sequence-length invariants from TR & TR-VAL."
  (let ((perm-idx nil) (subseq-idx nil) (len-sexp nil)
        (rtp (hof-trace-ret-type tr)) (ycol (hof-trace-y-col tr)) (yv (hof-trace-y-col tr-val)))
    (when (seq-type-p rtp)
      (loop for ds in (hof-trace-d-specs tr) for dc in (hof-trace-d-cols tr)
            for dcv in (hof-trace-d-cols tr-val) for idx from 0
            when (equal (cdr ds) rtp) do
              (cond ((and (null perm-idx)
                          (every (lambda (y x) (multiset-stable-perm y x)) ycol dc)
                          (every (lambda (y x) (multiset-stable-perm y x)) yv dcv))
                     (setf perm-idx idx))
                    ((and (null subseq-idx)
                          (every (lambda (y x) (multiset-stable-positions y x)) ycol dc)
                          (every (lambda (y x) (multiset-stable-positions y x)) yv dcv))
                     (setf subseq-idx idx))))
      (unless perm-idx
        (let* ((rsp (make-space (hof-trace-n-rows tr) :name :hof-len))
               (ltarget (map 'simple-vector #'length ycol))
               (lval (map 'simple-vector #'length yv))
               (ltm (hof-synth-col rsp '(+ - length) (hof-row-leaves tr nil) ltarget :int 4 ledger 25000)))
          (when (and ltm (hof-trace-verify-row-sexp (term->sexp ltm) tr-val lval nil ledger))
            (setf len-sexp (term->sexp ltm))))))
    (values perm-idx subseq-idx len-sexp)))

(defun hof-build-source-set-domain (tr scalar-idxs seq-idxs)
  "Materialize canonical unary source-set call space T_dom from SCALAR-IDXS and SEQ-IDXS when
every non-empty trace row of TR evaluated F on every element of S(r) and nothing outside S(r)."
  (let* ((nr (hof-trace-n-rows tr))
         (dcols (hof-trace-d-cols tr))
         (rcalls (hof-trace-row-calls tr))
         (rows-elems (make-array nr))
         (rows-rets (make-array nr))
         (total 0))
    (dotimes (r nr)
      (let* ((calls (svref rcalls r))
             (elems (append (loop for si in scalar-idxs collect (svref (nth si dcols) r))
                            (loop for qi in seq-idxs append (coerce (svref (nth qi dcols) r) 'list)))))
        (cond ((null calls)
               (setf (svref rows-elems r) #() (svref rows-rets r) #()))
              (t
               (let ((ret-map (make-hash-table :test 'equalp)))
                 (dolist (c calls)
                   (let ((arg (third c)))
                     (unless (member arg elems :test #'cell=)
                       (return-from hof-build-source-set-domain nil))
                     (setf (gethash arg ret-map) (second c))))
                 (let ((ev (coerce elems 'simple-vector))
                       (rv (make-array (length elems))))
                   (loop for e across ev for k from 0 do
                     (multiple-value-bind (rv-k found) (gethash e ret-map)
                       (unless found (return-from hof-build-source-set-domain nil))
                       (setf (svref rv k) rv-k)))
                   (setf (svref rows-elems r) ev (svref rows-rets r) rv)
                   (incf total (length ev))))))))
    (when (plusp total)
      (let ((t-row (make-array total))
            (t-step (make-array total))
            (t-arg0 (make-array total))
            (t-ret (make-array total))
            (pos 0))
        (dotimes (r nr)
          (let ((ev (svref rows-elems r)) (rv (svref rows-rets r)))
            (dotimes (j (length ev))
              (setf (aref t-row pos) r (aref t-step pos) j
                    (svref t-arg0 pos) (svref ev j) (svref t-ret pos) (svref rv j))
              (incf pos))))
        (make-hof-trace :n-rows nr :d-specs (hof-trace-d-specs tr) :ret-type (hof-trace-ret-type tr)
                        :f-arg-types (hof-trace-f-arg-types tr) :f-ret-type (hof-trace-f-ret-type tr)
                        :d-cols dcols :y-col (hof-trace-y-col tr)
                        :ncalls-col (map 'simple-vector #'length rows-elems)
                        :row-calls rcalls
                        :t-n total :t-row t-row :t-step t-step :t-args (list t-arg0) :t-ret t-ret)))))

(defun hof-learn-call-domain (tr tr-val ledger)
  "Learn either chronological (:CHRON COUNT-SEXP ARG-SEXPS) or source-set (:SOURCE-SET SCALARS SEQS)
call-domain generator verified 100% on both TR and TR-VAL. Returns (VALUES MODE COUNT ARGS SPECS TR1 TR1-VAL)."
  (let* ((rsp (make-space (hof-trace-n-rows tr) :name :hof-cnt))
         (cnt-tm (hof-synth-col rsp '(+ - length) (hof-row-leaves tr t)
                                (hof-trace-ncalls-col tr) :int 4 ledger 25000)))
    (when (and cnt-tm (hof-trace-verify-row-sexp (term->sexp cnt-tm) tr-val
                                                 (hof-trace-ncalls-col tr-val) t ledger)
               (plusp (hof-trace-t-n tr)) (plusp (hof-trace-t-n tr-val)))
      (let* ((tsp (make-space (hof-trace-t-n tr) :name :hof-t))
             (tval-sp (make-space (hof-trace-t-n tr-val) :name :hof-tv))
             (trow (hof-trace-t-row tr)) (tvrow (hof-trace-t-row tr-val))
             (tleaves (cons (cons (var '%step :int) (hof-trace-t-step tr))
                            (mapcar (lambda (vc) (cons (car vc) (reindex trow (cdr vc))))
                                    (hof-row-leaves tr t))))
             (tvenv-t (cons (cons '%step :int) (hof-row-env-types tr-val t)))
             (tvenv-c (cons (cons '%step (hof-trace-t-step tr-val))
                            (mapcar (lambda (kc) (cons (car kc) (reindex tvrow (cdr kc))))
                                    (hof-row-env-cols tr-val t))))
             (arg-sexps '()) (ok t))
        (loop for ac in (hof-trace-t-args tr) for acv in (hof-trace-t-args tr-val)
              for atp in (hof-trace-f-arg-types tr) do
                (let ((atm (hof-synth-col-or-step0 tsp '(+ - at length =) tleaves
                                                   (hof-trace-t-step tr) ac atp 5 ledger)))
                  (if (and atm
                           (let ((got (hof-trace-eval-sexp (term->sexp atm) tvenv-t tval-sp tvenv-c ledger)))
                             (and got (col= got acv))))
                      (push (term->sexp atm) arg-sexps)
                      (setf ok nil))))
        (when ok
          (return-from hof-learn-call-domain
            (values :chron (term->sexp cnt-tm) (nreverse arg-sexps) nil tr tr-val))))))
  ;; Fallback Mode 2: canonical unary source-set domain (e.g. arg_min_or over [init] ++ xs)
  (when (= 1 (length (hof-trace-f-arg-types tr)))
    (let* ((a0 (first (hof-trace-f-arg-types tr)))
           (scalars (loop for ds in (hof-trace-d-specs tr) for k from 0 when (equal (cdr ds) a0) collect k))
           (seqs (loop for ds in (hof-trace-d-specs tr) for k from 0
                       when (and (seq-type-p (cdr ds)) (equal (second (cdr ds)) a0)) collect k)))
      (when (or scalars seqs)
        (let ((d-tr (hof-build-source-set-domain tr scalars seqs))
              (d-tv (hof-build-source-set-domain tr-val scalars seqs)))
          (when (and d-tr d-tv)
            (values :source-set nil nil (cons scalars seqs) d-tr d-tv)))))))

(defun hof-trace-out-positions (tr)
  "Compute canonical correspondence columns (VALUES MODE OUT-POS OUT-RANK) for unary-arg TR,
matching sequence outputs via MULTISET-STABLE-POSITIONS or scalar outputs via first arg0 == y."
  (when (or (null (hof-trace-t-args tr)) (zerop (hof-trace-t-n tr)))
    (return-from hof-trace-out-positions (values nil nil nil)))
  (let* ((nr (hof-trace-n-rows tr)) (tn (hof-trace-t-n tr))
         (a0-tp (first (hof-trace-f-arg-types tr)))
         (rtp (hof-trace-ret-type tr))
         (mode (cond ((and (seq-type-p rtp) (equal (second rtp) a0-tp)) :seq-pos)
                     ((equal rtp a0-tp) :scalar-win))))
    (unless mode (return-from hof-trace-out-positions (values nil nil nil)))
    (let ((out-pos (make-array tn :initial-element -1))
          (out-rank (make-array tn :initial-element 0))
          (arg0 (first (hof-trace-t-args tr)))
          (ycol (hof-trace-y-col tr))
          (ncalls (hof-trace-ncalls-col tr))
          (base 0))
      (dotimes (r nr (values mode out-pos out-rank))
        (let ((c (svref ncalls r)) (y (svref ycol r)))
          (when (plusp c)
            (let ((avec (subseq arg0 base (+ base c))))
              (if (eq mode :seq-pos)
                  (let ((pos (multiset-stable-positions y avec)))
                    (unless pos (return-from hof-trace-out-positions (values nil nil nil)))
                    (dotimes (j c)
                      (let ((p (aref pos j)))
                        (setf (aref out-pos (+ base j)) p
                              (aref out-rank (+ base j)) (if (>= p 0) p c)))))
                  (let ((w (position y avec :test #'cell=)))
                    (unless w (return-from hof-trace-out-positions (values nil nil nil)))
                    (dotimes (j c)
                      (setf (aref out-pos (+ base j)) (if (= j w) 0 -1)
                            (aref out-rank (+ base j)) (if (= j w) 0 1))))))
            (incf base c)))))))

(defun hof-trace-call-env (tr out-pos)
  (let* ((trow (hof-trace-t-row tr))
         (base-l (cons (cons (var '%step :int) (hof-trace-t-step tr))
                       (mapcar (lambda (vc) (cons (car vc) (reindex trow (cdr vc))))
                               (hof-row-leaves tr t))))
         (base-t (cons (cons '%step :int) (hof-row-env-types tr t)))
         (base-c (cons (cons '%step (hof-trace-t-step tr))
                       (mapcar (lambda (kc) (cons (car kc) (reindex trow (cdr kc))))
                               (hof-row-env-cols tr t)))))
    (if out-pos
        (values (cons (cons (var '%out_pos :int) out-pos) base-l)
                (cons (cons '%out_pos :int) base-t)
                (cons (cons '%out_pos out-pos) base-c))
        (values base-l base-t base-c))))

(defun hof-bool-atom-classes (sp ops leaves max-size ledger &optional (budget 120000))
  (let* ((ltypes (mapcar (lambda (vc) (term-type (car vc))) leaves))
         (btypes (remove-duplicates (append '(:bool :int) ltypes) :test #'equal))
         (bank (make-bank sp ops :types btypes)))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank -1 :int) (add-constant bank 0 :int) (add-constant bank 1 :int)
    (add-constant bank nil :bool) (add-constant bank t :bool)
    (enumerate bank max-size ledger budget)
    (loop for c across (bank-all bank)
          when (and (eq :bool (cls-type c)) (values-only-p (cls-col c))
                    (some #'identity (cls-col c)) (some #'null (cls-col c)))
            collect c)))

(defun hof-learn-bool-implicants (sp t-leaves tv-sp tv-types tv-cols target val-target want-val ops max-size ledger)
  "Greedy set-cover of up to 3 small sound Boolean implicants P(t) => (target[t] == WANT-VAL),
verified to have 0 violations on both SP and held-out TV-SP (quantifier introduction)."
  (let* ((raw-atoms (hof-bool-atom-classes sp ops t-leaves max-size ledger))
         ;; Include both positive atoms A and their negations (= false A) with zero extra bank levels.
         (atoms (loop for c in raw-atoms
                      for s = (term->sexp (cls-term c))
                      for col = (cls-col c)
                      collect (cons s col)
                      collect (cons (list '= 'false s) (map 'simple-vector #'not col))))
         (n (length target))
         (min-cov (max 3 (floor (count want-val target :test #'eq) 20)))
         (cands '())
         (n-atoms (min 64 (length atoms))))
    ;; Collect single literals and 2-literal conjunctions (if a1 a2 false) that are 100% sound on SP!
    (flet ((sound-on-tr-p (col)
             (loop for p across col for y across target always (or (not p) (eq y want-val)))))
      (dolist (a atoms)
        (when (sound-on-tr-p (cdr a))
          (push a cands)))
      (let ((top (subseq atoms 0 n-atoms)))
        (loop for (a . rest) on top do
          (dolist (b rest)
            (let* ((ca (cdr a)) (cb (cdr b))
                   (conj (map 'simple-vector (lambda (x y) (and x y)) ca cb)))
              (when (and (some #'identity conj) (sound-on-tr-p conj))
                (push (cons (list 'if (car a) (car b) 'false) conj) cands)))))))
    ;; Greedily pick sound implicants verified on held-out TV-SP (package-independent structural size)
    (labels ((sexp-nodes (x) (if (consp x) (reduce #'+ x :key #'sexp-nodes) 1)))
      (let ((covered (make-array n :initial-element nil)) (picked '()))
        (dotimes (round 3 (nreverse picked))
          (declare (ignore round))
          (let ((best nil) (best-gain 0) (best-sz 999))
            (dolist (cd cands)
              (let* ((col (cdr cd))
                     (gain (loop for p across col for cv across covered count (and p (not cv))))
                     (sz (sexp-nodes (car cd))))
                (when (and (>= gain min-cov)
                           (or (> gain best-gain) (and (= gain best-gain) (< sz best-sz))))
                  (let ((vcol (hof-trace-eval-sexp (car cd) tv-types tv-sp tv-cols ledger)))
                    (when (and vcol (values-only-p vcol)
                               (>= (count t vcol) 2)
                               (loop for p across vcol for y across val-target
                                     always (or (not p) (eq y want-val))))
                      (setf best cd best-gain gain best-sz sz))))))
            (unless best (return (nreverse picked)))
            (push (car best) picked)
            (loop for p across (cdr best) for i below n when p do (setf (svref covered i) t))))))))

(defun hof-learn-seq-index-law (tr tr-val ledger)
  "When HOF output %Y is (:SEQ B) matching F's return type B, discover an index map I(%step, %ylen, ...)
such that (0 <= I < (length %y)) => (ret = (at %y I)) holds with 0 violations on TR and TR-VAL
(handles drop1, tail, init, slice, reverse, rotate, and window-composed HOFs)."
  (let ((rtp (hof-trace-ret-type tr)) (ret-tp (hof-trace-f-ret-type tr)))
    (unless (and (seq-type-p rtp) (equal (second rtp) ret-tp))
      (return-from hof-learn-seq-index-law nil))
    (let* ((tn (hof-trace-t-n tr)) (tvn (hof-trace-t-n tr-val))
           (tsp (make-space tn :name :hof-ix)) (tvsp (make-space tvn :name :hof-ixv))
           (ycol (reindex (hof-trace-t-row tr) (hof-trace-y-col tr)))
           (yvcol (reindex (hof-trace-t-row tr-val) (hof-trace-y-col tr-val)))
           (ylen (map 'simple-vector #'length ycol))
           (tret (hof-trace-t-ret tr)) (tvret (hof-trace-t-ret tr-val))
           (int-ds (loop for ds in (hof-trace-d-specs tr) for k from 0
                         when (eq :int (cdr ds)) collect (cons (car ds) k)))
           (lvs (list* (cons (var '%step :int) (hof-trace-t-step tr))
                       (cons (var '%ylen :int) ylen)
                       (loop for (nm . k) in int-ds
                             collect (cons (var nm :int) (reindex (hof-trace-t-row tr) (nth k (hof-trace-d-cols tr)))))))
           (tv-types (cons (cons '%step :int) (hof-row-env-types tr-val t)))
           (tv-cols (cons (cons '%step (hof-trace-t-step tr-val))
                          (mapcar (lambda (kc) (cons (car kc) (reindex (hof-trace-t-row tr-val) (cdr kc))))
                                  (hof-row-env-cols tr-val t))))
           (bank (make-bank tsp '(+ -) :types '(:int)))
           (best-sx nil) (best-cov 0))
      (loop for (v . c) in lvs do (add-leaf bank v c))
      (add-constant bank 0 :int) (add-constant bank 1 :int)
      (enumerate bank 6 ledger 40000)
      (loop for c across (bank-all bank)
            when (and (eq :int (cls-type c)) (values-only-p (cls-col c))) do
              (let ((col (cls-col c)) (cov 0) (ok t))
                (dotimes (k tn)
                  (let ((idx (svref col k)) (y (svref ycol k)))
                    (when (< -1 idx (length y))
                      (if (cell= (svref y idx) (svref tret k))
                          (incf cov)
                          (progn (setf ok nil) (return))))))
                (when (and ok (>= cov (max 6 (floor tn 4))) (> cov best-cov))
                  (let* ((isx (subst '(length %y) '%ylen (term->sexp (cls-term c))))
                         (vc (hof-trace-eval-sexp isx tv-types tvsp tv-cols ledger)))
                    (when (and vc (values-only-p vc)
                               (let ((vcov 0))
                                 (and (dotimes (k tvn t)
                                        (let ((idx (svref vc k)) (y (svref yvcol k)))
                                          (when (< -1 idx (length y))
                                            (if (cell= (svref y idx) (svref tvret k))
                                                (incf vcov)
                                                (return nil)))))
                                      (>= vcov (max 6 (floor tvn 4))))))
                      (setf best-sx isx best-cov cov))))))
      (when best-sx
        (list (cons (list 'if (list '< -1 best-sx) (list '< best-sx '(length %y)) 'false)
                    (list 'at '%y best-sx)))))))

(defun hof-learn-exact-laws (tr tr-val out-pos out-pos-v ledger)
  "Learn unconditional or guarded exact unary witness laws on T, verified 100% on TR-VAL."
  (multiple-value-bind (tl tt tc) (hof-trace-call-env tr out-pos)
    (declare (ignore tt tc))
    (multiple-value-bind (tvl tvt tvc) (hof-trace-call-env tr-val out-pos-v)
      (declare (ignore tvl))
      (let* ((tsp (make-space (hof-trace-t-n tr) :name :hof-ex))
             (tvsp (make-space (hof-trace-t-n tr-val) :name :hof-exv))
             (ret-tp (hof-trace-f-ret-type tr))
             (ops '(+ - < = at length))
             (uncond (hof-synth-col tsp ops tl (hof-trace-t-ret tr) ret-tp 4 ledger 35000)))
        (when (and uncond
                   (let ((vc (hof-trace-eval-sexp (term->sexp uncond) tvt tvsp tvc ledger)))
                     (and vc (col= vc (hof-trace-t-ret tr-val)))))
          (return-from hof-learn-exact-laws (list (cons t (term->sexp uncond)))))
        (if (eq :bool ret-tp)
            (let* ((f-imps (hof-learn-bool-implicants tsp tl tvsp tvt tvc
                                                      (hof-trace-t-ret tr) (hof-trace-t-ret tr-val)
                                                      nil '(< = length -) 4 ledger))
                   (t-imps (hof-learn-bool-implicants tsp tl tvsp tvt tvc
                                                      (hof-trace-t-ret tr) (hof-trace-t-ret tr-val)
                                                      t '(< = length -) 4 ledger)))
              (nconc (mapcar (lambda (g) (cons g nil)) f-imps)
                     (mapcar (lambda (g) (cons g t)) t-imps)))
            (hof-learn-seq-index-law tr tr-val ledger))))))

(defun hof-learn-cand-law (tr tr-val ledger)
  "Learn forward-equation candidate law (GUARD-SEXP SEQ-IDX TARGET-ELEM-SEXP) for index-returning HOFs."
  (unless (eq :int (hof-trace-f-ret-type tr)) (return-from hof-learn-cand-law nil))
  (multiple-value-bind (tl tt tc) (hof-trace-call-env tr nil)
    (declare (ignore tt tc))
    (multiple-value-bind (tvl tvt tvc) (hof-trace-call-env tr-val nil)
      (declare (ignore tvl))
      (let ((tn (hof-trace-t-n tr))
            (tret (hof-trace-t-ret tr)) (tvret (hof-trace-t-ret tr-val))
            (tsp (make-space (hof-trace-t-n tr) :name :hof-c))
            (tvsp (make-space (hof-trace-t-n tr-val) :name :hof-cv)))
        (loop for ds in (hof-trace-d-specs tr) for k from 0
              when (seq-type-p (cdr ds)) do
                (let* ((etp (second (cdr ds)))
                       (scol (reindex (hof-trace-t-row tr) (nth k (hof-trace-d-cols tr))))
                       (svcol (reindex (hof-trace-t-row tr-val) (nth k (hof-trace-d-cols tr-val))))
                       (inb (map 'simple-vector (lambda (s idx) (and (integerp idx) (< -1 idx (length s)))) scol tret))
                       (inb-v (map 'simple-vector (lambda (s idx) (and (integerp idx) (< -1 idx (length s)))) svcol tvret)))
                  (when (>= (count t inb) (max 6 (floor tn 4)))
                    (multiple-value-bind (isp iback) (subspace tsp inb :name :hof-inb)
                      (let* ((ilvs (mapcar (lambda (vc) (cons (car vc) (reindex iback (cdr vc)))) tl))
                             (vals (map 'simple-vector (lambda (s idx) (svref s idx))
                                        (reindex iback scol) (reindex iback tret)))
                             (vtm (hof-synth-col isp '(+ - at length) ilvs vals etp 4 ledger 30000)))
                        (when vtm
                          (let* ((vsexp (term->sexp vtm))
                                 (vcol (hof-trace-eval-sexp vsexp (cons (cons '%step :int) (hof-row-env-types tr t))
                                                            tsp (cons (cons '%step (hof-trace-t-step tr))
                                                                      (mapcar (lambda (kc) (cons (car kc) (reindex (hof-trace-t-row tr) (cdr kc))))
                                                                              (hof-row-env-cols tr t)))
                                                            ledger))
                                 (vvcol (hof-trace-eval-sexp vsexp tvt tvsp tvc ledger)))
                            (when (and vcol vvcol)
                              (let ((good (map 'simple-vector (lambda (ok s idx v)
                                                                (and ok (not (status-p v)) (cell= (svref s idx) v)))
                                               inb scol tret vcol))
                                    (good-v (map 'simple-vector (lambda (ok s idx v)
                                                                  (and ok (not (status-p v)) (cell= (svref s idx) v)))
                                                 inb-v svcol tvret vvcol)))
                                (cond ((and (every #'identity good) (every #'identity good-v))
                                       (return-from hof-learn-cand-law (list t k vsexp)))
                                      ((>= (count t good) (max 4 (floor tn 5)))
                                       (let ((imps (hof-learn-bool-implicants
                                                    tsp tl tvsp tvt tvc good good-v t
                                                    '(= < at length) 5 ledger)))
                                         (when imps
                                           (return-from hof-learn-cand-law (list (first imps) k vsexp)))))))))))))))))))

(defun hof-pair-space-data (tr out-rank &optional (max-pairs 600))
  "Build within-row distinct-argument pair space T^(2) columns (STEP1 STEP2 OUT1 OUT2 LE LT)."
  (let ((nr (hof-trace-n-rows tr)) (ncalls (hof-trace-ncalls-col tr))
        (arg0 (first (hof-trace-t-args tr))) (ret (hof-trace-t-ret tr))
        (s1 '()) (s2 '()) (o1 '()) (o2 '()) (le '()) (lt '())
        (base 0) (cnt 0))
    (dotimes (r nr)
      (let ((c (svref ncalls r)))
        (dotimes (i c)
          (dotimes (j c)
            (when (and (/= i j) (< cnt max-pairs)
                       (not (cell= (svref arg0 (+ base i)) (svref arg0 (+ base j)))))
              (let ((r1 (svref ret (+ base i))) (r2 (svref ret (+ base j))))
                (push i s1) (push j s2)
                (push (aref out-rank (+ base i)) o1)
                (push (aref out-rank (+ base j)) o2)
                (push (not (ord< r2 r1)) le)
                (push (ord< r1 r2) lt)
                (incf cnt)))))
        (incf base c)))
    (when (>= cnt 12)
      (list cnt
            (coerce (nreverse s1) 'simple-vector)
            (coerce (nreverse s2) 'simple-vector)
            (coerce (nreverse o1) 'simple-vector)
            (coerce (nreverse o2) 'simple-vector)
            (coerce (nreverse le) 'simple-vector)
            (coerce (nreverse lt) 'simple-vector)))))

(defun hof-learn-order-laws (tr tr-val out-rank out-rank-v ledger)
  "Learn 100%-sound pairwise :ORD witness guards (ORDER-LE-SEXP . ORDER-LT-SEXP) over
(%STEP1 %STEP2 %OUT1 %OUT2) on within-row pair space T^(2), verified on held-out T_VAL^(2)."
  (unless (and out-rank out-rank-v (ord-type-p (hof-trace-f-ret-type tr)))
    (return-from hof-learn-order-laws (values nil nil)))
  (let ((pd (hof-pair-space-data tr out-rank))
        (pdv (hof-pair-space-data tr-val out-rank-v)))
    (unless (and pd pdv) (return-from hof-learn-order-laws (values nil nil)))
    (destructuring-bind (np s1 s2 o1 o2 le lt) pd
      (destructuring-bind (npv s1v s2v o1v o2v lev ltv) pdv
        (let* ((psp (make-space np :name :hof-p2))
               (pvsp (make-space npv :name :hof-p2v))
               (plvs (list (cons (var '%step1 :int) s1) (cons (var '%step2 :int) s2)
                           (cons (var '%out1 :int) o1) (cons (var '%out2 :int) o2)))
               (pvtypes '((%step1 . :int) (%step2 . :int) (%out1 . :int) (%out2 . :int)))
               (pvcols (list (cons '%step1 s1v) (cons '%step2 s2v)
                             (cons '%out1 o1v) (cons '%out2 o2v)))
               (le-imps (hof-learn-bool-implicants psp plvs pvsp pvtypes pvcols le lev t '(< =) 3 ledger))
               (lt-imps (hof-learn-bool-implicants psp plvs pvsp pvtypes pvcols lt ltv t '(< =) 3 ledger)))
          (values (first le-imps) (first lt-imps)))))))

;;; --- Inductive Certification of Generalized X2 :HOF-WITNESS Propagators ---

(defun hof-cert-lift-eq-type (tp map-box)
  "Lift :ANY type variables inside TP to rigid :EQ type variables (?E0, ...) so = membership
obligations typecheck polymorphically without specializing to :INT."
  (cond ((type-variable-p tp)
         (if (eq :any (type-variable-sort tp))
             (or (cdr (assoc tp (car map-box) :test #'eq))
                 (let ((nv (intern (format nil "?E~d" (length (car map-box))) '#:lisploop2)))
                   (push (cons tp nv) (car map-box))
                   nv))
             tp))
        ((atom tp) tp)
        ((eq :fn (first tp))
         (fn-type (mapcar (lambda (a) (hof-cert-lift-eq-type a map-box)) (second tp))
                  (hof-cert-lift-eq-type (third tp) map-box)))
        (t (cons (first tp) (mapcar (lambda (a) (hof-cert-lift-eq-type a map-box)) (rest tp))))))

(defun hof-cert-entry-spec (entry lift-eq-p)
  "Parse ENTRY's body polymorphically under rigid type variables for inductive witness certification.
Returns (VALUES F-VAR F-TYPE D-SPECS D-VARS RET-TYPE AST RIGID-TVS)."
  (let* ((map-box (list '()))
         (f-specs '()) (d-specs '())
         (conv (lambda (tp) (if lift-eq-p (hof-cert-lift-eq-type tp map-box) tp))))
    (dolist (sp (entry-params entry))
      (let ((ctp (funcall conv (second sp))))
        (if (fn-type-p ctp)
            (push (cons (first sp) ctp) f-specs)
            (push (cons (first sp) ctp) d-specs))))
    (when (= 1 (length f-specs))
      (let* ((fs (first f-specs))
             (ds (nreverse d-specs))
             (ret (funcall conv (entry-returns entry)))
             (env (cons fs ds))
             (rigid (type-variables (cons ret (mapcar #'cdr env))))
             (*rigid-type-vars* (union *rigid-type-vars* rigid))
             (ast (ignore-errors (parse-term (entry-program entry) env ret))))
        (when ast
          (values (var (car fs) (cdr fs)) (cdr fs) ds
                  (mapcar (lambda (d) (var (car d) (cdr d))) ds)
                  ret ast rigid))))))

(defun hof-collect-at-subterms (tm &optional acc)
  (case (term-kind tm)
    (:app (let ((acc (if (prim-app-p tm 'at) (cons tm acc) acc)))
            (dolist (a (term-args tm) acc) (setf acc (hof-collect-at-subterms a acc)))))
    (:lam (hof-collect-at-subterms (term-body tm) acc))
    (t acc)))

(defun hof-step-offset-const (idx step-var)
  "When IDX is STEP-VAR or (+ STEP-VAR C) / (+ C STEP-VAR) with integer constant C >= 0, return C."
  (cond ((eq idx step-var) 0)
        ((prim-app-p idx '+)
         (let ((a (first (term-args idx))) (b (second (term-args idx))))
           (cond ((and (eq a step-var) (eq :const (term-kind b)) (integerp (term-head b)) (>= (term-head b) 0))
                  (term-head b))
                 ((and (eq b step-var) (eq :const (term-kind a)) (integerp (term-head a)) (>= (term-head a) 0))
                  (term-head a)))))))

(defun hof-conjoin-guards (gs)
  (let ((gs (remove nil gs)))
    (if (null gs)
        (true)
        (reduce (lambda (a b) (app 'both a b)) gs))))

(defun hof-witness-domain-guard (cnt-tm arg-tms step-var)
  "Extract the exact runtime totality guard enforced by WITNESS-BUILD-CALL-SPACE from (CNT-TM ARG-TMS)."
  (let ((gs (list (app '< (const -1 :int) cnt-tm))))
    (dolist (a arg-tms)
      (dolist (at-tm (hof-collect-at-subterms a))
        (let ((s (first (term-args at-tm))) (idx (second (term-args at-tm))))
          (if (not (member step-var (term-variables idx) :test #'eq))
              (progn (push (app '< (const -1 :int) idx) gs)
                     (push (app '< idx (app 'length s)) gs))
              (let ((c (hof-step-offset-const idx step-var)))
                (cond (c (let ((req (if (zerop c) cnt-tm (app '+ cnt-tm (const c :int)))))
                           (push (app '= (false) (app '< (app 'length s) req)) gs)))
                      ((and (prim-app-p idx '-) (eq (second (term-args idx)) step-var))
                       (push (app '= (false) (app '< (app 'length s) cnt-tm)) gs))))))))
    (hof-conjoin-guards (nreverse gs))))

(defun hof-ast-defined-guard (ast)
  "Root definedness guard implied by AST evaluating to a non-fault value (e.g. AT(S, 0) => 0 < |S|)."
  (when (prim-app-p ast 'at)
    (let ((s (first (term-args ast))) (idx (second (term-args ast))))
      (app 'both (app '< (const -1 :int) idx) (app '< idx (app 'length s))))))

(defun hof-unfold-to-core (tm &optional (depth 4))
  "Unfold compiled non-primitive definitions at the root of TM up to DEPTH."
  (if (and (plusp depth) (defined-op-app-p tm))
      (let ((unf (unfold-defined-op (term-head tm) (term-args tm))))
        (if unf (hof-unfold-to-core unf (1- depth)) tm))
      tm))

(defun hof-rev-inner-seq (tm)
  "When TM is a total sequence reversal (TABULATE (LENGTH S) (LAMBDA (I) (AT S (- (- (LENGTH S) 1) I)))), return S."
  (let ((tm (ind-alpha-canon (hof-unfold-to-core tm))))
    (when (and (prim-app-p tm 'tabulate)
               (prim-app-p (first (term-args tm)) 'length)
               (eq :lam (term-kind (second (term-args tm))))
               (= 1 (length (term-head (second (term-args tm))))))
      (let* ((s (first (term-args (first (term-args tm)))))
             (fn (second (term-args tm)))
             (iv (first (term-head fn))) (body (term-body fn)))
        (when (and (prim-app-p body 'at) (eq s (first (term-args body)))
                   (ind-poly-eq-p (second (term-args body))
                                  (app '- (app '- (app 'length s) (const 1 :int)) iv) nil))
          s)))))

(defun hof-prefix-slice-inner (tm)
  "When TM is a prefix slice (TABULATE K (LAMBDA (I) (AT S I))) or (SLICE S 0 K), return S."
  (let ((tm (ind-alpha-canon (hof-unfold-to-core tm))))
    (when (and (prim-app-p tm 'tabulate)
               (eq :lam (term-kind (second (term-args tm))))
               (= 1 (length (term-head (second (term-args tm))))))
      (let* ((fn (second (term-args tm)))
             (iv (first (term-head fn))) (body (term-body fn)))
        (when (and (prim-app-p body 'at)
                   (or (eq iv (second (term-args body)))
                       (ind-poly-eq-p (second (term-args body)) iv nil)))
          (first (term-args body)))))))

(defun hof-ind-perm-of-p (tm xs &optional (depth 4))
  "Sound structural proof that TM is a permutation of XS."
  (let ((tm (hof-unfold-to-core tm depth)))
    (cond ((eq tm xs) t)
          ((zerop depth) nil)
          ((prim-app-p tm 'order_by)
           (hof-ind-perm-of-p (first (term-args tm)) xs (1- depth)))
          (t (let ((rs (hof-rev-inner-seq tm)))
               (and rs (hof-ind-perm-of-p rs xs (1- depth))))))))

(defun hof-ind-subseq-of-p (tm xs &optional (depth 4))
  "Sound structural proof that TM is an order-preserving subsequence of XS."
  (let ((tm (hof-unfold-to-core tm depth)))
    (cond ((eq tm xs) t)
          ((zerop depth) nil)
          ((and (prim-app-p tm 'tabulate)
                (prim-app-p (first (term-args tm)) 'length)
                (prim-app-p (first (term-args (first (term-args tm)))) 'where)
                (eq :lam (term-kind (second (term-args tm))))
                (= 1 (length (term-head (second (term-args tm))))))
           (let* ((w (first (term-args (first (term-args tm)))))
                  (k (first (term-head (second (term-args tm)))))
                  (b (term-body (second (term-args tm)))))
             (and (prim-app-p b 'at)
                  (prim-app-p (second (term-args b)) 'at)
                  (eq (first (term-args (second (term-args b)))) w)
                  (eq (second (term-args (second (term-args b)))) k)
                  (hof-ind-subseq-of-p (first (term-args b)) xs (1- depth)))))
          (t (let ((ps (hof-prefix-slice-inner tm)))
               (and ps (hof-ind-subseq-of-p ps xs (1- depth))))))))

(defun hof-replace-out-pos-sexp (sexp op-mode arg0-sexp)
  "Translate (< -1 %OUT_POS) inside SEXP to exact object-language membership/equality on %Y.
Returns (VALUES TRANSLATED OK)."
  (labels ((walk (x)
             (cond ((eq x '%out_pos) (return-from hof-replace-out-pos-sexp (values nil nil)))
                   ((atom x) x)
                   ((and (eq '< (first x)) (= 3 (length x))
                         (eql -1 (second x)) (eq '%out_pos (third x)))
                    (case op-mode
                      (:seq-pos `(fold false (lambda (%m0 %m1) (if (= %m1 ,arg0-sexp) true %m0)) %y))
                      (:scalar-win `(= ,arg0-sexp %y))
                      (t (return-from hof-replace-out-pos-sexp (values nil nil)))))
                   (t (mapcar #'walk x)))))
    (values (walk sexp) t)))

(defun hof-extract-order-key-polarity (key-fn f-var)
  "Return +1 if KEY-FN is strictly increasing in F-VAR (e.g. f, f(x)+c), -1 if strictly
decreasing (e.g. c-f(x)), or NIL otherwise."
  (cond ((eq key-fn f-var) 1)
        ((and (eq :lam (term-kind key-fn)) (= 1 (length (term-head key-fn))))
         (let* ((x (first (term-head key-fn)))
                (b (ind-alpha-canon (hof-unfold-to-core (term-body key-fn))))
                (fx (app 'call f-var x)))
           (cond ((eq b fx) 1)
                 ((and (prim-app-p b '+)
                       (or (and (eq (first (term-args b)) fx) (not (member x (term-variables (second (term-args b))) :test #'eq)))
                           (and (eq (second (term-args b)) fx) (not (member x (term-variables (first (term-args b))) :test #'eq)))))
                  1)
                 ((and (prim-app-p b '-) (eq (first (term-args b)) fx)
                       (not (member x (term-variables (second (term-args b))) :test #'eq)))
                  1)
                 ((and (prim-app-p b '-) (eq (second (term-args b)) fx)
                       (not (member x (term-variables (first (term-args b))) :test #'eq)))
                  -1))))))

(defun hof-extract-order-by-polarity (tm f-var xs-var &optional (depth 4))
  "Extract (VALUES OUT-DIR KEY-POL) for order_by / rev(order_by) / prefix-slice(order_by) HOFs."
  (let ((tm (hof-unfold-to-core tm depth)))
    (cond ((zerop depth) (values nil nil))
          ((and (prim-app-p tm 'order_by) (eq (first (term-args tm)) xs-var))
           (let ((kpol (hof-extract-order-key-polarity (second (term-args tm)) f-var)))
             (when kpol (values 1 kpol))))
          (t (let ((rs (hof-rev-inner-seq tm)))
               (if rs
                   (multiple-value-bind (od kp) (hof-extract-order-by-polarity rs f-var xs-var (1- depth))
                     (when od (values (- od) kp)))
                   (let ((ps (hof-prefix-slice-inner tm)))
                     (when ps
                       (multiple-value-bind (od kp) (hof-extract-order-by-polarity ps f-var xs-var (1- depth))
                         (when (eql od 1) (values 1 kp)))))))))))

(defun hof-extract-fold-scalar-win-spec (ast f-var init-var xs-var)
  "Recognize (FOLD INIT (LAMBDA (ACC X) (IF (< (CALL F X) (CALL F ACC)) X ACC)) XS) (e.g. arg_min_or)
and its strict max / late-tie variants, returning (VALUES WANT-LE-LT WANT-STRICT-STEP-DIR)."
  (let ((u (ind-alpha-canon (ind-simplify ast (make-ind-ctx :total-fns (list f-var) :unfold-depth 3) 4))))
    (when (and (prim-app-p u 'fold)
               (eq (first (term-args u)) init-var)
               (eq (third (term-args u)) xs-var)
               (eq :lam (term-kind (second (term-args u))))
               (= 2 (length (term-head (second (term-args u))))))
      (let* ((fn (second (term-args u)))
             (acc (first (term-head fn))) (x (second (term-head fn)))
             (body (term-body fn))
             (fa (app 'call f-var acc)) (fx (app 'call f-var x)))
        (when (and (prim-app-p body 'if) (prim-app-p (first (term-args body)) '<))
          (let ((c0 (first (term-args (first (term-args body)))))
                (c1 (second (term-args (first (term-args body)))))
                (th (second (term-args body))) (el (third (term-args body))))
            (cond ((and (eq c0 fx) (eq c1 fa) (eq th x) (eq el acc)) (values 1 -1))   ; min, keep earlier on tie
                  ((and (eq c0 fa) (eq c1 fx) (eq th acc) (eq el x)) (values 1 1))    ; min, replace on tie
                  ((and (eq c0 fa) (eq c1 fx) (eq th x) (eq el acc)) (values -1 -1))  ; max, keep earlier on tie
                  ((and (eq c0 fx) (eq c1 fa) (eq th acc) (eq el x)) (values -1 1)))))))))

(defun hof-certify-order-laws (w ast f-var d-vars cnt-tm arg-tms step-var)
  "Inductively/symbolically certify ORDER-LE-SEXP and ORDER-LT-SEXP of HOF-WITNESS W."
  (let* ((ole-sx (hof-witness-order-le-sexp w))
         (olt-sx (hof-witness-order-lt-sexp w))
         (penv '((%step1 . :int) (%step2 . :int) (%out1 . :int) (%out2 . :int)))
         (ole-tm (and ole-sx (ignore-errors (parse-term ole-sx penv :bool))))
         (olt-tm (and olt-sx (ignore-errors (parse-term olt-sx penv :bool))))
         (s1v (var '%step1 :int)) (s2v (var '%step2 :int))
         (o1v (var '%out1 :int)) (o2v (var '%out2 :int)))
    (when (or (and ole-sx (null ole-tm)) (and olt-sx (null olt-tm)))
      (return-from hof-certify-order-laws nil))
    ;; Case 1: Finite 2-call :SCALAR-WIN (e.g. min_by) — direct symbolic case-split over both pairs
    (when (and (eq :chron (hof-witness-domain-mode w))
               (eq :scalar-win (hof-witness-out-pos-mode w))
               (= 1 (length arg-tms))
               (ind-poly-eq-p cnt-tm (const 2 :int) nil))
      (let* ((arg0 (first arg-tms))
             (ctx0 (make-ind-ctx :total-fns (list f-var))))
        (return-from hof-certify-order-laws
          (every (lambda (pair)
                   (let* ((k1 (const (car pair) :int)) (k2 (const (cdr pair) :int))
                          (a1 (ind-simplify (substitute-free arg0 (list (cons step-var k1))) ctx0))
                          (a2 (ind-simplify (substitute-free arg0 (list (cons step-var k2))) ctx0))
                          (r1 (app 'if (app '= a1 ast) (const 0 :int) (const 1 :int)))
                          (r2 (app 'if (app '= a2 ast) (const 0 :int) (const 1 :int)))
                          (sub (list (cons s1v k1) (cons s2v k2) (cons o1v r1) (cons o2v r2)))
                          (dg (app '= (false) (app '= a1 a2)))
                          (f1 (app 'call f-var a1)) (f2 (app 'call f-var a2)))
                     (and (or (null ole-tm)
                              (eq :certified (prove-implication-by-induction
                                              (substitute-free ole-tm sub)
                                              (app '= (false) (app '< f2 f1)) :guard dg)))
                          (or (null olt-tm)
                              (eq :certified (prove-implication-by-induction
                                              (substitute-free olt-tm sub)
                                              (app '< f1 f2) :guard dg))))))
                 '((0 . 1) (1 . 0))))))
    ;; Case 2: Source-set fold :SCALAR-WIN (e.g. arg_min_or)
    (when (and (eq :source-set (hof-witness-domain-mode w))
               (eq :scalar-win (hof-witness-out-pos-mode w))
               (= 1 (length (car (hof-witness-source-specs w))))
               (= 1 (length (cdr (hof-witness-source-specs w)))))
      (let ((init-v (nth (first (car (hof-witness-source-specs w))) d-vars))
            (xs-v (nth (first (cdr (hof-witness-source-specs w))) d-vars)))
        (multiple-value-bind (dir tie) (hof-extract-fold-scalar-win-spec ast f-var init-v xs-v)
          (when dir
            (let* ((pg (hof-conjoin-guards
                        (list (app '< (const -1 :int) s1v) (app '< (const -1 :int) s2v)
                              (app '= (false) (app '= s1v s2v))
                              (app '< (const -1 :int) o1v) (app '< o1v (const 2 :int))
                              (app '< (const -1 :int) o2v) (app '< o2v (const 2 :int)))))
                   (win-cond (if (= dir 1) (app '< o1v o2v) (app '< o2v o1v)))
                   (step-cond (if (= tie -1) (app '< s2v s1v) (app '< s1v s2v))))
              (return-from hof-certify-order-laws
                (and (or (null ole-tm)
                         (eq :certified (prove-implication-by-induction ole-tm win-cond :guard pg)))
                     (or (null olt-tm)
                         (eq :certified (prove-implication-by-induction
                                         olt-tm (app 'both win-cond step-cond) :guard pg))))))))))
    ;; Case 3: order_by / rev(order_by) / prefix-slice(order_by) / negated key
    (when (and (eq :chron (hof-witness-domain-mode w))
               (eq :seq-pos (hof-witness-out-pos-mode w))
               (= 1 (length arg-tms))
               (prim-app-p (first arg-tms) 'at)
               (eq step-var (second (term-args (first arg-tms)))))
      (let ((xs-v (first (term-args (first arg-tms)))))
        (multiple-value-bind (od kp) (hof-extract-order-by-polarity ast f-var xs-v)
          (when (and od kp)
            (let* ((pg (hof-conjoin-guards
                        (list (app '< (const -1 :int) s1v) (app '< (const -1 :int) s2v)
                              (app '= (false) (app '= s1v s2v))
                              (app '< (const -1 :int) o1v) (app '< (const -1 :int) o2v))))
                   (ord12 (if (= od 1) (app '< o1v o2v) (app '< o2v o1v)))
                   (ord21 (if (= od 1) (app '< o2v o1v) (app '< o1v o2v)))
                   (le-req (if (= kp 1) ord12 ord21))
                   (lt-req (if (= kp 1)
                               (app 'both ord12 (app '< s2v s1v))
                               (app 'both ord21 (app '< s1v s2v)))))
              (and (or (null ole-tm)
                       (eq :certified (prove-implication-by-induction ole-tm le-req :guard pg)))
                   (or (null olt-tm)
                       (eq :certified (prove-implication-by-induction olt-tm lt-req :guard pg)))))))))))

(defun certify-hof-witness (entry w)
  "Attempt to discharge every row-guard, exact-law, candidate-law, and pairwise order-law obligation
asserted by HOF-WITNESS W for ENTRY via structural induction & equational proof.
Returns :CERTIFIED iff every asserted obligation is proved, else :TESTED."
  (let ((lift-eq-p (or (not (null (hof-witness-out-pos-mode w)))
                       (not (null (hof-witness-cand-law w)))
                       (some (lambda (cl) (not (eq t (car cl)))) (hof-witness-exact-laws w)))))
    (multiple-value-bind (f-var f-type d-specs d-vars ret-type ast rigid)
        (hof-cert-entry-spec entry lift-eq-p)
      (unless ast (return-from certify-hof-witness :tested))
      (let* ((*rigid-type-vars* (union *rigid-type-vars* rigid))
             (step-var (var '%step :int))
             (y-var (var '%y ret-type))
             (row-env (cons (cons '%y ret-type) d-specs))
             (step-env (cons (cons '%step :int) row-env))
             (dmode (hof-witness-domain-mode w))
             (cnt-tm (and (eq :chron dmode)
                          (ignore-errors (parse-term (hof-witness-call-count-sexp w) d-specs :int))))
             (arg-tms (and (eq :chron dmode)
                           (loop for asx in (hof-witness-arg-sexps w) for atp in (second f-type)
                                 for tm = (ignore-errors (parse-term asx step-env atp))
                                 unless tm return nil collect tm))))
        (when (and (eq :chron dmode) (or (null cnt-tm) (null arg-tms)))
          (return-from certify-hof-witness :tested))
        (let* ((dom-guard (if (eq :chron dmode) (hof-witness-domain-guard cnt-tm arg-tms step-var) (true)))
               (ast-def (hof-ast-defined-guard ast))
               (full-dom (if ast-def (app 'both ast-def dom-guard) dom-guard))
               (step-guard (and (eq :chron dmode)
                                (hof-conjoin-guards
                                 (list full-dom (app '< (const -1 :int) step-var) (app '< step-var cnt-tm)))))
               (call-ret (and (eq :chron dmode) (apply #'app 'call f-var arg-tms))))
          ;; 1. Row guards: len-term, perm-seq-idx, subseq-seq-idx
          (when (hof-witness-len-term w)
            (let ((ltm (ignore-errors (parse-term (hof-witness-len-term w) d-specs :int))))
              (unless (and ltm (eq :certified (prove-equation-by-induction (app 'length ast) ltm :guard full-dom)))
                (return-from certify-hof-witness :tested))))
          (when (hof-witness-perm-seq-idx w)
            (unless (hof-ind-perm-of-p ast (nth (hof-witness-perm-seq-idx w) d-vars))
              (return-from certify-hof-witness :tested)))
          (when (hof-witness-subseq-seq-idx w)
            (unless (hof-ind-subseq-of-p ast (nth (hof-witness-subseq-seq-idx w) d-vars))
              (return-from certify-hof-witness :tested)))
          ;; 2. Exact laws
          (when (hof-witness-exact-laws w)
            (unless (eq :chron dmode) (return-from certify-hof-witness :tested))
            (dolist (clause (hof-witness-exact-laws w))
              (destructuring-bind (gsx . raw-rsx) clause
                (let ((rsx (cond ((null raw-rsx) 'false) ((eq raw-rsx t) 'true) (t raw-rsx))))
                  (multiple-value-bind (gsx1 gok)
                      (if (eq gsx t) (values t t)
                          (hof-replace-out-pos-sexp gsx (hof-witness-out-pos-mode w) (first (hof-witness-arg-sexps w))))
                    (multiple-value-bind (rsx1 rok)
                        (hof-replace-out-pos-sexp rsx (hof-witness-out-pos-mode w) (first (hof-witness-arg-sexps w)))
                      (unless (and gok rok) (return-from certify-hof-witness :tested))
                      (let* ((rtm-raw (ignore-errors (parse-term rsx1 step-env (third f-type))))
                             (rtm (and rtm-raw (substitute-free rtm-raw (list (cons y-var ast)))))
                             (gtm-raw (unless (eq gsx1 t) (ignore-errors (parse-term gsx1 step-env :bool))))
                             (gtm (and gtm-raw (substitute-free gtm-raw (list (cons y-var ast)))))
                             (uses-step (or (member step-var (term-variables call-ret) :test #'eq)
                                            (and rtm (member step-var (term-variables rtm) :test #'eq))
                                            (and gtm (member step-var (term-variables gtm) :test #'eq))))
                             (use-guard (if uses-step step-guard full-dom)))
                        (unless (and rtm (or (eq gsx1 t) gtm))
                          (return-from certify-hof-witness :tested))
                        (unless (eq :certified
                                    (if (eq gsx1 t)
                                        (prove-equation-by-induction call-ret rtm :guard use-guard)
                                        (prove-implication-by-induction gtm (app '= call-ret rtm) :guard use-guard)))
                          (return-from certify-hof-witness :tested)))))))))
          ;; 3. Candidate law
          (when (hof-witness-cand-law w)
            (unless (and (eq :chron dmode) (eq :int (third f-type)))
              (return-from certify-hof-witness :tested))
            (destructuring-bind (gsx sidx vsx) (hof-witness-cand-law w)
              (let* ((seq (nth sidx d-vars))
                     (vtm-raw (ignore-errors (parse-term vsx step-env (second (term-type seq)))))
                     (vtm (and vtm-raw (substitute-free vtm-raw (list (cons y-var ast)))))
                     (gtm-raw (unless (eq gsx t) (ignore-errors (parse-term gsx step-env :bool))))
                     (gtm (and gtm-raw (substitute-free gtm-raw (list (cons y-var ast))))))
                (unless (and vtm (or (eq gsx t) gtm))
                  (return-from certify-hof-witness :tested))
                (let ((cons-tm (app 'both
                                    (app 'both (app '< (const -1 :int) call-ret) (app '< call-ret (app 'length seq)))
                                    (app '= (app 'at seq call-ret) vtm))))
                  (unless (eq :certified
                              (prove-implication-by-induction (if (eq gsx t) (true) gtm) cons-tm :guard step-guard))
                    (return-from certify-hof-witness :tested))))))
          ;; 4. Pairwise order laws
          (when (or (hof-witness-order-le-sexp w) (hof-witness-order-lt-sexp w))
            (unless (hof-certify-order-laws w ast f-var d-vars cnt-tm arg-tms step-var)
              (return-from certify-hof-witness :tested)))
          :certified)))))

(defun learn-hof-witness (entry &key (ledger (make-ledger)) (count 48))
  "Generalized X2: learn a verified backward relational fiber propagator HOF-WITNESS for a 1-hole
HOF ENTRY purely from traced RUN-EXPERIMENT executions, then attempt inductive certification
(:TESTED -> :CERTIFIED) over all asserted witness obligations."
  (multiple-value-bind (f-name f-type d-specs ret-type ast) (hof-probe-entry-spec entry)
    (unless ast (return-from learn-hof-witness (values nil nil *none*)))
    (let* ((start (ledger-total ledger))
           (tr (collect-hof-trace ast f-name f-type d-specs ret-type count 20261230 ledger))
           (tr-val (collect-hof-trace ast f-name f-type d-specs ret-type (* 2 count) 20270107 ledger)))
      (unless (and (>= (hof-trace-n-rows tr) 10) (>= (hof-trace-n-rows tr-val) 10))
        (return-from learn-hof-witness (values nil nil *none*)))
      (multiple-value-bind (perm-idx subseq-idx len-sexp) (hof-learn-row-guards tr tr-val ledger)
        (multiple-value-bind (dmode cnt-sexp arg-sexps sspecs tr1 tr1-v)
            (hof-learn-call-domain tr tr-val ledger)
          (unless dmode (return-from learn-hof-witness (values nil nil *none*)))
          (multiple-value-bind (op-mode out-pos out-rank) (hof-trace-out-positions tr1)
            (multiple-value-bind (op-mode-v out-pos-v out-rank-v) (hof-trace-out-positions tr1-v)
              (unless (eq op-mode op-mode-v)
                (setf op-mode nil out-pos nil out-rank nil out-pos-v nil out-rank-v nil))
              (let* ((exact-laws (hof-learn-exact-laws tr1 tr1-v out-pos out-pos-v ledger))
                     (cand-law (unless exact-laws (hof-learn-cand-law tr1 tr1-v ledger))))
                (multiple-value-bind (ord-le ord-lt)
                    (if (or exact-laws cand-law)
                        (values nil nil)
                        (hof-learn-order-laws tr1 tr1-v out-rank out-rank-v ledger))
                  (when (or exact-laws cand-law ord-le ord-lt)
                    (let ((w (make-hof-witness
                              :name (entry-name entry) :param-names (mapcar #'car d-specs)
                              :f-arity (length (second f-type))
                              :perm-seq-idx perm-idx :subseq-seq-idx subseq-idx :len-term len-sexp
                              :domain-mode dmode :call-count-sexp cnt-sexp :arg-sexps arg-sexps
                              :source-specs sspecs :out-pos-mode op-mode
                              :exact-laws exact-laws :cand-law cand-law
                              :order-le-sexp ord-le :order-lt-sexp ord-lt
                              :grade :tested :work (- (ledger-total ledger) start))))
                      (setf (hof-witness-grade w) (certify-hof-witness entry w))
                      (values w (list ast) *none* (hof-witness-grade w)))))))))))))

(defun hof-witness-entry-sig (entry)
  (sexp-digest (list (entry-params entry) (entry-returns entry) (entry-program entry))))

(defun ensure-hof-witness (entry &optional ledger)
  "Look up or learn and cache ENTRY's Generalized X2 HOF-WITNESS in KERNEL-INSTANCES."
  (when (and entry (entry-program entry))
    (ensure-instance
     :hof-witness (entry-name entry) (hof-witness-entry-sig entry)
     (lambda (ld) (learn-hof-witness entry :ledger ld))
     :ledger ledger)))
