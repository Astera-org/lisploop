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

(declaim (ftype function current-law-p current-tested-or-certified-law-p law-fault-closed certify-law attest binder-free-p))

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

(defun total-term-p (tm)
  "True when TM is syntactically guaranteed not to fault or diverge on any well-typed inputs.
Excludes partial primitives (/, MOD, AT, TABULATE, WHERE, :BUILTIN GATHER, CALL), *LIBRARY* ops,
and uninspected (:FN ...) variables that could bind partial closures (IRAE.md §14.3 Defect 1)."
  (case (term-kind tm)
    (:const t)
    (:var (not (fn-type-p (term-type tm))))
    (:lam (total-term-p (term-body tm)))
    (:app (let ((op (term-head tm)))
            (if (eq 'try (op-name op))
                (total-term-p (second (term-args tm)))
                (and (not (opdef-library (op-def op)))
                     (not (member (op-name op)
                                  '(/ mod at tabulate where gather scatter slice set_at
                                    map filter min_by count_where arg_min_or update_at call)))
                     (every #'total-term-p (term-args tm))))))))

(defun safe-law-instance-p (law bindings &optional allow-partial)
  "True when LAW's proof covers putting the terms of BINDINGS for its variables."
  (declare (notinline certificate-method))
  (let ((tms (mapcar #'cdr bindings)))
    (and (current-law-p law)
         (or (law-fault-closed law)
             (and (eq :functor-axiom (certificate-method (law-certificate law)))
                  (or allow-partial (every #'total-term-p tms)))
             (subsetp (mapcar #'term-kind tms) '(:const :var))))))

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
  (and (eq :app (term-kind inst)) (eq '< (op-name (term-head inst)))
       (equal (first (term-args inst)) (const -1 :int))
       (let ((b (second (term-args inst))))
         (and (eq :app (term-kind b)) (eq 'length (op-name (term-head b)))
              (total-term-p (first (term-args b)))))))

(defun eval-guard-on-space (inst space leaves guard-cache)
  (let ((v (if guard-cache (gethash inst guard-cache :unset) :unset)))
    (if (not (eq v :unset))
        v
        (let* ((col (term-column inst space leaves))
               (ok (and (plusp (length col)) (not (position t col :test-not #'eq)))))
          (if guard-cache (setf (gethash inst guard-cache) ok))
          ok))))

(defun rule-guard-holds-p (rule bindings space leaves guard-cache &optional allow-partial)
  (let* ((g (rewrite-rule-guard rule))
         (inst (and g (substitute-rule-term g bindings))))
    (cond ((or (null g) (syntactically-true-guard-p inst)) t)
          ((null (term-variables inst)) (eq t (run-term inst nil :fuel 1000)))
          ((and space leaves (subsetp (mapcar #'term-head (term-variables inst)) (mapcar #'car leaves)))
           (eval-guard-on-space inst space leaves guard-cache))
          (t allow-partial))))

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
  "Index reducing directions of a :TESTED or :CERTIFIED LAW in KERNEL-REFLECT-RULES."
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
      (and (eq :app (term-kind len-tm)) (eq 'length (op-name (term-head len-tm)))
           (let ((xs (first (term-args len-tm))))
             (and (total-term-p xs)
                  (labels ((ok (sub)
                             (case (term-kind sub)
                               (:const t)
                               (:var (not (fn-type-p (term-type sub))))
                               (:lam (ok (term-body sub)))
                               (:app (let ((nm (op-name (term-head sub))) (as (term-args sub)))
                                       (cond ((eq nm 'try) (ok (second as)))
                                             ((eq nm 'at) (and (eq (first as) xs) (eq (second as) idx-var)))
                                             (t (and (not (opdef-library (op-def (term-head sub))))
                                                     (not (member nm '(/ mod tabulate where gather scatter slice set_at call)))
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
            (if (and (eq 'at (op-name op)) (eq (second args) outer-idx)
                     (eq :app (term-kind a0)) (eq 'tabulate (op-name (term-head a0)))
                     (eq len-tm (first (term-args a0)))
                     (eq :lam (term-kind (second (term-args a0)))))
                (let* ((ilam (second (term-args a0))) (jvar (first (term-head ilam))) (ibody (term-body ilam)))
                  (if (in-bounds-tabulate-body-p ibody len-tm jvar)
                      (substitute-free ibody (list (cons jvar outer-idx)))
                      (app-op-retyped op args)))
                (app-op-retyped op args))))
    (t body)))

(defun flatten-ac-args (op-nm tm)
  (if (and (eq :app (term-kind tm)) (eq op-nm (op-name (term-head tm))))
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
        ((and (eq :app (term-kind tm)) (eq '+ (op-name (term-head tm))))
         (collect-signed-int-leaves (first (term-args tm)) sign pos-box neg-box const-box)
         (collect-signed-int-leaves (second (term-args tm)) sign pos-box neg-box const-box))
        ((and (eq :app (term-kind tm)) (eq '- (op-name (term-head tm))))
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
      (length (when (and (eq :app (term-kind a)) (eq 'tabulate (op-name (term-head a))))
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
  (when (and (eq :app (term-kind a)) (eq 'tuple (op-name (term-head a))))
    (let ((l (first (term-args a))) (r (second (term-args a))))
      (if (eq nm 'left)
          (and (total-term-p r) l)
          (and (total-term-p l) r)))))

(defun simplify-logic-tuple-app (nm args)
  (let ((a (first args)) (b (second args)))
    (case nm
      (try (and (total-term-p a) a))
      ((not not_b) (and (eq :app (term-kind a)) (eq nm (op-name (term-head a))) (first (term-args a))))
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
    (if (not (eq :app (term-kind r1)))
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
  (cond ((status-p val) nil)
        ((and (seq-type-p tp) (simple-vector-p val))
         (loop for e across val do (collect-seq-int-atoms e (second tp) ht)))
        ((and (eq :int tp) (integerp val))
         (setf (gethash val ht) t))))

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

(defun infer-cold-task-erlangen-sort (ptypes rtype rows)
  "Cold Pass-0 Klein Erlangen discrete-alphabet sort inference (docs/v2_kernel_assessment_and_experiments.md
§2.1, §6.1, §7.3): detect strictly from a single task's given ROWS whether (:SEQ ... :INT) carries a
discrete categorical symbol alphabet S_{Sigma\\{b_0}} (with inferred modal background b_0, never
hardcoding 0) rather than a metric/ring integer domain."
  (when (and (>= (length rows) 2)
             (or (seq-int-carrier-p rtype) (some #'seq-int-carrier-p ptypes)))
    (let ((all-cnt (make-hash-table :test 'eql))
          (out-row-cnt (make-hash-table :test 'eql))
          (fresh-out-rows (make-hash-table :test 'eql))
          (total-in-cells 0)
          (has-2d-p (or (and (seq-type-p rtype) (seq-type-p (second rtype)))
                        (some (lambda (tp) (and (seq-type-p tp) (seq-type-p (second tp)))) ptypes))))
      (dolist (row rows)
        (let ((ri (make-hash-table :test 'eql))
              (ro (make-hash-table :test 'eql)))
          (loop for x in (car row) for tp in ptypes
                when (seq-int-carrier-p tp) do
                  (incf total-in-cells (count-seq-int-atoms x tp all-cnt))
                  (collect-seq-int-atoms x tp ri))
          (when (or (seq-int-carrier-p rtype) (eq :int rtype))
            (count-seq-int-atoms (cdr row) rtype all-cnt)
            (collect-seq-int-atoms (cdr row) rtype ro))
          (maphash (lambda (c present)
                     (declare (ignore present))
                     (incf (gethash c out-row-cnt 0))
                     (unless (gethash c ri)
                       (incf (gethash c fresh-out-rows 0))))
                   ro)))
      (let* ((sigma (sort (loop for k being the hash-keys of all-cnt collect k) #'<))
             (nsig (length sigma)))
        (multiple-value-bind (modal-bg modal-cnt total-all) (modal-atom-from-counts all-cnt)
          (when (and (>= total-in-cells 24)
                     (or has-2d-p (>= (/ total-in-cells (max 1 (length rows))) 10))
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
        (when (and (<= 3 (length sigma) 24) (>= (length non-bg) 2)
                   (not (minusp (first sigma))) (<= (car (last sigma)) 31))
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
