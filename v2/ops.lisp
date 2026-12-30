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
  name      ; a symbol
  args      ; list of type patterns
  res       ; type pattern
  maker     ; function of the type bindings, returning the cell function
  strict    ; true when a status argument is passed through without calling the cell function
  library   ; true for a definition that is in scope only while its name is in *LIBRARY*
  requires  ; the definitions the compiled body closes over, transitively: fixed at definition
  (body :primitive) ; canonical body sexp (or :PRIMITIVE / (:OPAQUE . ver)) for cross-process digests
  (digest 0 :type fixnum)) ; transitive semantic digest (IRAE.md §10.4 #1)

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

(defstruct entry
  name
  params      ; list of (name type)
  returns     ; the result type
  program     ; the defining term, as written
  origin      ; :found for a function that a search returned (:landmark, :hof for reflected entries)
  work        ; the cells the search spent
  evidence    ; the bits by which the program beat the best description without it
  note        ; anything the maker of the entry wants kept with it, such as a held-out score
  ;; Dual-representation & Stage 3 scope-guard runtime slots (docs/coarsening_physics_and_biology.md §4.2-§4.4):
  ast         ; (kernel . parsed-term) cache for backward AST fiber pullbacks (Stage 2)
  definition  ; the overload DEFINE-ENTRY installed for this entry, itself and not its name
  (deps '())  ; names of the library operators the compiled body closes over, transitively
  (seed-types '()) ; concrete (returns . param-types) before rank-1 generalization
  (dataset nil) ; categorical :DATASET provenance symbol when single-domain, or NIL when universal
  (tier :l3)    ; cache tier: :L3 ratified persistent store vs :L2 probationary cohort cache (multilevel_library_audit.md §3.2-3.3)
  (minton-utility 0 :type integer) ; cumulative (saved - spent) Minton cell utility for reversible L3 <-> L2 gating
  guard       ; optional synthesized Boolean scope-guard S-expression on :PROBLEMS (Stage 3)
  guard-fn)   ; compiled native scope-guard closure, or nil

(defmethod print-object ((e entry) stream)
  (format stream "#<entry ~a ~a -> ~a>" (entry-name e) (entry-params e) (entry-returns e)))

(defun fork-entry (entry)
  "A copy of ENTRY that shares no mutable data with it (defect B of docs/v2_integration_audit.md
on branch weekend-astra: a child kernel wrote annotations into its parent's entries).
The compiled guard function is immutable and stays shared. The AST cache, the annotations and
the support lists belong to the kernel that uses them, so the copy gets its own, and its AST is
parsed again on first use in that kernel."
  (let ((copy (copy-entry entry)))
    (setf (entry-ast copy) nil
          (entry-deps copy) (copy-list (entry-deps entry))
          (entry-seed-types copy) (copy-tree (entry-seed-types entry))
          (entry-work copy) (copy-tree (entry-work entry))
          (entry-note copy) (copy-tree (entry-note entry))
          (entry-params copy) (copy-tree (entry-params entry))
          (entry-returns copy) (copy-tree (entry-returns entry))
          (entry-program copy) (copy-tree (entry-program entry))
          (entry-tier copy) (entry-tier entry)
          (entry-minton-utility copy) (entry-minton-utility entry)
          (entry-guard copy) (copy-tree (entry-guard entry)))
    copy))

;;; Scope is a property of a definition, not of a name. A compiled function closes over the
;;; definitions that were current when it was compiled. When one of them is defined again the
;;; function still computes with the old one, so its program, read now, says something else; it is
;;; out of scope until it is defined again itself. Deciding scope by name kept such a function in
;;; scope and offered it to banks (weekend-second-audit.md section 9.2 on branch weekend-astra).

(defun current-definition-p (def)
  "True while DEF is still a definition of its name in the kernel in force."
  (member def (gethash (opdef-name def) (kernel-opdefs *kernel*))))

(defun definition-enabled-p (def)
  "True when DEF may be used by itself: it is current, and if it is a library definition its name
is in *LIBRARY*, it is the definition its entry holds, and the library names it closes over are in
*LIBRARY*."
  (let ((name (opdef-name def)))
    (and (current-definition-p def)
         (or (not (opdef-library def))
             (and (member name *library*)
                  (let ((entry (gethash name (kernel-library-entries *kernel*))))
                    (or (null entry)
                        (and (eq def (entry-definition entry))
                             (subsetp (entry-deps entry) *library*)))))))))

(defun in-scope-p (def)
  "True when DEF may be applied now: it is enabled, and so is every definition it closes over."
  (and (definition-enabled-p def)
       (every #'definition-enabled-p (opdef-requires def))))

(defun active-library ()
  "The names of *LIBRARY* with a definition in scope: what OP-INSTANCES will in fact offer."
  (remove-if-not
   (lambda (name)
     (let ((entry (gethash name (kernel-library-entries *kernel*))))
       (if entry
           (and (entry-definition entry) (in-scope-p (entry-definition entry)))
           (some #'in-scope-p (gethash name (kernel-opdefs *kernel*))))))
   *library*))

(defun compute-opdef-digest (name args res body requires)
  "Deterministic transitive semantic digest of an operator definition (IRAE.md §10.4 #1)."
  (sexp-digest (list name args res body (sort (mapcar #'opdef-digest requires) #'<))))

(defun name-semantic-digest (name &optional (kernel *kernel*))
  "Combined semantic digest of all IN-SCOPE-P definitions of NAME in KERNEL (0 when out of scope or undefined)."
  (let ((defs (remove-if-not #'in-scope-p (gethash name (kernel-opdefs kernel)))))
    (if (null defs)
        0
        (sexp-digest (cons name (mapcar #'opdef-digest defs))))))

(defun define-op (name args res maker &key (strict t) library requires (body nil body-p))
  (let* ((ver (incf (gethash name (kernel-versions *kernel*) 0)))
         (eff-body (if body-p body (cons :opaque ver)))
         (def (make-opdef :name name :args args :res res :maker maker :strict strict :library library
                          :requires requires :body eff-body
                          :digest (compute-opdef-digest name args res eff-body requires)))
         (cur (gethash name (kernel-opdefs *kernel*)))
         (replaced (loop for d in cur when (or (and library (opdef-library d)) (equal (opdef-args d) args))
                         collect d)))
    (setf (gethash name (kernel-opdefs *kernel*)) (append (set-difference cur replaced) (list def)))
    ;; Evict both direct specializations of REPLACED and any polymorphic caller OP whose compiled
    ;; closure inlined a replaced callee definition (IRAE.md §10.1 Defect 3, §10.4 Phase 2).
    (loop for key being the hash-keys of (kernel-ops *kernel*) using (hash-value op)
          when (or (member (op-def op) replaced)
                   (intersection (opdef-requires (op-def op)) replaced))
            do (remhash key (kernel-ops *kernel*)))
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
  "The operator NAME at the argument types ARG-TYPES (concrete, or schematic during parsing)."
  (or (gethash (cons name arg-types) (kernel-ops *kernel*))
      (loop for def in (gethash name (kernel-opdefs *kernel*))
            for bindings = (if (= (length arg-types) (length (opdef-args def)))
                               (match-type (opdef-args def) arg-types nil)
                               :fail)
            unless (eq bindings :fail)
              return (setf (gethash (cons name arg-types) (kernel-ops *kernel*))
                           (%make-op :id (incf (kernel-op-count *kernel*)) :name name :args arg-types
                                     :res (substitute-type (opdef-res def) bindings)
                                     :fn (if (every #'ground-type-p arg-types)
                                             (funcall (opdef-maker def) bindings)
                                             (lambda (&rest args)
                                               (declare (ignore args))
                                               (error "Cannot evaluate a schematic operator before concrete type instantiation")))
                                     :arity (length arg-types)
                                     :strict (opdef-strict def) :def def)))
      (and errorp (error "No operator ~a at argument types ~s" name arg-types))))

(defun collect-def-op-instances (name def patterns bindings chosen max-depth found-box types-box changed-box)
  (when patterns
    (dolist (type (car types-box))
      (let ((b (match-type (first patterns) type bindings)))
        (unless (eq b :fail)
          (collect-def-op-instances name def (rest patterns) b (cons type chosen)
                                    max-depth found-box types-box changed-box))))
    (return-from collect-def-op-instances nil))
  (let* ((op (find-op name (reverse chosen))) (res (op-res op)))
    (unless (member op (car found-box))
      (push op (car found-box))
      (setf (car changed-box) t))
    (when (and (ground-type-p res)
               (or (ground-type-p (opdef-res def))
                   (and (<= (type-depth res) max-depth) (< (length (car types-box)) 24)))
               (not (member res (car types-box) :test #'equal)))
      (setf (car types-box) (append (car types-box) (list res))
            (car changed-box) t))))

(defun op-instances (names types)
  "Every operator named in NAMES whose argument types can all be drawn from TYPES, closed under
the result types that appear up to one constructor depth past TYPES (Contraindication A)."
  (let ((types-box (list (copy-list types))) (found-box (list '())) (changed-box (list t))
        (max-depth (1+ (reduce #'max types :key #'type-depth :initial-value 0))))
    (loop while (car changed-box) do
      (setf (car changed-box) nil)
      (dolist (name names)
        (dolist (def (remove-if-not #'in-scope-p
                                    (or (gethash name (kernel-opdefs *kernel*)) (error "Unknown operator ~a" name))))
          (collect-def-op-instances name def (opdef-args def) nil nil
                                    max-depth found-box types-box changed-box))))
    ;; keep the order of NAMES, then of first appearance, so that enumeration order is stable
    (stable-sort (reverse (car found-box)) #'< :key (lambda (op) (position (op-name op) names)))))

(defmacro defop (name (&rest args) res (&rest lambda-list) &body body)
  "Define a strict primitive operator whose cell function does not depend on the type bindings."
  `(define-op ',name ',args ',res
     (lambda (bindings) (declare (ignore bindings)) (lambda ,lambda-list ,@body))
     :body :primitive))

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

(defun numeric-binding-type (bindings)
  (cdr (find-if #'numeric-type-variable-p bindings :key #'car)))

(defun numeric-maker (field-fn &optional (int-fn field-fn))
  "A maker for a two-argument arithmetic operator: INT-FN on the integers, and FIELD-FN followed
by reduction modulo p on the field of p elements."
  (lambda (bindings)
    (let ((type (numeric-binding-type bindings)))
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

(define-op '+ '(?n ?n) '?n (numeric-maker #'+) :body :primitive)
(define-op '* '(?n ?n) '?n (numeric-maker #'* #'times) :body :primitive)
(define-op '- '(?n ?n) '?n (numeric-maker #'-) :body :primitive)

;;; Division on the integers rounds down, as MOD does and as Python's `//` and `%` do, so
;;; a = b * (a / b) + (a mod b) for every a and every b but 0. (v1 truncated, and this kernel did
;;; until the owner's ruling of 2 December 2026.) Division in a field is exact. Division by zero
;;; is a fault in both.
(define-op '/ '(?n ?n) '?n
  (lambda (bindings)
    (let ((type (numeric-binding-type bindings)))
      (if (eq type :int)
          (lambda (a b) (if (zerop b) (make-fault '/ (list a b)) (values (floor a b))))
          (let ((p (field-modulus type)))
            (lambda (a b)
              (if (zerop b) (make-fault '/ (list a b)) (mod (* a (modular-inverse b p)) p)))))))
  :body :primitive)

(defop mod (:int :int) :int (a b)
  (if (zerop b) (make-fault 'mod (list a b)) (mod a b)))

(define-op '< '(?o ?o) :bool
  (lambda (bindings)
    (if (eq :int (cdr (assoc '?o bindings))) #'< #'ord<))
  :body :primitive)
;;; Equality requires :EQ sort (?E, excluding :FN closures) so pure parametric ?A operators
;;; license full Reynolds-Wadler free theorems (IRAE.md §10.3).
(defop = (?e ?e) :bool (a b) (cell= a b))

;;; --- the two operators that are not strict ---

(define-op 'if '(:bool ?a ?a) '?a
  (lambda (bindings) (declare (ignore bindings))
    (lambda (g a b) (cond ((status-p g) g) (g a) (t b))))
  :strict nil :body :primitive)

;;; (try e fallback): the value of E, or of FALLBACK where E fails. It lets a guard that was
;;; learned from failures be written in the object language. It applies to faults, not to
;;; running out of fuel (plan section 7.1, change 4).
(define-op 'try '(?a ?a) '?a
  (lambda (bindings) (declare (ignore bindings))
    (lambda (e fallback) (if (fault-p e) fallback e)))
  :strict nil :body :primitive)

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

;;; (quotient xs rel): equivalence classes of XS under the reflexive-transitive closure (0-th
;;; homology H_0) of symmetric binary relation REL, preserving index order within and across classes.
(defun assemble-uf-classes (xs parent n)
  "Assemble union-find classes of XS preserving ascending index order within and across classes."
  (labels ((uf-find (x)
             (let ((p (aref parent x)))
               (if (= p x) x (setf (aref parent x) (uf-find p))))))
    (let ((buckets (make-array n :initial-element nil))
          (roots '()))
      (dotimes (i n)
        (let ((r (uf-find i)))
          (unless (svref buckets r) (push r roots))
          (push (svref xs i) (svref buckets r))))
      (coerce (loop for r in (nreverse roots)
                    collect (coerce (nreverse (svref buckets r)) 'simple-vector))
              'simple-vector))))

(defun eval-quotient-op (xs rel)
  (let ((n (length xs)))
    (when (> (incf *spent* (max 1 n)) *fuel*) (return-from eval-quotient-op *fuel-out*))
    (when (zerop n) (return-from eval-quotient-op #()))
    (let ((parent (make-array n :element-type 'fixnum)))
      (dotimes (i n) (setf (aref parent i) i))
      (labels ((uf-find (x)
                 (let ((p (aref parent x)))
                   (if (= p x) x (setf (aref parent x) (uf-find p))))))
        (loop for j from 1 below n do
          (loop for i downfrom (1- j) to 0 do
            (when (> (incf *spent*) *fuel*) (return-from eval-quotient-op *fuel-out*))
            (let ((rj (uf-find j)) (ri (uf-find i)))
              (when (/= ri rj)
                (let ((linked (apply-fn rel (svref xs i) (svref xs j))))
                  (when (status-p linked) (return-from eval-quotient-op linked))
                  (when linked
                    (if (< ri rj)
                        (setf (aref parent rj) ri)
                        (setf (aref parent ri) rj))))))))
        (assemble-uf-classes xs parent n)))))

(defop quotient ((:seq ?a) (:fn (?a ?a) :bool)) (:seq (:seq ?a)) (xs rel)
  (eval-quotient-op xs rel))

;;; (group_by xs key): equivalence classes of XS sharing equal KEY values (under CELL=),
;;; preserving index order within and across classes with honest hash/bucket *SPENT* metering.
(defun eval-group-by-op (xs key-fn)
  (let ((n (length xs)))
    (when (> (incf *spent* (max 1 n)) *fuel*) (return-from eval-group-by-op *fuel-out*))
    (when (zerop n) (return-from eval-group-by-op #()))
    (let ((buckets (make-hash-table :test 'eql :size (min n 64)))
          (groups (make-array 16 :adjustable t :fill-pointer 0)))
      (dotimes (j n)
        (let* ((xj (svref xs j))
               (k (apply-fn key-fn xj)))
          (when (status-p k) (return-from eval-group-by-op k))
          (when (> (incf *spent*) *fuel*) (return-from eval-group-by-op *fuel-out*))
          (let* ((h (cell-hash k))
                 (matched nil))
            (dolist (entry (gethash h buckets))
              (when (> (incf *spent*) *fuel*) (return-from eval-group-by-op *fuel-out*))
              (when (cell= k (car entry))
                (push xj (aref groups (cdr entry)))
                (setf matched t)
                (return)))
            (unless matched
              (let ((gid (length groups)))
                (vector-push-extend (list xj) groups)
                (push (cons k gid) (gethash h buckets)))))))
      (let ((out (make-array (length groups))))
        (dotimes (g (length groups) out)
          (setf (svref out g) (coerce (nreverse (aref groups g)) 'simple-vector)))))))

(defop group_by ((:seq ?a) (:fn (?a) ?e)) (:seq (:seq ?a)) (xs key)
  (eval-group-by-op xs key))

;;; (order_by xs key): 1D induced linear-order walk along the total preorder pulled back from
;;; (:ORD, <) by KEY, stable on equal keys with exact O(n log n) *SPENT* / *FUEL* metering.
(defun merge-order-by-indices (idx tmp keys lo mid hi)
  (let ((i lo) (j mid) (k lo))
    (loop while (and (< i mid) (< j hi)) do
      (when (> (incf *spent*) *fuel*) (return-from merge-order-by-indices *fuel-out*))
      (if (ord< (svref keys (svref idx j)) (svref keys (svref idx i)))
          (setf (svref tmp k) (svref idx j) j (1+ j))
          (setf (svref tmp k) (svref idx i) i (1+ i)))
      (incf k))
    (loop while (< i mid) do (setf (svref tmp k) (svref idx i) i (1+ i) k (1+ k)))
    (loop while (< j hi) do (setf (svref tmp k) (svref idx j) j (1+ j) k (1+ k)))
    (loop for p from lo below hi do (setf (svref idx p) (svref tmp p)))
    nil))

(defun eval-order-by-op (xs key-fn)
  (let ((n (length xs)))
    (when (> (incf *spent* (max 1 n)) *fuel*) (return-from eval-order-by-op *fuel-out*))
    (when (zerop n) (return-from eval-order-by-op #()))
    (let ((keys (make-array n))
          (idx (make-array n))
          (tmp (make-array n)))
      (dotimes (i n)
        (let ((k (apply-fn key-fn (svref xs i))))
          (when (status-p k) (return-from eval-order-by-op k))
          (setf (svref keys i) k (svref idx i) i)))
      (when (= n 1) (return-from eval-order-by-op (copy-seq xs)))
      (loop for width = 1 then (ash width 1) while (< width n) do
        (loop for lo from 0 below n by (ash width 1) do
          (let ((mid (min (+ lo width) n))
                (hi (min (+ lo (ash width 1)) n)))
            (when (< mid hi)
              (let ((st (merge-order-by-indices idx tmp keys lo mid hi)))
                (when (status-p st) (return-from eval-order-by-op st)))))))
      (let ((out (make-array n)))
        (dotimes (i n out) (setf (svref out i) (svref xs (svref idx i))))))))

(defop order_by ((:seq ?a) (:fn (?a) ?o)) (:seq ?a) (xs key)
  (eval-order-by-op xs key))

;;; (local_quotient xs coord moore-p rel): connected components of XS over the unit-step
;;; coordinate lattice (L1 axial when MOORE-P is false, L_inf Moore when MOORE-P is true, rank 1..4)
;;; filtered by REL, with honest per-element coord, hash, probe, and edge *SPENT* metering.
(defun collect-metered-lattice-neighbors (coord-ht cvec probe rank moore-p)
  "Probe all unit lattice neighbors of CVEC in COORD-HT, billing every probe and visited index to *SPENT*."
  (let ((acc '()))
    (labels ((probe-at (axis all-zero-p)
               (if (= axis rank)
                   (progn
                     (when (> (incf *spent*) *fuel*)
                       (return-from collect-metered-lattice-neighbors *fuel-out*))
                     (dolist (idx (gethash probe coord-ht))
                       (when (> (incf *spent*) *fuel*)
                         (return-from collect-metered-lattice-neighbors *fuel-out*))
                       (push idx acc)))
                   (let ((base (svref cvec axis)))
                     (setf (svref probe axis) base)
                     (probe-at (1+ axis) all-zero-p)
                     (when (or moore-p all-zero-p)
                       (setf (svref probe axis) (1- base))
                       (probe-at (1+ axis) nil)
                       (setf (svref probe axis) (1+ base))
                       (probe-at (1+ axis) nil))))))
      (probe-at 0 t))
    (sort acc #'>)))

(defun eval-local-quotient-op (xs coord-fn moore-p rel)
  (let ((n (length xs)))
    (when (> (incf *spent* (max 1 n)) *fuel*) (return-from eval-local-quotient-op *fuel-out*))
    (when (zerop n) (return-from eval-local-quotient-op #()))
    (let ((parent (make-array n :element-type 'fixnum))
          (coord-ht (make-hash-table :test 'equalp :size n))
          (rank nil)
          (probe nil))
      (dotimes (i n) (setf (aref parent i) i))
      (labels ((uf-find (x)
                 (let ((p (aref parent x)))
                   (if (= p x) x (setf (aref parent x) (uf-find p))))))
        (dotimes (j n)
          (let* ((xj (svref xs j))
                 (cvec (apply-fn coord-fn xj)))
            (when (status-p cvec) (return-from eval-local-quotient-op cvec))
            (unless (and (simple-vector-p cvec) (<= 1 (length cvec) 4) (every #'integerp cvec))
              (return-from eval-local-quotient-op (make-fault 'local_quotient (list cvec))))
            (cond ((null rank)
                   (setf rank (length cvec)
                         probe (make-array rank)))
                  ((/= (length cvec) rank)
                   (return-from eval-local-quotient-op (make-fault 'local_quotient (list cvec rank)))))
            (when (> (incf *spent* rank) *fuel*) (return-from eval-local-quotient-op *fuel-out*))
            (let ((nbrs (collect-metered-lattice-neighbors coord-ht cvec probe rank moore-p)))
              (when (status-p nbrs) (return-from eval-local-quotient-op nbrs))
              (dolist (i nbrs)
                (let ((rj (uf-find j)) (ri (uf-find i)))
                  (when (/= ri rj)
                    (let ((linked (apply-fn rel (svref xs i) xj)))
                      (when (status-p linked) (return-from eval-local-quotient-op linked))
                      (when linked
                        (if (< ri rj)
                            (setf (aref parent rj) ri)
                            (setf (aref parent ri) rj))))))))
            (push j (gethash cvec coord-ht))))
        (assemble-uf-classes xs parent n)))))

(defop local_quotient ((:seq ?a) (:fn (?a) (:seq :int)) :bool (:fn (?a ?a) :bool)) (:seq (:seq ?a))
  (xs coord moore-p rel)
  (eval-local-quotient-op xs coord moore-p rel))

;;; (scatter base updates): covariant pushforward dual to GATHER, depositing (index, value)
;;; writes into a fresh copy of BASE in sequence order.
(defun eval-scatter-op (base updates)
  (let ((n (length base)) (m (length updates)))
    (when (> (incf *spent* (+ (max 1 n) m)) *fuel*) (return-from eval-scatter-op *fuel-out*))
    (let ((out (copy-seq base)))
      (loop for u across updates
            for idx = (first u) and val = (second u) do
              (unless (and (integerp idx) (<= 0 idx) (< idx n))
                (return-from eval-scatter-op (make-fault 'scatter (list idx n))))
              (setf (svref out idx) val))
      out)))

(defop scatter ((:seq ?a) (:seq (:tuple :int ?a))) (:seq ?a) (base updates)
  (eval-scatter-op base updates))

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
(defop call ((:fn (?a ?b ?c ?d) ?r) ?a ?b ?c ?d) ?r (f a b c d) (apply-fn f a b c d))

;;; Object-DSL (DEFOP EXPERIMENT ...) wrappers + EVAL-CELL-EXPERIMENT / EVAL-TERM-EXPERIMENT
;;; were retired: host-level RUN-EXPERIMENT (store.lisp) and memoized BB-ASK-EXPERIMENT
;;; (propagator.lisp) handle all active introspection, law verification, Hora evaluation, and
;;; :ORACLE queries without metaprogramming overhead in the object DSL
;;; (see v2/notes/retired-mechanisms.md).

;;; Domain-agnostic 18-Boolean relational I/O action, residual, behavioral RUN-EXPERIMENT,
;;; synthesized dataset-law compatibility, and coincidence fallback guard schema on :PROBLEMS
;;; (docs/information_routing_and_experimentation.md §5.3, §14.6, §14.7).
(defparameter *task-guard-feature-names*
  '(ret_scalar ret_bool ret_seq has_seq two_seqs has_scalar
    same_len len_shrinks len_grows sparse_edit support_subset
    leaf_quotient word_conserved exp_defined exp_nonconst exp_novel))

(defparameter *guard-feature-names*
  (append *task-guard-feature-names* '(domain_laws same_dataset)))

(defop both (:bool :bool) :bool (a b) (and a b))
(defop either (:bool :bool) :bool (a b) (or a b))
(defop not_b (:bool) :bool (a) (not a))
