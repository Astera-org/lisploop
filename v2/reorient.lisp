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
  comm-ops idem-ops diag-ops inv-ops kr-classes law-solvers qsolvers dual-charts analogies)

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

(defun concrete-audit-arg-types (name def allowed-types)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (loop for at in (list (cdr (and e (entry-seed-types e))) (mapcar #'default-vocab-type (opdef-args def)))
          for op = (and (<= 1 (length at) 2) (every #'ground-type-p at) (find-op name at nil))
          when (and op (eq def (op-def op)) (subsetp (cons (op-res op) at) allowed-types :test #'equal))
            return at)))

(defun reorient-arg-range (tp unary state)
  (let ((fsize (finite-domain-size tp)))
    (cond ((and fsize (<= fsize (if unary 32 8))) (type-values tp))
          ((eq :int (type-kind tp))
           (if unary (coerce (iota-range-vec -12 12) 'list) '(0 1 -1 2 -2 3 -3 5 -5 7)))
          ((equal tp (seq-of :int)) (exp-seq-pool (if unary 40 10) 20261203))
          (t (remove-duplicates (loop repeat (if unary 24 8) collect (made-up-value tp state nil 4))
                                :test #'cell=)))))

(defun instance-reorient-ranges (arg-types)
  (let ((unary (null (rest arg-types))) (state (sb-ext:seed-random-state 20261203)))
    (loop for tp in arg-types collect (reorient-arg-range tp unary state))))

(defun solver-surjective-on-pool-p (s ledger)
  "True when SOLVER S has forward uniqueness SHARE = 1 and its replay guard holds identically across
an independent codomain x knowns pool (distinguishing Rung-I :GROUP bijections from Rung-II :SECTION
partial injections such as DBL or integer *)."
  (when (and (solver-answer s) (= 1 (solver-share s)))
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
        (and (plusp (space-n sp)) (every (lambda (g) (eq g t)) gcol))))))

(defun maybe-register-finite-inv-simp (name atypes s)
  (let* ((tp (first atypes)) (fsize (and (null (cdr atypes)) (finite-domain-size tp)))
         (ans (solver-answer s))
         (inv-nm (and fsize (<= fsize 64) (eq :app (term-kind ans)) (= 1 (length (term-args ans)))
                      (eq (solver-result s) (first (term-args ans))) (op-name (term-head ans)))))
    (when (and fsize (<= fsize 64) (equal tp (term-type (solver-result s))))
      (let ((x (var 'x tp)))
        (register-simp-law (make-law (app name (app name x)) x :observed))
        (when (and inv-nm (not (eq name inv-nm)))
          (register-simp-law (make-law (app name (app inv-nm x)) x :observed))
          (register-simp-law (make-law (app inv-nm (app name x)) x :observed)))))))

(defun compute-op-law-instance (name scope ledger)
  (let* ((*library* scope)
         (def (find-if #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
         (atypes (and def (concrete-audit-arg-types name def (active-audit-types scope)))))
    (unless atypes (return-from compute-op-law-instance nil))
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
      (let ((rung (cond ((null sols) :reset)
                        ((and (= (length sols) (length atypes))
                              (every (lambda (s) (solver-surjective-on-pool-p s ledger)) sols))
                         (maybe-register-finite-inv-simp name atypes (first sols))
                         :group)
                        (t :section))))
        (values (cons rung sols)
                (loop for s in sols append (list (solver-term s) (solver-answer s)))
                last-tid)))))

(defun ensure-op-law-instance (name scope)
  (ensure-instance :op-law name scope (lambda (ledger) (compute-op-law-instance name scope ledger))))

(defun synth-one-col (space ops leaves target type max-size ledger &optional (budget 400000))
  (let ((bank (make-bank space ops :types (list (seq-of :int) :int))))
    (loop for (v . col) in leaves do (add-leaf bank v col))
    (add-constant bank 0 :int) (add-constant bank 1 :int)
    (let ((hit (find-column bank target type max-size ledger budget)))
      (and hit (cls-term hit)))))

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
    (multiple-value-bind (sp leaves val tid) (term-table term (list u k) (list seqs seqs) :ledger ledger)
      (when (>= (space-n sp) 16)
        (let* ((us (cdr (assoc 'u leaves))) (ks (cdr (assoc 'k leaves)))
               (hit (or (exploded-pos-qsolver name arg-types res-type pos sp us ks val k c iv ledger)
                        (progn (charge ledger :dependency (space-n sp))
                               (when (= 1 (nth-value 1 (dependency us (list ks val) (space-n sp))))
                                 (let ((ans (synth-one-col sp ops (list (cons k ks) (cons c val))
                                                           us (seq-of :int) 3 ledger 80000)))
                                   (and ans (make-qsolver :kind :exact :op name :arg-types arg-types
                                                          :res-type res-type :pos pos :answer ans))))))))
          (values hit tid))))))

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

(defun audit-one-dual-chart (name sp ucol cvar scope ledger &optional known-psi)
  (let ((op (find-op name (list (seq-of :int)) nil)))
    (unless (and op (equal (op-res op) (seq-of :int))) (return-from audit-one-dual-chart nil))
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
                           (synth-one-col sub (unary-seq-ops scope) (list (cons cvar ys)) us (seq-of :int) 3 ledger)
                           (and (not (op-reflected-p name))
                                (synth-one-col sub scope (list (cons cvar ys)) us (seq-of :int) 4 ledger 400000)))))
              (and psi (values (make-dual-chart :phi name :psi psi) (list psi) tid)))))))))

(defun analogy-probe-maps (op1-inst a-col b-col ledger)
  (let* ((raw-n (length a-col)) (sp (make-space raw-n :name :analogy-exp))
         (raw-c (run-experiment op1-inst sp (list (cons 'a a-col) (cons 'b b-col))
                                :ledger ledger :charge-tag :analogy))
         (keep (coerce (loop for i below raw-n
                             unless (some #'status-p (list (svref a-col i) (svref b-col i) (svref raw-c i)))
                               collect i)
                       'simple-vector))
         (n (length keep)))
    (when (plusp n)
      (let ((all (concatenate 'simple-vector (reindex keep a-col) (reindex keep b-col) (reindex keep raw-c))))
        (charge ledger :analogy (* 3 n))
        (multiple-value-bind (groups nbase) (group-rows (list all) (* 3 n))
          (values (make-space nbase :name :analogy-base)
                  (reindex (group-first-rows groups nbase) all)
                  (subseq groups 0 n) (subseq groups n (* 2 n)) (subseq groups (* 2 n) (* 3 n)) n))))))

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

(defun compute-op-qsolvers (name scope ledger)
  (let* ((*library* scope)
         (op (find-op name (list (seq-of :int) (seq-of :int)) nil)))
    (when (and op (in-scope-p (op-def op)) (equal (op-res op) (seq-of :int)))
      (let ((seqs (exp-seq-pool 8 20261208)) (qlist '()) (tid *none*))
        (dotimes (pos 2 (values (nreverse qlist) (mapcar #'qsolver-answer qlist) tid))
          (multiple-value-bind (qs qtid)
              (exploded-qsolver name (op-args op) (op-res op) pos seqs (append '(+ - * / mod) scope) ledger)
            (when qs (push qs qlist) (setf tid qtid))))))))

(defun ensure-op-qsolvers (name scope)
  (ensure-instance :op-qsolver name scope (lambda (ledger) (compute-op-qsolvers name scope ledger))))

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
  (let ((names (first-order-library-names)))
    (loop for nm in names
          for def = (first (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*))))
          when (and def (= 2 (length (opdef-args def))))
            append (ensure-op-qsolvers nm (op-audit-scope nm names)))))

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
      (when i-p
        (setf (gethash op idem) t)
        (let* ((tp (first (op-args op))) (fsize (finite-domain-size tp)))
          (when (and fsize (<= fsize 64))
            (let ((x (var 'x tp)))
              (register-simp-law (make-law (app-op op (list x x)) x :observed))))))
      (if d-c (setf (gethash op diag) d-c)))))

(defun note-unary-inverse-pair (a b inv)
  (when (and a b)
    (pushnew b (gethash a inv))
    (pushnew a (gethash b inv))))

(defun record-catalog-inverses (lib-names kr dcharts inv)
  (dolist (nm lib-names)
    (let ((entry (and (eq :group (gethash nm kr))
                      (ensure-op-law-instance nm (op-audit-scope nm lib-names)))))
      (when (and entry (= 1 (length (cdr entry))))
        (let* ((s (second entry)) (ans (solver-answer s)))
          (when (and (= 1 (length (term-args (solver-term s))))
                     (eq :app (term-kind ans)) (= 1 (length (term-args ans)))
                     (eq (solver-result s) (first (term-args ans))))
            (note-unary-inverse-pair nm (op-name (term-head ans)) inv))))))
  (dolist (dc dcharts)
    (let ((psi (dual-chart-psi dc)))
      (when (and (eq :app (term-kind psi)) (= 1 (length (term-args psi)))
                 (eq :var (term-kind (first (term-args psi)))))
        (note-unary-inverse-pair (dual-chart-phi dc) (op-name (term-head psi)) inv)))))

(defun scope-sym-catalog ()
  "Assemble the active 4-rung SYM-CATALOG (:GROUP, :SECTION, :PREFIX-QUOTIENT, :RESET) from :INSTANCES."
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
                             append (ensure-op-homomorphisms nm (op-audit-scope nm lib-names)))))
          (dolist (qs qsols)
            (unless (member (gethash (qsolver-op qs) kr) '(:group :section))
              (setf (gethash (qsolver-op qs) kr) :prefix-quotient)))
          (record-catalog-inverses lib-names kr dcharts inv)
          (dolist (tp (active-audit-types lib-names))
            (dolist (nm (remove-duplicates (append *grammar* lib-names)))
              (record-op-sym (find-op nm (list tp tp) nil) comm idem diag)))
          (make-sym-catalog :comm-ops comm :idem-ops idem :diag-ops diag :inv-ops inv :kr-classes kr
                            :law-solvers (append base-sols lib-sols)
                            :qsolvers qsols :dual-charts dcharts :analogies analogs)))))

(defun maybe-active-sym-catalog ()
  (if *use-symmetry* (scope-sym-catalog)))
