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
    (:gf (loop for v below (second type) collect v))
    (:bool (list nil t))
    (:tuple (if (null (rest type))
                (list '())
                (loop for v in (type-values (second type))
                      append (loop for rest in (type-values (cons :tuple (cddr type)))
                                   collect (cons v rest)))))))

(defun exhaustive-space (variables &key faults)
  "The space with one row for each assignment of the VARIABLES, which must have finite types.
Returns the space and an alist from variable name to column. The first variable varies slowest."
  (let* ((domains (loop for v in variables for values = (type-values (term-type v))
                        collect (if faults (cons (make-fault 'substitution nil) values) values)))
         (rows (reduce (lambda (domain rows)
                         (loop for v in domain append (mapcar (lambda (row) (cons v row)) rows)))
                       domains :from-end t :initial-value (list '())))
         (space (make-space (length rows) :name :exhaustive)))
    (values space
            (loop for v in variables for k from 0
                  collect (cons (term-head v)
                                (map 'simple-vector (lambda (row) (nth k row)) rows))))))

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
  "Negative, zero or positive as A comes before, with or after B, in an order on names, types
and plain values: integers by value, then symbols by name, then lists and sequences element by
element. Anything else is left at zero."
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
  "A total order on terms: fewer nodes first, then leaves before applications, then by the name
of the head and by its type, then by the arguments in order. A law rewrites its later side to
its earlier side, so rewriting by laws always ends. The order reads what a term is and not when
it was made, so which side of a law is the later one is the same in every process. The one
exception is a constant that DATA-ORDER leaves at zero, such as a function value: two of those
are ordered by which was made first."
  (flet ((kind (term) (position (term-kind term) '(:var :const :hole :app :lam)))
         (name (term) (let ((head (term-head term)))
                        (case (term-kind term) (:app (op-name head)) (:lam nil) (t head))))
         (types (term) (if (eq :app (term-kind term)) (op-args (term-head term)) (term-type term)))
         (parts (term) (if (eq :lam (term-kind term))
                           (append (term-head term) (term-args term))
                           (term-args term)))
         (nonzero (order) (and (/= order 0) order)))
    (when (eq a b) (return-from term< nil))
    ;; the size is worked out each time it is asked for (terms.lisp): once for each side
    (let ((size-a (term-size a)) (size-b (term-size b)))
      (when (/= size-a size-b) (return-from term< (< size-a size-b)))
      (minusp (or (nonzero (- (kind a) (kind b)))
                  (nonzero (data-order (name a) (name b)))
                  (nonzero (data-order (types a) (types b)))
                  (loop for p in (parts a) for q in (parts b)
                        do (cond ((term< p q) (return -1)) ((term< q p) (return 1))))
                  (- (term-id a) (term-id b)))))))

(defun match-pattern (pattern term bindings)
  "One-way matching. A variable of PATTERN matches any term of its type, the same term at each
of its occurrences. Constants and operators match themselves. Returns the bindings, an alist
from variable to term, or :FAIL."
  (when (eq bindings :fail) (return-from match-pattern :fail))
  (case (term-kind pattern)
    (:var (let ((bound (assoc pattern bindings)))
            (cond (bound (if (eq (cdr bound) term) bindings :fail))
                  ((equal (term-type pattern) (term-type term)) (acons pattern term bindings))
                  (t :fail))))
    (:app (if (and (eq :app (term-kind term)) (eq (term-head pattern) (term-head term)))
              (reduce (lambda (b pq) (match-pattern (car pq) (cdr pq) b))
                      (mapcar #'cons (term-args pattern) (term-args term)) :initial-value bindings)
              :fail))
    (t (if (eq pattern term) bindings :fail))))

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

(defun safe-law-instance-p (law bindings)
  "True when LAW's proof covers putting the terms of BINDINGS for its variables."
  (and (current-law-p law)
       (or (law-fault-closed law)
           (every (lambda (b) (member (term-kind (cdr b)) '(:const :var))) bindings))))

(defun rule-statement-p (rule)
  (let ((law (rewrite-rule-law rule)) (a (rewrite-rule-from rule)) (b (rewrite-rule-to rule)))
    (and (eq (rewrite-rule-guard rule) (law-guard law))
         (or (and (eq a (law-lhs law)) (eq b (law-rhs law)))
             (and (eq b (law-lhs law)) (eq a (law-rhs law)))))))

;;; --- P5: Head-indexed O(1) rewrite dispatch & subspace-guarded conditional simp (§6.2 P5, §6.4) ---

(defun rule-head-key (rule)
  (let ((from (rewrite-rule-from rule)))
    (if (eq :app (term-kind from)) (op-name (term-head from)) :any)))

(defun index-rewrite-rules (rules &optional (table (make-hash-table :test 'eq)))
  (dolist (r rules table)
    (let ((k (rule-head-key r)))
      (pushnew r (gethash k table) :test #'equalp))))

(defun candidate-rules-for-term (term rules)
  (if (hash-table-p rules)
      (append (and (eq :app (term-kind term)) (gethash (op-name (term-head term)) rules))
              (gethash :any rules))
      rules))

(defun rule-guard-holds-p (rule bindings space leaves guard-cache)
  (let ((g (rewrite-rule-guard rule)))
    (when (null g) (return-from rule-guard-holds-p t))
    (when (or (null space) (null leaves)) (return-from rule-guard-holds-p nil))
    (let* ((inst (substitute-term g bindings))
           (cached (and guard-cache (gethash inst guard-cache :unset))))
      (if (not (eq cached :unset))
          cached
          (let* ((col (term-column inst space leaves))
                 (ok (and (plusp (length col)) (every (lambda (v) (eq v t)) col))))
            (if guard-cache (setf (gethash inst guard-cache) ok))
            ok)))))

(defun rewrite-at-root (term rules &optional space leaves guard-cache)
  "A term earlier than TERM that one instance of a rule gives at the root, or nil."
  (loop for rule in (candidate-rules-for-term term rules)
        for b = (match-pattern (rewrite-rule-from rule) term nil)
        when (and (not (eq b :fail)) (rule-statement-p rule)
                  (safe-law-instance-p (rewrite-rule-law rule) b)
                  (rule-guard-holds-p rule b space leaves guard-cache))
          do (let ((new (substitute-term (rewrite-rule-to rule) b)))
               (if (term< new term) (return new)))))

(defun rewrite-step (term rules &optional space leaves guard-cache)
  "A term earlier than TERM reached by one instance of a rule, at the root or inside, or nil."
  (or (rewrite-at-root term rules space leaves guard-cache)
      (and (eq :app (term-kind term))
           (loop for arg in (term-args term) for k from 0
                 do (let ((new (rewrite-step arg rules space leaves guard-cache)))
                      (when new
                        (return (app-op-retyped
                                 (term-head term)
                                 (append (subseq (term-args term) 0 k) (list new)
                                         (nthcdr (1+ k) (term-args term)))))))))))

(defun normalize-by-rules (term rules &key space leaves)
  (let ((gcache (and space leaves (make-hash-table :test 'eq))))
    (loop for new = (rewrite-step term rules space leaves gcache) while new
          do (setf term new) finally (return term))))

(defun register-simp-law (law)
  "Certify LAW (if uncertified) and index its active rewrite directions in KERNEL-SIMP-RULES."
  (unless (current-law-p law) (certify-law law))
  (let ((rules (law-rules law)))
    (when rules (index-rewrite-rules rules (kernel-simp-rules *kernel*)))
    rules))

(defun simp-normalize (term &key space leaves)
  "Normalize TERM in O(1) per node head against KERNEL-SIMP-RULES (and SPACE columns when guarded)."
  (let ((tbl (kernel-simp-rules *kernel*)))
    (if (zerop (hash-table-count tbl))
        term
        (normalize-by-rules term tbl :space space :leaves leaves))))

(defun small-finite-equation-p (lhs rhs &optional faults)
  "True when LHS = RHS can be checked by exhaustion on at most 65,536 assignments."
  (and (equal (term-type lhs) (term-type rhs))
       (binder-free-p lhs) (binder-free-p rhs) (not (term-holes lhs)) (not (term-holes rhs))
       (loop with n = 1 for v in (union (term-variables lhs) (term-variables rhs))
             for k = (finite-domain-size (term-type v))
             always (and k (<= (setf n (* n (+ k (if faults 1 0)))) 65536)))))

;;; --- Experiment-backed definedness check (retiring probe.lisp; §4.2 #2) ---

(defun fuzz-defined (term environments &key (fuel 200000) ledger)
  "First environment of ENVIRONMENTS on which TERM faults or runs out of fuel via RUN-EXPERIMENT."
  (when environments
    (let ((vars (loop for (nm) in (first environments) collect (var nm :int))))
      (multiple-value-bind (sp leaves) (rows->experiment-space vars environments :defined-exp)
        (loop for env in environments for v across (run-experiment term sp leaves :fuel fuel :ledger ledger)
              when (status-p v) return (values env v))))))

;;; --- what the store itself knows ---

(defun term-class (bank term &optional (memo (make-hash-table :test 'eq)))
  "The class of BANK that TERM falls in, found by evaluating TERM on the bank's space."
  (lookup bank (term-column term (bank-space bank) (bank-leaves bank) memo) (term-type term)))
