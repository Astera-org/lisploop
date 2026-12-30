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
(defconstant +other+ 15 "The label of a value outside active macrostate word buckets.")

(defstruct (fnval (:constructor make-fnval (name arity fn &optional types)))
  "A function as a value. NAME identifies it: two function cells are equal when their names are
EQUAL. A function given as code is named by that code. FN takes ARITY values and returns a value
or a status; TYPES optionally records concrete argument types for named operator constants."
  name arity fn types)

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
  (or (eql a b)
      (typecase a
        (simple-vector (and (simple-vector-p b) (= (length a) (length b)) (every #'cell= a b)))
        (cons (and (consp b) (cell= (car a) (car b)) (cell= (cdr a) (cdr b))))
        (none (none-p b))
        (fault (fault-p b))
        (pending (and (pending-p b) (name= (pending-call a) (pending-call b))))
        (fnval (and (fnval-p b) (name= (fnval-name a) (fnval-name b)))))))

(defun ord< (a b)
  "Strict lexicographic total order on :ORD values (:INT and ordered :TUPLE products)."
  (cond ((and (integerp a) (integerp b)) (< a b))
        ((and (consp a) (consp b))
         (loop for x in a for y in b
               unless (cell= x y) return (ord< x y)
               finally (return nil)))))

(defun name= (a b)
  "Equality of what names a function cell or a pending call: a symbol, or a structure of conses
that holds terms and the values of an environment. A term is one object, so it is compared with
EQ, and a value is compared as a cell. EQUAL would not do: it compares two sequences, which are
vectors, by identity, so two closures of one term over equal sequences would differ."
  (or (eq a b)
      (typecase a
        (cons (and (consp b) (name= (car a) (car b)) (name= (cdr a) (cdr b))))
        ((or integer simple-vector status fnval) (and (not (consp b)) (cell= a b)))
        (t (and (not (consp b)) (equal a b))))))

(defun name-hash (name)
  "A hash of a name that is the same for two names that are NAME=."
  (declare (notinline term-p term-id))
  (typecase name
    (cons (let ((h 13))
            (loop for part = name then (cdr part) while (consp part)
                  do (setf h (logand (+ (* h 41) (name-hash (car part))) #xFFFFFFF))
                  finally (return (if part (logand (+ (* h 41) (name-hash part)) #xFFFFFFF) h)))))
    ((or boolean integer simple-vector status fnval) (logand (cell-hash name) #xFFFFFFF))
    (symbol (logand (sxhash name) #xFFFFFFF))
    ;; hash-consed terms are EQ iff their TERM-IDs match; any other opaque atom shares bucket 17
    (t (if (term-p name) (logand (term-id name) #xFFFFFFF) 17))))

(defconstant +hash-mask+ #xFFFFFFFFF "Hashes are kept to 36 bits, so they stay fixnums.")

(defun cell-hash (v)
  (declare (notinline term-p term-id))   ; TERM is defined after this file
  (typecase v
    (integer (logand v #xFFFFFFF))
    (null #x10000001)
    ((eql t) #x10000002)
    (simple-vector (+ #x20000000 (reduce (lambda (h e) (logand (+ (* h 31) (cell-hash e)) #xFFFFFFF)) v :initial-value 7)))
    (cons (+ #x30000000 (reduce (lambda (h e) (logand (+ (* h 37) (cell-hash e)) #xFFFFFFF)) v :initial-value 11)))
    (fault #x10000003)
    (fuel-out #x10000004)
    (none #x10000005)
    (pending (logior #x40000000 (name-hash (pending-call v))))
    (fnval (logior #x50000000 (name-hash (fnval-name v))))
    ;; a term is stored once, so two cells hold the same term exactly when they are EQL
    (t (if (term-p v) (logior #x60000000 (logand (term-id v) #xFFFFFFF)) (error "Not a cell: ~s" v)))))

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

(defun sexp-digest (x)
  "Cross-process deterministic 36-bit FNV-style structural digest over plain Lisp data (IRAE.md §10.4 #1)."
  (typecase x
    (null #x10000001)
    ((eql t) #x10000002)
    (symbol (hash-mix #x20000003 (logand (sxhash (symbol-name x)) +hash-mask+)))
    (integer (hash-mix #x30000005 (logand x +hash-mask+)))
    (string (hash-mix #x40000007 (logand (sxhash x) +hash-mask+)))
    (simple-vector
     (let ((h (hash-mix +hash-seed+ (length x))))
       (loop for e across x do (setf h (hash-mix h (sexp-digest e))))
       h))
    (cons
     (let ((h #x5000000B))
       (loop for cur = x then (cdr cur) while (consp cur)
             do (setf h (hash-mix h (sexp-digest (car cur))))
             finally (return (if cur (hash-mix h (sexp-digest cur)) h)))))
    (t (hash-mix #x6000000D (cell-hash x)))))

;;; --- types ---

(defun gf (p) (list :gf p))
(defun seq-of (type) (list :seq type))
(defun fn-type (args res) (list :fn args res))
(defun term-of (type) (list :term type))
(defun row-of (space) (list :row space))
(defun fiber-of (type) (list :fiber type))

(defun type-kind (type) (if (consp type) (first type) type))
(defun gf-type-p (type) (and (consp type) (eq :gf (first type))))
(defun seq-type-p (type) (and (consp type) (eq :seq (first type))))
(defun fn-type-p (type) (and (consp type) (eq :fn (first type))))
(defun fiber-type-p (type) (and (consp type) (eq :fiber (first type))))
(defun numeric-type-p (type) (or (eq type :int) (gf-type-p type)))

(defun type-variable-p (x)
  (and (symbolp x) (plusp (length (symbol-name x))) (char= #\? (char (symbol-name x) 0))))

(defun type-variable-sort (x)
  "Constraint sort (:ANY, :EQ, :ORD, :RING, :FIELD, or :SPACE) of type variable X, or NIL (IRAE.md §10.3)."
  (when (type-variable-p x)
    (let* ((s (symbol-name x)) (n (length s)))
      (if (or (< n 2) (and (> n 2) (not (every #'digit-char-p (subseq s 2)))))
          :any
          (case (char-upcase (char s 1))
            (#\N :ring) (#\E :eq) (#\O :ord) (#\F :field) (#\S :space) (t :any))))))

(defun numeric-type-variable-p (x)
  "True for ?N/#\N (:RING) and ?F/#\F (:FIELD) numeric type variables."
  (and (member (type-variable-sort x) '(:ring :field)) t))

(defun eq-type-p (type)
  (let ((sv (type-variable-sort type)))
    (if sv
        (not (member sv '(:any :space)))
        (case (type-kind type)
          ((:int :bool :gf :row :term) t)
          ((:seq :tuple) (every #'eq-type-p (rest type)))))))

(defun ord-type-p (type)
  "True when TYPE inhabits the :ORD sort: :INT, an :ORD type variable, or a lexicographic :TUPLE of :ORD."
  (let ((sv (type-variable-sort type)))
    (if sv
        (eq sv :ord)
        (case (type-kind type)
          (:int t)
          (:tuple (every #'ord-type-p (rest type)))))))

(defun type-satisfies-sort-p (type sort)
  "True when TYPE (ground or schematic) inhabits constraint SORT in the 5-sort lattice (IRAE.md §10.3)."
  (declare (notinline space-p))
  (let ((sv (type-variable-sort type)))
    (ecase sort
      (:any (not (space-p type)))
      (:space (or (space-p type) (eq sv :space)))
      (:field (or (gf-type-p type) (eq sv :field)))
      (:ring (or (numeric-type-p type) (member sv '(:ring :field))))
      (:ord (ord-type-p type))
      (:eq (and (not (space-p type)) (eq-type-p type))))))

(defun type-variables (patterns)
  "The type variables of PATTERNS, each once, in order of first appearance."
  (let ((seen '()))
    (labels ((walk (p) (cond ((type-variable-p p) (pushnew p seen))
                             ((consp p) (mapc #'walk p)))))
      (walk patterns))
    (nreverse seen)))

(defun ground-type-p (pattern)
  (null (type-variables pattern)))

(defun default-vocab-type (pattern)
  (cond ((type-variable-p pattern)
         (case (type-variable-sort pattern)
           (:field (gf 5))
           (:space pattern)
           (t :int)))
        ((atom pattern) pattern)
        (t (mapcar #'default-vocab-type pattern))))

(defun type-depth (type)
  "Nesting depth of type constructors (:SEQ, :TUPLE, :FN, :TERM) in TYPE; 0 for scalars, (:GF P), and (:ROW S)."
  (cond ((or (atom type) (member (first type) '(:gf :row))) 0)
        ((eq :fn (first type)) (1+ (reduce #'max (cons (third type) (second type)) :key #'type-depth)))
        (t (1+ (reduce #'max (rest type) :key #'type-depth :initial-value 0)))))

(defun collect-type-parts (type &optional acc)
  (when (member type acc :test #'equal) (return-from collect-type-parts acc))
  (let ((next (cons type acc)))
    (case (type-kind type)
      (:seq (collect-type-parts (second type) next))
      (:tuple (reduce (lambda (a p) (collect-type-parts p a)) (rest type) :initial-value next))
      (t next))))

(defun match-type (pattern type bindings)
  "Match PATTERN (possibly containing sorted type variables ?A, ?E, ?O, ?N, ?F, ?S) against TYPE,
returning extended BINDINGS or :FAIL (IRAE.md §10.3)."
  (when (eq bindings :fail) (return-from match-type :fail))
  (when (type-variable-p pattern)
    (let ((bound (assoc pattern bindings)))
      (return-from match-type
        (cond (bound (if (equal (cdr bound) type) bindings :fail))
              ((not (type-satisfies-sort-p type (type-variable-sort pattern))) :fail)
              (t (acons pattern type bindings))))))
  (cond ((atom pattern) (if (eql pattern type) bindings :fail))
        ((or (atom type) (/= (length pattern) (length type))) :fail)
        (t (reduce (lambda (b pq) (match-type (car pq) (cdr pq) b))
                   (mapcar #'cons pattern type) :initial-value bindings))))

(defun substitute-type (pattern bindings &optional (errorp t))
  (cond ((type-variable-p pattern)
         (let ((bound (assoc pattern bindings)))
           (cond (bound (cdr bound))
                 (errorp (error "Unbound type variable ~s" pattern))
                 (t pattern))))
        ((atom pattern) pattern)
        (t (mapcar (lambda (p) (substitute-type p bindings errorp)) pattern))))

(defun meta-value-of-type-p (value type)
  (declare (notinline term-p term-type space-p space-n fiber-p fiber-type))
  (case (type-kind type)
    (:term (and (term-p value) (not (eq :fail (match-type (second type) (term-type value) nil)))))
    (:fiber (and (fiber-p value) (not (eq :fail (match-type (second type) (fiber-type value) nil)))))
    (:row (and (integerp value) (or (type-variable-p (second type))
                                    (and (space-p (second type)) (< -1 value (space-n (second type)))))))))

(defun value-of-type-p (value type)
  "True when VALUE is a well-formed value of TYPE. Used at the boundary, where rows come in."
  (case (type-kind type)
    (:int (integerp value))
    (:bool (typep value 'boolean))
    (:gf (and (integerp value) (< -1 value (second type))))
    (:seq (and (simple-vector-p value)
               (every (lambda (v) (value-of-type-p v (second type))) value)))
    (:tuple (and (listp value) (= (length value) (length (rest type)))
                 (every #'value-of-type-p value (rest type))))
    (:fn (and (fnval-p value) (= (fnval-arity value) (length (second type)))))
    ((:term :fiber :row) (meta-value-of-type-p value type))
    (t nil)))
