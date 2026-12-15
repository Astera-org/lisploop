(in-package #:lisploop2)

;;; Operators.
;;;
;;; An operator definition (OPDEF) has a name, a signature that may contain type variables, and a
;;; way to make its cell function once the type variables are known. An operator (OP) is a
;;; definition at one concrete signature: + on :int and + on (:gf 3) are two operators.
;;;
;;; A cell function works on single cells. The store applies it down a column, and the evaluator
;;; applies it at one node. A strict operator's function sees only values: if any argument is a
;;; status, the result is the first such status and the function is not called. IF and TRY are the
;;; two operators that are not strict.
;;;
;;; The primitives are those of v1 (+ * - / mod < = if), the six that build sequences and take
;;; them apart (plan section 7.1, change 3), and TRY and CALL. A primitive may encode the shape of
;;; a container, never the content of a domain.

(defvar *spent* 0
  "Work spent inside cell functions beyond the one unit per application that the caller charges:
the work of the functions a higher-order operator calls, and of a library function's body.")
(declaim (type fixnum *spent*))

(defvar *fuel* most-positive-fixnum
  "The value of *SPENT* past which an evaluation is cut off and yields the out-of-fuel cell.")
(declaim (type fixnum *fuel*))

(defvar *cell-fuel* 100000
  "The fuel for one cell when a bank evaluates a candidate by column. A cell that would cost more
is the out-of-fuel cell. Without a limit, a library function that takes a length, applied to a
large product, ran until the heap was exhausted.")
(declaim (type fixnum *cell-fuel*))

(defstruct opdef
  name     ; a symbol
  args     ; list of type patterns
  res      ; type pattern
  maker    ; function of the type bindings, returning the cell function
  strict   ; true when a status argument is passed through without calling the cell function
  library  ; true for a definition that is in scope only while its name is in *LIBRARY*
  requires  ; immutable transitive set of overloads closed over by compiled bodies
  instance-p) ; can check a typing derivation against exactly the body compiled here

(defstruct (op (:constructor %make-op))
  id name args res fn (arity 0 :type fixnum) strict def)

(defmethod print-object ((op op) stream)
  (format stream "#<op ~a ~a -> ~a>" (op-name op) (op-args op) (op-res op)))

;;; The definitions, and the operators made from them, are tables of the kernel in force
;;; (kernel.lisp): OPDEFS from a name to its definitions, one per overload, and OPS from a name
;;; with concrete argument types to the operator.

(defun definition-version (name)
  "How many times the operator NAME has been defined. Evidence about a statement records the
versions it was checked under, and lapses when one of them changes (evidence.lisp)."
  (gethash name (kernel-versions *kernel*) 0))

;;; The library in scope. A definition entered from a solved task stays in the table above after
;;; the search that made it, and a task may have the name of a primitive: the spec SCAN of the
;;; ladder defines a second operator under the name of the primitive SCAN. So such a definition
;;; is marked, and a bank takes it only while its name is in the library. Without the mark, a
;;; search saw the functions that an earlier search in the same process had defined.
(defvar *library* '() "Names of the library functions in scope, oldest first.")
(defvar *use-replay* t
  "When true, 1-task whole-solution (:ORIGIN :REPLAY) entries in *LIBRARY* remain in scope; binding NIL
isolates structural reflection from Step-1 replay (docs/coarsening_physics_and_biology.md §4.1-§4.2).")

(defstruct entry
  name
  params      ; list of (name type)
  returns     ; the result type
  program     ; the defining term, as written
  origin      ; :found for a function that a search returned (:landmark, :replay for reflected entries)
  work        ; the cells the search spent
  evidence    ; the bits by which the program beat the best description without it
  note        ; anything the maker of the entry wants kept with it, such as a held-out score
  ;; Dual-representation & Stage 3 scope-guard runtime slots (docs/coarsening_physics_and_biology.md §4.2-§4.4):
  ast         ; (kernel . parsed-term) cache for backward AST fiber pullbacks (Stage 2)
  definition  ; exact overload installed by DEFINE-ENTRY
  (deps '())  ; transitive library operator names, for ablation of a whole dependency cone
  probe       ; closed function argument observed at one supporting application (optional)
  guard       ; optional synthesized Boolean scope-guard S-expression on :PROBLEMS (Stage 3)
  guard-source ; :support (observational), :fit (predicted use), :savings (paired measurements)
  guard-words  ; exact vocabulary of a guard that reads word bits, or NIL
  guard-fn)   ; compiled native scope-guard closure, or nil

(defun fork-entry (entry)
  "Copy the mutable data of a library definition. Compiled functions are immutable,
but ASTs, guard annotations and support lists belong to the kernel that uses them."
  (let ((copy (copy-entry entry)))
    (setf (entry-ast copy) nil
          (entry-deps copy) (copy-list (entry-deps entry))
          (entry-work copy) (copy-tree (entry-work entry))
          (entry-note copy) (copy-tree (entry-note entry))
          (entry-params copy) (copy-tree (entry-params entry))
          (entry-returns copy) (copy-tree (entry-returns entry))
          (entry-program copy) (copy-tree (entry-program entry))
          (entry-probe copy) (copy-tree (entry-probe entry))
          (entry-guard-words copy) (copy-tree (entry-guard-words entry))
          (entry-guard copy) (copy-tree (entry-guard entry)))
    copy))

(defun ground-entry-p (entry)
  "The ground probe and inverse spaces have no function-valued inputs."
  (or (null entry)
      (and (not (eq (entry-origin entry) :replay))
           (not (fn-type-p (entry-returns entry)))
           (notany (lambda (spec) (fn-type-p (second spec))) (entry-params entry)))))

(defun current-definition-p (def)
  (member def (gethash (opdef-name def) (kernel-opdefs *kernel*))))

;;; A caller may use a helper internally without offering the helper
;;; as a search operator. Keep its exact definition private. A private
;;; name never re-enters *LIBRARY* or passes a direct occurrence test.
;;; See "Which definitions should the solver be allowed to call directly?"
;;; in docs/v2_reflective_search/protocol.md.
(defstruct library-interface owner generation definitions)
(defvar *library-interface* nil)

(defun compiled-imports ()
  (when (and *library-interface*
             (eq *kernel* (library-interface-owner *library-interface*))
             (= (kernel-generation *kernel*) (library-interface-generation *library-interface*)))
    (library-interface-definitions *library-interface*)))

(defun accessible-dependencies-p (names)
  (or (subsetp names *library*)
      (let ((imports (compiled-imports)))
        (and imports
             (every (lambda (name) (or (member name *library*) (assoc name imports))) names)))))

(defun definition-enabled-p (def &optional imported)
  (let ((name (opdef-name def)))
    (and (current-definition-p def)
         (or (not (opdef-library def))
             (and (let ((item (assoc name (compiled-imports))))
                    (if item (and imported (eq def (cdr item))) (member name *library*)))
                  (let ((entry (gethash name (kernel-library-entries *kernel*))))
                    (or (null entry)
                        (and (eq def (entry-definition entry))
                             (accessible-dependencies-p (entry-deps entry))
                             (or *use-replay* (not (eq :replay (entry-origin entry))))))))))))

(defun in-scope-p (def)
  ;; The owner must be independently visible. OPDEF-REQUIRES is
  ;; transitive, with overload identity preserved at compilation.
  (and (definition-enabled-p def)
       (every (lambda (dep) (definition-enabled-p dep (opdef-library def)))
              (opdef-requires def))))

(defun active-library ()
  "Give special routes, prices and memoization the same scope as OP-INSTANCES."
  (remove-if-not
   (lambda (name)
     (let ((entry (gethash name (kernel-library-entries *kernel*))))
       (if entry (in-scope-p (entry-definition entry))
           (some #'in-scope-p (gethash name (kernel-opdefs *kernel*))))))
   *library*))

(defun call-with-private-definitions (names ledger fn)
  "Run FN in the current library with NAMES private to compiled bodies.
Call after any omissions. Never grant a missing or disabled definition."
  (when (null names) (return-from call-with-private-definitions (funcall fn)))
  (let ((imports (compiled-imports)) (active (active-library)))
    (charge ledger :interface (+ (length *library*) (length names)))
    (dolist (name names)
      (let* ((entry (gethash name (kernel-library-entries *kernel*)))
             (def (and entry (entry-definition entry))))
        (unless (and def (opdef-library def) (member name active))
          (error "Cannot make unavailable entry ~S private." name))
        (charge ledger :interface (1+ (length (opdef-requires def))))
        (pushnew (cons name def) imports :key #'car)))
    (let ((*library* (remove-if (lambda (n) (assoc n imports)) active))
          (*library-interface* (make-library-interface
                             :owner *kernel* :generation (kernel-generation *kernel*) :definitions imports)))
      (funcall fn))))

(defun define-op (name args res maker &key (strict t) library requires instance-p)
  (let ((def (make-opdef :name name :args args :res res :maker maker :strict strict
                         :library library :requires requires :instance-p instance-p)))
    (incf (kernel-generation *kernel*))
    (clrhash (kernel-problem-memo *kernel*))
    (incf (gethash name (kernel-versions *kernel*) 0))
    ;; A redefinition replaces the overload with the same signature, and drops its instances.
    ;; The instances of the other overloads of the name stay: a new overload is tried after the
    ;; ones already there, so it changes nothing that they define, and a term built on one of
    ;; them before is still the term that is built on it after.
    (let ((replaced (remove-if-not (lambda (d) (equal (opdef-args d) args)) (gethash name (kernel-opdefs *kernel*)))))
      (setf (gethash name (kernel-opdefs *kernel*))
            (append (remove-if (lambda (d) (member d replaced)) (gethash name (kernel-opdefs *kernel*)))
                    (list def)))
      (maphash (lambda (key op) (when (member (op-def op) replaced) (remhash key (kernel-ops *kernel*)))) (kernel-ops *kernel*)))
    def))

;;; --- prices ---
;;;
;;; The size of a term is the sum of the prices of its nodes. Every node costs one unless a
;;; price says otherwise: an operator by its name here, a constant in *CONSTANTS* (terms.lisp).
;;; A cost is a double-float. A price is snapped, when it is given, to a grid of 2^-20 of a
;;; node. Every cost is then a binary fraction, and sums and differences of costs are exact in
;;; floating point, so two ways of reaching the same cost reach the same number and the levels
;;; of the enumeration do not split by rounding. The store enumerates terms in order of cost.
(defvar *prices* '() "The price of an operator in nodes, by name: an alist. Not listed: one.")

(defun as-cost (x)
  "X as a cost: the nearest double-float on the grid of 2^-20."
  (/ (fround (* (float x 1d0) 1048576d0)) 1048576d0))

(defun price (name)
  (if (null *prices*)
      1d0
      (let ((entry (assoc name *prices*)))
        (if entry (as-cost (cdr entry)) 1d0))))

(defun find-op (name arg-types &optional (errorp t))
  "The operator NAME at the concrete argument types ARG-TYPES."
  (or (gethash (cons name arg-types) (kernel-ops *kernel*))
      (dolist (def (gethash name (kernel-opdefs *kernel*)))
        (when (= (length arg-types) (length (opdef-args def)))
          (let ((bindings (match-type (opdef-args def) arg-types nil)))
            (unless (eq bindings :fail)
              (return (setf (gethash (cons name arg-types) (kernel-ops *kernel*))
                            (%make-op :id (incf (kernel-op-count *kernel*)) :name name :args arg-types
                                      :res (substitute-type (opdef-res def) bindings)
                                      :fn (funcall (opdef-maker def) bindings)
                                      :arity (length arg-types)
                                      :strict (opdef-strict def) :def def)))))))
      (and errorp (error "No operator ~a at argument types ~s" name arg-types))))

(defun bounded-result-depth-p (def)
  ;; The bare fixed point is finite if a return type can never nest a
  ;; type variable more deeply than it already occurs in an argument.
  ;; Fixed parts of the signature contribute only a constant depth.
  (labels ((present (v tp n)
             (if (consp tp)
                 (some (lambda (part) (present v part (1- n))) tp)
                 (and (eq tp v) (<= n 0))))
           (safe (tp n)
             (cond ((consp tp) (every (lambda (part) (safe part (1+ n))) tp))
                   ((type-variable-p tp) (present tp (opdef-args def) (1+ n)))
                   (t t))))
    (safe (opdef-res def) 0)))

(defun map-op-inputs (def types visit bound sizes ledger)
  ;; Each argument needs at least one node. SIZES can improve while
  ;; closing the type graph, so a cheaper derivation requests a new pass.
  (labels ((extend (patterns bindings chosen cost)
             (if (null patterns)
                 (funcall visit (reverse chosen) cost)
                 (dolist (type types)
                   (when ledger (charge ledger :signature))
                   (let ((b (match-type (first patterns) type bindings))
                         (next (if bound (+ cost (gethash type sizes)) 0)))
                     (unless (or (eq b :fail) (and bound (> (+ next (length (rest patterns))) bound)))
                       (extend (rest patterns) b (cons type chosen) next)))))))
    (when (or (null bound) (plusp bound))
      (extend (opdef-args def) nil nil 1))))

(defun op-instances (names types &key bound ledger)
  "Close the operator signatures over TYPES. BOUND limits the number of
nodes, treating each initial type as a leaf. Use it for type constructors
such as TUPLE which could otherwise generate infinitely many types."
  (let ((types (copy-list types)) (found nil) (changed t)
        (sizes (when bound (make-hash-table :test 'equal))))
    (when sizes (dolist (tp types) (setf (gethash tp sizes) 1)))
    (loop while changed do
      (setf changed nil)
      (dolist (name names)
        (dolist (def (or (gethash name (kernel-opdefs *kernel*)) (error "Unknown operator ~a" name)))
          (when (in-scope-p def)
            (unless (or bound (bounded-result-depth-p def))
              (error "Supply a node bound when closing types under ~a" name))
            (flet ((add (inputs cost)
                     (let* ((op (find-op name inputs)) (tp (op-res op)))
                       ;; An earlier polymorphic overload can shadow DEF.
                       (when (eq def (op-def op))
                         (pushnew op found)
                         (cond ((not (member tp types :test #'equal))
                                (setf types (append types (list tp)) changed t)
                                (when sizes (setf (gethash tp sizes) cost)))
                               ((and sizes (< cost (gethash tp sizes)))
                                (setf (gethash tp sizes) cost changed t)))))))
              (map-op-inputs def types #'add bound sizes ledger))))))
    ;; Preserve name order, then order of first discovery.
    (stable-sort (reverse found) #'< :key (lambda (op) (position (op-name op) names)))))

(defmacro defop (name (&rest args) res (&rest lambda-list) &body body)
  "Define a strict operator whose cell function does not depend on the type bindings."
  `(define-op ',name ',args ',res
     (lambda (bindings) (declare (ignore bindings)) (lambda ,lambda-list ,@body))))

;;; --- arithmetic ---

(defun modular-inverse (a p)
  "The inverse of A modulo the prime P, for A not divisible by P."
  (let ((r0 p) (r1 (mod a p)) (s0 0) (s1 1))
    (loop until (zerop r1)
          do (let ((q (floor r0 r1)))
               (psetf r0 r1 r1 (- r0 (* q r1)))
               (psetf s0 s1 s1 (- s0 (* q s1)))))
    (mod s0 p)))

(defun field-modulus (type)
  "The p of the field type (:gf p), which must be a prime: the integers modulo anything else are
not a field, and division by MODULAR-INVERSE would be wrong there."
  (let ((p (second type)))
    (unless (and (integerp p) (> p 1) (loop for d from 2 to (isqrt p) never (zerop (mod p d))))
      (error "~s is not a field: ~s is not a prime" type p))
    p))

(defun numeric-maker (field-fn &optional (int-fn field-fn))
  "A maker for a two-argument arithmetic operator: INT-FN on the integers, and FIELD-FN followed
by reduction modulo p on the field of p elements."
  (lambda (bindings)
    (let ((type (cdr (assoc '?n bindings))))
      (if (eq type :int)
          int-fn
          (let ((p (field-modulus type)))
            (lambda (a b) (mod (funcall field-fn a b) p)))))))

(defun times (a b)
  "A times B on the integers. Multiplying takes the words of A times the words of B, and a product
that would take more than the fuel that is left is not made: it is the out-of-fuel cell. A step
that squares its accumulator doubles its length at each element, and at one unit a step a fold of
it over 30 elements ran for minutes within the fuel of one cell. No product is charged for its
length, so a search that makes no such product costs what it did."
  (if (> (* (ash (integer-length a) -6) (ash (integer-length b) -6)) (- *fuel* *spent*))
      *fuel-out*
      (* a b)))

(define-op '+ '(?n ?n) '?n (numeric-maker #'+))
(define-op '* '(?n ?n) '?n (numeric-maker #'* #'times))
(define-op '- '(?n ?n) '?n (numeric-maker #'-))

;;; Division on the integers rounds down, as MOD does and as Python's `//` and `%` do, so
;;; a = b * (a / b) + (a mod b) for every a and every b but 0. (v1 truncated, and this kernel did
;;; until the owner's ruling of 2 December 2026.) Division in a field is exact. Division by zero
;;; is a fault in both.
(define-op '/ '(?n ?n) '?n
  (lambda (bindings)
    (let ((type (cdr (assoc '?n bindings))))
      (if (eq type :int)
          (lambda (a b) (if (zerop b) (make-fault '/ (list a b)) (values (floor a b))))
          (let ((p (field-modulus type)))
            (lambda (a b)
              (if (zerop b) (make-fault '/ (list a b)) (mod (* a (modular-inverse b p)) p))))))))

(defop mod (:int :int) :int (a b)
  (if (zerop b) (make-fault 'mod (list a b)) (mod a b)))

(defop < (:int :int) :bool (a b) (< a b))
(defop = (?a ?a) :bool (a b) (cell= a b))

;;; --- the two operators that are not strict ---

(define-op 'if '(:bool ?a ?a) '?a
  (lambda (bindings) (declare (ignore bindings))
    (lambda (g a b) (cond ((status-p g) g) (g a) (t b))))
  :strict nil)

;;; (try e fallback): the value of E, or of FALLBACK where E fails. It lets a guard that was
;;; learned from failures be written in the object language. It applies to faults, not to
;;; running out of fuel (plan section 7.1, change 4).
(define-op 'try '(?a ?a) '?a
  (lambda (bindings) (declare (ignore bindings))
    (lambda (e fallback) (if (fault-p e) fallback e)))
  :strict nil)

;;; --- sequences: three that take them apart, three that build them ---

(defop length ((:seq ?a)) :int (s) (length s))

(defop at ((:seq ?a) :int) ?a (s i)
  (if (and (<= 0 i) (< i (length s))) (svref s i) (make-fault 'at (list s i))))

(defun apply-fn (f &rest args)
  "Apply the function value F. The call itself costs one unit; what F does inside is charged by F."
  (if (> (incf *spent*) *fuel*) *fuel-out* (apply (fnval-fn f) args)))

;;; (tabulate n f): the sequence f(0), f(1), ..., f(n-1).
(defop tabulate (:int (:fn (:int) ?a)) (:seq ?a) (n f)
  (if (minusp n)
      (make-fault 'tabulate (list n))
      ;; built one element at a time, so that a length which no fuel could pay for is never
      ;; allocated: the calls run out of fuel, or fail, first
      (let ((out '()))
        (dotimes (i n (coerce (nreverse out) 'simple-vector))
          (let ((v (apply-fn f i)))
            (when (status-p v) (return v))
            (push v out))))))

;;; (fold init f xs): f(... f(f(init, xs[0]), xs[1]) ..., xs[n-1]).
(defop fold (?b (:fn (?b ?a) ?b) (:seq ?a)) ?b (init f xs)
  (let ((acc init))
    (dotimes (i (length xs) acc)
      (setf acc (apply-fn f acc (svref xs i)))
      (when (status-p acc) (return acc)))))

;;; (scan init f xs): every intermediate value of the accumulator of FOLD, as a sequence.
(defop scan (?b (:fn (?b ?a) ?b) (:seq ?a)) (:seq ?b) (init f xs)
  (let ((acc init) (out (make-array (length xs))))
    (dotimes (i (length xs) out)
      (setf acc (apply-fn f acc (svref xs i)))
      (when (status-p acc) (return acc))
      (setf (svref out i) acc))))

;;; (where n f): the positions i below n at which f(i) is true, in increasing order.
(defop where (:int (:fn (:int) :bool)) (:seq :int) (n f)
  (if (minusp n)
      (make-fault 'where (list n))
      (let ((out '()))
        (dotimes (i n (coerce (nreverse out) 'simple-vector))
          (let ((v (apply-fn f i)))
            (when (status-p v) (return v))
            (when v (push i out)))))))

;;; Pairs. A tuple is built by the tuple row of the refinement table and read with LEFT and RIGHT.
(defop tuple (?a ?b) (:tuple ?a ?b) (a b) (list a b))
(defop left ((:tuple ?a ?b)) ?a (pair) (first pair))
(defop right ((:tuple ?a ?b)) ?b (pair) (second pair))

;;; There was an operator (decode m r) here, which added a residual R to an integer M, or to
;;; every element of a sequence M, in one node. It was removed on 2 December 2026: the decode row
;;; writes its correction with + and TABULATE (synth.lisp, RESIDUAL-PROPOSALS). A library file
;;; written before that, with DECODE in a definition, can no longer be read.

;;; (call f a ...): apply a function-valued input.
(defop call ((:fn (?a) ?r) ?a) ?r (f a) (apply-fn f a))
(defop call ((:fn (?a ?b) ?r) ?a ?b) ?r (f a b) (apply-fn f a b))
(defop call ((:fn (?a ?b ?c) ?r) ?a ?b ?c) ?r (f a b c) (apply-fn f a b c))

;;; Row-permutation-invariant feature schema and Boolean meta-connectives for Stage 3
;;; self-referential scope-guard synthesis on :PROBLEMS (docs/coarsening_physics_and_biology.md §4.4).
(defparameter *guard-word-names*
  (loop for j below 6 append
    (loop for prop in '(same nonzero conserved)
          collect (intern (format nil "W~D-~A" j prop) '#:lisploop2))))

(defparameter *guard-feature-names*
  (append '(ret_int ret_bool ret_seq has_seq two_seqs has_int
            same_len nonneg_seq has_zero m_defined m_nonconst m_in_bounds)
          *guard-word-names*))

(defop both (:bool :bool) :bool (a b) (and a b))
(defop either (:bool :bool) :bool (a b) (or a b))
(defop not_b (:bool) :bool (a) (not a))
