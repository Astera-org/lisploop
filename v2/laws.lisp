(in-package #:lisploop2)

;;; Laws from collisions.
;;;
;;; A law is two terms in one class. Nothing here is a mechanism of its own: when enumeration
;;; builds a term whose column is already in the bank, that collision is an equation between the
;;; new term and the class's smallest term (plan sections 5.3 and 8.3).
;;;
;;; What a law is worth depends on the space it was observed on. On a space that holds every
;;; assignment of a finite domain the equation is certified: it has been checked exhaustively.
;;; On a sample of rows it is observed on that sample, and it becomes tested when it also holds
;;; on fresh rows (plan section 5.5).

;;; --- spaces that hold every assignment ---

(defun type-values (type)
  "Every value of the finite TYPE, in a fixed order."
  (ecase (type-kind type)
    (:gf (coerce (iota-vector (second type)) 'list))
    (:bool (list nil t))
    (:tuple (reduce (lambda (d rows) (mapcan (lambda (v) (mapcar (lambda (r) (cons v r)) rows)) d))
                    (mapcar #'type-values (rest type)) :from-end t :initial-value (list '())))))

(defun exhaustive-space (variables &key faults)
  "The space with one row for each assignment of the VARIABLES, which must have finite types.
Returns the space and an alist from variable name to column. The first variable varies slowest."
  (let* ((fcell (and faults (make-fault 'substitution nil)))
         (domains (mapcar (lambda (v)
                            (let ((vals (type-values (term-type v))))
                              (if fcell (cons fcell vals) vals)))
                          variables))
         (rows (reduce (lambda (d rs) (mapcan (lambda (v) (mapcar (lambda (r) (cons v r)) rs)) d))
                       domains :from-end t :initial-value (list '()))))
    (values (make-space (length rows) :name :exhaustive)
            (loop for v in variables for k from 0
                  collect (cons (term-head v) (map 'simple-vector (lambda (row) (nth k row)) rows))))))

(defun finite-domain-size (type)
  "How many values TYPE has, or nil when it has no finite listing here."
  (case (type-kind type)
    (:bool 2)
    (:gf (let ((p (second type))) (and (integerp p) (> p 1) p)))
    (:tuple (let ((sizes (mapcar #'finite-domain-size (rest type))))
              (when (every #'identity sizes) (reduce #'* sizes :initial-value 1))))))

(defun equation-variables (lhs rhs)
  "The variables of the equation LHS = RHS."
  (union (term-variables lhs) (term-variables rhs)))

(defun equation-context-p (lhs rhs &optional (variables (equation-variables lhs rhs)))
  ;; Columns are addressed by name. In the VM a zero of GF(3) also
  ;; looks like the integer zero, so value equality alone cannot check
  ;; either the input environment or the type of the result.
  (and (equal (term-type lhs) (term-type rhs))
       (not (term-holes lhs)) (not (term-holes rhs))
       (= (length variables) (length (remove-duplicates variables :key #'term-head)))))

(defun row-assignment (leaves r)
  (mapcar (lambda (lc) (cons (car lc) (svref (cdr lc) r))) leaves))

(defun check-equation-rows (n leaves gcol a b)
  (let ((checked 0) (cut nil))
    (dotimes (r n (cond (cut (values :undecided (row-assignment leaves cut)))
                        ((and gcol (zerop checked)) :undecided)
                        (t :certified)))
      (let ((gv (if gcol (svref gcol r) t)))
        (cond ((fuel-out-p gv) (setf cut (or cut r)))
              ((not (eq gv t)))
              ((or (fuel-out-p (svref a r)) (fuel-out-p (svref b r)))
               (incf checked) (setf cut (or cut r)))
              ((not (cell= (svref a r) (svref b r)))
               (return (values :refuted (row-assignment leaves r))))
              (t (incf checked)))))))

(defun certify-equation (lhs rhs &key faults guard)
  "Check the equation LHS = RHS on every assignment of its variables (restricted to rows where
Boolean GUARD is T when given), which must have finite types."
  (let ((variables (equation-variables lhs rhs)))
    (unless (and (equation-context-p lhs rhs variables)
                 (binder-free-p lhs) (binder-free-p rhs)
                 (or (null guard) (and (eq :bool (term-type guard)) (binder-free-p guard)
                                       (not (term-holes guard)) (subsetp (term-variables guard) variables)))
                 (every (lambda (v) (finite-domain-size (term-type v))) variables))
      (return-from certify-equation :undecided))
    (multiple-value-bind (space leaves) (exhaustive-space variables :faults faults)
      (let ((memo (make-hash-table :test 'eq)))
        (check-equation-rows (space-n space) leaves
                             (and guard (term-column guard space leaves memo))
                             (term-column lhs space leaves memo)
                             (term-column rhs space leaves memo))))))

;;; --- an order on terms, and rewriting by laws ---

(defun term-order-key (tm)
  (let ((k (term-kind tm)) (h (term-head tm)))
    (list (position k '(:var :const :hole :app :lam))
          (case k (:app (op-name h)) (:lam nil) (t h))
          (term-type tm)
          (if (eq :app k) (op-args h))
          (if (eq :app k) (or (position (op-def h) (gethash (op-name h) (kernel-opdefs *kernel*))) 0) 0))))

(defun term-subparts (tm)
  (if (eq :lam (term-kind tm)) (append (term-head tm) (term-args tm)) (term-args tm)))

(defun term-list< (pa pb)
  (if (/= (length pa) (length pb))
      (< (length pa) (length pb))
      (loop for p in pa for q in pb unless (eq p q) return (term< p q))))

(defun term< (a b)
  "Process-canonical total order on terms (zero TERM-ID allocation dependence): fewer nodes first,
then kind/head/type signature, then subterms."
  (unless (eq a b)
    (let ((sa (term-size a)) (sb (term-size b)))
      (if (/= sa sb)
          (< sa sb)
          (let ((ka (term-order-key a)) (kb (term-order-key b)))
            (cond ((canonical-cell< ka kb) t)
                  ((canonical-cell< kb ka) nil)
                  (t (term-list< (term-subparts a) (term-subparts b)))))))))

(declaim (ftype function match-pattern))

(defun match-compound-pat (pat tm vb sc nb)
  (let ((tk (term-kind tm)))
    (case (term-kind pat)
      (:lam (and (eq :lam tk) (equal (term-head pat) (term-head tm))
                 (multiple-value-list (match-pattern (term-body pat) (term-body tm) vb sc nb))))
      (:app (and (eq :app tk) (eq (op-def (term-head pat)) (op-def (term-head tm)))
                 (multiple-value-list (match-arg-list (term-args pat) (term-args tm) vb sc nb))))
      (:const (and (eq :const tk) (cell= (term-head pat) (term-head tm)) (list vb nb)))
      (t (and (eq pat tm) (list vb nb))))))

(defun match-arg-list (ps qs vb sc tb)
  (if (null ps)
      (values vb tb)
      (multiple-value-bind (vb1 tb1) (match-pattern (car ps) (car qs) vb sc tb)
        (match-arg-list (cdr ps) (cdr qs) vb1 sc tb1))))

(defun match-pattern (pat tm vb &optional schematic-p tb)
  "One-way matching (exact types by default, or schematic type matching when SCHEMATIC-P is true)."
  (let ((nb (cond ((eq vb :fail) :fail)
                  (schematic-p (match-type (term-type pat) (term-type tm) tb))
                  ((equal (term-type pat) (term-type tm)) tb)
                  (t :fail))))
    (cond ((eq nb :fail) (values :fail :fail))
          ((eq :var (term-kind pat))
           (let ((hit (assoc pat vb :test #'eq)))
             (cond ((null hit) (values (acons pat tm vb) nb))
                   ((eq (cdr hit) tm) (values vb nb))
                   (t (values :fail :fail)))))
          (t (values-list (or (match-compound-pat pat tm vb schematic-p nb) '(:fail :fail)))))))

(declaim (ftype function current-law-p current-tested-or-certified-law-p law-fault-closed
                certify-law certify-law-by-induction attest binder-free-p))

(defstruct (law (:constructor make-law (lhs rhs &optional (grade :observed) guard)))
  "The equation LHS = RHS (optionally conditioned on GUARD = T), with RHS the earlier side under TERM<."
  lhs rhs grade guard
  certificate)  ; set by CERTIFY-LAW (evidence.lisp)

(defun law-statement (law)
  (if (law-guard law) (list (law-lhs law) (law-rhs law) (law-guard law)) (list (law-lhs law) (law-rhs law))))

(defmethod print-object ((law law) stream)
  (format stream "~@[~a => ~]~a = ~a" (law-guard law) (law-lhs law) (law-rhs law)))

;;; A rule keeps the law it came from, so that its proof can be asked again where the rule is used
;;; (docs/v2_integration_audit.md on branch weekend-astra, defect C).
(defstruct (rewrite-rule (:constructor rewrite-rule (law from to &optional guard))) law from to guard)

(defun law-rules (law)
  "The directions in which LAW may rewrite: from a side to the other when the other side and any
guard have no variable that the first lacks. Only a law with a current certificate gives any."
  (unless (current-law-p law) (return-from law-rules nil))
  (let* ((l (law-lhs law)) (r (law-rhs law)) (g (law-guard law))
         (gvs (and g (term-variables g))))
    (append (when (subsetp (union (term-variables r) gvs) (term-variables l))
              (list (rewrite-rule law l r g)))
            (when (and (eq :app (term-kind r)) (subsetp (union (term-variables l) gvs) (term-variables r)))
              (list (rewrite-rule law r l g))))))

(defparameter *total-primitive-ops*
  '(+ - * < = if length tuple left right both either not_b)
  "Non-library primitive operators guaranteed not to fault or invoke closures on well-typed non-status inputs.")

(defun prim-app-p (tm &optional expected-name)
  "True when TM is an :APP of a non-library primitive operator (optionally named EXPECTED-NAME)."
  (and (eq :app (term-kind tm))
       (not (opdef-library (op-def (term-head tm))))
       (or (null expected-name) (eq expected-name (op-name (term-head tm))))))

(defun total-term-p (tm)
  "True when TM is syntactically guaranteed not to fault or diverge on any well-typed inputs.
Excludes partial/HOF primitives (/, MOD, AT, TABULATE, WHERE, FOLD, SCAN, QUOTIENT, GROUP_BY,
LOCAL_QUOTIENT, EXPERIMENT, CALL, GATHER, SCATTER, ...), *LIBRARY* ops, status constants, and
any (:FN ...) constants or variables that could hold partial closures."
  (case (term-kind tm)
    (:const (and (not (status-p (term-head tm)))
                 (not (type-contains-fn-p (term-type tm)))))
    (:var (not (type-contains-fn-p (term-type tm))))
    (:lam (total-term-p (term-body tm)))
    (:app (let ((op (term-head tm)))
            (if (prim-app-p tm 'try)
                (total-term-p (second (term-args tm)))
                (and (prim-app-p tm)
                     (member (op-name op) *total-primitive-ops* :test #'eq)
                     (every #'total-term-p (term-args tm))))))))

(defun safe-law-instance-p (law bindings &optional allow-partial)
  "True when LAW's proof covers putting the terms of BINDINGS for its variables."
  (declare (notinline certificate-method))
  (let ((tms (mapcar #'cdr bindings)))
    (and (current-law-p law)
         (cond ((law-fault-closed law) t)
               ((member (certificate-method (law-certificate law))
                        '(:functor-axiom :structural-induction :equational-proof)
                        :test #'eq)
                (or allow-partial (every #'total-term-p tms)))
               (t (subsetp (mapcar #'term-kind tms) '(:const :var)))))))

(defun rule-statement-p (rule)
  (let ((law (rewrite-rule-law rule)) (a (rewrite-rule-from rule)) (b (rewrite-rule-to rule)))
    (and (eq (rewrite-rule-guard rule) (law-guard law))
         (or (and (eq a (law-lhs law)) (eq b (law-rhs law)))
             (and (eq b (law-lhs law)) (eq a (law-rhs law)))))))

;;; --- P5: Head-indexed O(1) rewrite dispatch & subspace-guarded conditional simp (§6.2 P5, §6.4) ---

(defun substitute-rule-term (tm vbindings)
  (ecase (term-kind tm)
    (:var (or (cdr (assoc tm vbindings :test #'eq)) (var (term-head tm) (term-type tm))))
    ((:const :hole) tm)
    (:lam (lam (term-head tm) (substitute-rule-term (term-body tm) vbindings)))
    (:app (app-op-retyped (term-head tm)
                          (mapcar (lambda (a) (substitute-rule-term a vbindings)) (term-args tm))))))

(defun syntactically-true-guard-p (inst)
  (and (prim-app-p inst '<)
       (equal (first (term-args inst)) (const -1 :int))
       (let ((b (second (term-args inst))))
         (and (prim-app-p b 'length)
              (total-term-p (first (term-args b)))))))

(defun eval-guard-on-space (inst space leaves guard-cache)
  (let ((v (if guard-cache (gethash inst guard-cache :unset) :unset)))
    (if (not (eq v :unset))
        v
        (multiple-value-bind (col work) (term-column inst space leaves)
          (let ((ledger (and (fboundp 'ledger-in-hand) (funcall 'ledger-in-hand))))
            (when ledger (charge ledger :law work)))
          (let ((ok (and (plusp (length col)) (not (position t col :test-not #'eq)))))
            (if guard-cache (setf (gethash inst guard-cache) ok))
            ok)))))

(defun rule-guard-holds-p (rule bindings space leaves guard-cache &optional allow-partial)
  (declare (ignore allow-partial))
  (let* ((g (rewrite-rule-guard rule))
         (inst (and g (substitute-rule-term g bindings))))
    (cond ((or (null g) (syntactically-true-guard-p inst)) t)
          ((null (term-variables inst)) (eq t (run-term inst nil :fuel 1000)))
          ((and space leaves (subsetp (mapcar #'term-head (term-variables inst)) (mapcar #'car leaves)))
           (eval-guard-on-space inst space leaves guard-cache))
          (t nil))))

(defun rewrite-at-root (term rules &optional space leaves guard-cache allow-partial)
  "A term earlier than TERM that one instance of a rule gives at the root, or nil."
  (let ((cands (if (hash-table-p rules)
                   (append (and (eq :app (term-kind term)) (gethash (op-name (term-head term)) rules))
                           (gethash :any rules))
                   rules)))
    (loop for rule in cands
          for b = (match-pattern (rewrite-rule-from rule) term nil t)
          when (and (not (eq b :fail)) (rule-statement-p rule)
                    (safe-law-instance-p (rewrite-rule-law rule) b allow-partial)
                    (rule-guard-holds-p rule b space leaves guard-cache allow-partial))
            do (let ((new (substitute-rule-term (rewrite-rule-to rule) b)))
                 (if (term< new term) (return new))))))

(defun rewrite-step (term rules &optional space leaves guard-cache allow-partial)
  "A term earlier than TERM reached by one instance of a rule, at the root or inside, or nil."
  (or (rewrite-at-root term rules space leaves guard-cache allow-partial)
      (case (term-kind term)
        (:lam (let ((new (rewrite-step (term-body term) rules space leaves guard-cache allow-partial)))
                (and new (lam (term-head term) new))))
        (:app (loop for arg in (term-args term)
                    for new = (rewrite-step arg rules space leaves guard-cache allow-partial)
                    when new return (app-op-retyped (term-head term)
                                                    (substitute new arg (term-args term) :count 1 :test #'eq)))))))

(defun normalize-by-rules (term rules &key space leaves allow-partial)
  (let ((gcache (and space leaves (make-hash-table :test 'eq))))
    (loop for new = (rewrite-step term rules space leaves gcache allow-partial) while new
          do (setf term new) finally (return term))))

(defun register-simp-law (law)
  "Certify LAW (if uncertified) and index its active rewrite directions in KERNEL-SIMP-RULES."
  (unless (current-law-p law) (certify-law law))
  (let ((rules (law-rules law)) (table (kernel-simp-rules *kernel*)))
    (dolist (r rules rules)
      (let* ((from (rewrite-rule-from r))
             (key (if (eq :app (term-kind from)) (op-name (term-head from)) :any)))
        (pushnew r (gethash key table) :test #'equalp)))))

(defun simp-normalize (term &key space leaves allow-partial)
  "Normalize TERM in O(1) per node head against KERNEL-SIMP-RULES (and SPACE columns when guarded)."
  (let ((tbl (kernel-simp-rules *kernel*)))
    (if (zerop (hash-table-count tbl))
        term
        (normalize-by-rules term tbl :space space :leaves leaves :allow-partial allow-partial))))

;;; --- Stage 2: Reflection-time SIMPNF, AC signed-sum canonicalization, & X6 functor fusion
;;;     (docs/information_routing_and_experimentation.md §11.2 #2, §12.2 #1, §14.3, §14.6) ---

(defun reflect-law-rules (law)
  "Total-safe reducing rewrite rules from a :TESTED or :CERTIFIED LAW for offline reflection SIMPNF."
  (when (current-tested-or-certified-law-p law)
    (let* ((l (law-lhs law)) (r (law-rhs law)) (g (law-guard law))
           (gvs (and g (term-variables g))))
      (append (when (and (term< r l) (subsetp (union (term-variables r) gvs) (term-variables l)))
                (list (rewrite-rule law l r g)))
              (when (and (eq :app (term-kind r)) (term< l r)
                         (subsetp (union (term-variables l) gvs) (term-variables r)))
                (list (rewrite-rule law r l g)))))))

(defun register-reflect-law (law)
  "Index reducing directions of a :TESTED or :CERTIFIED LAW in KERNEL-REFLECT-RULES, upgrading
provable :TESTED laws to :CERTIFIED via structural induction and indexing them in KERNEL-SIMP-RULES."
  (when (and (eq :tested (law-grade law))
             (not (current-law-p law))
             (fboundp 'certify-law-by-induction)
             (eq :certified (certify-law-by-induction law)))
    (register-simp-law law))
  (let ((rules (reflect-law-rules law)) (table (kernel-reflect-rules *kernel*)))
    (dolist (r rules rules)
      (let* ((from (rewrite-rule-from r))
             (key (if (eq :app (term-kind from)) (op-name (term-head from)) :any)))
        (pushnew r (gethash key table) :test #'equalp)))))

(defun reflect-binding-safe-p (kv rto-vars)
  (or (total-term-p (cdr kv))
      (and (eq :var (term-kind (cdr kv))) (member (car kv) rto-vars :test #'eq))))

(defun apply-reflect-table-at-root (term tbl)
  (when (plusp (hash-table-count tbl))
    (loop for rule in (append (and (eq :app (term-kind term)) (gethash (op-name (term-head term)) tbl))
                              (gethash :any tbl))
          for b = (match-pattern (rewrite-rule-from rule) term nil t)
          for rto = (rewrite-rule-to rule)
          when (and (not (eq b :fail)) (rule-statement-p rule)
                    (current-tested-or-certified-law-p (rewrite-rule-law rule))
                    (let ((tvs (term-variables rto)))
                      (every (lambda (kv) (reflect-binding-safe-p kv tvs)) b))
                    (rule-guard-holds-p rule b nil nil nil nil))
            do (let ((new (substitute-rule-term rto b)))
                 (if (term< new term) (return new))))))

(defun in-bounds-tabulate-body-p (body len-tm idx-var)
  "True when BODY inside (TABULATE LEN-TM (LAMBDA (IDX-VAR) BODY)) cannot fault at 0 <= IDX-VAR < LEN-TM."
  (or (total-term-p body)
      (and (prim-app-p len-tm 'length)
           (let ((xs (first (term-args len-tm))))
             (and (total-term-p xs)
                  (labels ((ok (sub)
                             (case (term-kind sub)
                               (:const (and (not (status-p (term-head sub)))
                                            (not (type-contains-fn-p (term-type sub)))))
                               (:var (not (type-contains-fn-p (term-type sub))))
                               (:lam (ok (term-body sub)))
                               (:app (let ((nm (op-name (term-head sub))) (as (term-args sub)))
                                       (cond ((prim-app-p sub 'try) (ok (second as)))
                                             ((prim-app-p sub 'at) (and (eq (first as) xs) (eq (second as) idx-var)))
                                             (t (and (prim-app-p sub)
                                                     (member nm *total-primitive-ops* :test #'eq)
                                                     (every #'ok as)))))))))
                    (ok body)))))))

(defun fuse-tabulate-reads (body len-tm outer-idx)
  "Fuse (AT (TABULATE LEN-TM (LAMBDA (J) INNER)) OUTER-IDX) -> INNER[J := OUTER-IDX] inside TABULATE."
  (case (term-kind body)
    (:lam (if (member outer-idx (term-head body) :test #'eq)
              body
              (lam (term-head body) (fuse-tabulate-reads (term-body body) len-tm outer-idx))))
    (:app (let* ((op (term-head body))
                 (args (mapcar (lambda (a) (fuse-tabulate-reads a len-tm outer-idx)) (term-args body)))
                 (a0 (first args)))
            (if (and (prim-app-p body 'at) (eq (second args) outer-idx)
                     (prim-app-p a0 'tabulate)
                     (eq len-tm (first (term-args a0)))
                     (eq :lam (term-kind (second (term-args a0)))))
                (let* ((ilam (second (term-args a0))) (jvar (first (term-head ilam))) (ibody (term-body ilam)))
                  (if (in-bounds-tabulate-body-p ibody len-tm jvar)
                      (substitute-free ibody (list (cons jvar outer-idx)))
                      (app-op-retyped op args)))
                (app-op-retyped op args))))
    (t body)))

(defun flatten-ac-args (op-nm tm)
  (if (prim-app-p tm op-nm)
      (append (flatten-ac-args op-nm (first (term-args tm)))
              (flatten-ac-args op-nm (second (term-args tm))))
      (list tm)))

(defun build-right-chain (op-nm items)
  (if (null (cdr items))
      (first items)
      (app op-nm (first items) (build-right-chain op-nm (rest items)))))

(defun collect-signed-int-leaves (tm sign pos-box neg-box const-box)
  (cond ((and (eq :const (term-kind tm)) (integerp (term-head tm)))
         (incf (car const-box) (* sign (term-head tm))))
        ((prim-app-p tm '+)
         (collect-signed-int-leaves (first (term-args tm)) sign pos-box neg-box const-box)
         (collect-signed-int-leaves (second (term-args tm)) sign pos-box neg-box const-box))
        ((prim-app-p tm '-)
         (collect-signed-int-leaves (first (term-args tm)) sign pos-box neg-box const-box)
         (collect-signed-int-leaves (second (term-args tm)) (- sign) pos-box neg-box const-box))
        ((plusp sign) (push tm (car pos-box)))
        (t (push tm (car neg-box)))))

(defun cancel-total-signed-pairs (pos neg)
  (let ((rem-p '()) (rem-n (copy-list neg)))
    (dolist (p pos (values (nreverse rem-p) rem-n))
      (if (and (total-term-p p) (member p rem-n :test #'eq))
          (setf rem-n (remove p rem-n :count 1 :test #'eq))
          (push p rem-p)))))

(defun canon-signed-int-term (tm)
  "Canonicalize integer +/- trees into sorted right-associated positive/negative sums, canceling
identical total subterms without length-4-specific butterfly special cases (IRAE.md §14.3 Defect 10)."
  (let ((pbox (list '())) (nbox (list '())) (cbox (list 0)))
    (collect-signed-int-leaves tm 1 pbox nbox cbox)
    (multiple-value-bind (pos neg) (cancel-total-signed-pairs (car pbox) (car nbox))
      (let ((c (car cbox)))
        (cond ((plusp c) (push (const c :int) pos))
              ((minusp c) (if pos (push (const (- c) :int) neg) (push (const c :int) pos))))
        (setf pos (sort pos #'term<) neg (sort neg #'term<))
        (let ((rebuilt (cond ((and (null pos) (null neg)) (const 0 :int))
                             ((null neg) (build-right-chain '+ pos))
                             ((null pos) (app '- (const 0 :int) (build-right-chain '+ neg)))
                             (t (app '- (build-right-chain '+ pos) (build-right-chain '+ neg))))))
          (if (<= (term-size rebuilt) (term-size tm)) rebuilt tm))))))

(defun simplify-functor-app (tm nm args)
  (let ((a (first args)) (b (second args)))
    (case nm
      (call (when (and (eq :lam (term-kind a)) (every #'total-term-p (rest args)))
              (substitute-free (term-body a) (mapcar #'cons (term-head a) (rest args)))))
      (length (when (prim-app-p a 'tabulate)
                (let ((ltm (first (term-args a))) (fn (second (term-args a))))
                  (when (and (eq :lam (term-kind fn))
                             (syntactically-true-guard-p (app '< (const -1 :int) ltm))
                             (in-bounds-tabulate-body-p (term-body fn) ltm (first (term-head fn))))
                    ltm))))
      (tabulate (when (eq :lam (term-kind b))
                  (let* ((ivar (first (term-head b))) (fbody (fuse-tabulate-reads (term-body b) a ivar)))
                    (unless (eq fbody (term-body b))
                      (app-op-retyped (term-head tm) (list a (lam (term-head b) fbody))))))))))

(defun simplify-mul-app (tm a b)
  (cond ((and (eq :const (term-kind a)) (eql 1 (term-head a))) b)
        ((and (eq :const (term-kind b)) (eql 1 (term-head b))) a)
        ((and (eq :const (term-kind a)) (eql 0 (term-head a)) (total-term-p b)) a)
        ((and (eq :const (term-kind b)) (eql 0 (term-head b)) (total-term-p a)) b)
        (t (build-right-chain '* (sort (flatten-ac-args '* tm) #'term<)))))

(defun simplify-mul-or-comm-app (tm nm a b)
  (case nm
    (* (simplify-mul-app tm a b))
    (= (if (and (eq a b) (total-term-p a)) (true) (if (term< b a) (app-op (term-head tm) (list b a)) tm)))
    ((both either) (if (and (eq a b) (total-term-p a)) a (if (term< b a) (app-op (term-head tm) (list b a)) tm)))))

(defun simplify-tuple-proj-app (nm a)
  (when (prim-app-p a 'tuple)
    (let ((l (first (term-args a))) (r (second (term-args a))))
      (if (eq nm 'left)
          (and (total-term-p r) l)
          (and (total-term-p l) r)))))

(defun simplify-logic-tuple-app (nm args)
  (let ((a (first args)) (b (second args)))
    (case nm
      (try (and (total-term-p a) a))
      (not_b (and (prim-app-p a 'not_b) (first (term-args a))))
      (< (and (eq a b) (total-term-p a) (false)))
      (if (cond ((and (eq :const (term-kind a)) (total-term-p b) (total-term-p (third args)))
                 (if (term-head a) b (third args)))
                ((and (eq b (third args)) (total-term-p a)) b)))
      ((left right) (simplify-tuple-proj-app nm a)))))

(defun simplify-core-total-app (tm nm args)
  (or (simplify-functor-app tm nm args)
      (simplify-mul-or-comm-app tm nm (first args) (second args))
      (simplify-logic-tuple-app nm args)))

(defun reflect-simp-step (tm)
  (let* ((sub (case (term-kind tm)
                (:lam (let ((nb (reflect-simp-step (term-body tm))))
                        (if (eq nb (term-body tm)) tm (lam (term-head tm) nb))))
                (:app (let ((nargs (mapcar #'reflect-simp-step (term-args tm))))
                        (if (every #'eq nargs (term-args tm)) tm (app-op-retyped (term-head tm) nargs))))
                (t tm)))
         (r1 (or (rewrite-at-root sub (kernel-simp-rules *kernel*))
                 (apply-reflect-table-at-root sub (kernel-reflect-rules *kernel*))
                 sub)))
    (if (not (prim-app-p r1))
        r1
        (let ((nm (op-name (term-head r1))))
          (cond ((and (eq :int (term-type r1)) (member nm '(+ -)))
                 (canon-signed-int-term r1))
                ((and (gf-type-p (term-type r1)) (eq nm '+))
                 (build-right-chain '+ (sort (flatten-ac-args '+ r1) #'term<)))
                (t (or (simplify-core-total-app r1 nm (term-args r1)) r1)))))))

(defun reflect-simp-normalize (term)
  "Canonicalize TERM offline before anti-unification using certified/tested laws, functor beta/tabulate
fusion, total identities, and AC / dyadic signed-sum normal forms (IRAE.md §11.2 #2, §12.4 #4)."
  (loop repeat 8
        for next = (reflect-simp-step term)
        until (eq next term)
        do (setf term next)
        finally (return term)))

(defun small-finite-equation-p (lhs rhs &optional faults)
  "True when LHS = RHS can be checked by exhaustion on at most 65,536 assignments."
  (and (equal (term-type lhs) (term-type rhs))
       (binder-free-p lhs) (binder-free-p rhs) (not (term-holes lhs)) (not (term-holes rhs))
       (loop with n = 1 for v in (union (term-variables lhs) (term-variables rhs))
             for k = (finite-domain-size (term-type v))
             always (and k (<= (setf n (* n (+ k (if faults 1 0)))) 65536)))))

(defun fuzz-defined (term environments &key (fuel 200000) ledger)
  "First environment of ENVIRONMENTS on which TERM faults or runs out of fuel via RUN-EXPERIMENT."
  (when environments
    (let ((vars (loop for (nm) in (first environments) collect (var nm :int))))
      (multiple-value-bind (sp leaves) (rows->experiment-space vars environments :defined-exp)
        (loop for env in environments for v across (run-experiment term sp leaves :fuel fuel :ledger ledger)
              when (status-p v) return (values env v))))))

;;; --- Unsupervised relational dataset conservation law discovery via :PROBLEMS & :INSTANCES ---
;;;     (docs/information_routing_and_experimentation.md §14.6-§14.7, Appendix A.2)
;;;
;;; Reading opaque (:ROW :DATASETS) coincidence groups directly from DERIVATION's :PROBLEMS space
;;; (or a list of tasks/roots), the kernel discovers BOTH:
;;;   1. Separated input-manifold conservation laws (:DATASET-LAWS in KERNEL-INSTANCES, keyed by
;;;      (DS-NAME . TYPE)), validated across 100% of observed input values (zero sample-cap blind
;;;      spot) and pruned against unconstrained DESIGN-EXPERIMENT-SPACE via REFUTE-MASK subsumption;
;;;   2. Cross-task paired (X0..XK, WANTED) & multi-input conservation laws (:DATASET-IO-LAWS in
;;;      KERNEL-INSTANCES, keyed by (DS-NAME . (:IO PTYPES RTYPE))), including conserved numeric
;;;      constants Q(X, Y) = c_0 spanning tasks in a dataset — attested via ATTEST (:TESTED).

(declaim (notinline record-p record-roots problem-p problem-dataset problem-leaves
                    problem-target problem-type problem-solution
                    task-p task-dataset task-params task-returns task-rows)
         (ftype function record-p derivation hole-fill-term record-roots problem-p problem-dataset
                problem-leaves problem-target problem-type problem-solution
                task-p task-dataset task-params task-returns task-rows))

(defun dataset-input-laws (ds-name tp)
  "Return the attested ((LEVEL . LAW) ...) list for (DS-NAME, TP) from KERNEL-INSTANCES, or NIL."
  (let ((row (and ds-name (lookup-instance :dataset-laws ds-name tp))))
    (and row (getf (instance-row-data row) :laws))))

(defun dataset-input-samples (ds-name tp)
  "Return the spread witness sample vector for (DS-NAME, TP) from KERNEL-INSTANCES, or NIL."
  (let ((row (and ds-name (lookup-instance :dataset-laws ds-name tp))))
    (and row (getf (instance-row-data row) :samples))))

(defun dataset-categorical-sort (ds-name tp)
  "Return the attested Erlangen S_{Sigma\\{0}}-categorical sort plist (:CATEGORICAL T :PALETTE
:CAT-COST :EQUIV-SHARE) for (DS-NAME, TP) from KERNEL-INSTANCES, or NIL (IRAE.md §14.7)."
  (let* ((row (and ds-name (lookup-instance :dataset-laws ds-name tp)))
         (data (and row (instance-row-data row))))
    (and (getf data :categorical) data)))

(defun dataset-io-laws (ds-name ptypes rtype)
  "Return the attested cross-task I/O & multi-input LAW list for (DS-NAME, PTYPES -> RTYPE)."
  (let ((row (and ds-name (lookup-instance :dataset-io-laws ds-name (list :io ptypes rtype)))))
    (and row (getf (instance-row-data row) :laws))))

(defun clear-dataset-instances (&optional (kernel *kernel*))
  "Remove :DATASET-LAWS and :DATASET-IO-LAWS rows from KERNEL-INSTANCES."
  (let ((dead '()))
    (maphash (lambda (k v)
               (declare (ignore v))
               (when (and (consp k) (member (first k) '(:dataset-laws :dataset-io-laws) :test #'eq))
                 (push k dead)))
             (kernel-instances kernel))
    (dolist (k dead) (remhash k (kernel-instances kernel)))))

(defun explode-seq-col (sp col)
  (multiple-value-bind (csp home idx) (explode sp (map 'simple-vector #'length col))
    (let ((re (reindex home col)))
      (values csp home idx re (element-column re idx)))))

(defun dataset-law-holds-on-space-p (law sp leaves)
  (let ((a (term-column (law-lhs law) sp leaves))
        (b (term-column (law-rhs law) sp leaves)))
    (dotimes (r (space-n sp) t)
      (when (or (status-p (svref a r)) (status-p (svref b r))
                (not (cell= (svref a r) (svref b r))))
        (return nil)))))

(defun dataset-law-refute-mask (law sp leaves)
  (let ((a (term-column (law-lhs law) sp leaves))
        (b (term-column (law-rhs law) sp leaves))
        (mask 0))
    (dotimes (r (space-n sp) mask)
      (when (or (status-p (svref a r)) (status-p (svref b r))
                (not (cell= (svref a r) (svref b r))))
        (setf mask (logior mask (ash 1 r)))))))

(defun laws-for-level (entries level)
  (loop for (lv . l) in entries when (eq lv level) collect l))

(defun dataset-laws-hold-on-level-p (entries level sp leaves)
  (every (lambda (l) (dataset-law-holds-on-space-p l sp leaves))
         (laws-for-level entries level)))

(defun dataset-exploded-laws-hold-p (entries tp sp0 col)
  (multiple-value-bind (csp1 h1 idx1 x1 el1) (explode-seq-col sp0 col)
    (declare (ignore h1))
    (when (zerop (space-n csp1)) (return-from dataset-exploded-laws-hold-p t))
    (and (dataset-laws-hold-on-level-p entries :l1x csp1 (list (cons 'x x1) (cons 'v0 idx1)))
         (dataset-laws-hold-on-level-p entries :l1e csp1 (list (cons 'e0 el1)))
         (or (not (and (seq-type-p (second tp)) (laws-for-level entries :l2e)))
             (multiple-value-bind (csp2 h2 i2 r2 el2) (explode-seq-col csp1 el1)
               (declare (ignore h2 i2 r2))
               (or (zerop (space-n csp2))
                   (dataset-laws-hold-on-level-p entries :l2e csp2 (list (cons 'e1 el2)))))))))

(defun dataset-laws-hold-on-col-p (entries tp col)
  "True when every kernel-synthesized conservation law in ENTRIES = ((LEVEL . LAW) ...) holds on COL."
  (when (or (null entries) (zerop (length col)))
    (return-from dataset-laws-hold-on-col-p t))
  (let ((sp0 (make-space (length col) :name :ds-chk)))
    (and (dataset-laws-hold-on-level-p entries :l0 sp0 (list (cons 'x col)))
         (or (not (and (seq-type-p tp) (some (lambda (p) (not (eq :l0 (car p)))) entries)))
             (dataset-exploded-laws-hold-p entries tp sp0 col)))))

(defun constant-scalar-class-law (cls)
  "If CLS is a non-ground scalar class taking one constant value V0 on every row, emit TM = V0."
  (let* ((tm (cls-term cls)) (ctp (cls-type cls)) (col (cls-col cls)))
    (when (and (term-variables tm) (> (length col) 1)
               (member (type-kind ctp) '(:int :bool :gf)))
      (let ((v0 (svref col 0)))
        (when (and (not (status-p v0))
                   (or (not (integerp v0)) (<= (abs v0) 10000))
                   (not (position v0 col :test-not #'cell=)))
          (make-law tm (const v0 ctp) :tested))))))

(defun collect-raw-space-laws (sp leaves max-size budget &optional ledger
                               (op-names '(length at < = + - mod)) detect-const-p)
  "Run a compact MAKE-BANK + RAW-ENUMERATE collision pass over SPACE/LEAVES using universal base
ops and constants (0 1 -1 NIL T), optionally emitting constant-column conservation laws Q = c_0,
charging LEDGER (IRAE.md §14.7)."
  (let* ((types (remove-duplicates
                 (append (mapcan (lambda (lf) (copy-list (collect-type-parts (term-type (car lf))))) leaves)
                         '(:int :bool))
                 :test #'equal))
         (ops (remove-if-not (lambda (nm) (gethash nm (kernel-opdefs *kernel*))) op-names))
         (bank (make-bank sp ops :types (remove-if #'fn-type-p types)))
         (laws '())
         (eff-ledger (or ledger (ledger-in-hand) (make-ledger))))
    (setf (bank-on-collision bank)
          (lambda (cls op args)
            (let ((tm (app-op op (mapcar #'cls-term args))) (rep (cls-term cls)))
              (when (and (or (term-variables tm) (term-variables rep)) (not (eq tm rep)))
                (push (make-law tm rep :tested) laws)))
            nil))
    (when detect-const-p
      (setf (bank-on-new bank)
            (lambda (cls)
              (let ((cl (constant-scalar-class-law cls))) (when cl (push cl laws)))
              nil)))
    (dolist (lf leaves) (add-leaf bank (car lf) (cdr lf)))
    (dolist (c '(0 1 -1)) (add-constant bank c :int))
    (add-constant bank nil :bool)
    (add-constant bank t :bool)
    (raw-enumerate bank max-size eff-ledger budget)
    (nreverse laws)))

(defun law-mentions-var-p (law vname)
  (or (null vname)
      (member vname (union (term-variables (law-lhs law)) (term-variables (law-rhs law)))
              :key #'term-head :test #'eq)))

(defun dataset-law-cand< (p1 p2)
  (let ((c1 (logcount (cdr p1))) (c2 (logcount (cdr p2)))
        (s1 (+ (term-size (law-lhs (car p1))) (term-size (law-rhs (car p1)))))
        (s2 (+ (term-size (law-lhs (car p2))) (term-size (law-rhs (car p2))))))
    (cond ((/= c1 c2) (> c1 c2))
          ((/= s1 s2) (< s1 s2))
          (t (term< (law-lhs (car p1)) (law-lhs (car p2)))))))

(defun orient-dataset-law (law)
  (let ((a (law-lhs law)) (b (law-rhs law)))
    (cond ((and (term-variables a) (null (term-variables b))) law)
          ((and (term-variables b) (null (term-variables a))) (make-law b a :tested))
          ((term< b a) law)
          (t (make-law b a :tested)))))

(defun attest-dataset-law (law)
  (setf (law-grade law) :tested
        (law-certificate law) (attest :tested :dataset-collision (law-lhs law) (law-rhs law)))
  law)

(defun prune-dataset-laws (raw val-sp val-leaves ref-sp ref-leaves &optional req-var)
  "Validate RAW collisions on 100% of VAL-SP, reject universal tautologies via unconstrained REF-SP,
keep maximal-strength minimal-AST non-subsumed equations via REFUTE-MASK subsumption, and attest."
  (let ((cands '()) (seen (make-hash-table :test 'equal)))
    (dolist (l raw)
      (let* ((nl (orient-dataset-law l))
             (key (list (term->sexp (law-lhs nl)) (term->sexp (law-rhs nl)))))
        (when (and (not (gethash key seen)) (setf (gethash key seen) t)
                   (term-variables (law-lhs nl)) (law-mentions-var-p nl req-var)
                   (dataset-law-holds-on-space-p nl val-sp val-leaves))
          (let ((rmask (dataset-law-refute-mask nl ref-sp ref-leaves)))
            (if (plusp rmask) (push (cons nl rmask) cands))))))
    (let ((kept '()) (covered 0))
      (dolist (p (sort cands #'dataset-law-cand<) (nreverse kept))
        (when (plusp (logandc2 (cdr p) covered))
          (push (attest-dataset-law (car p)) kept)
          (setf covered (logior covered (cdr p))))))))

(defun discover-level-laws (level sp leaves val-sp val-leaves ref-pair max-size budget &optional req-var ledger)
  (when (and ref-pair (plusp (space-n sp)) (plusp (space-n val-sp)))
    (mapcar (lambda (l) (cons level l))
            (prune-dataset-laws (collect-raw-space-laws sp leaves max-size budget ledger)
                                val-sp val-leaves (car ref-pair) (cdr ref-pair) req-var))))

(defun build-dataset-ref-spaces (tp &optional (n 40))
  (let ((xvar (var 'x tp)))
    (multiple-value-bind (sp0 l0) (design-experiment-space (list xvar) n :mode :domain :seed 20261221)
      (let ((col0 (cdar l0)) (res (list :l0 (cons sp0 l0))))
        (when (seq-type-p tp)
          (multiple-value-bind (csp1 h1 idx1 x1 el1) (explode-seq-col sp0 col0)
            (declare (ignore h1))
            (when (plusp (space-n csp1))
              (setf (getf res :l1x) (cons csp1 (list (cons 'x x1) (cons 'v0 idx1)))
                    (getf res :l1e) (cons csp1 (list (cons 'e0 el1))))
              (when (seq-type-p (second tp))
                (multiple-value-bind (csp2 h2 i2 r2 el2) (explode-seq-col csp1 el1)
                  (declare (ignore h2 i2 r2))
                  (when (plusp (space-n csp2))
                    (setf (getf res :l2e) (cons csp2 (list (cons 'e1 el2))))))))))
        res))))

(defun pick-spread-vec (vals cap)
  (let ((n (length vals)))
    (if (<= n cap)
        (coerce vals 'simple-vector)
        (coerce (loop for i below cap collect (nth (floor (* i n) cap) vals)) 'simple-vector))))

(defun discover-exploded-type-laws (tp sp0 vt sp0v vv refs &optional ledger)
  (let ((etp (second tp)))
    (multiple-value-bind (csp1 h1 idx1 x1 el1) (explode-seq-col sp0 vt)
      (declare (ignore h1))
      (multiple-value-bind (csp1v h1v idx1v x1v el1v) (explode-seq-col sp0v vv)
        (declare (ignore h1v))
        (when (and (plusp (space-n csp1)) (plusp (space-n csp1v)))
          (append
           (discover-level-laws :l1x csp1 (list (cons (var 'x tp) x1) (cons (var 'v0 :int) idx1))
                                csp1v (list (cons 'x x1v) (cons 'v0 idx1v)) (getf refs :l1x) 4.5d0 40000 'v0 ledger)
           (discover-level-laws :l1e csp1 (list (cons (var 'e0 etp) el1))
                                csp1v (list (cons 'e0 el1v)) (getf refs :l1e) 4.0d0 25000 nil ledger)
           (when (seq-type-p etp)
             (multiple-value-bind (csp2 h2 i2 r2 el2) (explode-seq-col csp1 el1)
               (declare (ignore h2 i2 r2))
               (multiple-value-bind (csp2v h2v i2v r2v el2v) (explode-seq-col csp1v el1v)
                 (declare (ignore h2v i2v r2v))
                 (discover-level-laws :l2e csp2 (list (cons (var 'e1 (second etp)) el2))
                                      csp2v (list (cons 'e1 el2v)) (getf refs :l2e) 4.0d0 25000 nil ledger))))))))))

(defun discover-type-conservation-laws (tp vals &optional ledger)
  "Synthesize minimal independent input conservation laws for type TP validated across ALL VALS."
  (when (and (>= (length vals) 6) (not (fn-type-p tp)))
    (let* ((vt (pick-spread-vec vals 16))
           (vv (coerce vals 'simple-vector))
           (sp0 (make-space (length vt) :name :ds-tr))
           (sp0v (make-space (length vv) :name :ds-val))
           (refs (build-dataset-ref-spaces tp 40)))
      (append
       (discover-level-laws :l0 sp0 (list (cons (var 'x tp) vt))
                            sp0v (list (cons 'x vv)) (getf refs :l0) 4.0d0 12000 nil ledger)
       (when (seq-type-p tp)
         (discover-exploded-type-laws tp sp0 vt sp0v vv refs ledger))))))

(defun dedup-cell-list (vals)
  "O(N) order-preserving deduplication of store cells by CELL-HASH / CELL=."
  (let ((ht (make-hash-table :test 'eql)) (out '()))
    (dolist (v vals (nreverse out))
      (unless (status-p v)
        (let* ((h (cell-hash v)) (b (gethash h ht)))
          (unless (find v b :test #'cell=)
            (setf (gethash h ht) (cons v b))
            (push v out)))))))

(defun dataset-law-terms (laws)
  (loop for l in laws collect (law-lhs l) collect (law-rhs l)))

(defun dataset-io-var (k tp)
  (var (intern (format nil "X~d" k) '#:lisploop2) tp))

(defun dataset-io-law-input-only-p (law)
  (not (law-mentions-var-p law 'wanted)))

(defun negated-eq-law-p (law)
  (let ((a (law-lhs law)) (b (law-rhs law)))
    (and (eq :app (term-kind a)) (eq '= (op-name (term-head a)))
         (eq :const (term-kind b)) (null (term-head b)))))

(defun dataset-io-coupled-p (law)
  "Keep cross-task I/O laws that either constrain WANTED or relate >= 2 distinct input parameters,
excluding coincidental negated equalities (= A B) = FALSE."
  (and (not (negated-eq-law-p law))
       (or (law-mentions-var-p law 'wanted)
           (>= (length (remove-duplicates (mapcar #'term-head (equation-variables (law-lhs law) (law-rhs law)))
                                          :test #'eq))
               2))))

(defun dataset-io-laws-hold-on-leaves-p (laws pvars leaves &optional target)
  "Evaluate canonical X0..XK / WANTED dataset I/O laws against PVARS' columns (and optional TARGET)."
  (when (null laws) (return-from dataset-io-laws-hold-on-leaves-p t))
  (let* ((env (loop for v in pvars for k from 0
                    for col = (cdr (assoc v leaves :test #'eq))
                    when col collect (cons (term-head (dataset-io-var k (term-type v))) col)))
         (n (and env (length (cdar env)))))
    (when (or (null n) (zerop n)) (return-from dataset-io-laws-hold-on-leaves-p t))
    (when target (push (cons 'wanted target) env))
    (let ((sp (make-space n :name :ds-io-chk)))
      (every (lambda (l)
               (or (and (null target) (not (dataset-io-law-input-only-p l)))
                   (dataset-law-holds-on-space-p l sp env)))
             laws))))

(defun item->dataset-root-spec (item)
  (cond ((and (problem-p item) (symbolp (problem-dataset item)) (problem-dataset item))
         (list (problem-dataset item) (problem-leaves item) (problem-target item)
               (problem-type item) (problem-solution item)))
        ((and (task-p item) (symbolp (task-dataset item)) (task-dataset item))
         (let ((rws (task-rows item)))
           (list (task-dataset item)
                 (loop for v in (task-params item) for k from 0
                       collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rws)))
                 (map 'simple-vector #'cdr rws)
                 (task-returns item)
                 nil)))))

(defun record->dataset-root-specs (rec)
  (multiple-value-bind (problems pcols steps scols datasets ds-names) (derivation rec)
    (declare (ignore steps scols datasets))
    (let ((parent (column-named 'parent pcols)) (dcol (column-named 'dataset pcols))
          (outcome (column-named 'outcome pcols)) (req (column-named 'requirement pcols))
          (ans (column-named 'answer pcols)) (roots (record-roots rec)))
      (loop for r below (space-n problems)
            for ds-id = (svref dcol r)
            for rp = (and (none-p (svref parent r)) (not (none-p ds-id)) (gethash r roots))
            when rp
              collect (list (nth ds-id ds-names)
                            (problem-leaves rp) (problem-target rp) (problem-type rp)
                            (or (problem-solution rp)
                                (and (= 1 (svref outcome r)) (not (none-p (svref ans r)))
                                     (hole-fill-term (svref req r) (svref ans r)))))))))

(defun extract-dataset-root-specs (source)
  "Extract ((DS-NAME LEAVES TARGET RTYPE PROG) ...) from DERIVATION's :PROBLEMS space (when SOURCE
is a RECORD) or directly from a list of PROBLEM / TASK structs (IRAE.md §14.7)."
  (cond ((record-p source) (record->dataset-root-specs source))
        ((listp source) (remove nil (mapcar #'item->dataset-root-spec source)))))

(defun seq-int-carrier-p (tp)
  "True when TP is a non-empty (:SEQ ...) tower whose innermost element type is :INT."
  (and (seq-type-p tp)
       (loop for cur = (second tp) then (second cur)
             while (seq-type-p cur)
             finally (return (eq cur :int)))))

(defun collect-seq-int-atoms (val tp ht)
  "Record distinct :INT atoms inside container VAL of type TP into HT, returning cells scanned."
  (let ((scanned 0))
    (labels ((rec (v tsub)
               (cond ((status-p v) nil)
                     ((and (seq-type-p tsub) (simple-vector-p v))
                      (loop for e across v do (rec e (second tsub))))
                     ((and (eq :int tsub) (integerp v))
                      (setf (gethash v ht) t)
                      (incf scanned)))))
      (rec val tp)
      scanned)))

(defun apply-seq-int-perm (val tp perm)
  (cond ((status-p val) val)
        ((and (seq-type-p tp) (simple-vector-p val))
         (map 'simple-vector (lambda (e) (apply-seq-int-perm e (second tp) perm)) val))
        ((and (eq :int tp) (integerp val))
         (or (gethash val perm) val))
        (t val)))

(defun make-nz-derangement (nz-vec shift)
  (let ((k (length nz-vec)) (ht (make-hash-table :test 'eql)))
    (dotimes (i k ht)
      (setf (gethash (svref nz-vec i) ht) (svref nz-vec (mod (+ i shift) k))))))

(defun spec-equivariant-under-perm-p (sp perm ledger)
  "Test whether solved root SP = (DS LEAVES TARGET RTYPE PROG) commutes with or is invariant under
nonzero payload permutation PERM: F(pi . X) = pi . Y or F(pi . X) = Y across all training rows."
  (let* ((leaves (second sp)) (target (third sp)) (rtype (fourth sp)) (prog (fifth sp))
         (n (and target (length target))))
    (when (and n (plusp n) (values-only-p target))
      (let* ((pleaves (loop for (v . col) in leaves
                            collect (cons (term-head v)
                                          (if (seq-int-carrier-p (term-type v))
                                              (map 'simple-vector
                                                   (lambda (x) (apply-seq-int-perm x (term-type v) perm))
                                                   col)
                                              col))))
             (pout (run-experiment prog (make-space n :name :erlangen-exp) pleaves
                                   :fuel 20000 :ledger ledger :persist nil)))
        (and (values-only-p pout)
             (or (col= pout target)
                 (and (or (seq-int-carrier-p rtype) (eq :int rtype))
                      (col= pout (map 'simple-vector
                                      (lambda (y) (apply-seq-int-perm y rtype perm))
                                      target)))))))))

(defun count-seq-int-atoms (val tp counts)
  "Accumulate occurrence counts of all :INT atoms inside container VAL of type TP."
  (let ((total 0))
    (labels ((rec (v tsub)
               (cond ((status-p v) nil)
                     ((and (seq-type-p tsub) (simple-vector-p v))
                      (loop for e across v do (rec e (second tsub))))
                     ((and (eq :int tsub) (integerp v))
                      (incf (gethash v counts 0))
                      (incf total)))))
      (rec val tp)
      total)))

(defun modal-atom-from-counts (counts)
  "Return (VALUES MODAL-BG MODAL-COUNT TOTAL-COUNT) from atom frequency table COUNTS,
preferring 0 on exact ties."
  (let ((best 0) (bc -1) (tot 0))
    (maphash (lambda (k cnt)
               (incf tot cnt)
               (when (or (> cnt bc) (and (= cnt bc) (zerop k)))
                 (setf bc cnt best k)))
             counts)
    (values best (max 0 bc) tot)))

(defun infer-cold-task-erlangen-sort (ptypes rtype rows &optional ledger)
  "Cold Pass-0 Klein Erlangen discrete-alphabet sort inference (docs/v2_kernel_assessment_and_experiments.md
§2.1, §6.1, §7.3): detect strictly from a single task's given ROWS whether (:SEQ ... :INT) carries a
discrete categorical symbol alphabet S_{Sigma\\{b_0}} (with inferred modal background b_0, never
hardcoding 0) rather than a metric/ring integer domain, billing scanned cells to LEDGER."
  (when (and (>= (length rows) 2)
             (or (seq-int-carrier-p rtype) (some #'seq-int-carrier-p ptypes)))
    (let ((all-cnt (make-hash-table :test 'eql))
          (out-row-cnt (make-hash-table :test 'eql))
          (fresh-out-rows (make-hash-table :test 'eql))
          (total-in-cells 0)
          (total-scanned 0)
          (eff-ledger (or ledger (and (fboundp 'ledger-in-hand) (funcall 'ledger-in-hand))))
          (has-2d-p (or (and (seq-type-p rtype) (seq-type-p (second rtype)))
                        (some (lambda (tp) (and (seq-type-p tp) (seq-type-p (second tp)))) ptypes))))
      (let ((scan-rows (if (> (length rows) 32)
                           (loop with step = (max 1 (floor (length rows) 32))
                                 for tail on rows by (lambda (l) (nthcdr step l))
                                 repeat 32 collect (car tail))
                           rows)))
        (dolist (row scan-rows)
          (let ((ri (make-hash-table :test 'eql))
                (ro (make-hash-table :test 'eql)))
            (loop for x in (car row) for tp in ptypes
                  when (seq-int-carrier-p tp) do
                    (let ((c (count-seq-int-atoms x tp ri)))
                      (incf total-in-cells c)
                      (incf total-scanned c)))
            (maphash (lambda (k cnt) (incf (gethash k all-cnt 0) cnt)) ri)
            (when (or (seq-int-carrier-p rtype) (eq :int rtype))
              (incf total-scanned (count-seq-int-atoms (cdr row) rtype ro))
              (maphash (lambda (k cnt) (incf (gethash k all-cnt 0) cnt)) ro))
            (maphash (lambda (c present)
                       (declare (ignore present))
                       (incf (gethash c out-row-cnt 0))
                       (unless (gethash c ri)
                         (incf (gethash c fresh-out-rows 0))))
                     ro))))
      (when (and eff-ledger (plusp total-scanned))
        (charge eff-ledger :erlangen total-scanned))
      (let* ((sigma (sort (loop for k being the hash-keys of all-cnt collect k) #'<))
             (nsig (length sigma))
             (nscan (min 32 (length rows))))
        (multiple-value-bind (modal-bg modal-cnt total-all) (modal-atom-from-counts all-cnt)
          (when (and (>= total-in-cells 24)
                     (or has-2d-p (>= (/ total-in-cells (max 1 nscan)) 10))
                     (<= 3 nsig 20)
                     (not (minusp (first sigma)))
                     (or (and (<= nsig 14)
                              (<= (car (last sigma)) 15)
                              (>= (* 4 modal-cnt) total-all))
                         (and (>= total-in-cells (* 4 nsig))
                              (>= (* 3 modal-cnt) total-all)))
                     (loop for c being the hash-keys of fresh-out-rows
                           always (>= (gethash c out-row-cnt 0) 2)))
            (let ((cost (as-cost (max 1.25d0 (/ (+ 2 (index-width nsig)) 4d0)))))
              (list :categorical t
                    :palette (coerce sigma 'simple-vector)
                    :bg modal-bg
                    :cat-cost cost))))))))

(defun discover-type-categorical-sort (tp all-vals specs prior-cat ledger)
  "Klein's Erlangen Program sort discovery (IRAE.md §14.7; docs/v2_kernel_assessment_and_experiments.md §7.3):
test whether solved morphisms touching container type TP commute with non-background payload
permutations S_{Sigma\\{b_0}} (inferring modal vacuum symbol b_0 rather than hardcoding 0) via
metered RUN-EXPERIMENT."
  (when (seq-int-carrier-p tp)
    (let ((atom-counts (make-hash-table :test 'eql)))
      (dolist (v all-vals) (count-seq-int-atoms v tp atom-counts))
      (dolist (sp specs)
        (when (and (third sp) (seq-int-carrier-p (fourth sp)))
          (loop for y across (third sp) do (count-seq-int-atoms y (fourth sp) atom-counts))))
      (let* ((sigma (sort (loop for k being the hash-keys of atom-counts collect k) #'<))
             (modal-bg (modal-atom-from-counts atom-counts))
             (non-bg (coerce (remove modal-bg sigma :test #'=) 'simple-vector))
             (solved (loop for sp in specs
                           when (and (fifth sp) (null (term-holes (fifth sp)))
                                     (some (lambda (lf) (equal tp (term-type (car lf)))) (second sp)))
                             collect sp)))
        (when (and (<= 3 (length sigma) 32) (>= (length non-bg) 2))
          (let ((cost (as-cost (max 1.25d0 (/ (+ 2 (index-width (length sigma))) 4d0))))
                (pvec (coerce sigma 'simple-vector)))
            (cond ((< (length solved) 3)
                   (when prior-cat
                     (list :categorical t :palette pvec :bg modal-bg :cat-cost cost
                           :equiv-share (getf prior-cat :equiv-share))))
                  (t (let ((trials 0) (equiv 0)
                           (eff-l (or ledger (ledger-in-hand) (make-ledger))))
                       (dolist (sp (subseq solved 0 (min 20 (length solved))))
                         (dolist (shift '(1 2 3))
                           (when (< shift (length non-bg))
                             (incf trials)
                             (when (spec-equivariant-under-perm-p sp (make-nz-derangement non-bg shift) eff-l)
                               (incf equiv)))))
                       (when (and (>= trials 6) (>= (* 4 equiv) (* 3 trials)))
                         (list :categorical t :palette pvec :bg modal-bg :cat-cost cost
                               :equiv-share (/ equiv trials))))))))))))

(defun discover-dataset-input-laws (ds-name specs ledger)
  "Discover separated input-manifold conservation laws and Erlangen S_{Sigma\\{0}}-categorical sorts
across ALL roots in coincidence group DS-NAME, merging prior witness samples."
  (let ((by-tp (make-hash-table :test 'equal)) (n-tasks (length specs)))
    (dolist (sp specs)
      (dolist (lf (second sp))
        (let ((tp (term-type (car lf))))
          (unless (fn-type-p tp)
            (loop for v across (cdr lf) unless (status-p v) do (push v (gethash tp by-tp)))))))
    (maphash (lambda (tp raw-vals)
               (let* ((prior (dataset-input-samples ds-name tp))
                      (prior-cat (dataset-categorical-sort ds-name tp))
                      (all-vals (dedup-cell-list (append (if prior (coerce prior 'list) '()) (nreverse raw-vals))))
                      (entries (discover-type-conservation-laws tp all-vals ledger))
                      (cat-plist (discover-type-categorical-sort tp all-vals specs prior-cat ledger))
                      (cat-tested-p (or (not (null prior-cat))
                                        (>= (count-if (lambda (sp)
                                                        (and (fifth sp)
                                                             (null (term-holes (fifth sp)))
                                                             (some (lambda (lf) (equal tp (term-type (car lf))))
                                                                   (second sp))))
                                                      specs)
                                            3)))
                      (terms (dataset-law-terms (mapcar #'cdr entries))))
                 (record-instance :dataset-laws ds-name tp
                                  (append (list :tasks n-tasks :laws entries
                                                :cat-tested cat-tested-p
                                                :samples (and (or entries cat-plist)
                                                              (pick-spread-vec all-vals 32)))
                                          cat-plist)
                                  :terms terms :grade :tested)))
             by-tp)))

(defun build-io-concat-spaces (sig-specs ptypes rtype)
  (let* ((k (length ptypes)) (rows '()))
    (dolist (sp sig-specs)
      (let* ((lvs (second sp)) (tgt (third sp)) (n (and tgt (length tgt))))
        (when (and n (plusp n) (= k (length lvs)) (values-only-p tgt)
                   (every (lambda (lf) (values-only-p (cdr lf))) lvs))
          (dotimes (r n)
            (push (append (mapcar (lambda (lf) (svref (cdr lf) r)) lvs) (list (svref tgt r))) rows)))))
    (setf rows (nreverse rows))
    (when (>= (length rows) 6)
      (let* ((vars (append (loop for tp in ptypes for i from 0 collect (dataset-io-var i tp))
                           (list (var 'wanted rtype))))
             (vcols (loop for i below (1+ k)
                          collect (map 'simple-vector (lambda (row) (nth i row)) rows)))
             (tidxs (pick-spread-vec (loop for i below (length rows) collect i) 20))
             (tcols (mapcar (lambda (c) (reindex tidxs c)) vcols)))
        (values vars
                (make-space (length tidxs) :name :ds-io-tr) (mapcar #'cons vars tcols)
                (make-space (length rows) :name :ds-io-val)
                (mapcar (lambda (v c) (cons (term-head v) c)) vars vcols))))))

(defun discover-one-io-sig-laws (ds-name sig grp ledger)
  (multiple-value-bind (vars tr-sp tr-lvs val-sp val-lvs)
      (build-io-concat-spaces grp (car sig) (cdr sig))
    (when vars
      (multiple-value-bind (ref-sp ref-lvs)
          (design-experiment-space vars 40 :mode :domain :seed 20261223)
        (let* ((raw (collect-raw-space-laws tr-sp tr-lvs 4.0d0 25000 ledger
                                            '(length at < = + - * mod) t))
               (prior (dataset-io-laws ds-name (car sig) (cdr sig)))
               (kept (remove-if-not #'dataset-io-coupled-p
                                    (prune-dataset-laws (append prior raw) val-sp val-lvs
                                                        ref-sp ref-lvs))))
          (record-instance :dataset-io-laws ds-name (list :io (car sig) (cdr sig))
                           (list :tasks (length grp) :laws kept)
                           :terms (dataset-law-terms kept) :grade :tested))))))

(defun discover-dataset-io-laws (ds-name specs ledger)
  "Discover cross-task paired (X0..XK, WANTED) & multi-input conservation laws per signature in
DS-NAME (reusing CODED + MAKE-BANK + RAW-ENUMERATE + REFUTE-MASK subsumption; IRAE.md §14.7)."
  (let ((eligible (loop for sp in specs
                        for ptypes = (mapcar (lambda (lf) (term-type (car lf))) (second sp))
                        for rtype = (fourth sp)
                        when (and (<= 1 (length ptypes) 3) (third sp)
                                  (not (fn-type-p rtype)) (notany #'fn-type-p ptypes))
                          collect (cons (cons ptypes rtype) sp))))
    (when (>= (length eligible) 2)
      (multiple-value-bind (scol snames) (coded (mapcar #'car eligible))
        (dotimes (g (length snames))
          (let ((grp (loop for it in eligible for i from 0 when (= g (svref scol i)) collect (cdr it))))
            (when (>= (length grp) 2)
              (discover-one-io-sig-laws ds-name (nth g snames) grp ledger))))))))

(defun discover-dataset-laws (source &optional ledger)
  "Partition SOURCE (a settled RECORD via DERIVATION's opaque DATASET column, or a list of
PROBLEM/TASK structs) by opaque coincidence key via CODED and record attested :DATASET-LAWS &
:DATASET-IO-LAWS rows in KERNEL-INSTANCES (IRAE.md §14.7)."
  (let ((specs (extract-dataset-root-specs source)))
    (when (>= (length specs) 2)
      (multiple-value-bind (dcol dnames) (coded (mapcar #'first specs))
        (dotimes (g (length dnames) t)
          (let ((grp (loop for sp in specs for i from 0 when (= g (svref dcol i)) collect sp)))
            (when (>= (length grp) 2)
              (let ((ds-name (nth g dnames)))
                (discover-dataset-input-laws ds-name grp ledger)
                (discover-dataset-io-laws ds-name grp ledger)))))))))

;;; --- Structural Induction & Equational Theorem Prover over :INT, :SEQ, and :FN ---
;;;
;;; Certifies universally quantified equations over infinite domains without adding any object-DSL
;;; constructors: sequence snoc(s, e) is represented as the exact total object-language term
;;; (TABULATE (+ (LENGTH s) 1) (LAMBDA (k) (IF (< k (LENGTH s)) (AT s k) e))), Peano induction
;;; runs over guarded non-negative :INT variables (0 and n + 1), auxiliary free variables are
;;; universally generalized in the induction hypothesis, and exact integer polynomial ring
;;; canonicalization discharges arithmetic step identities (e.g. Gauss sum, functor/fold fusion).

(defparameter *ind-poly-max-terms* 48
  "Term cap for multivariate Z-polynomial expansion inside structural induction.")

(defstruct ind-ctx
  (nonneg-vars '())
  (bound-vars '())
  (total-fns '())
  (unfold-depth 4)
  (steps-box (list 0))
  (max-steps 500))

(defun ind-extend-ctx (ctx &key add-nonneg add-bound unfold-depth)
  (make-ind-ctx :nonneg-vars (if add-nonneg (cons add-nonneg (ind-ctx-nonneg-vars ctx))
                                 (ind-ctx-nonneg-vars ctx))
                :bound-vars (if add-bound (cons add-bound (ind-ctx-bound-vars ctx))
                                (ind-ctx-bound-vars ctx))
                :total-fns (ind-ctx-total-fns ctx)
                :unfold-depth (or unfold-depth (ind-ctx-unfold-depth ctx))
                :steps-box (ind-ctx-steps-box ctx)
                :max-steps (ind-ctx-max-steps ctx)))

(defun ind-tick (ctx)
  (let ((n (incf (car (ind-ctx-steps-box ctx)))))
    (<= n (ind-ctx-max-steps ctx))))

(defun ind-fresh-var (prefix type avoid)
  (let ((used (mapcar #'term-head avoid)))
    (loop for i from 0
          for sym = (intern (format nil "~a~d" prefix i) '#:lisploop2)
          unless (member sym used :test #'eq)
            return (var sym type))))

(defun ind-term-all-var-names (tm &optional acc)
  "All variable names (both free and bound) occurring anywhere in TM."
  (case (term-kind tm)
    (:var (adjoin (term-head tm) acc :test #'eq))
    (:lam (ind-term-all-var-names (term-body tm)
                                  (union (mapcar #'term-head (term-head tm)) acc :test #'eq)))
    (:app (dolist (a (term-args tm) acc) (setf acc (ind-term-all-var-names a acc))))
    (t acc)))

(defun ind-rename-free (tm pairs)
  "Capture-free variable renaming when replacement names are guaranteed absent from TM."
  (case (term-kind tm)
    (:var (or (cdr (assoc tm pairs :test #'eq)) tm))
    (:lam (let ((rem (remove-if (lambda (kv) (member (car kv) (term-head tm) :test #'eq)) pairs)))
            (if (null rem)
                tm
                (let ((nb (ind-rename-free (term-body tm) rem)))
                  (if (eq nb (term-body tm)) tm (lam (term-head tm) nb))))))
    (:app (let ((nas (mapcar (lambda (a) (ind-rename-free a pairs)) (term-args tm))))
            (if (every #'eq nas (term-args tm)) tm (app-op-retyped (term-head tm) nas))))
    (t tm)))

(defun ind-alpha-canon (tm)
  "Bottom-up canonical binder naming (%B0, %B1, ...): each lambda picks the lowest %Bk not occurring
anywhere inside its canonicalized body, so identical sub-lambdas are EQ at every nesting depth and
inner binders are never alpha-renamed."
  (case (term-kind tm)
    (:lam (let* ((old (term-head tm))
                 (body (ind-alpha-canon (term-body tm)))
                 (used (set-difference (ind-term-all-var-names body) (mapcar #'term-head old) :test #'eq))
                 (fresh (let ((res '()))
                          (dolist (v old (nreverse res))
                            (let ((nv (loop for k from 0
                                            for sym = (intern (format nil "%B~d" k) '#:lisploop2)
                                            unless (member sym used :test #'eq)
                                              do (push sym used) (return (var sym (term-type v))))))
                              (push nv res))))))
            (if (every #'eq old fresh)
                (lam old body)
                (lam fresh (ind-rename-free body (mapcar #'cons old fresh))))))
    (:app (let ((nargs (mapcar #'ind-alpha-canon (term-args tm))))
            (if (every #'eq nargs (term-args tm))
                tm
                (app-op-retyped (term-head tm) nargs))))
    (t tm)))

;;; --- Exact multivariate Z-polynomial arithmetic over total opaque :INT atoms ---

(defun ind-monomial< (m1 m2)
  (cond ((/= (length m1) (length m2)) (< (length m1) (length m2)))
        (t (loop for a in m1 for b in m2 unless (eq a b) return (term< a b)))))

(defun ind-monomial-mul (m1 m2)
  (merge 'list (copy-list m1) (copy-list m2) #'term<))

(defun ind-poly-add (p1 p2)
  (cond ((null p1) p2)
        ((null p2) p1)
        ((equal (caar p1) (caar p2))
         (let ((c (+ (cdar p1) (cdar p2)))
               (rest (ind-poly-add (cdr p1) (cdr p2))))
           (if (zerop c) rest (acons (caar p1) c rest))))
        ((ind-monomial< (caar p1) (caar p2))
         (cons (car p1) (ind-poly-add (cdr p1) p2)))
        (t (cons (car p2) (ind-poly-add p1 (cdr p2))))))

(defun ind-poly-neg (p)
  (mapcar (lambda (kv) (cons (car kv) (- (cdr kv)))) p))

(defun ind-poly-mul (p1 p2)
  (let ((acc '()))
    (dolist (t1 p1 acc)
      (dolist (t2 p2)
        (setf acc (ind-poly-add acc (list (cons (ind-monomial-mul (car t1) (car t2))
                                                (* (cdr t1) (cdr t2))))))
        (when (> (length acc) *ind-poly-max-terms*)
          (return-from ind-poly-mul :overflow))))))

(declaim (ftype function ind-total-p ind-nonneg-p ind-in-bounds-len-p ind-simplify))

(defun ind-poly-from-term (tm ctx)
  "Parse total :INT term TM into canonical sparse Z-polynomial, or :FAIL if non-total/overflow."
  (when (eq :int (term-type tm))
    (cond
      ((and (eq :const (term-kind tm)) (integerp (term-head tm)))
       (if (zerop (term-head tm)) nil (list (cons nil (term-head tm)))))
      ((or (prim-app-p tm '+) (prim-app-p tm '-) (prim-app-p tm '*))
       (let* ((a (first (term-args tm))) (b (second (term-args tm)))
              (pa (ind-poly-from-term a ctx))
              (pb (and (not (eq pa :fail)) (ind-poly-from-term b ctx))))
         (if (or (eq pa :fail) (eq pb :fail))
             :fail
             (let ((res (case (op-name (term-head tm))
                          (+ (ind-poly-add pa pb))
                          (- (ind-poly-add pa (ind-poly-neg pb)))
                          (* (ind-poly-mul pa pb)))))
               (if (eq res :overflow) :fail res)))))
      ((or (null ctx) (ind-total-p tm ctx))
       (list (cons (list tm) 1)))
      (t :fail))))

(defun ind-poly-mon-term (mon abs-c)
  (cond ((null mon) (const abs-c :int))
        ((= abs-c 1) (build-right-chain '* mon))
        (t (build-right-chain '* (cons (const abs-c :int) mon)))))

(defun ind-poly->term (poly)
  (let ((pos '()) (neg '()))
    (dolist (kv poly)
      (if (plusp (cdr kv))
          (push (ind-poly-mon-term (car kv) (cdr kv)) pos)
          (push (ind-poly-mon-term (car kv) (- (cdr kv))) neg)))
    (setf pos (sort pos #'term<) neg (sort neg #'term<))
    (cond ((and (null pos) (null neg)) (const 0 :int))
          ((null neg) (build-right-chain '+ pos))
          ((null pos) (app '- (const 0 :int) (build-right-chain '+ neg)))
          (t (app '- (build-right-chain '+ pos) (build-right-chain '+ neg))))))

(defun ind-poly-eq-p (a b ctx)
  (or (eq a b)
      (and (eq :int (term-type a)) (eq :int (term-type b))
           (let ((pa (ind-poly-from-term a ctx))
                 (pb (ind-poly-from-term b ctx)))
             (and (not (eq pa :fail)) (not (eq pb :fail)) (equal pa pb))))))

(defun ind-poly-diff-nonneg-p (a b ctx)
  "True when A - B is a provably non-negative :INT polynomial under CTX."
  (when (and (eq :int (term-type a)) (eq :int (term-type b)))
    (let ((pa (ind-poly-from-term a ctx))
          (pb (ind-poly-from-term b ctx)))
      (when (and (not (eq pa :fail)) (not (eq pb :fail)))
        (ind-nonneg-p (ind-poly->term (ind-poly-add pa (ind-poly-neg pb))) ctx)))))

(defun ind-poly-extract-plus1 (tm ctx)
  "When TM equals (+ M 1) for a provably non-negative M (avoiding large constant unrolling), return M."
  (unless (and (eq :const (term-kind tm)) (or (<= (term-head tm) 0) (> (term-head tm) 4)))
    (let ((p (ind-poly-from-term tm ctx)))
      (unless (eq p :fail)
        (let ((c (or (cdr (assoc nil p :test #'eq)) 0)))
          (when (plusp c)
            (let ((m (ind-poly->term (ind-poly-add p '((nil . -1))))))
              (when (ind-nonneg-p m ctx) m))))))))

;;; --- Snoc representation as exact total object-language TABULATE ---

(defun make-snoc-term (s e)
  (let* ((len (app 'length s))
         (used (union (ind-term-all-var-names s) (ind-term-all-var-names e) :test #'eq))
         (k (loop for i from 0
                  for sym = (intern (format nil "%IK~d" i) '#:lisploop2)
                  unless (member sym used :test #'eq) return (var sym :int))))
    (app 'tabulate (app '+ len (const 1 :int))
         (lam (list k) (app 'if (app '< k len) (app 'at s k) e)))))

(defun snoc-parts (tm)
  "Recognize (TABULATE (+ (LENGTH S) 1) (LAMBDA (K) (IF (< K (LENGTH S)) (AT S K) E))) -> (VALUES S E)."
  (when (prim-app-p tm 'tabulate)
    (let ((n (first (term-args tm))) (fn (second (term-args tm))))
      (when (and (eq :lam (term-kind fn)) (= 1 (length (term-head fn))))
        (let ((k (first (term-head fn))) (body (term-body fn)))
          (when (prim-app-p body 'if)
            (destructuring-bind (cond-tm then-tm else-tm) (term-args body)
              (when (and (prim-app-p cond-tm '<) (eq k (first (term-args cond-tm)))
                         (prim-app-p then-tm 'at) (eq k (second (term-args then-tm))))
                (let ((len (second (term-args cond-tm))) (s (first (term-args then-tm))))
                  (when (and (prim-app-p len 'length) (eq s (first (term-args len)))
                             (not (member k (term-variables s) :test #'eq))
                             (not (member k (term-variables else-tm) :test #'eq))
                             (ind-poly-eq-p n (app '+ len (const 1 :int)) nil))
                    (values s else-tm)))))))))))

;;; --- Compiled operator unfolding & totality / bounds tracking ---

(defun defined-op-app-p (tm)
  "True when TM applies a compiled operator with an unfoldable canonical OPDEF-BODY."
  (and (eq :app (term-kind tm))
       (let ((b (opdef-body (op-def (term-head tm)))))
         (and b (not (eq b :primitive))
              (not (and (consp b) (eq :opaque (car b))))))))

(defun unfold-defined-op (op args)
  "Unfold a current compiled non-primitive operator OP applied to ARGS via OPDEF-BODY."
  (let* ((def (op-def op)) (cbody (opdef-body def)))
    (when (and cbody (not (eq cbody :primitive))
               (not (and (consp cbody) (eq :opaque (car cbody))))
               (every #'current-definition-p (cons def (opdef-requires def))))
      (let* ((d-args (opdef-args def))
             (pvars (loop for tp in d-args for k from 0
                          collect (var (intern (format nil "%D~d" k) '#:lisploop2) tp)))
             (tb (match-type d-args (op-args op) nil))
             (env (mapcar (lambda (v) (cons (term-head v) (term-type v))) pvars))
             (*rigid-type-vars* (union *rigid-type-vars* (type-variables (cons (opdef-res def) d-args))))
             (parsed (ignore-errors (parse-term cbody env (opdef-res def)))))
        (when (and parsed (not (eq tb :fail)))
          (let* ((inst (if tb (instantiate-term-types parsed tb) parsed))
                 (subst (loop for v in pvars for a in args
                              collect (cons (if tb (instantiate-term-types v tb) v) a))))
            (ind-alpha-canon (substitute-free inst subst))))))))

(defun ind-nonneg-p (tm ctx)
  (when (eq :int (term-type tm))
    (case (term-kind tm)
      (:const (and (integerp (term-head tm)) (>= (term-head tm) 0)))
      (:var (or (member tm (ind-ctx-nonneg-vars ctx) :test #'eq)
                (assoc tm (ind-ctx-bound-vars ctx) :test #'eq)))
      (:app (let ((nm (op-name (term-head tm))) (as (term-args tm)))
              (cond ((and (prim-app-p tm 'length) (ind-total-p (first as) ctx)) t)
                    ((and (prim-app-p tm) (member nm '(+ *) :test #'eq))
                     (and (ind-nonneg-p (first as) ctx) (ind-nonneg-p (second as) ctx)))
                    ((prim-app-p tm 'if)
                     (and (ind-total-p (first as) ctx)
                          (ind-nonneg-p (second as) ctx) (ind-nonneg-p (third as) ctx)))
                    ((some (lambda (b) (ind-poly-eq-p tm (car b) ctx)) (ind-ctx-bound-vars ctx)) t)))))))

(defun ind-seq-elems-in-bounds-p (seq len ctx)
  "True when every element of SEQ is provably in [0, LEN) under CTX."
  (cond ((prim-app-p seq 'where)
         (ind-poly-diff-nonneg-p len (first (term-args seq)) ctx))
        (t (multiple-value-bind (s0 e0) (snoc-parts seq)
             (and s0 (ind-seq-elems-in-bounds-p s0 len ctx)
                  (ind-nonneg-p e0 ctx)
                  (ind-poly-diff-nonneg-p (app '- len (const 1 :int)) e0 ctx))))))

(defun ind-in-bounds-len-p (idx len ctx)
  "True when 0 <= IDX < LEN is provably guaranteed under CTX."
  (or (some (lambda (b)
              (and (ind-poly-eq-p len (cdr b) nil)
                   (or (ind-poly-eq-p idx (car b) nil)
                       (ind-poly-eq-p idx (app '- (app '- len (const 1 :int)) (car b)) nil))))
            (ind-ctx-bound-vars ctx))
      (let ((m (ind-poly-extract-plus1 len ctx)))
        (and m (or (ind-in-bounds-len-p idx m ctx) (ind-poly-eq-p idx m nil))))
      (and (prim-app-p idx 'at)
           (let ((w (first (term-args idx))) (k (second (term-args idx))))
             (and (ind-seq-elems-in-bounds-p w len ctx)
                  (ind-in-bounds-p k w ctx))))))

(defun ind-in-bounds-p (idx seq ctx)
  (or (ind-in-bounds-len-p idx (app 'length seq) ctx)
      (multiple-value-bind (s e) (snoc-parts seq)
        (declare (ignore e))
        (and s (or (ind-in-bounds-len-p idx (app '+ (app 'length s) (const 1 :int)) ctx)
                   (ind-in-bounds-p idx s ctx)
                   (ind-poly-eq-p idx (app 'length s) nil))))))

(defun ind-out-of-bounds-p (idx seq ctx)
  (and (ind-total-p seq ctx) (ind-total-p idx ctx)
       (ind-poly-diff-nonneg-p idx (app 'length seq) ctx)))

(defun ind-fn-total-on-range-p (fn len ctx)
  (cond ((member fn (ind-ctx-total-fns ctx) :test #'eq) t)
        ((and (eq :lam (term-kind fn)) (= 1 (length (term-head fn))))
         (or (and (eq :const (term-kind len)) (eql 0 (term-head len)))
             (let ((ivar (first (term-head fn))))
               (ind-total-p (term-body fn)
                            (ind-extend-ctx ctx :add-nonneg ivar :add-bound (cons ivar len))))))))

(defun ind-fn-total-p (fn ctx)
  (cond ((member fn (ind-ctx-total-fns ctx) :test #'eq) t)
        ((eq :lam (term-kind fn))
         (and (notany (lambda (v) (type-contains-fn-p (term-type v))) (term-head fn))
              (ind-total-p (term-body fn) ctx)))))

(defun ind-try-fallback-bound (a idx ctx)
  "Inside (TRY (AT A IDX) FB), if IDX is bounded by (+ (LENGTH A) L) with L >= 0, return ((- IDX (LENGTH A)) . L)."
  (when (ind-nonneg-p idx ctx)
    (loop for (bidx . blen) in (ind-ctx-bound-vars ctx)
          when (ind-poly-eq-p idx bidx nil) do
            (let ((pa (ind-poly-from-term (app 'length a) nil))
                  (pl (ind-poly-from-term blen nil)))
              (when (and (not (eq pa :fail)) (not (eq pl :fail)))
                (let ((rem (ind-poly->term (ind-poly-add pl (ind-poly-neg pa)))))
                  (when (ind-nonneg-p rem ctx)
                    (return (cons (app '- idx (app 'length a)) rem)))))))))

(defun ind-app-total-p (tm ctx)
  (let ((op (term-head tm)) (as (term-args tm)))
    (cond
      ((defined-op-app-p tm)
       (when (plusp (ind-ctx-unfold-depth ctx))
         (let ((unf (unfold-defined-op op as)))
           (and unf (ind-total-p unf (ind-extend-ctx ctx :unfold-depth (1- (ind-ctx-unfold-depth ctx))))))))
      ((not (prim-app-p tm)) nil)
      ((eq 'try (op-name op))
       (let* ((e0 (first as))
              (fb-b (and (prim-app-p e0 'at)
                         (ind-try-fallback-bound (first (term-args e0)) (second (term-args e0)) ctx))))
         (ind-total-p (second as) (if fb-b (ind-extend-ctx ctx :add-bound fb-b) ctx))))
      ((eq 'if (op-name op))
       (destructuring-bind (c a b) as
         (and (ind-total-p c ctx)
              (let ((tb (and (prim-app-p c '<) (ind-nonneg-p (first (term-args c)) ctx)
                             (ind-nonneg-p (second (term-args c)) ctx)
                             (cons (first (term-args c)) (second (term-args c))))))
                (and (ind-total-p a (if tb (ind-extend-ctx ctx :add-bound tb) ctx))
                     (ind-total-p b ctx))))))
      ((eq 'at (op-name op))
       (and (ind-total-p (first as) ctx) (ind-total-p (second as) ctx)
            (ind-in-bounds-p (second as) (first as) ctx)))
      ((eq 'call (op-name op))
       (and (ind-fn-total-p (first as) ctx)
            (every (lambda (a) (ind-total-p a ctx)) (rest as))))
      ((member (op-name op) '(fold scan) :test #'eq)
       (and (ind-total-p (first as) ctx) (ind-fn-total-p (second as) ctx) (ind-total-p (third as) ctx)))
      ((member (op-name op) '(tabulate where) :test #'eq)
       (and (ind-nonneg-p (first as) ctx) (ind-fn-total-on-range-p (second as) (first as) ctx)))
      ((member (op-name op) *total-primitive-ops* :test #'eq)
       (every (lambda (a) (ind-total-p a ctx)) as)))))

(defun ind-total-p (tm ctx)
  (case (term-kind tm)
    (:const (and (not (status-p (term-head tm))) (not (type-contains-fn-p (term-type tm)))))
    (:var (or (not (type-contains-fn-p (term-type tm)))
              (member tm (ind-ctx-total-fns ctx) :test #'eq)))
    (:lam (ind-fn-total-p tm ctx))
    (:app (ind-app-total-p tm ctx))))

;;; --- Symbolic VM reduction & certified lemma application ---

(defun ind-guard-holds-p (ginst ctx)
  (cond ((null ginst) t)
        ((eq ginst (true)) t)
        ((syntactically-true-guard-p ginst) t)
        ((prim-app-p ginst 'both)
         (and (ind-guard-holds-p (first (term-args ginst)) ctx)
              (ind-guard-holds-p (second (term-args ginst)) ctx)))
        ((and (prim-app-p ginst '<) (equal (first (term-args ginst)) (const -1 :int)))
         (ind-nonneg-p (second (term-args ginst)) ctx))
        ((null (term-variables ginst)) (eq t (run-term ginst nil :fuel 1000)))))

(defun ind-apply-certified-rules (tm ctx)
  (let ((tbl (kernel-simp-rules *kernel*)))
    (when (and (eq :app (term-kind tm)) (plusp (hash-table-count tbl)))
      (loop for rule in (append (gethash (op-name (term-head tm)) tbl) (gethash :any tbl))
            for law = (rewrite-rule-law rule)
            for b = (and (current-law-p law) (rule-statement-p rule)
                         (match-pattern (rewrite-rule-from rule) tm nil t))
            when (and b (not (eq b :fail))
                      (or (law-fault-closed law)
                          (and (ind-total-p tm ctx)
                               (every (lambda (kv)
                                        (or (type-contains-fn-p (term-type (cdr kv)))
                                            (ind-total-p (cdr kv) ctx)))
                                      b)))
                      (let ((g (rewrite-rule-guard rule)))
                        (or (null g) (ind-guard-holds-p (substitute-rule-term g b) ctx))))
              do (let ((new (substitute-rule-term (rewrite-rule-to rule) b)))
                   (when (term< new tm) (return new)))))))

(defun ind-reduce-tabulate-root (tm n fn ctx)
  (cond
    ((and (eq :const (term-kind n)) (eql 0 (term-head n)) (ind-fn-total-on-range-p fn n ctx))
     (const #() (term-type tm)))
    ((and (prim-app-p n 'length) (eq :lam (term-kind fn)) (= 1 (length (term-head fn)))
          (let ((s (first (term-args n))) (k (first (term-head fn))) (body (term-body fn)))
            (and (prim-app-p body 'at) (eq s (first (term-args body))) (eq k (second (term-args body)))
                 (ind-total-p s ctx))))
     (first (term-args n)))
    ((and (not (snoc-parts tm)) (ind-fn-total-on-range-p fn n ctx))
     (let ((m (ind-poly-extract-plus1 n ctx)))
       (when m
         (make-snoc-term (app 'tabulate m fn) (app 'call fn m)))))))

(defun ind-reduce-at-root (s idx ctx)
  (multiple-value-bind (s0 e0) (snoc-parts s)
    (if s0
        (when (and (ind-total-p s0 ctx) (ind-total-p e0 ctx))
          (cond ((ind-poly-eq-p idx (app 'length s0) nil) e0)
                ((ind-in-bounds-p idx s0 ctx) (app 'at s0 idx))))
        (when (and (prim-app-p s 'tabulate) (ind-total-p s ctx))
          (let ((n (first (term-args s))) (fn (second (term-args s))))
            (when (ind-in-bounds-len-p idx n ctx)
              (if (and (eq :lam (term-kind fn)) (= 1 (length (term-head fn))))
                  (substitute-free (term-body fn) (list (cons (first (term-head fn)) idx)))
                  (app 'call fn idx))))))))

(defun ind-reduce-fold-scan-root (tm nm init f xs ctx)
  (when (and (ind-total-p init ctx) (ind-fn-total-p f ctx))
    (cond ((and (eq :const (term-kind xs)) (simple-vector-p (term-head xs))
                (zerop (length (term-head xs))))
           (if (eq nm 'fold) init (const #() (term-type tm))))
          (t (multiple-value-bind (s0 e0) (snoc-parts xs)
               (when (and s0 (ind-total-p s0 ctx) (ind-total-p e0 ctx))
                 (let ((step (app 'call f (app 'fold init f s0) e0)))
                   (if (eq nm 'fold) step (make-snoc-term (app 'scan init f s0) step)))))))))

(defun ind-reduce-core-root (tm nm as ctx)
  (case nm
    (call (when (and (eq :lam (term-kind (first as)))
                     (every (lambda (a) (ind-total-p a ctx)) (rest as)))
            (substitute-free (term-body (first as))
                             (mapcar #'cons (term-head (first as)) (rest as)))))
    (try (cond ((ind-total-p (first as) ctx) (first as))
               ((and (prim-app-p (first as) 'at)
                     (ind-out-of-bounds-p (second (term-args (first as)))
                                          (first (term-args (first as))) ctx))
                (second as))))
    (if (cond ((eq (first as) (true)) (second as))
              ((eq (first as) (false)) (third as))
              ((and (eq (second as) (third as)) (ind-total-p (first as) ctx)) (second as))))
    (< (cond ((ind-in-bounds-len-p (first as) (second as) ctx) (true))
             ((ind-poly-diff-nonneg-p (first as) (second as) ctx) (false))))
    (= (when (and (eq (first as) (second as)) (ind-total-p (first as) ctx)) (true)))
    ((left right)
     (when (prim-app-p (first as) 'tuple)
       (let ((l (first (term-args (first as)))) (r (second (term-args (first as)))))
         (if (eq nm 'left) (and (ind-total-p r ctx) l) (and (ind-total-p l ctx) r)))))
    ((+ - *)
     (when (eq :int (term-type tm))
       (let ((p (ind-poly-from-term tm ctx)))
         (unless (eq p :fail)
           (let ((canon (ind-poly->term p)))
             (unless (eq canon tm) canon))))))))

(defun ind-reduce-seq-root (tm nm as ctx)
  (case nm
    (length
     (let ((s (first as)))
       (cond ((and (eq :const (term-kind s)) (simple-vector-p (term-head s)))
              (const (length (term-head s)) :int))
             (t (multiple-value-bind (s0 e0) (snoc-parts s)
                  (when (and s0 (ind-total-p s0 ctx) (ind-total-p e0 ctx))
                    (app '+ (app 'length s0) (const 1 :int))))))))
    ((fold scan) (ind-reduce-fold-scan-root tm nm (first as) (second as) (third as) ctx))
    (tabulate (ind-reduce-tabulate-root tm (first as) (second as) ctx))
    (where
     (destructuring-bind (n p) as
       (when (ind-fn-total-on-range-p p n ctx)
         (cond ((and (eq :const (term-kind n)) (eql 0 (term-head n))) (const #() (seq-of :int)))
               (t (let ((m (ind-poly-extract-plus1 n ctx)))
                    (when m
                      (app 'if (app 'call p m)
                           (make-snoc-term (app 'where m p) m)
                           (app 'where m p)))))))))
    (at (ind-reduce-at-root (first as) (second as) ctx))))

(defun ind-reduce-root (tm ctx)
  (or (ind-apply-certified-rules tm ctx)
      (when (prim-app-p tm)
        (let ((nm (op-name (term-head tm))) (as (term-args tm)))
          (or (ind-reduce-core-root tm nm as ctx)
              (ind-reduce-seq-root tm nm as ctx))))))

(defun ind-simplify-children (tm ctx)
  (case (term-kind tm)
    (:lam (let ((nb (ind-simplify-step (term-body tm) ctx)))
            (if (eq nb (term-body tm)) tm (lam (term-head tm) nb))))
    (:app
     (let ((op (term-head tm)) (as (term-args tm)))
       (multiple-value-bind (s0 e0) (snoc-parts tm)
         (cond
           (s0 (let ((ns (ind-simplify-step s0 ctx)) (ne (ind-simplify-step e0 ctx)))
                 (if (and (eq ns s0) (eq ne e0)) tm (make-snoc-term ns ne))))
           ((and (defined-op-app-p tm) (plusp (ind-ctx-unfold-depth ctx)))
            (let ((unf (unfold-defined-op op as)))
              (if unf
                  (ind-simplify-step unf (ind-extend-ctx ctx :unfold-depth (1- (ind-ctx-unfold-depth ctx))))
                  tm)))
           ((and (or (prim-app-p tm 'tabulate) (prim-app-p tm 'where))
                 (eq :lam (term-kind (second as))) (= 1 (length (term-head (second as)))))
            (let* ((nn (ind-simplify-step (first as) ctx))
                   (fn (second as)) (ivar (first (term-head fn)))
                   (bctx (if (ind-nonneg-p nn ctx)
                             (ind-extend-ctx ctx :add-nonneg ivar :add-bound (cons ivar nn))
                             ctx))
                   (nb (ind-simplify-step (term-body fn) bctx)))
              (if (and (eq nn (first as)) (eq nb (term-body fn)))
                  tm
                  (app-op-retyped op (list nn (lam (list ivar) nb))))))
           ((prim-app-p tm 'if)
            (let* ((nc (ind-simplify-step (first as) ctx))
                   (tb (and (prim-app-p nc '<) (ind-nonneg-p (first (term-args nc)) ctx)
                            (ind-nonneg-p (second (term-args nc)) ctx)
                            (cons (first (term-args nc)) (second (term-args nc)))))
                   (na (ind-simplify-step (second as) (if tb (ind-extend-ctx ctx :add-bound tb) ctx)))
                   (nb (ind-simplify-step (third as) ctx)))
              (if (and (eq nc (first as)) (eq na (second as)) (eq nb (third as)))
                  tm (app-op-retyped op (list nc na nb)))))
           ((prim-app-p tm 'try)
            (let* ((n0 (ind-simplify-step (first as) ctx))
                   (fb-b (and (prim-app-p n0 'at)
                              (ind-try-fallback-bound (first (term-args n0)) (second (term-args n0)) ctx)))
                   (n1 (ind-simplify-step (second as) (if fb-b (ind-extend-ctx ctx :add-bound fb-b) ctx))))
              (if (and (eq n0 (first as)) (eq n1 (second as)))
                  tm (app-op-retyped op (list n0 n1)))))
           (t (let ((nas (mapcar (lambda (a) (ind-simplify-step a ctx)) as)))
                (if (every #'eq nas as) tm (app-op-retyped op nas))))))))
    (t tm)))

(defun ind-simplify-step (tm ctx)
  (unless (ind-tick ctx) (return-from ind-simplify-step tm))
  (let* ((sub (ind-simplify-children tm ctx))
         (red (ind-reduce-root sub ctx)))
    (or red sub)))

(defun ind-simplify (tm ctx &optional (passes 14))
  (setf tm (ind-alpha-canon tm))
  (loop repeat passes
        for next = (ind-alpha-canon (ind-simplify-step tm ctx))
        until (eq next tm)
        do (setf tm next)
        finally (return tm)))

;;; --- Universally quantified IH rewriting, polynomial-modulo-IH, & bounded case-split ---

(defun ind-ih-bindings-ok-p (ih-var rep bindings ctx)
  (and (not (eq bindings :fail))
       (let ((hit (assoc ih-var bindings :test #'eq)))
         (or (null hit) (eq (cdr hit) ih-var)))
       (subsetp (term-variables rep) (cons ih-var (mapcar #'car bindings)) :test #'eq)
       (every (lambda (kv)
                (or (eq (car kv) ih-var)
                    (and (ind-total-p (cdr kv) ctx)
                         (or (not (member (car kv) (ind-ctx-nonneg-vars ctx) :test #'eq))
                             (ind-nonneg-p (cdr kv) ctx)))))
              bindings)))

(defun ind-rewrite-by-ih-once (tm ih-var pat rep ctx)
  "Rewrite every non-overlapping match of universally quantified IH PAT -> REP (keeping IH-VAR rigid)."
  (let ((b (match-pattern pat tm nil)))
    (if (ind-ih-bindings-ok-p ih-var rep b ctx)
        (substitute-rule-term rep b)
        (case (term-kind tm)
          (:lam (let ((nb (ind-rewrite-by-ih-once (term-body tm) ih-var pat rep ctx)))
                  (if (eq nb (term-body tm)) tm (lam (term-head tm) nb))))
          (:app (let ((nas (mapcar (lambda (a) (ind-rewrite-by-ih-once a ih-var pat rep ctx))
                                   (term-args tm))))
                  (if (every #'eq nas (term-args tm)) tm (app-op-retyped (term-head tm) nas))))
          (t tm)))))

(defun ind-poly-multiple-p (lhs rhs ih-l ih-r ctx)
  "True when :INT polynomial (LHS - RHS) is an integer constant multiple of (IH-L - IH-R)."
  (when (and (eq :int (term-type lhs)) (eq :int (term-type ih-l)))
    (let ((p1 (ind-poly-from-term lhs ctx)) (p2 (ind-poly-from-term rhs ctx))
          (q1 (ind-poly-from-term ih-l ctx)) (q2 (ind-poly-from-term ih-r ctx)))
      (unless (or (eq p1 :fail) (eq p2 :fail) (eq q1 :fail) (eq q2 :fail))
        (let ((dp (ind-poly-add p1 (ind-poly-neg p2)))
              (dq (ind-poly-add q1 (ind-poly-neg q2))))
          (cond ((null dp) t)
                ((and dq (equal (caar dp) (caar dq)) (zerop (mod (cdar dp) (cdar dq))))
                 (let ((k (/ (cdar dp) (cdar dq))))
                   (equal dp (mapcar (lambda (kv) (cons (car kv) (* k (cdr kv)))) dq))))))))))

(defun ind-find-split-cond (tm free-vars)
  "Find outermost total non-constant IF condition whose variables are all in FREE-VARS."
  (case (term-kind tm)
    (:app (if (prim-app-p tm 'if)
              (let ((c (first (term-args tm))))
                (if (and (not (eq c (true))) (not (eq c (false)))
                         (subsetp (term-variables c) free-vars :test #'eq))
                    c
                    (some (lambda (a) (ind-find-split-cond a free-vars)) (term-args tm))))
              (some (lambda (a) (ind-find-split-cond a free-vars)) (term-args tm))))
    (:lam (ind-find-split-cond (term-body tm)
                               (set-difference free-vars (term-head tm) :test #'eq)))))

(defun ind-replace-subterm (tm target repl)
  (cond ((eq tm target) repl)
        ((eq :lam (term-kind tm))
         (if (intersection (term-head tm) (term-variables target) :test #'eq)
             tm
             (let ((nb (ind-replace-subterm (term-body tm) target repl)))
               (if (eq nb (term-body tm)) tm (lam (term-head tm) nb)))))
        ((eq :app (term-kind tm))
         (let ((nas (mapcar (lambda (a) (ind-replace-subterm a target repl)) (term-args tm))))
           (if (every #'eq nas (term-args tm)) tm (app-op-retyped (term-head tm) nas))))
        (t tm)))

(defun ind-discharge-with-ihs (l r ihs ctx)
  (loop for (iv il ir) in ihs
        thereis (or (ind-poly-multiple-p l r il ir ctx)
                    (let* ((l1 (ind-simplify (ind-rewrite-by-ih-once l iv il ir ctx) ctx))
                           (l2 (ind-simplify (ind-rewrite-by-ih-once l iv ir il ctx) ctx))
                           (r1 (ind-simplify (ind-rewrite-by-ih-once r iv il ir ctx) ctx))
                           (r2 (ind-simplify (ind-rewrite-by-ih-once r iv ir il ctx) ctx)))
                      (or (ind-poly-eq-p l1 r ctx) (ind-poly-eq-p l2 r ctx)
                          (ind-poly-eq-p l r1 ctx) (ind-poly-eq-p l r2 ctx)
                          (ind-poly-eq-p l1 r1 ctx) (ind-poly-eq-p l2 r2 ctx))))))

(defun ind-discharge-goal (lhs rhs ihs ctx &optional (split-depth 2))
  (let ((l (ind-simplify lhs ctx))
        (r (ind-simplify rhs ctx)))
    (cond
      ((ind-poly-eq-p l r ctx) t)
      ((and ihs (ind-discharge-with-ihs l r ihs ctx)) t)
      ((plusp split-depth)
       (let* ((fvs (union (term-variables l) (term-variables r) :test #'eq))
              (c (or (ind-find-split-cond l fvs) (ind-find-split-cond r fvs))))
         (when (and c (ind-total-p c ctx))
           (and (ind-discharge-goal (ind-replace-subterm l c (true))
                                    (ind-replace-subterm r c (true)) ihs ctx (1- split-depth))
                (ind-discharge-goal (ind-replace-subterm l c (false))
                                    (ind-replace-subterm r c (false)) ihs ctx (1- split-depth)))))))))

;;; --- Top-level induction driver ---

(defun ind-extract-nonneg-guard (guard)
  "Extract non-negative :INT variable list from GUARD ((< -1 N) or BOTH-conjunction), or (VALUES NIL NIL)."
  (cond ((null guard) (values nil t))
        ((prim-app-p guard 'both)
         (multiple-value-bind (v1 ok1) (ind-extract-nonneg-guard (first (term-args guard)))
           (multiple-value-bind (v2 ok2) (ind-extract-nonneg-guard (second (term-args guard)))
             (if (and ok1 ok2) (values (union v1 v2 :test #'eq) t) (values nil nil)))))
        ((and (prim-app-p guard '<)
              (equal (first (term-args guard)) (const -1 :int))
              (eq :var (term-kind (second (term-args guard))))
              (eq :int (term-type (second (term-args guard)))))
         (values (list (second (term-args guard))) t))
        (t (values nil nil))))

(defun ind-try-variable (lhs rhs ivar base-term step-term ctx)
  (let* ((s-l (ind-simplify lhs ctx))
         (s-r (ind-simplify rhs ctx))
         (ihs (list (list ivar s-l s-r)))
         (base-l (substitute-free lhs (list (cons ivar base-term))))
         (base-r (substitute-free rhs (list (cons ivar base-term))))
         (step-l (substitute-free lhs (list (cons ivar step-term))))
         (step-r (substitute-free rhs (list (cons ivar step-term))))
         (bctx (make-ind-ctx :nonneg-vars (ind-ctx-nonneg-vars ctx) :total-fns (ind-ctx-total-fns ctx)
                             :max-steps 1000))
         (sctx (make-ind-ctx :nonneg-vars (ind-ctx-nonneg-vars ctx) :total-fns (ind-ctx-total-fns ctx)
                             :max-steps 2000)))
    (and (ind-discharge-goal base-l base-r nil bctx)
         (ind-discharge-goal step-l step-r ihs sctx))))

(defun prove-equation-by-induction (lhs rhs &key guard)
  "Attempt to prove universal equality LHS = RHS (under optional non-negativity GUARD) by exact
equational/polynomial reasoning, Snoc sequence induction, or Peano natural induction.
Returns (VALUES :CERTIFIED METHOD WITNESS) on success or (VALUES :UNDECIDED NIL NIL) otherwise."
  (let* ((lhs (ind-alpha-canon lhs)) (rhs (ind-alpha-canon rhs))
         (vars (equation-variables lhs rhs)))
    (unless (and (equation-context-p lhs rhs vars)
                 (or (null guard) (and (eq :bool (term-type guard)) (not (term-holes guard))
                                       (subsetp (term-variables guard) vars :test #'eq))))
      (return-from prove-equation-by-induction (values :undecided nil nil)))
    (multiple-value-bind (nonneg ok-guard) (ind-extract-nonneg-guard guard)
      (unless ok-guard (return-from prove-equation-by-induction (values :undecided nil nil)))
      (let* ((*rigid-type-vars* (union *rigid-type-vars* (type-variables (list lhs rhs guard))))
             (total-fns (remove-if-not (lambda (v) (type-contains-fn-p (term-type v))) vars))
             (ctx (make-ind-ctx :nonneg-vars nonneg :total-fns total-fns)))
        (unless (and (ind-total-p lhs ctx) (ind-total-p rhs ctx))
          (return-from prove-equation-by-induction (values :undecided nil nil)))
        (when (ind-discharge-goal lhs rhs nil ctx)
          (return-from prove-equation-by-induction
            (values :certified :equational-proof (list :method :equational))))
        (dolist (v vars)
          (cond
            ((seq-type-p (term-type v))
             (let* ((el (ind-fresh-var "%IE" (second (term-type v)) vars))
                    (vctx (make-ind-ctx :nonneg-vars nonneg :total-fns total-fns)))
               (when (ind-try-variable lhs rhs v (const #() (term-type v)) (make-snoc-term v el) vctx)
                 (return-from prove-equation-by-induction
                   (values :certified :structural-induction
                           (list :method :snoc-induction :var (term-head v)))))))
            ((member v nonneg :test #'eq)
             (let ((vctx (make-ind-ctx :nonneg-vars nonneg :total-fns total-fns)))
               (when (ind-try-variable lhs rhs v (const 0 :int) (app '+ v (const 1 :int)) vctx)
                 (return-from prove-equation-by-induction
                   (values :certified :structural-induction
                           (list :method :nat-induction :var (term-head v)))))))))
        (values :undecided nil nil)))))
