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

(defun data-order (a b)
  "Negative, zero or positive as A comes before, with or after B."
  (flet ((rank (x) (typecase x (integer 0) (symbol 1) (sequence 2) (t 3))))
    (let ((ra (rank a)) (rb (rank b)))
      (when (/= ra rb) (return-from data-order (- ra rb)))
      (case ra
        (0 (signum (- a b)))
        (1 (cond ((string< (symbol-name a) (symbol-name b)) -1)
                 ((string< (symbol-name b) (symbol-name a)) 1)
                 (t 0)))
        (2 (or (some (lambda (x y) (let ((o (data-order x y))) (and (/= o 0) o))) a b)
               (- (length a) (length b))))
        (t 0)))))

(defun term< (a b)
  "A total order on terms: fewer nodes first, then leaves before applications, then by head/type, then arguments."
  (flet ((kind (term) (position (term-kind term) '(:var :const :hole :app :lam)))
         (name (term) (let ((head (term-head term)))
                        (case (term-kind term) (:app (op-name head)) (:lam nil) (t head))))
         (types (term) (if (eq :app (term-kind term)) (op-args (term-head term)) (term-type term)))
         (parts (term) (if (eq :lam (term-kind term)) (append (term-head term) (term-args term)) (term-args term)))
         (nonzero (order) (and (/= order 0) order)))
    (when (eq a b) (return-from term< nil))
    (let ((size-a (term-size a)) (size-b (term-size b)))
      (when (/= size-a size-b) (return-from term< (< size-a size-b)))
      (minusp (or (nonzero (- (kind a) (kind b)))
                  (nonzero (data-order (name a) (name b)))
                  (nonzero (data-order (types a) (types b)))
                  (loop for p in (parts a) for q in (parts b)
                        do (cond ((term< p q) (return -1)) ((term< q p) (return 1))))
                  (- (term-id a) (term-id b)))))))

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
             (if (and hit (not (eq (cdr hit) tm)))
                 (values :fail :fail)
                 (values (if hit vb (acons pat tm vb)) nb))))
          (t (values-list (or (match-compound-pat pat tm vb schematic-p nb) '(:fail :fail)))))))

(declaim (ftype function current-law-p law-fault-closed certify-law attest binder-free-p))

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

(defun index-rewrite-rules (rules &optional (table (make-hash-table :test 'eq)))
  (dolist (r rules table)
    (let* ((from (rewrite-rule-from r))
           (key (if (eq :app (term-kind from)) (op-name (term-head from)) :any)))
      (pushnew r (gethash key table) :test #'equalp))))

(defun candidate-rules-for-term (term rules)
  (if (hash-table-p rules)
      (append (and (eq :app (term-kind term)) (gethash (op-name (term-head term)) rules))
              (gethash :any rules))
      rules))

(defun syntactically-true-guard-p (inst)
  (and (eq :app (term-kind inst)) (eq '< (op-name (term-head inst)))
       (equal (first (term-args inst)) (const -1 :int))
       (let ((b (second (term-args inst))))
         (and (eq :app (term-kind b)) (eq 'length (op-name (term-head b)))
              (total-term-p (first (term-args b)))))))

(defun eval-guard-on-space (inst space leaves guard-cache)
  (multiple-value-bind (cached found) (if guard-cache (gethash inst guard-cache) (values nil nil))
    (if found
        cached
        (let* ((col (term-column inst space leaves))
               (ok (and (plusp (length col)) (= (count t col) (length col)))))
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
  (loop for rule in (candidate-rules-for-term term rules)
        for b = (match-pattern (rewrite-rule-from rule) term nil t)
        when (and (not (eq b :fail)) (rule-statement-p rule)
                  (safe-law-instance-p (rewrite-rule-law rule) b allow-partial)
                  (rule-guard-holds-p rule b space leaves guard-cache allow-partial))
          do (let ((new (substitute-rule-term (rewrite-rule-to rule) b)))
               (if (term< new term) (return new)))))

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
  (let ((rules (law-rules law)))
    (when rules (index-rewrite-rules rules (kernel-simp-rules *kernel*)))
    rules))

(defun register-stage0-functor-laws ()
  "Register Stage-0 container functor laws (LENGTH (TABULATE N F)) = N [guarded by (< -1 N)] and
(LENGTH (SCAN INIT STEP XS)) = (LENGTH XS) into KERNEL-SIMP-RULES (§6.3 #2, retiring SIMPLIFY-SPINE-TERM)."
  (let* ((n (var 'n :int)) (f (var 'f '(:fn (:int) ?t0)))
         (g (app '< (const -1 :int) n))
         (l1 (make-law (app 'length (app 'tabulate n f)) n :certified g))
         (init (var 'init '?t0)) (step (var 'step '(:fn (?t0 ?t1) ?t0))) (xs (var 'xs '(:seq ?t1)))
         (l2 (make-law (app 'length (app 'scan init step xs)) (app 'length xs) :certified)))
    (setf (law-certificate l1) (apply #'attest :certified :functor-axiom (law-statement l1))
          (law-certificate l2) (apply #'attest :certified :functor-axiom (law-statement l2)))
    (append (register-simp-law l1) (register-simp-law l2))))

(defun simp-normalize (term &key space leaves allow-partial)
  "Normalize TERM in O(1) per node head against KERNEL-SIMP-RULES (and SPACE columns when guarded)."
  (let ((tbl (kernel-simp-rules *kernel*)))
    (if (zerop (hash-table-count tbl))
        term
        (normalize-by-rules term tbl :space space :leaves leaves :allow-partial allow-partial))))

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
