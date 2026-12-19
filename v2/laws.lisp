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
  (case (term-kind tm)
    ((:const :var) t)
    (:lam (total-term-p (term-body tm)))
    (:app (let ((op (term-head tm)))
            (if (eq 'try (op-name op))
                (total-term-p (second (term-args tm)))
                (and (not (opdef-library (op-def op)))
                     (not (member (op-name op) '(/ mod at tabulate call)))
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

;;; --- Stage 2: Reflection-time SIMPNF, AC / dyadic signed-sum canonicalization, & X6 functor fusion
;;;     (docs/information_routing_and_experimentation.md §11.2 #2, §12.2 #1, §12.4 #4) ---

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

(defun apply-reflect-table-at-root (term tbl)
  (when (plusp (hash-table-count tbl))
    (loop for rule in (append (and (eq :app (term-kind term)) (gethash (op-name (term-head term)) tbl))
                              (gethash :any tbl))
          for b = (match-pattern (rewrite-rule-from rule) term nil t)
          when (and (not (eq b :fail)) (rule-statement-p rule)
                    (current-tested-or-certified-law-p (rewrite-rule-law rule))
                    (every (lambda (kv) (total-term-p (cdr kv))) b)
                    (rule-guard-holds-p rule b nil nil nil nil))
            do (let ((new (substitute-rule-term (rewrite-rule-to rule) b)))
                 (if (term< new term) (return new))))))

(defun in-bounds-tabulate-body-p (body len-tm idx-var)
  "True when BODY inside (TABULATE LEN-TM (LAMBDA (IDX-VAR) BODY)) cannot fault at 0 <= IDX-VAR < LEN-TM."
  (or (total-term-p body)
      (and (eq :app (term-kind len-tm)) (eq 'length (op-name (term-head len-tm)))
           (let ((xs (first (term-args len-tm))))
             (and (total-term-p xs)
                  (labels ((ok (sub)
                             (case (term-kind sub)
                               ((:const :var) t)
                               (:lam (ok (term-body sub)))
                               (:app (let ((nm (op-name (term-head sub))) (as (term-args sub)))
                                       (cond ((eq nm 'try) (ok (second as)))
                                             ((eq nm 'at) (and (eq (first as) xs) (eq (second as) idx-var)))
                                             (t (and (not (opdef-library (op-def (term-head sub))))
                                                     (not (member nm '(/ mod tabulate call)))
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

(defun dyadic-leaf-sign (tm pos)
  (if (member tm pos :test #'eq) 1 -1))

(defun dyadic-pair-term (x y same-sign-p)
  (if same-sign-p (app '+ x y) (app '- x y)))

(defun try-dyadic-four-butterfly (pos neg)
  "When 4 distinct :INT leaves have Kronecker-separable signs s0*s1 = s2*s3 (s0 = +1), emit the
2-level balanced butterfly ((t0 +- t1) +- (t2 +- t3)) so multi-slot transforms share Stage-1 DAG nodes."
  (let ((all (and (= 4 (+ (length pos) (length neg)))
                  (sort (copy-list (append pos neg)) #'term<))))
    (when (and all (= 4 (length (remove-duplicates all :test #'eq))))
      (destructuring-bind (t0 t1 t2 t3) all
        (let ((s0 (dyadic-leaf-sign t0 pos)) (s1 (dyadic-leaf-sign t1 pos))
              (s2 (dyadic-leaf-sign t2 pos)) (s3 (dyadic-leaf-sign t3 pos)))
          (when (and (plusp s0) (= (* s0 s1) (* s2 s3)))
            (dyadic-pair-term (dyadic-pair-term t0 t1 (= s0 s1))
                              (dyadic-pair-term t2 t3 (= s2 s3))
                              (plusp s2))))))))

(defun canon-signed-int-term (tm)
  (let ((pbox (list '())) (nbox (list '())) (cbox (list 0)))
    (collect-signed-int-leaves tm 1 pbox nbox cbox)
    (multiple-value-bind (pos neg) (cancel-total-signed-pairs (car pbox) (car nbox))
      (let ((c (car cbox)))
        (cond ((plusp c) (push (const c :int) pos))
              ((minusp c) (if pos (push (const (- c) :int) neg) (push (const c :int) pos))))
        (setf pos (sort pos #'term<) neg (sort neg #'term<))
        (let ((rebuilt (or (and (zerop c) (try-dyadic-four-butterfly pos neg))
                           (cond ((and (null pos) (null neg)) (const 0 :int))
                                 ((null neg) (build-right-chain '+ pos))
                                 ((null pos) (app '- (const 0 :int) (build-right-chain '+ neg)))
                                 (t (app '- (build-right-chain '+ pos) (build-right-chain '+ neg)))))))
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
