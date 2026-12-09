(in-package #:lisploop2)

;;; Contracts of the store core. These are the test contracts that plan section 9 names as an
;;; asset independent of the code, restated for the store: budget obedience and resumption
;;; parity, agreement of the two evaluators, and the identities of the change of space.

(defparameter *int-env* '((x . :int) (y . :int) (z . :int) (xs . (:seq :int)) (b . :bool)))

(defun pt (sexp &optional (env *int-env*)) (parse-term sexp env))
(defun val (sexp env &optional (types *int-env*)) (values (run-term (parse-term sexp types) env)))

(deftest test-cells
  (check (cell= 3 3))
  (check (not (cell= 3 4)))
  (check (cell= (vector 1 2 (vector 3)) (vector 1 2 (vector 3))))
  (check (not (cell= (vector 1 2) (vector 1 2 3))))
  (check (not (cell= (vector) nil)) "the empty sequence is not false")
  (check (cell= (list 1 t) (list 1 t)))
  (check (cell= (make-fault '/ '(1 0)) (make-fault 'at '(2))) "faults are equal whatever their detail")
  (check (not (cell= (make-fault '/ '(1 0)) *fuel-out*)) "a fault is not a cut-off")
  (check (not (cell= (make-pending '(f 1)) (make-pending '(f 2)))))
  (check (cell= (make-pending '(f 1)) (make-pending '(f 1))))
  (check (= (cell-hash (vector 1 2)) (cell-hash (vector 1 2))))
  (check (= (cell-hash (make-fault '/ '(1 0))) (cell-hash (make-fault 'at '(2)))))
  (check (col= (vector 1 (vector 2) nil) (vector 1 (vector 2) nil)))
  (check (= (col-hash (vector 1 (vector 2) nil)) (col-hash (vector 1 (vector 2) nil)))))

(deftest test-types
  (check-equal '((?a . :int)) (match-type '(:seq ?a) '(:seq :int) nil))
  (check-equal :fail (match-type '(?a ?a) '(:int :bool) nil))
  (check-equal :fail (match-type '?n :bool nil))
  (check-equal '((?n :gf 3)) (match-type '?n '(:gf 3) nil))
  (check (value-of-type-p (vector 1 2) '(:seq :int)))
  (check (not (value-of-type-p (vector 1 t) '(:seq :int))))
  (check (not (value-of-type-p 3 '(:gf 3))))
  (check (value-of-type-p (list 1 nil) '(:tuple :int :bool))))

(deftest test-terms
  (check (eq (pt '(+ x (* y 2))) (pt '(+ x (* y 2)))) "a term is stored once")
  (check (not (eq (pt '(+ x y)) (pt '(+ y x)))))
  ;; four nodes of one each, and the constant 2, which *CONSTANTS* does not list and which
  ;; therefore counts by the bits of its code: a node and a quarter
  (check-equal 5 (term-size (pt '(+ x (* y 1)))))
  (check-equal 5.25d0 (term-size (pt '(+ x (* y 2)))))
  (check-equal :int (term-type (pt '(at xs (+ x 1)))))
  (check-equal '(:seq :int) (term-type (pt '(tabulate x (lambda (i) (* i i))))))
  (check-equal '(:seq :bool) (term-type (pt '(tabulate x (lambda (i) (< i y))))))
  (check-equal '(+ x (* y 2)) (term->sexp (pt '(+ x (* y 2)))))
  (dolist (sexp '((if (< x y) (- y x) 0)
                  (fold 0 (lambda (acc e) (+ acc e)) xs)
                  (tabulate (length xs) (lambda (i) (at xs (- (- (length xs) i) 1))))
                  (try (/ x y) 0)
                  (= b (< x 1))
                  (where (length xs) (lambda (j) (= (at xs j) x)))))
    (check (equal sexp (term->sexp (pt sexp))) (format nil "~s does not print as written" sexp)))
  (check-equal (list (var 'x :int) (var 'xs '(:seq :int)))
               (term-variables (pt '(tabulate x (lambda (i) (+ (at xs i) x))))))
  (check-equal (pt '(+ (* y y) 1)) (substitute-term (pt '(+ x 1)) (list (cons (var 'x :int) (pt '(* y y))))))
  ;; a numeric literal takes the type of its context
  (let ((env `((a . ,(gf 5)))))
    (check-equal (gf 5) (term-type (parse-term '(+ a 3) env)))
    (check-equal (gf 5) (term-type (second (term-args (parse-term '(+ a 3) env)))))))

(deftest test-evaluator
  (let ((env `((x . 5) (y . -2) (z . 0) (xs . ,(vector 3 4 10)) (b . t))))
    (check-equal 1 (val '(+ x (* y 2)) env))
    (check-equal -3 (val '(/ x y) env) "integer division rounds down")
    (check-equal -1 (val '(mod x y) env) "mod takes the sign of the divisor")
    (check (fault-p (val '(/ x z) env)))
    (check (fault-p (val '(mod x z) env)))
    (check (fault-p (val '(at xs 3) env)))
    (check (fault-p (val '(at xs (- 0 1)) env)))
    (check (fault-p (val '(+ 1 (at xs 3)) env)) "a fault passes through a strict operator")
    (check-equal 7 (val '(if b 7 (/ x z)) env) "the branch not taken is not evaluated")
    (check-equal 9 (val '(try (/ x z) 9) env))
    (check-equal 2 (val '(try (- x 3) 9) env))
    (check-equal (vector 10 4 3) (val '(tabulate (length xs) (lambda (i) (at xs (- (- (length xs) i) 1)))) env))
    (check (fault-p (val '(tabulate (length xs) (lambda (i) (at xs (+ i 1)))) env))
           "a sequence cannot hold a fault, so the whole sequence fails")
    (check-equal (vector) (val '(tabulate z (lambda (i) i)) env))
    (check (fault-p (val '(tabulate y (lambda (i) i)) env)))
    (check-equal 17 (val '(fold 0 (lambda (acc e) (+ acc e)) xs) env))
    (check-equal (vector 3 7 17) (val '(scan 0 (lambda (acc e) (+ acc e)) xs) env))
    (check-equal (vector 1 2) (val '(where (length xs) (lambda (j) (< 3 (at xs j)))) env))
    (check-equal 3 (val '(length xs) env))
    ;; a function-valued input
    (let ((types (append '((f . (:fn (:int :int) :int))) *int-env*))
          (env (acons 'f (primitive-fnval '- :int :int) env)))
      (check-equal 7 (val '(call f x y) env types))
      (check-equal (vector 1 6) (val '(tabulate (- (length xs) 1) (lambda (i) (call f (at xs (+ i 1)) (at xs i))))
                                     env types)))))

(deftest test-fields
  (let* ((types `((a . ,(gf 3)) (c . ,(gf 3))))
         (table (loop for a below 3 collect
                  (loop for c below 3 collect (values (run-term (parse-term '(/ a c) types)
                                                                `((a . ,a) (c . ,c))))))))
    (check (every #'fault-p (mapcar #'first table)) "division by zero fails in a field")
    (check-equal '((0 0) (1 2) (2 1)) (mapcar #'rest table))
    (check-equal 1 (values (run-term (parse-term '(* 2 2) nil (gf 3)) nil)))
    (check-equal 2 (values (run-term (parse-term '(- a c) types) '((a . 0) (c . 1)))))))

(deftest test-metering
  (let ((env `((x . 5) (y . -2) (z . 0) (xs . ,(vector 3 4 10)) (b . t))))
    (check-equal 2 (nth-value 1 (run-term (pt '(+ x (* y 2))) env)) "one unit per application")
    (check-equal 1 (nth-value 1 (run-term (pt '(if b 7 (/ x z))) env)))
    (check (fuel-out-p (run-term (pt '(fold 0 (lambda (acc e) (+ acc e)) xs)) env :fuel 3)))
    (check (not (status-p (run-term (pt '(fold 0 (lambda (acc e) (+ acc e)) xs)) env :fuel 7))))
    (check-equal 7 (nth-value 1 (run-term (pt '(fold 0 (lambda (acc e) (+ acc e)) xs)) env)))
    ;; TRY does not hide a cut-off
    (check (fuel-out-p (run-term (pt '(try (fold 0 (lambda (acc e) (+ acc e)) xs) 0)) env :fuel 3)))
    ;; a length that no fuel could pay for is cut off, and no sequence of that length is allocated
    (check (fuel-out-p (run-term (pt '(tabulate (* 1000000 (* 1000000 x)) (lambda (i) i))) env :fuel 1000)))
    ;; a product that no fuel could pay for is not made: a step that squares what it is given
    ;; doubles its length at each element, and 40 doublings is more memory than there is
    (let ((squares (pt '(fold 3 (lambda (acc e) (* acc acc)) xs)))
          (forty (make-array 40 :initial-element 0)))
      (check (fuel-out-p (run-term squares `((xs . ,forty)))))
      (check-equal (expt 3 (expt 2 10)) (values (run-term squares `((xs . ,(subseq forty 0 10)))))
                   "a long product within the fuel is made")
      (check-equal 21 (nth-value 1 (run-term squares `((xs . ,(subseq forty 0 10)))))
                   "and costs one unit, as any product does"))
    ;; the same when a bank evaluates by column, where each cell has its own fuel
    (define-function 'count-up '(n) '(:int) '(tabulate n (lambda (i) i)))
    (let ((buffer (make-array 3)))
      (apply-op-column (find-op 'count-up '(:int)) (list (vector 3 77220864000 2)) buffer 3)
      (check-equal (vector 0 1 2) (svref buffer 0))
      (check (fuel-out-p (svref buffer 1)))
      (check-equal (vector 0 1) (svref buffer 2) "the cell after a cut-off has fuel of its own"))))

(deftest test-ledger
  (let ((ledger (make-ledger)))
    (charge ledger :a 3) (charge ledger :b 2) (charge ledger :a 1)
    (check-equal 6 (ledger-total ledger))
    (check-equal 4 (ledger-count ledger :a))
    (check-equal :cut (with-work-limit (ledger 5 :cut) (charge ledger :a 4) (charge ledger :a 4) :finished))
    (check-equal 11 (ledger-total ledger) "a cut-off charges exactly up to the limit")
    (let ((debt 10))
      (check-equal 4 (pay-debt debt 4 ledger :c))
      (check-equal 6 debt)
      (check-equal 6 (pay-debt debt 100 ledger :c))
      (check-equal 0 debt))))

(deftest test-division-rounds-down-as-mod-does
  ;; the quotient and the remainder belong together, whatever the signs
  (loop for a from -7 to 7
        do (loop for b in '(-3 -2 -1 1 2 3)
                 do (check-equal a (val '(+ (* y (/ x y)) (mod x y)) `((x . ,a) (y . ,b))))))
  (check-equal -4 (val '(/ x y) '((x . -7) (y . 2))) "Python's -7 // 2")
  (check-equal 1 (val '(mod x y) '((x . -7) (y . 2))) "Python's -7 % 2")
  (check-equal -4 (val '(/ x y) '((x . 7) (y . -2))))
  (check (fault-p (val '(/ x y) '((x . 7) (y . 0))))))

(deftest test-spaces
  (let* ((space (make-space 3))
         (xs (vector (vector 3 1 4) (vector) (vector 2 2)))
         (k (vector 10 20 30)))
    (multiple-value-bind (positions home index) (explode space (map 'simple-vector #'length xs))
      (check-equal 5 (space-n positions))
      (check-equal (vector 0 1 2 0 1) index)
      (check-equal (vector 0 0 0 2 2) home)
      (check-equal (vector 10 10 10 30 30) (reindex home k))
      ;; unnesting a sequence and collecting its elements gives the sequence back
      (check (col= xs (collect home 3 (element-column (reindex home xs) index))))
      (check (fault-p (svref (element-column (reindex home xs) index 1) 2))))
    (multiple-value-bind (sub back) (subspace space (vector t nil t))
      (check-equal 2 (space-n sub))
      (check-equal (vector 10 30) (reindex back k)))))

(deftest test-dependency
  ;; plan section 5.3: with c = a + b, the column b is a function of a and c
  (let* ((rows (loop for a from -3 to 3 append (loop for b from -3 to 3 collect (list a b))))
         (n (length rows))
         (a (map 'simple-vector #'first rows)) (b (map 'simple-vector #'second rows))
         (sum (map 'simple-vector #'+ a b)) (product (map 'simple-vector #'* a b)))
    (check-equal 1 (nth-value 1 (dependency b (list a sum) n)))
    (check (< (nth-value 1 (dependency b (list sum) n)) 1) "the sum alone does not determine b")
    ;; with c = a * b, b is determined by a and c exactly on the rows where a is not zero
    (multiple-value-bind (mask share) (dependency b (list a product) n)
      (check-equal 6/7 share)
      (check (every (lambda (m av) (eq m (/= av 0))) mask a)))
    (multiple-value-bind (groups count) (group-rows (list a) n)
      (check-equal 7 count)
      (check (every (lambda (g av) (= g (+ av 3))) groups a)))))

(deftest test-enumeration
  (let* ((rows (xyz-rows 32 7))
         (whole (rows-bank rows '(x y z) '(+ * -) :constants '(0 1)))
         (ledger (make-ledger)))
    (check-equal :done (enumerate whole 6 ledger most-positive-fixnum))
    (check-equal 6 (bank-done whole))
    (check-equal (* 32 (bank-candidates whole)) (ledger-total ledger) "one unit per cell")
    (check-equal (+ 5 (bank-candidates whole))
                 (+ (bank-size whole) (bank-collisions whole) (bank-dropped whole)))
    ;; every class keeps the smallest term that denotes its column: classes appear in size order
    (check (every (lambda (a b) (<= (cls-size a) (cls-size b))) (bank-all whole) (subseq (bank-all whole) 1)))
    (check (every (lambda (c) (= (cls-size c) (term-size (cls-term c)))) (bank-all whole)))
    ;; x + y and y + x are one class (plan section 5.3)
    (let ((c (lookup whole (map 'simple-vector (lambda (r) (+ (first r) (second r))) rows) :int)))
      (check (and c (= 3 (cls-size c)))))
    ;; resumption parity: any slicing of the budget gives the same bank and the same total work
    (dolist (slice '(1 7 100 1000 33333))
      (let ((sliced (rows-bank rows '(x y z) '(+ * -) :constants '(0 1))) (l2 (make-ledger)))
        (loop for status = (enumerate sliced 6 l2 slice)
              do (check (member status '(:done :cutoff)))
              until (eq status :done))
        (check-equal (ledger-total ledger) (ledger-total l2))
        (check (and (= (bank-size whole) (bank-size sliced))
                    (every (lambda (a b) (and (eq (cls-term a) (cls-term b)) (col= (cls-col a) (cls-col b))))
                           (bank-all whole) (bank-all sliced)))
               (format nil "slices of ~d give a different bank" slice))))
    ;; budget obedience: a call never charges more than its budget
    (let ((bank (rows-bank rows '(x y z) '(+ * -) :constants '(0 1))) (l3 (make-ledger)))
      (dotimes (k 50)
        (let ((before (ledger-total l3)))
          (enumerate bank 6 l3 77)
          (check (<= (- (ledger-total l3) before) 77)))))
    ;; a hook stops the enumeration, which can then go on
    (let ((bank (rows-bank rows '(x y z) '(+ * -) :constants '(0 1))) (l4 (make-ledger))
          (target (map 'simple-vector (lambda (r) (* (first r) (+ (second r) 1))) rows)))
      (setf (bank-on-new bank) (lambda (c) (and (col= (cls-col c) target) c)))
      (let ((found (enumerate bank 6 l4 most-positive-fixnum)))
        (check (cls-p found))
        (check-equal 5 (cls-size found)))
      (setf (bank-on-new bank) nil)
      (check-equal :done (enumerate bank 6 l4 most-positive-fixnum))
      (check-equal (ledger-total ledger) (ledger-total l4))
      (check-equal (bank-size whole) (bank-size bank)))))

(deftest test-enumeration-in-passes
  ;; A bank's DEFER function gives each candidate a rank, and a level is enumerated in one pass
  ;; for each rank given. The bank that results holds the same columns at the same sizes, and
  ;; the work is the same. Between two passes the level is incomplete.
  (let* ((rows (xyz-rows 32 7))
         (whole (rows-bank rows '(x y z) '(+ * -) :constants '(0 1)))
         (ledger (make-ledger)))
    (enumerate whole 6 ledger most-positive-fixnum)
    (loop for (ranks slice) in (list (list 2 most-positive-fixnum) (list 2 53)
                                     (list 5 most-positive-fixnum) (list 5 53))
          do (let ((bank (rows-bank rows '(x y z) '(+ * -) :constants '(0 1))) (l2 (make-ledger))
                   (k 0) (passes 0) (most 0) (at nil))
               (setf (bank-defer bank)
                     (if (= ranks 2)
                         ;; as a predicate: every third candidate waits for a second pass
                         (lambda (op args) (declare (ignore op args)) (zerop (mod (incf k) 3)))
                         ;; as a rank: five passes, and the ranks need not be consecutive
                         (lambda (op args) (declare (ignore op args)) (* 7 (mod (incf k) ranks)))))
               (loop for status = (enumerate bank 6 l2 slice)
                     do (when (eq status :pass)
                          (let ((level (cursor-size (bank-cursor bank))))
                            (incf passes)
                            (check (between-passes-p bank level))
                            (check (< (bank-done bank) level))
                            (check (plusp (bank-waiting bank)))
                            (check-equal (passes-over bank level) (length (cdr (bank-pass-starts bank))))
                            (setf most (max most (passes-over bank level)))
                            ;; the classes of the passes that are over lie below the last start
                            (check (apply #'<= (append (cdr (bank-pass-starts bank)) (list (bank-size bank)))))
                            (setf at level)))
                     until (eq status :done))
               (check (plusp passes))
               (check-equal (1- ranks) most "one pass for each rank given")
               (check at)
               (check (plusp (bank-put-off bank)))
               (check-equal 0 (bank-waiting bank))
               (check-equal (ledger-total ledger) (ledger-total l2) "the same work")
               (check-equal (bank-candidates whole) (bank-candidates bank))
               (check-equal (bank-size whole) (bank-size bank))
               ;; the same columns at the same sizes; only the order within a level differs
               (check (every (lambda (c)
                               (let ((other (lookup bank (cls-col c) (cls-type c))))
                                 (and other (= (cls-size c) (cls-size other)))))
                             (bank-all whole)))
               (check (every (lambda (a b) (<= (cls-size a) (cls-size b))) (bank-all bank) (subseq (bank-all bank) 1)))
               (check (every (lambda (c) (= (cls-size c) (term-size (cls-term c)))) (bank-all bank)))))))

(deftest test-a-cursor-with-a-window
  ;; A cursor with a window gives the candidates whose newest class from one level lies in a
  ;; range of ids. The windows of the passes of a level, taken in turn, give each candidate that
  ;; takes a class of that level exactly once, and none besides.
  (let* ((rows (xyz-rows 16 7))
         (bank (rows-bank rows '(x y z) '(+ * -) :constants '(0 1)))
         (ledger (make-ledger)) (k 0) (starts nil))
    ;; every operator here takes two arguments, so the levels are 1, 3, 5 and 7
    (enumerate bank 3 ledger most-positive-fixnum)
    (setf (bank-defer bank) (lambda (op args) (declare (ignore op args)) (mod (incf k) 4)))
    (loop for status = (enumerate bank 5 ledger most-positive-fixnum)
          do (when (eq status :pass) (setf starts (cdr (bank-pass-starts bank))))
          until (eq status :done))
    (check-equal 3 (length starts) "four passes")
    (flet ((candidates (&rest keys)
             ;; a table from each candidate that the cursor gives to how often it gave it
             (let ((cursor (apply #'make-cursor :size 7 :ops (copy-list (fix-operators bank)) keys))
                   (seen (make-hash-table :test 'equal)))
               (loop (multiple-value-bind (op args) (next-candidate bank cursor)
                       (when (null op) (return seen))
                       (incf (gethash (cons (op-name op) (mapcar #'cls-id args)) seen 0))))))
           (subset-p (a b) (loop for key being the hash-keys of a always (gethash key b))))
      (let* ((all (candidates)) (with (candidates :need 5)) (without (candidates :without 5))
             (bounds (append (list nil) starts (list nil)))
             (parts (loop for (lo hi) on bounds while (or hi (eq lo (car (last starts))))
                          collect (candidates :need 5 :window (list 5 lo hi))))
             (total (make-hash-table :test 'equal)))
        (check-equal (hash-table-count all) (+ (hash-table-count with) (hash-table-count without)))
        (check-equal 4 (length parts))
        (dolist (part parts)
          (check (plusp (hash-table-count part)))
          (maphash (lambda (key count) (incf (gethash key total 0) count)) part))
        (check-equal (hash-table-count with) (hash-table-count total) "the windows cover the level's candidates")
        (check (subset-p total with))
        (check (loop for count being the hash-values of total always (= count 1)) "each candidate once")
        ;; a window that begins at the first class and has no NEED also gives the candidates
        ;; that take nothing from the level
        (let ((first-part (candidates :window (list 5 nil (first starts)))))
          (check-equal (+ (hash-table-count without) (hash-table-count (first parts)))
                       (hash-table-count first-part))
          (check (subset-p without first-part)))
        ;; a window that does not begin at the first class gives none of them
        (check (subset-p (candidates :window (list 5 (first starts) nil)) with))))))

(deftest test-the-cost-of-a-term-is-no-part-of-what-it-is
  ;; A term is its operator and its arguments. What it costs is read off it under the prices of
  ;; operators and of constants that are in force, so the same term has another size under
  ;; other prices, and it is still the same term.
  (let ((product (pt '(* x 2))) (two (const 2 :int)))
    (check-equal 13/4 (term-size product) "one for *, one for x, and the bits of an unlisted 2")
    (let ((*prices* '((* . 2.25d0))) (*constants* '((:int 0 1 (2 . 1.5d0)))))
      (check (eq product (pt '(* x 2))) "the term written under other prices is the same term")
      (check (eq two (const 2 :int)))
      (check-equal 19/4 (term-size product))
      (check-equal 3/2 (term-size two)))
    (check-equal 13/4 (term-size product) "and its size is again what the prices in force give")))

(deftest test-enumeration-by-cost
  ;; A price need not be a whole number. Here the constant 2 counts for one and a half nodes
  ;; and multiplication for two and a quarter. Costs are double-floats on a binary grid, so
  ;; their sums are exact. The enumeration goes in order of cost.
  (let* ((*constants* '((:int 0 1 (2 . 1.5d0))))
         (*prices* '((* . 2.25d0)))
         (rows (xyz-rows 16 7))
         (whole (rows-bank rows '(x y) '(+ *) :constants '(0 1 2)))
         (ledger (make-ledger)))
    (check-equal 3/2 (term-size (const 2 :int)))
    (check-equal 7/2 (term-size (pt '(+ x 2))) "one for +, one for x, and 3/2")
    (check-equal 17/4 (term-size (pt '(* x y))))
    (check-equal :done (enumerate whole 6 ledger most-positive-fixnum))
    (check-equal 6 (bank-done whole))
    ;; the levels are the costs that occur, in order, and not all of them are whole numbers
    (check (equal (bank-levels whole) (sort (copy-list (bank-levels whole)) #'<)))
    (check (member 3/2 (bank-levels whole) :test #'=))
    (check (member 17/4 (bank-levels whole) :test #'=))
    (check (every (lambda (level) (typep level 'double-float)) (bank-levels whole)))
    ;; a price that is not a binary fraction is snapped to the grid, and sums stay exact
    (check (= (+ (as-cost 0.1d0) (as-cost 0.2d0)) (as-cost 0.3d0)))
    ;; classes appear in order of cost, and each has the cost of its term
    (check (every (lambda (a b) (<= (cls-size a) (cls-size b))) (bank-all whole) (subseq (bank-all whole) 1)))
    (check (every (lambda (c) (= (cls-size c) (term-size (cls-term c)))) (bank-all whole)))
    ;; x + 2 is found with the priced constant, at 7/2, and not as x + (1 + 1), which costs 5
    (let ((c (lookup whole (map 'simple-vector (lambda (r) (+ (first r) 2)) rows) :int)))
      (check c)
      (check-equal 7/2 (and c (cls-size c)))
      (check-equal '(+ x 2) (and c (term->sexp (cls-term c)))))
    ;; the same bank when the budget is cut into small slices
    (let ((sliced (rows-bank rows '(x y) '(+ *) :constants '(0 1 2))) (calls 0))
      (loop until (eq :done (enumerate sliced 6 (make-ledger) 37)) do (incf calls))
      (check (> calls 3))
      (check-equal (bank-size whole) (bank-size sliced))
      (check (every (lambda (a b) (and (eq (cls-term a) (cls-term b)) (= (cls-size a) (cls-size b))))
                    (bank-all whole) (bank-all sliced)))))
  ;; with every price one, the levels are sizes
  (let ((bank (rows-bank (xyz-rows 16 7) '(x y) '(+ *) :constants '(0 1))))
    (enumerate bank 5 (make-ledger) most-positive-fixnum)
    (check-equal '(1 3 5) (bank-levels bank))))

(deftest test-evaluators-agree
  ;; the column a class holds equals the row-by-row value of its term, for every operator
  (let* ((rows (xyz-rows 24 3 :lo -4 :hi 4))
         (bank (rows-bank rows '(x y z) '(+ * - / mod < = if try) :constants '(0 1 2)))
         (ledger (make-ledger)) (cells 0) (bad 0) (faults 0))
    (enumerate bank 5 ledger most-positive-fixnum)
    (loop for c across (bank-all bank)
          do (loop for row in rows for r from 0
                   do (let ((cell (svref (cls-col c) r)))
                        (incf cells)
                        (when (fault-p cell) (incf faults))
                        (unless (cell= cell (run-term (cls-term c) (pairlis '(x y z) row)))
                          (incf bad)))))
    (check (> cells 10000))
    (check (> faults 100) "the comparison covers failing cells")
    (check-equal 0 bad)
    ;; TERM-COLUMN, which evaluates a given term on a space, agrees as well
    (let ((leaves (loop for name in '(x y z) for k from 0
                        collect (cons name (map 'simple-vector (lambda (r) (nth k r)) rows)))))
      (dolist (sexp '((+ (* x y) (- z 1)) (if (< x y) (/ x z) (mod y x)) (try (/ x (- y z)) 0)))
        (let ((term (pt sexp)))
          (multiple-value-bind (column work) (term-column term (bank-space bank) leaves)
            (check (plusp work))
            (check (every (lambda (cell row) (cell= cell (run-term term (pairlis '(x y z) row))))
                          column rows))))))))
