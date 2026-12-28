(in-package #:lisploop2)

;;; The prefix code for terms, and the description length it gives.
;;;
;;; The design is v1's (v1/codec.lisp; plan section 9, "Prefix codec, as design"). The size of a
;;; program is found by running the encoder as a counter that only adds up bits. Decoding is
;;; directed by types: both sides know the variables in scope and the type the term must have,
;;; so nothing that can be inferred is written. The decoder rejects any code that is not the
;;; canonical one, so each program has exactly one code. The prices are this file's own; v1's
;;; were not kept.
;;;
;;; A term is written as a two-bit tag and then:
;;;   variable     its index among the variables of the expected type that are in scope
;;;   constant     its value, by type (for :FN constants, among operators matching (:FN ARGS RES))
;;;   application  the operator's index in TYPED-NAMES-IN-SCOPE for the expected result type; the
;;;                overload in TYPED-OVERLOADS-IN-SCOPE, when the name has several matching that
;;;                type; each argument type variable that the expected result type does not fix;
;;;                then the arguments, each at its now known type (docs/information_routing_and_experimentation.md §10.2)
;;;   lambda       its body; the parameter types are known from the expected type
;;; A hole is a leaf of the scope, as a variable is, and is written as one: a term with holes has a
;;; code wherever its holes are in scope. A term that is a constant (quoted code) is written as a
;;; term, in the scope where the constant stands.
;;;
;;; Bound variables are written by position, so their names cost nothing. The decoder names the
;;; parameters V0, V1, ... by depth of binding; CANONICAL-TERM gives any term those names.

(defun emit-positive (value emit)
  "Elias-delta code of the positive integer VALUE: about log2 + 2 log2 log2 bits."
  (assert (plusp value))
  (let* ((width (integer-length value)) (length-width (integer-length width)))
    (funcall emit (1- length-width) 0)
    (funcall emit length-width width)
    (funcall emit (1- width) (ldb (byte (1- width) 0) value))))

(defun signed-code (n) "A bijection from the integers to the positive integers." (if (minusp n) (* -2 n) (1+ (* 2 n))))

(defun index-width (count) "Bits to name one of COUNT things." (integer-length (max 0 (1- count))))

(defvar *names-in-scope* nil
  "When set: the operator names that a term may use, in the order of their codes. The price of a
name is then the bits it takes to pick one of them, so it rises as the library grows. When nil,
every defined name is in scope.")

(defun operator-names ()
  "The names of the operators in scope, in a fixed order. An operator's code is its index here."
  (or *names-in-scope*
      (let ((names '()))
        (maphash (lambda (name defs) (declare (ignore defs)) (push name names)) (kernel-opdefs *kernel*))
        (sort names #'string< :key #'symbol-name))))

(defun overloads-in-scope (name)
  "The definitions of NAME that a term may use now, in the order they were made. A definition
entered from a task counts only while the library names it (ops.lisp): without that, a task with
the name of a primitive, once solved, cost every later use of the primitive one more bit."
  (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))

;;; Type-conditioned operator and overload codebooks (IRAE.md §10.2, "Type-Complete Conditional
;;; Kraft Coding"): both encoder and decoder hold the expected TYPE at every AST node, so excluding
;;; definitions whose codomain cannot unify with TYPE eliminates wasted sub-Kraft mass and prevents
;;; disjoint store types (:BOOL, (:SEQ ?A), (:TERM ?A), (:ROW ?S)) from taxing unrelated nodes.

(defun typed-overloads-in-scope (name type)
  "In-scope definitions of NAME whose result pattern unifies with expected TYPE (IRAE.md §10.2)."
  (remove-if (lambda (def) (eq :fail (match-type (opdef-res def) type nil)))
             (overloads-in-scope name)))

(defun typed-names-in-scope (type)
  "Operator names in scope with at least one overload unifying with expected TYPE (IRAE.md §10.2)."
  (remove-if-not (lambda (name) (typed-overloads-in-scope name type)) (operator-names)))

(defun typed-fn-names-in-scope (type)
  "Operator names in scope denoting a function constant of (:FN ARGS RES) TYPE (IRAE.md §10.2)."
  (remove-if-not (lambda (name)
                   (let ((op (find-op name (second type) nil)))
                     (and op (in-scope-p (op-def op)) (equal (op-res op) (third type)))))
                 (operator-names)))

(defun universal-return-names ()
  "Operator names in scope with an unconstrained :ANY type-variable return, unifying with every TYPE
(used by LEAST-BITS as a universal lower bound across subterm types; IRAE.md §10.2-§10.3)."
  (remove-if-not (lambda (name)
                   (some (lambda (d) (eq :any (type-variable-sort (opdef-res d))))
                         (overloads-in-scope name)))
                 (operator-names)))

(declaim (ftype function emit-term canonical-term substitute-free))

(defun emit-type (type emit)
  (let* ((kind (type-kind type))
         (tag (position kind '(:int :bool :gf :tuple :seq :fn :term))))
    (cond (tag
           (funcall emit 3 tag)
           (case kind
             (:gf (emit-positive (second type) emit))
             (:tuple (emit-positive (length type) emit) (dolist (part (rest type)) (emit-type part emit)))
             ((:seq :term) (emit-type (second type) emit))
             (:fn (emit-positive (1+ (length (second type))) emit)
                  (dolist (part (second type)) (emit-type part emit))
                  (emit-type (third type) emit))))
          ((eq kind :fiber)
           (funcall emit 3 7) (funcall emit 1 0) (emit-type (second type) emit))
          ((eq kind :row)
           (funcall emit 3 7) (funcall emit 1 1)
           (emit-positive (1+ (if (space-p (second type)) (space-n (second type)) 0)) emit))
          (t (error "Cannot encode type ~s" type)))))

(defun closure->closed-lam-term (value type)
  "Lower a first-class lexical closure FNVAL into a closed, canonical :LAM term of TYPE."
  (let* ((nm (fnval-name value))
         (lam-tm (and (consp nm) (term-p (first nm)) (first nm)))
         (env (and lam-tm (second nm))))
    (unless (and lam-tm (eq :lam (term-kind lam-tm)) (equal (term-type lam-tm) type))
      (error "Cannot encode function constant ~s at type ~s" value type))
    (let* ((fvs (term-variables lam-tm))
           (subst (mapcar (lambda (v)
                            (let ((cell (assoc (term-head v) env :test #'eq)))
                              (unless cell
                                (error "Unbound variable ~a in closure constant" (term-head v)))
                              (cons v (const (cdr cell) (term-type v)))))
                          fvs)))
      (canonical-term (if subst (substitute-free lam-tm subst) lam-tm) 0))))

(defun emit-value (value type emit &optional scope)
  "Write VALUE, which has TYPE. SCOPE is for a value that holds a term: the variables and holes
in scope where the value stands. Function constants encode both named operators in scope and
first-class lexical closures."
  (ecase (type-kind type)
    (:int (emit-positive (signed-code value) emit))
    (:bool (funcall emit 1 (if value 1 0)))
    (:gf (funcall emit (index-width (second type)) value))
    (:tuple (loop for item in value for part in (rest type) do (emit-value item part emit scope)))
    (:seq (emit-positive (1+ (length value)) emit)
          (loop for item across value do (emit-value item (second type) emit scope)))
    (:term (emit-term value (second type) scope emit))
    (:row (funcall emit (index-width (space-n (second type))) value))
    (:fn (let* ((names (typed-fn-names-in-scope type))
                (m (length names))
                (nm (fnval-name value)))
           (if (and (consp nm) (term-p (first nm)))
               (let ((closed-lam (closure->closed-lam-term value type)))
                 (funcall emit (index-width (1+ m)) m)
                 (emit-term closed-lam type nil emit))
               (funcall emit (index-width (1+ m))
                        (or (position nm names)
                            (error "The operator ~s of type ~s is not in scope as a function constant"
                                   nm type))))))))

(defun typed-variables (scope type)
  "The leaves of SCOPE, a list of variable and hole terms, that have TYPE, in order."
  (remove type scope :key #'term-type :test-not #'equal))

(defun emit-term (term type scope emit)
  "Write TERM, which must have TYPE, given the variables in SCOPE (innermost binding first)."
  (assert (equal type (term-type term)) () "~a does not have type ~s" term type)
  (ecase (term-kind term)
    ((:var :hole)
     (let ((choices (typed-variables scope type)))
       (funcall emit 2 0)
       (funcall emit (index-width (length choices))
                (or (position term choices) (error "The leaf ~a is not in scope" term)))))
    (:const (funcall emit 2 1) (emit-value (term-head term) type emit scope))
    (:app (let* ((op (term-head term)) (def (op-def op)) (names (typed-names-in-scope type))
                 (overloads (typed-overloads-in-scope (op-name op) type))
                 (bindings (match-type (opdef-args def) (op-args op) nil))
                 (fixed (match-type (opdef-res def) type nil)))
            (funcall emit 2 2)
            (funcall emit (index-width (length names))
                     (or (position (op-name op) names)
                         (error "The operator ~a is not in scope for type ~s" (op-name op) type)))
            (funcall emit (index-width (length overloads))
                     (or (position def overloads)
                         (error "The definition of ~a that ~a uses is not in scope" (op-name op) term)))
            (dolist (v (type-variables (opdef-args def)))
              (unless (assoc v fixed) (emit-type (cdr (assoc v bindings)) emit)))
            (loop for arg in (term-args term) for arg-type in (op-args op)
                  do (emit-term arg arg-type scope emit))))
    (:lam (funcall emit 2 3)
          (emit-term (term-body term) (third type) (append (reverse (term-head term)) scope) emit))))

(defun term-bits (term scope)
  "The description length of TERM in bits, given the variables in SCOPE."
  (let ((bits 0))
    (emit-term term (term-type term) scope (lambda (width value) (declare (ignore value)) (incf bits width)))
    bits))

(defun encode-term (term scope)
  (let ((bits (make-array 0 :element-type 'bit :adjustable t :fill-pointer 0)))
    (emit-term term (term-type term) scope
               (lambda (width value)
                 (loop for index downfrom (1- width) to 0
                       do (vector-push-extend (ldb (byte 1 index) value) bits))))
    (coerce bits 'simple-bit-vector)))

(defun bound-name (depth) (intern (format nil "V~d" depth) '#:lisploop2))

;;; Binder names are V0, V1, ... by depth, and a task may name an input V0. A binder that took the
;;; name of a free variable of its body would capture it: (lambda (i) (+ (at xs i) v0)) became
;;; (lambda (v0) (+ (at xs v0) v0)), a different function. So a binder skips every name in use
;;; (weekend-second-audit.md section 9.2 on branch weekend-astra).

(defun fresh-binders (types depth reserved)
  "A variable for each of TYPES, named from BOUND-NAME of DEPTH on, skipping the names in RESERVED."
  (loop for tp in types collect
    (loop for nm = (bound-name depth) do (incf depth)
          unless (member nm reserved) return (var nm tp))))

(defun canonical-term (term &optional (depth 0) avoid)
  "TERM with the parameters of its lambdas renamed V0, V1, ... by depth of binding, skipping the
names of TERM's free variables and the names in AVOID. Free variables are left as they are."
  (let ((reserved (append avoid (mapcar #'term-head (term-variables term)))))
    (labels ((walk (term depth renaming)
               (ecase (term-kind term)
                 (:var (or (cdr (assoc term renaming)) term))
                 ((:const :hole) term)
                 (:app (app-op (term-head term)
                               (mapcar (lambda (a) (walk a depth renaming)) (term-args term))))
                 (:lam (let* ((params (term-head term))
                              (fresh (fresh-binders (mapcar #'term-type params) depth
                                                    (append reserved (mapcar (lambda (a) (term-head (cdr a)))
                                                                             renaming)))))
                         (lam fresh (walk (term-body term) (+ depth (length params))
                                          (append (mapcar #'cons params fresh) renaming))))))))
      (walk term depth nil))))

(defun substitute-free (term bindings)
  "TERM with the terms of BINDINGS, an alist from variable to term, put for its free variables,
all at once and without capture: the parameters of TERM's lambdas are first renamed away from
every variable of the terms put in. Filling a hole that is meant to sit under a binder is the
other operation, SUBSTITUTE-TERM."
  (if (or (null bindings) (binder-free-p term))
      (substitute-term term bindings)
      (let ((avoid (loop for (key . value) in bindings
                         append (cons (term-head key) (mapcar #'term-head (term-variables value))))))
        (substitute-term (canonical-term term 0 avoid) bindings))))

(defun decode-term (bits type scope)
  "The term of TYPE that BITS encodes, given SCOPE. Rejects a truncated code, trailing bits, an
unused code, and any code that is not the one the encoder writes for the decoded term."
  (let ((cursor 0))
    (labels ((take (width)
               (assert (<= (+ cursor width) (length bits)) () "Truncated code")
               (let ((value 0))
                 (dotimes (i width value)
                   (setf value (+ (* 2 value) (sbit bits cursor)))
                   (incf cursor))))
             (positive ()
               (let ((zeros 0))
                 (loop while (zerop (take 1)) do (incf zeros))
                 (let ((width (+ (ash 1 zeros) (take zeros))))
                   (+ (ash 1 (1- width)) (take (1- width))))))
             (read-type ()
               (ecase (take 3)
                 (0 :int) (1 :bool) (2 (gf (positive)))
                 (3 (cons :tuple (loop repeat (1- (positive)) collect (read-type))))
                 (4 (seq-of (read-type)))
                 (5 (let ((args (loop repeat (1- (positive)) collect (read-type))))
                      (fn-type args (read-type))))
                 (6 (term-of (read-type)))
                 (7 (ecase (take 1)
                      (0 (fiber-of (read-type)))
                      (1 (row-of (make-space (1- (positive)) :name :decoded)))))))
             (read-value (type scope depth)
               (ecase (type-kind type)
                 (:int (let ((k (positive))) (if (evenp k) (- (/ k 2)) (/ (1- k) 2))))
                 (:bool (= 1 (take 1)))
                 (:gf (let ((v (take (index-width (second type)))))
                        (assert (< v (second type)) () "Unused field element") v))
                 (:tuple (mapcar (lambda (part) (read-value part scope depth)) (rest type)))
                 (:seq (coerce (loop repeat (1- (positive))
                                     collect (read-value (second type) scope depth))
                               'simple-vector))
                 (:term (read-term (second type) scope depth))
                 (:row (let ((v (take (index-width (space-n (second type))))))
                         (assert (< v (space-n (second type))) () "Unused row number") v))
                 (:fn (let* ((names (typed-fn-names-in-scope type))
                             (m (length names))
                             (k (take (index-width (1+ m)))))
                        (assert (<= k m) () "Unused operator code")
                        (if (= k m)
                            (let ((closed-lam (read-term type nil 0)))
                              (assert (eq :lam (term-kind closed-lam)) () "Closure code must decode to a lambda")
                              (make-closure closed-lam nil))
                            (let ((op (find-op (nth k names) (second type) nil)))
                              (assert (and op (equal (op-res op) (third type))) ()
                                      "A function of the wrong type")
                              (apply #'primitive-fnval (nth k names) (second type))))))))
             (read-term (type scope depth)
               (ecase (take 2)
                 (0 (let* ((choices (typed-variables scope type))
                           (k (take (index-width (length choices)))))
                      (assert (< k (length choices)) () "Unused variable code")
                      (nth k choices)))
                 (1 (const (read-value type scope depth) type))
                 (2 (let* ((names (typed-names-in-scope type)) (k (take (index-width (length names)))))
                      (assert (< k (length names)) () "Unused operator code")
                      (let* ((overloads (typed-overloads-in-scope (nth k names) type))
                             (j (take (index-width (length overloads)))))
                        (assert (< j (length overloads)) () "Unused overload code")
                        (let* ((def (nth j overloads))
                               (bindings (match-type (opdef-res def) type nil)))
                          (assert (not (eq bindings :fail)) () "Operator of the wrong type")
                          (dolist (v (type-variables (opdef-args def)))
                            (unless (assoc v bindings)
                              (setf bindings (match-type v (read-type) bindings))
                              (assert (not (eq bindings :fail)) () "Type outside the operator's domain")))
                          (let ((arg-types (substitute-type (opdef-args def) bindings)))
                            (let ((op (find-op (opdef-name def) arg-types)))
                              ;; the code named DEF; another overload must not answer for it
                              (assert (eq def (op-def op)) () "Shadowed overload")
                              (app-op op (mapcar (lambda (arg-type) (read-term arg-type scope depth))
                                                 arg-types))))))))
                 (3 (assert (fn-type-p type) () "A lambda where no function is expected")
                    (let ((params (fresh-binders (second type) depth (mapcar #'term-head scope))))
                      (lam params (read-term (third type) (append (reverse params) scope)
                                             (+ depth (length params)))))))))
      (let ((term (read-term type scope 0)))
        (assert (= cursor (length bits)) () "Trailing bits")
        (assert (equal bits (encode-term term scope)) () "Not the canonical code")
        term))))
