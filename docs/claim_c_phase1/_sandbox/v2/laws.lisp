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

(defun exhaustive-space (variables)
  "The space with one row for each assignment of the VARIABLES, which must have finite types.
Returns the space and an alist from variable name to column. The first variable varies slowest."
  (let* ((domains (mapcar (lambda (v) (type-values (term-type v))) variables))
         (rows (reduce (lambda (domain rows)
                         (loop for v in domain append (mapcar (lambda (row) (cons v row)) rows)))
                       domains :from-end t :initial-value (list '())))
         (space (make-space (length rows) :name :exhaustive)))
    (values space
            (loop for v in variables for k from 0
                  collect (cons (term-head v)
                                (map 'simple-vector (lambda (row) (nth k row)) rows))))))

(defun certify-equation (lhs rhs)
  "Check the equation LHS = RHS on every assignment of its variables, which must have finite
types. Returns :CERTIFIED, or :REFUTED with a counterexample as an alist from variable name to
value, or :UNDECIDED with an assignment on which a side ran out of fuel: two computations that
were both cut off are equal as cells, and that is not a proof that they are equal; and one that
was cut off, beside one that was not, refutes nothing. This is the
one proof rule: exhaustion of a finite domain (v1/laws.lisp, finite-field certification)."
  (let ((variables (union (term-variables lhs) (term-variables rhs))))
    (multiple-value-bind (space leaves) (exhaustive-space variables)
      (let* ((memo (make-hash-table :test 'eq))
             (a (term-column lhs space leaves memo))
             (b (term-column rhs space leaves memo)))
        (flet ((assignment (r) (loop for (name . column) in leaves collect (cons name (svref column r)))))
          (let ((cut-off (position-if #'fuel-out-p a)))
            (dotimes (r (space-n space) (if (or cut-off (find-if #'fuel-out-p b))
                                            (values :undecided
                                                    (assignment (or cut-off (position-if #'fuel-out-p b))))
                                            :certified))
              (unless (or (fuel-out-p (svref a r)) (fuel-out-p (svref b r))
                          (cell= (svref a r) (svref b r)))
                (return (values :refuted (assignment r)))))))))))

;;; --- an order on terms, and rewriting by laws ---

(defun data-order (a b)
  "Negative, zero or positive as A comes before, with or after B, in an order on names, types
and plain values: integers by value, then symbols by name, then lists and sequences element by
element. Anything else is left at zero."
  (flet ((rank (x) (cond ((integerp x) 0) ((symbolp x) 1) ((typep x 'sequence) 2) (t 3))))
    (let ((ra (rank a)) (rb (rank b)))
      (cond ((/= ra rb) (- ra rb))
            ((= ra 0) (signum (- a b)))
            ((= ra 1) (cond ((string< (symbol-name a) (symbol-name b)) -1)
                            ((string< (symbol-name b) (symbol-name a)) 1)
                            (t 0)))
            ((= ra 2) (or (some (lambda (x y) (let ((o (data-order x y))) (and (/= o 0) o))) a b)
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
    (and (not (eq a b))
         ;; the size is worked out each time it is asked for (terms.lisp): once for each side
         (let ((size-a (term-size a)) (size-b (term-size b)))
           (if (/= size-a size-b)
               (< size-a size-b)
               (minusp (or (nonzero (- (kind a) (kind b)))
                           (nonzero (data-order (name a) (name b)))
                           (nonzero (data-order (types a) (types b)))
                           (loop for p in (parts a) for q in (parts b)
                                 do (cond ((term< p q) (return -1)) ((term< q p) (return 1))))
                           (- (term-id a) (term-id b)))))))))

(defun match-pattern (pattern term bindings)
  "One-way matching. A variable of PATTERN matches any term of its type, the same term at each
of its occurrences. Constants and operators match themselves. Returns the bindings, an alist
from variable to term, or :FAIL."
  (cond ((eq bindings :fail) :fail)
        ((eq :var (term-kind pattern))
         (let ((bound (assoc pattern bindings)))
           (cond (bound (if (eq (cdr bound) term) bindings :fail))
                 ((equal (term-type pattern) (term-type term)) (acons pattern term bindings))
                 (t :fail))))
        ;; a pattern that is not an application has no variables in it: it matches itself only.
        ;; An application is matched argument by argument even when it is the very term in hand,
        ;; because the variables inside it must still be bound.
        ((not (eq :app (term-kind pattern))) (if (eq pattern term) bindings :fail))
        ((not (and (eq :app (term-kind term)) (eq (term-head pattern) (term-head term))))
         :fail)
        (t (loop for p in (term-args pattern) for q in (term-args term)
                 do (setf bindings (match-pattern p q bindings))
                    (when (eq bindings :fail) (return :fail))
                 finally (return bindings)))))

(defstruct (law (:constructor make-law (lhs rhs &optional (grade :observed))))
  "The equation LHS = RHS, with RHS the earlier side under TERM<."
  lhs rhs grade
  certificate)   ; set by CERTIFY-LAW (evidence.lisp)

(defmethod print-object ((law law) stream)
  (format stream "~a = ~a" (law-lhs law) (law-rhs law)))

(defun law-rules (law)
  "The directions in which LAW may rewrite: from a side to the other when the other side has no
variable that the first lacks."
  (let ((l (law-lhs law)) (r (law-rhs law)))
    (append (when (subsetp (term-variables r) (term-variables l)) (list (cons l r)))
            (when (and (eq :app (term-kind r)) (subsetp (term-variables l) (term-variables r)))
              (list (cons r l))))))

(defun rewrite-at-root (term rules)
  "A term earlier than TERM that one instance of a rule gives at the root, or nil."
  (loop for (from . to) in rules
        do (let ((b (match-pattern from term nil)))
             (unless (eq b :fail)
               (let ((new (substitute-term to b)))
                 (when (term< new term) (return new)))))))

(defun rewrite-step (term rules)
  "A term earlier than TERM reached by one instance of a rule, at the root or inside, or nil."
  (or (rewrite-at-root term rules)
      (and (eq :app (term-kind term))
           (loop for arg in (term-args term) for k from 0
                 do (let ((new (rewrite-step arg rules)))
                      (when new
                        (return (app-op-retyped
                                 (term-head term)
                                 (append (subseq (term-args term) 0 k) (list new)
                                         (nthcdr (1+ k) (term-args term)))))))))))

(defun normalize-by-rules (term rules)
  (loop for new = (rewrite-step term rules) while new do (setf term new) finally (return term)))

;;; --- collecting laws during enumeration ---

(defstruct (law-book (:constructor %make-law-book))
  "The laws that enumeration of a bank has found. Every collision is counted. A collision is
kept as a law unless it follows from the laws already kept (FOLLOWS-P): such a collision is an
instance of what is known. (That a kept law rewrites the later side is not enough. On GF(3),
x1 + x1 + x1 = x0 + x0 + x0 has a later side that associativity rewrites, and it follows from no
law about one variable: of the 708 collisions that the weaker test dropped at four leaves, 14
did not follow from the laws kept.)"
  bank grade
  (laws (make-array 64 :adjustable t :fill-pointer 0))
  (rules '())
  (loose '())                   ; the kept laws that give no rewrite rule: neither side has every
                                ; variable of the other, as in x1 + x1 + x1 = x0 + x0 + x0
  table                         ; when every collision is kept: the colliding term -> the class's term
  (collisions 0) (instances 0))

(defun collect-laws (bank &key (grade :observed) every)
  "Record the laws that further enumeration of BANK finds. Returns the law book. With EVERY, each
collision is also kept in a table from the colliding term to the smallest term of its class."
  (let ((book (%make-law-book :bank bank :grade grade
                              :table (and every (make-hash-table :test 'eq)))))
    (setf (bank-on-collision bank)
          (lambda (class op args)
            (incf (law-book-collisions book))
            (let* ((new (app-op op (mapcar #'cls-term args)))
                   (rep (cls-term class))
                   (later (if (term< rep new) new rep))
                   (earlier (if (eq later new) rep new)))
              (when every (setf (gethash new (law-book-table book)) rep))
              (multiple-value-bind (follows a b) (follows-p later earlier book)
                (if follows
                    (incf (law-book-instances book))
                    ;; The law is kept between the two normal forms, the later one first. No
                    ;; older rule rewrites a normal form, so the rule that this law gives is
                    ;; the one that applies to its later side. Kept as the collision stood, a
                    ;; law could be shut out by an older rule that rewrote its later side to
                    ;; some third term, and would then give nothing.
                    (let* ((law (if (term< a b) (make-law b a grade) (make-law a b grade)))
                           (rules (law-rules law)))
                      (vector-push-extend law (law-book-laws book))
                      (if rules
                          (setf (law-book-rules book) (append (law-book-rules book) rules))
                          (push law (law-book-loose book)))))))
            nil))
    book))

(defun instance-of-law-p (law a b)
  "True when the equation A = B is LAW with terms put for its variables, either way round."
  (flet ((matches (x y)
           (let ((bindings (match-pattern (law-lhs law) x nil)))
             (and (not (eq bindings :fail))
                  (not (eq :fail (match-pattern (law-rhs law) y bindings)))))))
    (or (matches a b) (matches b a))))

(defun follows-p (lhs rhs book)
  "True when the laws kept in BOOK give LHS = RHS: their rewrite rules take the two sides to one
term, or to the two sides of a kept law that gives no rule. Returns also the two normal forms."
  (let* ((rules (law-book-rules book))
         (a (normalize-by-rules lhs rules)) (b (normalize-by-rules rhs rules)))
    (values (or (eq a b)
                (and (some (lambda (law) (instance-of-law-p law a b)) (law-book-loose book)) t))
            a b)))

(defun normal-form (term table)
  "TERM rewritten bottom-up by the collisions kept in TABLE, using nothing else. Each argument is
first replaced by its normal form; the resulting term is then either the smallest term of a class,
or a term that enumeration built and found to collide, and the table gives the class's term.
Every collision is one equation, so two terms with one normal form are equal by those equations
and the rule that equals may be replaced inside a term. No column is evaluated."
  (if (eq :app (term-kind term))
      (let ((rebuilt (app-op-retyped (term-head term)
                                     (mapcar (lambda (a) (normal-form a table)) (term-args term)))))
        (or (gethash rebuilt table) rebuilt))
      term))

(defun derivable-p (lhs rhs rules)
  "True when the kept laws rewrite LHS and RHS to one term."
  (eq (normalize-by-rules lhs rules) (normalize-by-rules rhs rules)))

;;; --- what the store itself knows ---

(defun term-class (bank term &optional (memo (make-hash-table :test 'eq)))
  "The class of BANK that TERM falls in, found by evaluating TERM on the bank's space. Nil when
the bank has not reached that column. This is what the store knows without any list of laws:
two terms are equal on the space exactly when they fall in one class."
  (lookup bank (term-column term (bank-space bank) (bank-leaves bank) memo) (term-type term)))
