(in-package #:lisploop2)

;;; Cells and types.
;;;
;;; A cell holds a value or a status (plan section 5.2).
;;;
;;; Values, by type:
;;;   :int               a Lisp integer
;;;   (:gf p)            an integer in [0, p): an element of the prime field of p elements
;;;   :bool              T or NIL
;;;   (:seq T)           a simple-vector of values of type T, so reading an element costs one unit
;;;   (:tuple T1 ... Tk) a Lisp list of k values
;;;   (:fn (T1 ...) R)   an FNVAL: a function-valued input, a library function, or a closure
;;;   (:term T)          a term of type T, as a value: quoted code. The term may have holes.
;;;
;;; A reference to a row of another space:
;;;   (:row S)           a row of the space S, as its number. A column of this type is a map into
;;;                      S, and a map from S to S is an endomap. A row that has no image holds
;;;                      NONE.
;;;
;;; Statuses, in place of a value:
;;;   NONE      there is nothing here, and nothing went wrong: the row has no image in a map, or
;;;             no cell in this column. It is not a FAULT.
;;;   FAULT     the computation failed here; it records which operator failed on which arguments
;;;   FUEL-OUT  the computation was cut off by its fuel limit
;;;   PENDING   the computation waits on a named call
;;;
;;; A column is typed, so NIL as "false" and NIL as "the empty tuple" never meet in one column.

(defstruct status)
(defstruct (none (:include status)))
(defstruct (fault (:include status) (:constructor make-fault (op args))) op args)
(defstruct (fuel-out (:include status)))
(defstruct (pending (:include status) (:constructor make-pending (call))) call)

(defvar *none* (make-none) "The one cell that holds nothing.")
(defvar *fuel-out* (make-fuel-out) "The one out-of-fuel cell.")

(defstruct (fnval (:constructor make-fnval (name arity fn &optional operator)))
  "A function as a value. Code and environment identify a closure.
A named operator also carries the precise instance it applies. Two
definitions can share both name and type but disagree on a call."
  name arity fn operator)

(defmethod print-object ((n none) stream)
  (format stream "#<none>"))
(defmethod print-object ((f fault) stream)
  (format stream "#<fault ~a~{ ~s~}>" (fault-op f) (fault-args f)))
(defmethod print-object ((f fnval) stream)
  (format stream "#<fn ~a>" (fnval-name f)))

;;; --- equality and hashing of cells ---
;;;
;;; Two faults are equal as cells whatever their detail. No program can tell one failure from
;;; another: TRY, the one form that observes a failure, treats them all alike. So two terms that
;;; fail on the same rows and agree elsewhere denote the same column. The detail of a fault is
;;; kept in the cell as data for learning guards (plan section 7.1, change 2). Two pending cells
;;; are equal only when they wait on the same call.
;;;
;;; NONE is equal to NONE and to nothing else, a fault included. A strict operator passes it on
;;; as it passes any status. TRY does not replace it, because nothing failed.

(defun cell= (a b)
  (cond ((eql a b) t)
        ((integerp a) nil)
        ((simple-vector-p a)
         (and (simple-vector-p b) (= (length a) (length b))
              (dotimes (i (length a) t)
                (unless (cell= (svref a i) (svref b i)) (return nil)))))
        ((consp a)
         (and (consp b) (cell= (car a) (car b)) (cell= (cdr a) (cdr b))))
        ((none-p a) (none-p b))
        ((fault-p a) (fault-p b))
        ((pending-p a) (and (pending-p b) (name= (pending-call a) (pending-call b))))
        ((fnval-p a) (and (fnval-p b) (eq (fnval-operator a) (fnval-operator b))
                          (name= (fnval-name a) (fnval-name b))))
        (t nil)))

(defun name= (a b)
  "Equality of what names a function cell or a pending call: a symbol, or a structure of conses
that holds terms and the values of an environment. A term is one object, so it is compared with
EQ, and a value is compared as a cell. EQUAL would not do: it compares two sequences, which are
vectors, by identity, so two closures of one term over equal sequences would differ."
  (cond ((eq a b) t)
        ((consp a) (and (consp b) (name= (car a) (car b)) (name= (cdr a) (cdr b))))
        ((consp b) nil)
        ((or (integerp a) (simple-vector-p a) (status-p a) (fnval-p a)) (cell= a b))
        (t (equal a b))))

(defun name-hash (name)
  "A hash of a name that is the same for two names that are NAME=."
  (cond ((consp name)
         (let ((h 13))
           (loop for part = name then (cdr part)
                 while (consp part)
                 do (setf h (logand (+ (* h 41) (name-hash (car part))) #xFFFFFFF))
                 finally (when part (setf h (logand (+ (* h 41) (name-hash part)) #xFFFFFFF))))
           h))
        ((or (null name) (eq name t) (integerp name) (simple-vector-p name) (status-p name) (fnval-p name))
         (logand (cell-hash name) #xFFFFFFF))
        ((symbolp name) (logand (sxhash name) #xFFFFFFF))
        ;; a term, or anything else that is compared by identity or by EQUAL: one bucket
        (t 17)))

(defconstant +hash-mask+ #xFFFFFFFFF "Hashes are kept to 36 bits, so they stay fixnums.")

(defun cell-hash (v)
  (declare (notinline term-p term-id))   ; TERM is defined after this file
  (cond ((integerp v) (logand v #xFFFFFFF))
        ((null v) #x10000001)
        ((eq v t) #x10000002)
        ((simple-vector-p v)
         (let ((h 7))
           (dotimes (i (length v) (+ h #x20000000))
             (setf h (logand (+ (* h 31) (cell-hash (svref v i))) #xFFFFFFF)))))
        ((consp v)
         (let ((h 11))
           (dolist (e v (+ h #x30000000))
             (setf h (logand (+ (* h 37) (cell-hash e)) #xFFFFFFF)))))
        ((fault-p v) #x10000003)
        ((fuel-out-p v) #x10000004)
        ((none-p v) #x10000005)
        ((pending-p v) (logior #x40000000 (name-hash (pending-call v))))
        ((fnval-p v) (logior #x50000000 (name-hash (fnval-name v))))
        ;; a term is stored once, so two cells hold the same term exactly when they are EQL
        ((term-p v) (logior #x60000000 (logand (term-id v) #xFFFFFFF)))
        (t (error "Not a cell: ~s" v))))

(declaim (inline hash-mix))
(defun hash-mix (h cell-hash)
  "One step of an FNV-style hash over the cells of a column."
  (logand (* (logxor h cell-hash) 16777619) +hash-mask+))

(defconstant +hash-seed+ 2166136261)

(defun col-hash (col)
  (let ((h +hash-seed+))
    (dotimes (r (length col) h)
      (setf h (hash-mix h (cell-hash (svref col r)))))))

(defun col= (a b)
  "Exact equality of two columns. Every hash hit is confirmed with this."
  (and (= (length a) (length b)) (every #'cell= a b)))

;;; --- types ---

(defun gf (p) (list :gf p))
(defun seq-of (type) (list :seq type))
(defun fn-type (args res) (list :fn args res))
(defun term-of (type) (list :term type))
(defun row-of (space) (list :row space))

(defun type-kind (type) (if (consp type) (first type) type))
(defun gf-type-p (type) (and (consp type) (eq :gf (first type))))
(defun seq-type-p (type) (and (consp type) (eq :seq (first type))))
(defun fn-type-p (type) (and (consp type) (eq :fn (first type))))
(defun numeric-type-p (type) (or (eq type :int) (gf-type-p type)))

(defun type-variable-p (x)
  (and (symbolp x) (plusp (length (symbol-name x))) (char= #\? (char (symbol-name x) 0))))

(defun match-type (pattern type bindings)
  "Match the type PATTERN, which may contain type variables such as ?A, against the concrete
TYPE. Returns the extended bindings, or :FAIL. The variable ?N matches only a numeric type."
  (cond ((eq bindings :fail) :fail)
        ((type-variable-p pattern)
         (let ((bound (assoc pattern bindings)))
           (cond (bound (if (equal (cdr bound) type) bindings :fail))
                 ((and (eq pattern '?n) (not (numeric-type-p type))) :fail)
                 (t (acons pattern type bindings)))))
        ((atom pattern) (if (eq pattern type) bindings :fail))
        ((or (atom type) (/= (length pattern) (length type))) :fail)
        (t (reduce (lambda (b pq) (match-type (car pq) (cdr pq) b))
                   (mapcar #'cons pattern type) :initial-value bindings))))

(defun substitute-type (pattern bindings)
  (cond ((type-variable-p pattern)
         (let ((bound (assoc pattern bindings)))
           (if bound (cdr bound) (error "Unbound type variable ~s" pattern))))
        ((atom pattern) pattern)
        (t (mapcar (lambda (p) (substitute-type p bindings)) pattern))))

(defun value-of-type-p (value type)
  "True when VALUE is a well-formed value of TYPE. Used at the boundary, where rows come in."
  (declare (notinline term-p term-type space-n op-args op-res))   ; defined after this file
  (case (type-kind type)
    (:int (integerp value))
    (:bool (typep value 'boolean))
    (:gf (and (integerp value) (< -1 value (second type))))
    (:seq (and (simple-vector-p value)
               (every (lambda (v) (value-of-type-p v (second type))) value)))
    (:tuple (and (listp value) (= (length value) (length (rest type)))
                 (every #'value-of-type-p value (rest type))))
    (:fn (and (fnval-p value) (= (fnval-arity value) (length (second type)))
              (let ((op (fnval-operator value)))
                ;; An opaque input carries only its arity. A named
                ;; operator must agree at the entire concrete type.
                (or (null op) (and (equal (second type) (op-args op))
                                   (equal (third type) (op-res op)))))))
    (:term (and (term-p value) (equal (term-type value) (second type))))
    (:row (and (integerp value) (< -1 value (space-n (second type)))))
    (t nil)))
