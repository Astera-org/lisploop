(in-package #:lisploop2)

;;; A speculative change of coordinates based on conservation of a multiset
;;; (docs/topological_synthesis.md §§3 and 6). No sorting or comparison
;;; operator is supplied to the subproblem. The missing program is a
;;; binary relation over a key read at the two source positions. An
;;; observed permutation admits many such descriptions. Always execute
;;; the complete program in the original space before making an offer.

(defun occurrence-map (source target ledger)
  "Pair the occurrences of each value in order. Return input -> output
positions, or NIL when the multisets differ. Equal positions are just
one possible witness. No other branch is pruned when this choice fails."
  (let ((n (length source)))
    (when (= n (length target))
      (charge ledger :transport (* 4 n))
      (multiple-value-bind (groups k)
          (group-rows (list (concatenate 'simple-vector source target)) (* 2 n))
        (let ((slots (make-array k :initial-element nil)) (pos (make-array n)))
          (loop for j downfrom (1- n) to 0 do (push j (svref slots (svref groups (+ n j)))))
          (dotimes (i n pos)
            (setf (svref pos i) (or (pop (svref slots (svref groups i)))
                                    (return-from occurrence-map nil)))))))))

(defun order-table (keys maps ledger)
  "Quotient the pair space by its two keys. A differing decision for
the same pair refutes every relation on this pair of coordinates."
  (let ((a nil) (b nil) (labels nil))
    (loop for row across keys for pos across maps do
      (dotimes (i (length pos))
        (dotimes (j (length pos))
          (charge ledger :transport)
          (if (cell= (svref row i) (svref row j))
              ;; This chart chooses stable ties on equal keys.
              (unless (eq (< i j) (< (svref pos i) (svref pos j)))
                (return-from order-table nil))
              (progn (push (svref row i) a) (push (svref row j) b)
                     (push (< (svref pos i) (svref pos j)) labels))))))
    (let ((xs (coerce a 'simple-vector)) (ys (coerce b 'simple-vector))
          (wants (coerce labels 'simple-vector)) (n (length labels)))
      (when (plusp n)
        (charge ledger :transport (* 3 n))
        (multiple-value-bind (g k) (group-rows (list xs ys) n)
          (unless (conflicting-rows wants g k)
            (let ((rows (make-array k)))
              (dotimes (i n) (setf (svref rows (svref g i)) i))
              (values (reindex rows wants) (reindex rows xs) (reindex rows ys)))))))))

(defun order-term (xs keys depth vars predicate)
  ;; rank(j) = number of i before j. Evaluate the inverse image of each
  ;; destination through WHERE. An inconsistent relation can yield a
  ;; duplicate or missing rank. This is an ordinary VM failure.
  (let* ((dst (bound-var depth :int)) (j (bound-var (1+ depth) :int))
         (i (bound-var (+ 2 depth) :int)) (n (app 'length xs))
         (a (app 'at keys i)) (b (app 'at keys j))
         (relation (substitute-free predicate (mapcar #'cons vars (list a b))))
         (order (app 'if (app '= a b) (app '< i j) relation))
         (rank (app 'length (app 'where n (lam (list i) order))))
         (sources (app 'where n (lam (list j) (app '= rank dst)))))
    (app 'tabulate n (lam (list dst) (app 'at xs (app 'at sources (const 0 :int)))))))

(defun order-route (p source key)
  (let* ((depth (problem-depth p)) (tp (second (term-type (car key))))
         (vars (fresh-binders (list tp tp) (+ depth 3) *reserved-inputs*))
         (hole (hole '?before :bool)) (xs (car source)) (ks (car key))
         (schema (order-term xs ks depth vars hole)))
    (sub-route
     :order p (1- (term-size schema))
     (lambda ()
       (let* ((ledger (search-ledger *search*))
              (maps (map 'simple-vector (lambda (x y) (occurrence-map x y ledger))
                         (cdr source) (problem-target p))))
         (when (every #'identity maps)
           (multiple-value-bind (y a b) (order-table (cdr key) maps ledger)
             (when y
               (make-problem :space (make-space (length y) :name :pairs)
                             :depth (+ depth 5) :type :bool :target y :hole hole :projected t
                             :leaves (mapcar #'cons vars (list a b)) :label "before"
                             :construct (pull-back p schema)))))))
     (lambda (sub)
       (let ((tm (order-term xs ks depth vars (problem-solution sub))))
         (when (satisfies-p p tm)
           (offer p tm :place (place sub) :strict t))))
     300000)))

(defun add-order-routes (p target add)
  ;; Bound the size of this change of coordinates up front. It is a
  ;; search heuristic, never a restriction on VM lengths or other routes.
  (when (and (null (problem-parent p)) (subsetp '(tabulate length where at < =) *grammar*)
             (<= (loop for y across target sum (expt (length y) 2)) 4096))
    (let ((leaves (sequence-leaves p)))
      (dolist (source (sequence-leaves p (second (problem-type p))))
        (when (and (not (col= (cdr source) target))
                   (every (lambda (x y) (= (length x) (length y))) (cdr source) target))
          (dolist (key leaves)
            ;; Extra keys do not name source positions. The observations
            ;; can thereby distinguish which sequence supplies the length.
            (when (every (lambda (x y) (>= (length x) (length y))) (cdr key) target)
              (funcall add (order-route p source key)))))))))

;;; Other uses of the pair space. A relation marks edges (i,j) by a
;;; predicate on positions and a predicate on data. Push forward to the
;;; number of neighbours of i. Any two edge sets with the same degrees
;;; are interchangeable for every downstream predicate on that column.
;;; Only this search is quotiented. No other route inherits an exclusion.

(defun relation-tests (terms columns size ledger)
  "Small predicates on distinct input tuples. Return their pullbacks.
Columns that fault on any tuple cannot label every pair."
  (let ((n (length (first columns))))
    (charge ledger :transport (* (length terms) n))
    (multiple-value-bind (ids k) (group-rows columns n)
      (let ((bank (make-bank (make-space k :name :edge-classes) *grammar* :types '(:bool)))
            (rows (make-array k)))
        (dotimes (r n) (setf (svref rows (svref ids r)) r))
        (loop for tm in terms for col in columns do (add-leaf bank tm (reindex rows col)))
        (dolist (v (cdr (assoc :int *constants*))) (add-constant bank (constant-entry-value v) :int))
        (enumerate bank size ledger (remaining-work ledger most-positive-fixnum))
        (incf (search-classes *search*) (bank-size bank))
        (loop for c across (bank-all bank)
              when (and (eq :bool (cls-type c)) (values-only-p (cls-col c))
                        (non-constant-col-p (cls-col c)))
                do (charge ledger :transport n)
                and collect (cons (cls-term c) (reindex ids (cls-col c))))))))

(defun relation-degrees (n home left right ledger)
  (charge ledger :transport (length home))
  (let ((out (make-array n :initial-element 0)))
    (loop for k across home for j from 0
          when (and (svref right j) (or (null left) (svref left j))) do (incf (svref out k)))
    out))

(defun signed-relations (predicates ledger)
  ;; Both sides of a Boolean partition define edge sets. They need
  ;; separate degrees, even though they induce the same equivalence.
  (let ((seen (make-hash-table :test 'equalp)) (extra nil))
    (loop for (nil . col) in predicates do (setf (gethash col seen) t))
    (loop for (test . col) in predicates do
      (charge ledger :transport (length col))
      (let ((other (map 'simple-vector #'not col)))
        (unless (gethash other seen)
          (push (cons (app 'if test (false) (true)) other) extra))))
    (append predicates (nreverse extra))))

(defun degree-counts-fit-p (wanted home degrees predicate ledger)
  "Check all row cardinalities before materializing a proposal, even for
a selection with an ambiguous embedding. A positive test still needs replay."
  (charge ledger :transport (+ (length home) (length wanted)))
  (let ((counts (make-array (length wanted) :initial-element 0)))
    (loop for r across home for d across degrees
          when (svref predicate d) do (incf (svref counts r)))
    (col= wanted counts)))

(defun selection-term (op xs i keep)
  (let ((idx (app 'where (app 'length xs) (lam (list i) keep))))
    (ecase op (:count (app 'length idx)) (:indices idx) (:select (app 'gather xs idx)))))

(defun degree-guard (xs j deg index-test key-test result-test)
  (let* ((relation (if index-test (app 'if index-test key-test (false)) key-test))
         (degree (app 'length (app 'where (app 'length xs) (lam (list j) relation)))))
    (substitute-free result-test (list (cons deg degree)))))

(defun selection-offer (p modes xs i guard ways)
  ;; Encode which projection, input pair and arity, as well as
  ;; which predicate(s) in this bank. A forward check is compulsory.
  (let ((factor (* 3 2 (expt (length (sequence-leaves p)) 2))))
    (loop for mode in modes for tm = (selection-term mode xs i guard)
          thereis (and (satisfies-p p tm) (offer p tm :alternatives (* ways factor) :strict t)))))

(defun try-unary-tests (p modes source keys wanted home ii ledger)
  ;; Test the lower dimensional explanation before lifting to pairs.
  (let* ((i (bound-var 0 :int)) (xs (car source))
         (column (element-column (reindex home (cdr keys)) ii))
         (tests (relation-tests (list (app 'at (car keys) i)) (list column) 7 ledger))
         (ids (iota-vector (length home))))
    (loop for (pred . mask) in tests
          thereis (and (degree-counts-fit-p wanted home ids mask ledger)
                       (selection-offer p modes xs i pred (length tests))))))

(defun try-degree-tests (p modes source keys lengths wanted ledger positions)
  (multiple-value-bind (space home ii) (explode (problem-space p) lengths)
    (when (try-unary-tests p modes source keys wanted home ii ledger)
      (return-from try-degree-tests t))
    (multiple-value-bind (pairs parent jj) (explode space (reindex home lengths))
      (declare (ignore pairs))
      (let* ((i (bound-var 0 :int)) (j (bound-var 1 :int)) (deg (bound-var 2 :int))
             (pos (reindex parent ii)) (src (reindex (reindex parent home) (cdr keys)))
             (index-tests (funcall positions i j pos jj ledger))
             (key-tests (signed-relations
                         (relation-tests (list (app 'at (car keys) i) (app 'at (car keys) j))
                                         (list (element-column src pos) (element-column src jj)) 3 ledger)
                         ledger))
             (tests (relation-tests (list deg) (list (iota-vector (1+ (reduce #'max lengths)))) 3 ledger))
             (seen (make-hash-table :test 'equalp))
             (choices (* (length index-tests) (length key-tests) (length tests))))
        (dolist (row index-tests)
          (dolist (key key-tests)
            (let ((counts (relation-degrees (length home) parent (cdr row) (cdr key) ledger)))
              (unless (gethash counts seen)
                (setf (gethash counts seen) t)
                (dolist (test tests)
                  (when (degree-counts-fit-p wanted home counts (cdr test) ledger)
                    (let ((guard (degree-guard (car source) j deg (car row) (car key) (car test))))
                      (when (selection-offer p modes (car source) i guard choices)
                        (return-from try-degree-tests t)))))))))))))

(defun degree-route (p modes source keys lengths wanted n positions)
  (make-route
   :name :degree :bound (constantly 4)
   :cost (lambda () (* n (length *grammar*)))
   :step (lambda (budget)
           (let ((ledger (search-ledger *search*)))
             (with-work-limit (ledger (floor budget 8) nil)
               (try-degree-tests p modes source keys lengths wanted ledger positions)))
           :exhausted)))

(defun degree-modes (type target source lengths)
  (if (eq type :int) '(:count)
      (append (when (and (equal type (term-type (car source)))
                         (every (lambda (y x) (left-monotone-positions y x #'cell=)) target (cdr source)))
                '(:select))
              (when (every (lambda (y l) (left-monotone-positions y (iota-vector l) #'eql)) target lengths)
                '(:indices)))))

(defun degree-geometry ()
  ;; Different keys for the same source use one position space. Only
  ;; publish the table after a complete enumeration at this bound.
  (let ((cache nil))
    (lambda (i j pos jj ledger)
      (or cache
          (let ((tests (cons nil (relation-tests (list i j) (list pos jj) 5 ledger))))
            (when (plusp (remaining-work ledger 1)) (setf cache tests))
            tests)))))

(defun add-degree-routes (p target add)
  (let ((type (problem-type p)) (inputs (sequence-leaves p)))
    (when (and inputs (subsetp '(length where at) *grammar*)
               (or (eq type :int) (equal type (seq-of :int))))
      (let ((wanted (if (eq type :int) target (map 'simple-vector #'length target))))
        (loop for source in inputs for lengths = (map 'simple-vector #'length (cdr source))
              for n = (loop for x across lengths sum (* x x))
              for modes = (and (<= 1 n 4096) (every (lambda (y l) (<= 0 y l)) wanted lengths)
                               (degree-modes type target source lengths))
              when modes do
                (let ((positions (degree-geometry)))
                  (loop for key in inputs
                        when (every (lambda (x l) (>= (length x) l)) (cdr key) lengths)
                          do (funcall add (degree-route p modes source key lengths wanted n positions)))))))))
