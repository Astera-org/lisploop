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

(defvar *use-dual-charts* :auto
  "Invertible dual-chart control: T or :AUTO queries (Phi, Psi) from :INSTANCES; NIL disables; or a list of DUAL-CHARTs.")
(defvar *grammar*)
(defvar *use-symmetry* t
  "Master switch for the store-native :INSTANCES symmetry, Krohn-Rhodes & conservation catalog.")
(defvar *active-sym-catalog* nil
  "Per-search cached SYM-CATALOG view assembled from :INSTANCES.")

(defstruct sym-catalog
  comm-ops idem-ops diag-ops inv-ops kr-classes law-solvers qsolvers dual-charts analogies fibers)

(defun positive-instance-data-p (trait data)
  (case trait
    (:op-law (and (consp data) (member (car data) '(:group :section)) (not (null (cdr data)))))
    (:op-dual-chart (dual-chart-p data))
    ((:op-qsolver :op-homomorphism :op-fiber) (not (null data)))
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

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  (let* ((raw-n (length a-col)) (sp (make-space raw-n :name :analogy-exp))
         (raw-c (run-experiment op1-inst sp (list (cons 'a a-col) (cons 'b b-col))
                                :ledger ledger :charge-tag :analogy))
         (keep (coerce (loop for i below raw-n
                             unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                               collect i)
                       'simple-vector))
         (n (length keep)))
    (unless (plusp n) (return-from analogy-probe-maps nil))
    (let ((all (concatenate 'simple-vector (reindex keep a-col) (reindex keep b-col) (reindex keep raw-c))))
      (charge ledger :analogy (* 3 n))
      (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
        (values (make-space nbase :name :analogy-base)
                (reindex (group-first-rows groups nbase) all)
                (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n)) n)))))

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
    (when (and (eq ftm xvar) (equal domain-type codomain-type) (eq op1 o2))
      (return-from check-analogy-pair nil))
    (let ((rhs (run-experiment o2-inst (make-space n :name :analogy-chk)
                               (list (cons 'a fa) (cons 'b fb))
                               :ledger ledger :charge-tag :analogy :persist nil)))
      (when (and (values-only-p rhs) (col= fz rhs)
                 (or (null fresh-cols)
                     (verify-homomorphism-fresh-p ftm op1-inst o2-inst
                                                  (car fresh-cols) (cdr fresh-cols) ledger)))
        (list :term ftm :sexp (term->sexp ftm) :op1 op1 :op2 o2 :verified-p t :rows-checked n)))))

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
              when (position (svref fcol 0) fcol :test-not #'cell=)
                do (let ((fa (reindex map-a fcol)) (fb (reindex map-b fcol)) (fz (reindex map-c fcol)))
                     (charge ledger :analogy (* 3 n))
                     (dolist (pair op2-insts)
                       (let ((hit (check-analogy-pair ftm xvar op1 op1-inst domain-type codomain-type
                                                      pair fa fb fz fresh-cols ledger)))
                         (if hit (push hit found))))))
        (nreverse found)))))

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

(defun ensure-op-homomorphisms (op1 scope)
  (ensure-instance
   :op-homomorphism op1 :any
   (lambda (ledger)
     (let ((*library* scope))
       (multiple-value-bind (op atypes) (resolve-op-audit-target op1 scope 2)
         (let ((stp (and op (equal (first atypes) (second atypes)) (seq-type-p (first atypes)) (first atypes))))
           (when (and stp (equal stp (op-res op)))
             (let ((p0 (coerce (polymorphic-seq-pool stp 18 20261211) 'simple-vector))
                   (p1 (coerce (polymorphic-seq-pool stp 18 20261212) 'simple-vector))
                   (f0 (coerce (polymorphic-seq-pool stp 12 20261213) 'simple-vector))
                   (f1 (coerce (polymorphic-seq-pool stp 12 20261214) 'simple-vector))
                   (b-int (loop for nm in scope for io = (find-op nm '(:int :int) nil)
                                when (and io (eq :int (op-res io))) collect nm)))
               (let ((hits (discover-operator-analogies op1 (remove-duplicates (append '(+ - *) b-int))
                                                        stp :int (cons p0 p1)
                                                        :grammar '(length) :constants '() :max-size 2
                                                        :fresh-cols (cons f0 f1) :ledger ledger :budget 25000)))
                 (values hits (mapcar (lambda (h) (getf h :term)) hits)))))))))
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
            (let* ((grade (if (and (finite-domain-size utp) (null kvars)) :certified :tested))
                   (fsols (mapcar (lambda (ctm)
                                    (make-solver :term term :unknown u :result cvar :answer ctm
                                                 :guard (replay-guard term u ctm cvar)
                                                 :unique-guard (false) :share 1/2 :grade grade))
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
              (analogs (loop for nm in lib-names
                             append (ensure-op-homomorphisms nm (op-audit-scope nm lib-names))))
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
                            :qsolvers qsols :dual-charts dcharts :analogies analogs :fibers fibers)))))

(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))

(defun x6-discovery-scope (raw-scope)
  "Filter RAW-SCOPE for X6 law discovery: omit TRY (preventing defined-row (TRY X C) = X coincidences)
and binder/branching/partial primitives so enumeration reaches depth-2 *LIBRARY* functor compositions
up to size 5 within budget (IRAE.md §14.3 Defect 11, §14.6)."
  (remove-if (lambda (nm)
               (member nm '(try if tabulate fold scan where experiment tuple left right call / mod)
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
