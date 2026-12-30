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
(defvar *categorical-const-cost* nil
  "When bound to 4-element list (PALETTE-VECTOR NODE-COST ACTIVE-LATE-VECTOR ESORT-PLIST) on a task
of an attested or cold-inferred S_{Sigma\\{b_0}}-categorical dataset, prices dataset-palette symbol
constants outside [-1..1] by log2(|Sigma|) and publishes ACTIVE-LATE-VECTOR + ESORT-PLIST (IRAE.md §14.7).")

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
          ((and *categorical-const-cost* (eq type :int) (integerp value)
                (not (<= -1 value 1)) (find value (first *categorical-const-cost*) :test #'=))
           (second *categorical-const-cost*))
          ((and (or (eq type :int) (numeric-type-variable-p type)) (integerp value))
           (as-cost (max 1 (/ (integer-code-bits value) (integer-code-bits 1)))))
          (t 1d0))))

(defun const (value type) (intern-term (list :const value type) :const value nil type))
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

(defun type-contains-code-p (type)
  "True when TYPE is or contains a :FN or :TERM type whose constant payloads can hold operators."
  (when (consp type)
    (or (member (first type) '(:fn :term) :test #'eq)
        (case (first type)
          ((:seq :fiber) (type-contains-code-p (second type)))
          (:tuple (some #'type-contains-code-p (rest type)))))))

(defun term-definitions (term &key direct)
  "The definitions of the operators that TERM applies (including inside :CONST :FN/:TERM leaves),
each once: the overloads themselves, not their names. Unless DIRECT, with the definitions their
compiled bodies close over (OPDEF-REQUIRES)."
  (let ((seen nil))
    (labels ((record-def (def)
               (when def
                 (pushnew def seen :test #'eq)
                 (unless direct
                   (dolist (dep (opdef-requires def)) (pushnew dep seen :test #'eq)))))
             (walk-val (v)
               (cond ((term-p v) (walk v))
                     ((fnval-p v)
                      (let ((nm (fnval-name v))
                            (tps (fnval-types v)))
                        (cond ((and (symbolp nm) tps)
                               (let ((op (find-op nm tps nil)))
                                 (when op (record-def (op-def op)))))
                              ((and (symbolp nm) (gethash nm (kernel-opdefs *kernel*)))
                               (dolist (d (remove-if-not #'in-scope-p (gethash nm (kernel-opdefs *kernel*))))
                                 (record-def d)))
                              ((and (consp nm) (eq :closure (car nm)) (term-p (cdr nm)))
                               (walk (cdr nm)))
                              ((and (consp nm) (term-p (car nm)))
                               (walk (car nm))
                               (dolist (kv (second nm)) (walk-val (cdr kv)))))))
                     ((simple-vector-p v) (loop for e across v do (walk-val e)))
                     ((consp v) (walk-val (car v)) (walk-val (cdr v)))))
             (walk (tm)
               (case (term-kind tm)
                 (:app (record-def (op-def (term-head tm)))
                       (mapc #'walk (term-args tm)))
                 (:lam (walk (term-body tm)))
                 (:const (when (type-contains-code-p (term-type tm))
                           (walk-val (term-head tm)))))))
      (walk term))
    seen))

(defun term-in-scope-p (term)
  "True when every operator TERM applies is in scope as the definition TERM was built on."
  (every #'in-scope-p (term-definitions term :direct t)))

(defun term-operators (term)
  "The names of the operators that TERM applies (including inside :CONST :FN/:TERM leaves), each once."
  (let ((names '()))
    (labels ((walk-val (v)
               (cond ((term-p v) (walk v))
                     ((fnval-p v)
                      (let ((nm (fnval-name v)))
                        (cond ((and (symbolp nm) (gethash nm (kernel-opdefs *kernel*)))
                               (pushnew nm names :test #'eq))
                              ((and (consp nm) (eq :closure (car nm)) (term-p (cdr nm)))
                               (walk (cdr nm)))
                              ((and (consp nm) (term-p (car nm)))
                               (walk (car nm))
                               (dolist (kv (second nm)) (walk-val (cdr kv)))))))
                     ((simple-vector-p v) (loop for e across v do (walk-val e)))
                     ((consp v) (walk-val (car v)) (walk-val (cdr v)))))
             (walk (term)
               (case (term-kind term)
                 (:app (pushnew (op-name (term-head term)) names :test #'eq)
                       (mapc #'walk (term-args term)))
                 (:lam (walk (term-body term)))
                 (:const (when (type-contains-code-p (term-type term))
                           (walk-val (term-head term)))))))
      (walk term))
    names))

(defun binder-free-p (term)
  "True when TERM holds no lambda. Bound variables are named by their depth, so only such a term
can be put under a new binder as it stands."
  (case (term-kind term)
    (:lam nil)
    (:app (every #'binder-free-p (term-args term)))
    (t t)))

;;; Two other sizes of a term, beside the count of its nodes as a tree (TERM-SIZE). A term is
;;; stored once, so a sub-term that occurs twice in a term is one object, and the term is a
;;; graph. (if (< a b) a b) has four nodes beyond a and b as a tree counts them, and two as a
;;; graph, because a and b each occur twice.

(defun term-node-weight (term)
  "Single-node price of TERM under the operator and constant prices in force (0 for :LAM binders)."
  (ecase (term-kind term)
    ((:var :hole) 1d0)
    (:const (constant-size (term-head term) (term-type term)))
    (:lam 0d0)
    (:app (price (op-name (term-head term))))))

(defun alpha-subterm-dag-key (term &optional bound-syms)
  "Alpha-canonical structural key for TERM under enclosing lexical BOUND-SYMS (innermost first)."
  (ecase (term-kind term)
    (:const (list :c (term-id term)))
    (:hole (list :h (term-id term)))
    (:var (let ((idx (position (term-head term) bound-syms :test #'eq)))
            (if idx (list :bv idx (term-type term)) (list :fv (term-id term)))))
    (:lam (let ((ls (mapcar #'term-head (term-head term))))
            (list :l (mapcar #'term-type (term-head term))
                  (alpha-subterm-dag-key (term-body term) (append ls bound-syms)))))
    (:app (list* :a (op-id (term-head term))
                 (mapcar (lambda (a) (alpha-subterm-dag-key a bound-syms)) (term-args term))))))

(defun term-dag-size (term)
  "The weighted DAG cost of TERM modulo alpha-equivalence: each distinct alpha-canonical sub-term
pays its honest TERM-NODE-WEIGHT (PRICE / CONSTANT-SIZE) once, and binders add nothing."
  (let ((seen (make-hash-table :test 'equal)) (total 0d0))
    (labels ((walk (tm bound-syms)
               (let ((key (alpha-subterm-dag-key tm bound-syms)))
                 (unless (gethash key seen)
                   (setf (gethash key seen) t)
                   (incf total (term-node-weight tm))
                   (case (term-kind tm)
                     (:lam (walk (term-body tm) (append (mapcar #'term-head (term-head tm)) bound-syms)))
                     (:app (dolist (a (term-args tm)) (walk a bound-syms))))))))
      (walk term nil))
    (nodes total)))

(defun term-path-size (term)
  "The greatest weighted alpha-DAG cost computed along a single execution path of TERM: as in
TERM-DAG-SIZE, except a conditional counts its guard together with whichever branch adds more cost."
  (labels ((merge-sets (s1 s2)
             (let ((out s2))
               (dolist (kv s1 out)
                 (unless (assoc (car kv) out :test #'equal)
                   (push kv out)))))
           (set-cost (s)
             (reduce #'+ s :key #'cdr :initial-value 0d0))
           (walk (tm bound-syms)
             (case (term-kind tm)
               (:lam (walk (term-body tm) (append (mapcar #'term-head (term-head tm)) bound-syms)))
               (:app (let* ((entry (cons (alpha-subterm-dag-key tm bound-syms) (term-node-weight tm)))
                            (args (term-args tm)))
                       (merge-sets
                        (list entry)
                        (if (eq 'if (op-name (term-head tm)))
                            (let* ((g (walk (first args) bound-syms))
                                   (a (merge-sets g (walk (second args) bound-syms)))
                                   (b (merge-sets g (walk (third args) bound-syms))))
                              (if (>= (set-cost a) (set-cost b)) a b))
                            (reduce #'merge-sets
                                    (mapcar (lambda (arg) (walk arg bound-syms)) args)
                                    :initial-value '())))))
               (t (list (cons (alpha-subterm-dag-key tm bound-syms) (term-node-weight tm)))))))
    (nodes (reduce #'+ (walk term nil) :key #'cdr :initial-value 0d0))))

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
  (if (equal (mapcar #'term-type args) (op-args op))
      (app-op op args)
      (apply #'app (op-name op) args)))

(defun substitute-term (term replacements)
  "TERM with each leaf that appears as a key of the alist REPLACEMENTS replaced by its value."
  (labels ((walk (term)
             (let ((hit (assoc term replacements)))
               (if hit
                   (cdr hit)
                   (case (term-kind term)
                     (:app (app-op-retyped (term-head term) (mapcar #'walk (term-args term))))
                     (:lam (lam (term-head term) (walk (term-body term))))
                     (t term))))))
    (walk term)))

;;; --- terms as s-expressions ---
;;;
;;; Written form: an integer for a numeric constant, TRUE and FALSE, (seq v1 v2 ...) for a
;;; constant sequence, a symbol for a variable, ?name for a hole, (lambda (p1 p2) body),
;;; (operator arg ...), and (quote term) for a term that is a constant.

(defun value->sexp (value type)
  (case (type-kind type)
    (:bool (if value 'true 'false))
    (:seq (cons 'seq (map 'list (lambda (v) (value->sexp v (second type))) value)))
    (:tuple (cons 'tuple (mapcar #'value->sexp value (rest type))))
    (:fn (fnval-name value))
    (:term (list 'quote (term->sexp value)))
    (t value)))

(defun bad-written-value (sexp type)
  (error "~s is not written as a value of type ~s" sexp type))

(defun sexp->value (sexp type)
  "The value of TYPE that is written SEXP: what VALUE->SEXP writes, read back. A function has no
written form that can be read."
  (or (case (if (numeric-type-variable-p type) :int (type-kind type))
        (:bool (cond ((eq sexp 'true) (return-from sexp->value t))
                     ((eq sexp 'false) (return-from sexp->value nil))))
        (:seq (and (consp sexp) (eq 'seq (first sexp))
                   (map 'simple-vector (lambda (s) (sexp->value s (second type))) (rest sexp))))
        (:tuple (and (consp sexp) (eq 'tuple (first sexp)) (= (length (rest sexp)) (length (rest type)))
                     (return-from sexp->value (mapcar #'sexp->value (rest sexp) (rest type)))))
        ((:int :gf) (and (integerp sexp) (if (gf-type-p type) (mod sexp (second type)) sexp))))
      (bad-written-value sexp type)))

(defun term->sexp (term)
  (ecase (term-kind term)
    (:var (term-head term))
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

(defun argument-parse-stage (sexp)
  "Parse order for TRY-PARSE-OPDEF: concrete terms (0) -> numeric/seq literals (1, defaulting to
:INT / (:SEQ :INT) when unconstrained) -> lambdas (2, so (CALL (LAMBDA (V) ...) 1) types V)."
  (cond ((and (consp sexp) (eq 'lambda (first sexp))) 2)
        ((deferred-argument-p sexp) 1)
        (t 0)))

(defvar *rigid-type-vars* '()
  "Type variables treated as rigid schematic parameters during PARSE-TERM (Contraindication C).")

(defun known-type-p (pattern)
  (subsetp (type-variables pattern) *rigid-type-vars*))

(defun partial-substitute (pattern bindings)
  "PATTERN with the type variables that BINDINGS knows replaced, and the others left in place."
  (substitute-type pattern bindings nil))

(defun freshen-def-types (args res)
  "When *RIGID-TYPE-VARS* is active, freshen DEF's pattern variables so they cannot alias rigid vars."
  (if (null *rigid-type-vars*)
      (values args res)
      (let ((ren (loop for v in (type-variables (cons res args))
                       collect (cons v (make-symbol (symbol-name v))))))
        (values (substitute-type args ren) (substitute-type res ren)))))

(defun parse-lambda-term (sexp env expected)
  (destructuring-bind (params body) (rest sexp)
    (unless (and expected (fn-type-p expected) (known-type-p (second expected))
                 (= (length params) (length (second expected))))
      (error "The parameter types of ~s are not determined by its context" sexp))
    (lam (mapcar #'var params (second expected))
         (parse-term body (append (mapcar #'cons params (second expected)) env) (third expected)))))

(defun parse-symbol-term (sexp env expected)
  (case sexp
    (true (true))
    (false (false))
    (t (let ((bound (assoc sexp env)))
         (cond (bound (var sexp (cdr bound)))
               ((not (type-variable-p sexp)) (error "Unbound variable ~a" sexp))
               ((and expected (known-type-p expected)) (hole sexp expected))
               (t (error "A hole needs a known type: ~a" sexp)))))))

(defun parse-term (sexp env &optional expected)
  "The term written as SEXP. ENV is an alist from variable names to types. EXPECTED, when given,
is the type the term should have, possibly with type variables left in it; it decides the type
of a numeric literal and the parameter types of a lambda."
  (etypecase sexp
    (integer (let ((tp (if (and expected (known-type-p expected)
                                (or (numeric-type-p expected) (numeric-type-variable-p expected)))
                           expected :int)))
               (const (sexp->value sexp tp) tp)))
    (symbol (parse-symbol-term sexp env expected))
    (cons (case (first sexp)
            (seq (let ((type (if (and expected (seq-type-p expected) (known-type-p expected))
                                 expected (seq-of :int))))
                   (const (sexp->value sexp type) type)))
            (lambda (parse-lambda-term sexp env expected))
            (t (parse-application sexp env expected))))))

(defun try-parse-opdef (name def written n env expected)
  (multiple-value-bind (d-args d-res) (freshen-def-types (opdef-args def) (opdef-res def))
    (let ((bindings (and expected
                         (let ((b (match-partial d-res expected nil)))
                           (if (eq b :fail) (error "result type mismatch") b))))
          (args (make-list n)))
      (dolist (stage '(0 1 2))
        (loop for w in written for pattern in d-args for k from 0
              when (= stage (argument-parse-stage w)) do
                (let ((arg (parse-term w env (partial-substitute pattern bindings))))
                  (setf bindings (match-type pattern (term-type arg) bindings))
                  (if (eq bindings :fail) (error "argument type mismatch"))
                  (setf (nth k args) arg))))
      (app-op (find-op name (mapcar #'term-type args)) args))))

(defun parse-application (sexp env expected)
  (let* ((name (first sexp)) (written (rest sexp)) (n (length written)) (failures '())
         (defs (or (gethash name (kernel-opdefs *kernel*)) (error "Unknown operator ~a in ~s" name sexp))))
    (dolist (def (remove n defs :test-not #'= :key (lambda (d) (length (opdef-args d)))))
      (handler-case (return-from parse-application (try-parse-opdef name def written n env expected))
        (error (e) (push e failures))))
    (error "Cannot type ~s~@[: ~a~]" sexp (first failures))))

(defun match-partial (pattern type bindings)
  "Like MATCH-TYPE, but non-rigid type variables in TYPE act as wildcards."
  (when (eq bindings :fail) (return-from match-partial :fail))
  (cond ((and (type-variable-p type) (not (member type *rigid-type-vars*))) bindings)
        ((type-variable-p pattern)
         (if (known-type-p type) (match-type pattern type bindings) bindings))
        ((atom pattern) (if (eq pattern type) bindings :fail))
        ((or (atom type) (/= (length pattern) (length type))) :fail)
        (t (reduce (lambda (b pq) (match-partial (car pq) (cdr pq) b))
                   (mapcar #'cons pattern type) :initial-value bindings))))

(defun instantiate-const-value (val type)
  (case (type-kind type)
    (:gf (mod val (second type)))
    (:seq (map 'simple-vector (lambda (v) (instantiate-const-value v (second type))) val))
    (:tuple (mapcar #'instantiate-const-value val (rest type)))
    (t val)))

(defun instantiate-term-types (term bindings)
  "Rebuild TERM in the current *KERNEL* with type variables specialized via BINDINGS."
  (unless bindings (return-from instantiate-term-types term))
  (ecase (term-kind term)
    (:var (var (term-head term) (partial-substitute (term-type term) bindings)))
    (:hole (hole (term-head term) (partial-substitute (term-type term) bindings)))
    (:const (let ((tp (partial-substitute (term-type term) bindings)))
              (const (instantiate-const-value (term-head term) tp) tp)))
    (:lam (lam (mapcar (lambda (v) (instantiate-term-types v bindings)) (term-head term))
               (instantiate-term-types (term-body term) bindings)))
    (:app (let ((args (mapcar (lambda (a) (instantiate-term-types a bindings)) (term-args term))))
            (app-op (find-op (op-name (term-head term)) (mapcar #'term-type args)) args)))))

(defun reintern-term (term)
  "Intern TERM and all subterms/operators into the current *KERNEL* so per-kernel EQ holds (IRAE.md §10.1 #1)."
  (if (not (term-p term))
      term
      (ecase (term-kind term)
        (:var (var (term-head term) (term-type term)))
        (:hole (hole (term-head term) (term-type term)))
        (:const (const (term-head term) (term-type term)))
        (:lam (lam (mapcar #'reintern-term (term-head term)) (reintern-term (term-body term))))
        (:app (let ((args (mapcar #'reintern-term (term-args term))))
                (app-op (find-op (op-name (term-head term)) (mapcar #'term-type args)) args))))))
