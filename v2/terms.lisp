(in-package #:lisploop2)

;;; Terms.
;;;
;;; A term is an operator applied to terms, or a leaf. Terms are stored once each (hash-consed),
;;; so a term is a node in a shared graph, and two terms are the same term exactly when they are
;;; EQ. A term has no rows. Evaluated over a space, it denotes a column (plan section 5.2).
;;;
;;; A term has no cost of its own either. What it costs depends on the prices of operators and of
;;; constants that are in force, and TERM-SIZE reads it off the term under those. So a term
;;; written under one set of prices is the same term under another, and only its size differs.
;;; (Until the owner's ruling of 2 December 2026 the size was kept in the term and the price was
;;; part of its key.)
;;;
;;; Kinds:
;;;   :var    a named variable; HEAD is its name. A leaf that names a column of a space.
;;;   :const  a constant; HEAD is its value
;;;   :app    an operator applied to arguments; HEAD is the OP, ARGS the argument terms
;;;   :lam    a function; HEAD is the list of its parameters (terms of kind :var), ARGS its one body
;;;   :hole   an unknown to be filled; HEAD is its name. Requirements are terms with holes (5.6).

(defstruct (term (:constructor %make-term))
  (id 0 :type fixnum)
  kind head args type)

;;; The table that stores each term once belongs to the kernel in force (kernel.lisp, which
;;; says why it holds its terms weakly and has a hash function of its own).

(defun intern-term (key kind head args type)
  (or (gethash key (kernel-terms *kernel*))
      (setf (gethash key (kernel-terms *kernel*))
            (%make-term :id (incf (kernel-term-count *kernel*)) :kind kind :head head :args args :type type))))

(defun nodes (cost)
  "COST for printing: a whole number of nodes as an integer, and any other cost as it is."
  (if (and (realp cost) (< (abs cost) 1d15) (= cost (ffloor cost))) (round cost) cost))

(defun compact-terms ()
  "Collect garbage, and rebuild the term table at the size of the terms still referred to. A
table that has once held millions of terms keeps that capacity after they are dropped, and the
collector walks a weak table at its full capacity on every collection."
  (sb-ext:gc :full t)
  (let ((fresh (make-term-table)))
    (maphash (lambda (key term) (setf (gethash key fresh) term)) (kernel-terms *kernel*))
    (setf (kernel-terms *kernel*) fresh)
    (hash-table-count fresh)))

(defun var (name type) (intern-term (list :var name type) :var name nil type))
;;; The constants in scope, and what each one counts for. An entry is a value, which counts
;;; for one node, or (value . size). A constant that counts for more than one node enters a
;;; bank when the enumeration reaches that size (store.lisp), so it is tried after everything
;;; smaller, and a term that uses it is that much larger. This is the price of a constant in
;;; the units of the size-order rule. Measured (gates/constants.lisp, and the README): with 2
;;; at one node, a special case on the number 2 is smaller than the right program for several
;;; library tasks, and they return impostors.
(defvar *constants* '((:int 0 1)) "The constants in scope: an alist from type to entries.")

(defun constant-entry-value (entry) (if (consp entry) (car entry) entry))
(defun constant-entry-size (entry) (if (consp entry) (cdr entry) 1))

(defun integer-code-bits (n)
  "The bits of the integer N in the code for terms: the Elias-delta code of its place among the
integers, as codec.lisp writes it (EMIT-POSITIVE of SIGNED-CODE). 0 takes 1 bit, 1 and -1 take 4,
2 and 3 take 5, 4 to 7 take 8. A test holds the two to one count."
  (let* ((place (if (minusp n) (* -2 n) (1+ (* 2 n))))
         (width (integer-length place)) (length-width (integer-length width)))
    (+ (1- length-width) length-width (1- width))))

(defun constant-size (value type)
  "The nodes that the constant VALUE counts for. A constant listed in *CONSTANTS* counts what its
entry says. An integer that is not listed is not one the enumeration tries: a route read it off
the rows (the decode row), or a program read from a file holds it. It is priced by the bits of
its code: one node for as many bits as the constant 1 takes, and never less than one node. So -1
counts 1 node, 2 and 3 count 1.25, 4 to 7 count 2, and 100 counts 3.5. The owner ruled this on
2 December 2026, until evidence says otherwise. Any other constant counts one node."
  (let ((entry (find value (cdr (assoc type *constants* :test #'equal))
                     :key #'constant-entry-value :test #'equalp)))
    (cond (entry (as-cost (constant-entry-size entry)))
          ((and (eq type :int) (integerp value))
           (as-cost (max 1 (/ (integer-code-bits value) (integer-code-bits 1)))))
          (t 1d0))))

(defun const (value type)
  (unless (value-of-type-p value type)
    (error "Invalid literal ~s for ~s" value type))
  ;; Re-reading a named function may allocate a fresh strictness
  ;; wrapper around the same operator. The wrapper is immaterial.
  (let ((key (or (and (fn-type-p type) (fnval-operator value)) value)))
    (intern-term (list :const key type) :const value nil type)))
(defun hole (name type) (intern-term (list :hole name type) :hole name nil type))

(defun app-op (op args)
  "The term that applies the operator OP to the terms ARGS, whose types must be OP's."
  (intern-term (list* :app (op-id op) (mapcar #'term-id args)) :app op args (op-res op)))

(defun app (name &rest args)
  "The term that applies the operator named NAME to ARGS, at their types."
  (app-op (find-op name (mapcar #'term-type args)) args))

(defun lam (params body)
  "The function of the variables PARAMS whose value is BODY. The binder adds no size of its own."
  (intern-term (list* :lam (term-id body) (mapcar #'term-id params)) :lam params (list body)
               (fn-type (mapcar #'term-type params) (term-type body))))

(defun tree-size-of-code (x)
  "Number of atoms in an external program, including the list terminators."
  (if (consp x) (+ (tree-size-of-code (car x)) (tree-size-of-code (cdr x))) 1))

(defun term-size (term)
  "The cost of TERM under the prices in force: the sum of the prices of its nodes. An operator
costs its price (PRICE), a constant what CONSTANT-SIZE says, a variable or a hole one node, and a
binder nothing. A sub-term that occurs twice is counted twice."
  (ecase (term-kind term)
    ((:var :hole) 1d0)
    (:const (constant-size (term-head term) (term-type term)))
    (:lam (term-size (first (term-args term))))
    (:app (+ (price (op-name (term-head term)))
             (loop for a in (term-args term) sum (term-size a))))))

(defun true () (const t :bool))
(defun false () (const nil :bool))

(defun term-body (term) (first (term-args term)))

;;; In addition to direct calls a program may carry a named operator as
;;; a value, including inside a tuple or sequence. A function supplied
;;; as input need not be a literal. See "When a constant can call code"
;;; in docs/v2_reflective_search.md.
(defun literal-operator (value type)
  (let ((op (fnval-operator value)))
    (unless (and op (eq (op-name op) (fnval-name value)) (value-of-type-p value type))
      (error "Expected a named operator of type ~s" type))
    op))

(defun term-definitions (term &key direct)
  "Precise overloads in TERM. By default include compiled dependencies."
  (let ((seen nil))
    (labels ((note (op)
               (let ((def (op-def op)))
                 (pushnew def seen)
                 (unless direct (dolist (dep (opdef-requires def)) (pushnew dep seen)))))
             (literal (value type)
               (case (type-kind type)
                 (:fn (note (literal-operator value type)))
                 (:tuple (mapc #'literal value (rest type)))
                 (:seq (map nil (lambda (v) (literal v (second type))) value))
                 (:term (walk value))))
             (walk (tm)
               (case (term-kind tm)
                 (:app (note (term-head tm)))
                 (:const (literal (term-head tm) (term-type tm))))
               (mapc #'walk (term-args tm))))
      (walk term))
    seen))

(defun term-in-scope-p (term)
  ;; IN-SCOPE-P validates each head and its complete implementation.
  (every #'in-scope-p (term-definitions term :direct t)))

;;; Two other sizes of a term, beside the count of its nodes as a tree (TERM-SIZE). A term is
;;; stored once, so a sub-term that occurs twice in a term is one object, and the term is a
;;; graph. (if (< a b) a b) has four nodes beyond a and b as a tree counts them, and two as a
;;; graph, because a and b each occur twice.

(defun term-dag-size (term)
  "The number of distinct sub-terms of TERM: its size when a sub-term that occurs more than once
is counted once. A binder adds nothing, as in TERM-SIZE."
  (let ((seen (make-hash-table :test 'eq)) (count 0))
    (labels ((walk (term)
               (unless (gethash term seen)
                 (setf (gethash term seen) t)
                 (unless (eq :lam (term-kind term)) (incf count))
                 (when (member (term-kind term) '(:app :lam)) (mapc #'walk (term-args term))))))
      (walk term))
    count))

(defun term-path-size (term)
  "The most distinct sub-terms that one evaluation of TERM computes. It is TERM-DAG-SIZE, except
that a conditional computes its guard and one of its branches: the one that adds more is counted."
  (labels ((nodes (term)
             (case (term-kind term)
               (:lam (nodes (term-body term)))
               (:app (let ((args (term-args term)))
                       (cons term
                             (if (eq 'if (op-name (term-head term)))
                                 (let* ((guard (nodes (first args)))
                                        (a (union guard (nodes (second args))))
                                        (b (union guard (nodes (third args)))))
                                   (if (>= (length a) (length b)) a b))
                                 (reduce #'union (mapcar #'nodes args) :initial-value '())))))
               (t (list term)))))
    (length (nodes term))))

(defun term-variables (term)
  "The free variables of TERM, each once, in order of first appearance."
  (let ((seen '()))
    (labels ((walk (term bound)
               (ecase (term-kind term)
                 (:var (unless (or (member term bound) (member term seen)) (push term seen)))
                 ((:const :hole))
                 (:app (dolist (a (term-args term)) (walk a bound)))
                 (:lam (walk (term-body term) (append (term-head term) bound))))))
      (walk term nil))
    (nreverse seen)))

(defun term-holes (term)
  (let ((seen '()))
    (labels ((walk (term)
               (case (term-kind term)
                 (:hole (pushnew term seen))
                 ((:app :lam) (mapc #'walk (term-args term))))))
      (walk term))
    (nreverse seen)))

(defun app-op-retyped (op args)
  "Apply the operator named as OP is to ARGS. The types of ARGS may differ from OP's after a
substitution, so the operator is looked up again."
  (if (every (lambda (a type) (equal (term-type a) type)) args (op-args op))
      (app-op op args)
      (apply #'app (op-name op) args)))

(defun substitute-term (term replacements)
  "TERM with each leaf that appears as a key of the alist REPLACEMENTS replaced by its value."
  (labels ((walk (term)
             (let ((hit (assoc term replacements)))
               (cond (hit (cdr hit))
                     ((eq :app (term-kind term))
                      (app-op-retyped (term-head term) (mapcar #'walk (term-args term))))
                     ((eq :lam (term-kind term))
                      (lam (term-head term) (walk (term-body term))))
                     (t term)))))
    (walk term)))

;;; --- terms as s-expressions ---
;;;
;;; Written form: an integer for a numeric constant, TRUE and FALSE, (seq v1 v2 ...) for a
;;; constant sequence, a symbol for a variable, ?name for a hole, (lambda (p1 p2) body),
;;; (operator arg ...), and (quote term) for a term that is a constant.
;;; An input sharing a Boolean literal's name is written (:var true) or
;;; (:var false). The unescaped literals keep their usual meaning.

(defun value->sexp (value type)
  (case (type-kind type)
    (:bool (if value 'true 'false))
    (:seq (cons 'seq (map 'list (lambda (v) (value->sexp v (second type))) value)))
    (:tuple (cons 'tuple (mapcar #'value->sexp value (rest type))))
    (:fn (list :fn (op-name (literal-operator value type)) type))
    (:term (list 'quote (term->sexp value)))
    (t value)))

(declaim (ftype function primitive-fnval))

(defun sexp->value (sexp type)
  "The value of TYPE that VALUE->SEXP writes. Only named functions can be read."
  (flet ((bad () (error "~s is not written as a value of type ~s" sexp type)))
    (case (type-kind type)
      (:bool (cond ((eq sexp 'true) t) ((eq sexp 'false) nil) (t (bad))))
      (:seq (unless (and (consp sexp) (eq 'seq (first sexp))) (bad))
            (map 'simple-vector (lambda (s) (sexp->value s (second type))) (rest sexp)))
      (:tuple (unless (and (consp sexp) (eq 'tuple (first sexp))
                           (= (length (rest sexp)) (length (rest type))))
                (bad))
              (mapcar #'sexp->value (rest sexp) (rest type)))
      (:fn (unless (and (consp sexp) (eq (car sexp) :fn) (= 3 (length sexp))
                        (equal type (third sexp))) (bad))
           (let ((value (apply #'primitive-fnval (second sexp) (second type))))
             (literal-operator value type)
             value))
      ((:int :gf) (if (integerp sexp) sexp (bad)))
      (t (bad)))))

(defun term->sexp (term)
  (ecase (term-kind term)
    (:var (if (member (term-head term) '(true false))
              (list :var (term-head term)) (term-head term)))
    (:hole (term-head term))
    (:const (value->sexp (term-head term) (term-type term)))
    (:lam `(lambda ,(mapcar #'term-head (term-head term)) ,(term->sexp (term-body term))))
    (:app (cons (op-name (term-head term)) (mapcar #'term->sexp (term-args term))))))

(defmethod print-object ((term term) stream)
  (let ((*print-case* :downcase) (*package* (find-package '#:lisploop2)))
    (format stream "~s" (term->sexp term))))

(defun deferred-argument-p (sexp)
  "True for a written argument whose type cannot be read off it alone: a numeric literal, which
may belong to the integers or to a field, a lambda, whose parameters have no written types, and
a constant sequence, whose elements may be of any type."
  (or (integerp sexp) (and (consp sexp) (member (first sexp) '(lambda seq)) t)))

(defun ground-type-p (pattern)
  (cond ((type-variable-p pattern) nil)
        ((atom pattern) t)
        (t (every #'ground-type-p pattern))))

(defun partial-substitute (pattern bindings)
  "PATTERN with the type variables that BINDINGS knows replaced, and the others left in place."
  (cond ((type-variable-p pattern)
         (let ((bound (assoc pattern bindings))) (if bound (cdr bound) pattern)))
        ((atom pattern) pattern)
        (t (mapcar (lambda (p) (partial-substitute p bindings)) pattern))))

(defun parse-identifier (name env &optional expected allow-hole)
  (let ((bound (assoc name env)))
    (cond (bound (var name (cdr bound)))
          ((and allow-hole (type-variable-p name))
           (unless (and expected (ground-type-p expected))
             (error "A hole needs a known type: ~a" name))
           (hole name expected))
          (t (error "Unbound variable ~a" name)))))

(defun parse-term (sexp env &optional expected)
  "The term written as SEXP. ENV is an alist from variable names to types. EXPECTED, when given,
is the type the term should have, possibly with type variables left in it; it decides the type
of a numeric literal and the parameter types of a lambda."
  (cond ((integerp sexp)
         (const sexp (if (and expected (ground-type-p expected) (numeric-type-p expected))
                         expected :int)))
        ((eq sexp 'true) (true))
        ((eq sexp 'false) (false))
        ((symbolp sexp) (parse-identifier sexp env expected t))
        ((eq :fn (first sexp))
         (let ((type (third sexp)))
           (unless (and (fn-type-p type) (= 3 (length type)) (ground-type-p type))
             (error "Expected a concrete function type"))
           (const (sexp->value sexp type) type)))
        ((eq :var (first sexp))
         (destructuring-bind (name) (rest sexp)
           (parse-identifier name env)))
        ((eq 'seq (first sexp))
         ;; a constant sequence, at the type its context expects, or of integers when none is known
         (let ((type (if (and expected (seq-type-p expected) (ground-type-p expected))
                         expected (seq-of :int))))
           (const (sexp->value sexp type) type)))
        ((eq 'lambda (first sexp))
         (destructuring-bind (params body) (rest sexp)
           (unless (and expected (fn-type-p expected) (ground-type-p (second expected))
                        (= (length params) (length (second expected))))
             (error "The parameter types of ~s are not determined by its context" sexp))
           (let ((vars (mapcar #'var params (second expected))))
             (lam vars (parse-term body (append (mapcar #'cons params (second expected)) env)
                                   (third expected))))))
        (t (parse-application sexp env expected))))

(defun parse-application (sexp env expected)
  (let* ((name (first sexp)) (written (rest sexp)) (n (length written)) (failures '())
         (defs (or (gethash name (kernel-opdefs *kernel*)) (error "Unknown operator ~a in ~s" name sexp))))
    (dolist (def (remove n defs :test-not #'= :key (lambda (d) (length (opdef-args d)))))
      (handler-case
          (let ((bindings (and expected
                               (let ((b (match-partial (opdef-res def) expected nil)))
                                 (if (eq b :fail) (error "result type mismatch") b))))
                (args (make-list n)))
            ;; arguments whose type can be read off them first, then the deferred ones
            (dolist (deferred '(nil t))
              (loop for w in written for pattern in (opdef-args def) for k from 0
                    when (eq deferred (and (deferred-argument-p w) t))
                      do (let ((arg (parse-term w env (partial-substitute pattern bindings))))
                           (setf bindings (match-type pattern (term-type arg) bindings))
                           (if (eq bindings :fail) (error "argument type mismatch"))
                           (setf (nth k args) arg))))
            (return-from parse-application
              (app-op (find-op name (mapcar #'term-type args)) args)))
        (error (e) (push e failures))))
    (error "Cannot type ~s~@[: ~a~]" sexp (first failures))))

(defun match-partial (pattern type bindings)
  "Like MATCH-TYPE, but TYPE may itself contain type variables, which match anything."
  (cond ((eq bindings :fail) :fail)
        ((type-variable-p type) bindings)
        ((type-variable-p pattern)
         (if (ground-type-p type) (match-type pattern type bindings) bindings))
        ((atom pattern) (if (eq pattern type) bindings :fail))
        ((or (atom type) (/= (length pattern) (length type))) :fail)
        (t (reduce (lambda (b pq) (match-partial (car pq) (cdr pq) b))
                   (mapcar #'cons pattern type) :initial-value bindings))))
