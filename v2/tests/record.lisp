(in-package #:lisploop2)

;;; Contracts of the two kinds of cell that reflection needs, and of the record of a search
;;; (plan sections 5.2 and 7.4): a cell may hold a term; a cell may refer to a row of a space,
;;; so that a column may be a map; a cell that has nothing to hold is not a fault; and a search
;;; is written down as two spaces joined by maps, which the store reads with the operations it
;;; has for any space.

(deftest test-a-cell-holds-a-term
  (let* ((env '((x . :int) (y . :int)))
         (x (var 'x :int)) (y (var 'y :int)) (k (hole '?k :int))
         (sum (parse-term '(+ x y) env)) (product (parse-term '(* x y) env))
         (open (parse-term '(+ x ?k) env))
         (column (vector sum product sum open product)))
    ;; a term is stored once, so a term written twice is one cell
    (check (cell= sum (parse-term '(+ x y) env)))
    (check (not (cell= sum product)))
    (check-equal (cell-hash sum) (cell-hash (parse-term '(+ x y) env)))
    (check (value-of-type-p sum (term-of :int)))
    (check (not (value-of-type-p sum (term-of :bool))))
    (check (not (value-of-type-p 3 (term-of :int))))
    ;; the store's own operations read a column of terms: group-by, the dependency test, a bank
    (multiple-value-bind (groups count) (group-rows (list column) 5)
      (check-equal 3 count)
      (check-equal (vector 0 1 0 2 1) groups))
    (check-equal 1 (nth-value 1 (dependency (map 'simple-vector #'term-size column) (list column) 5)))
    (check (< (nth-value 1 (dependency column (list (vector 0 0 0 0 0)) 5)) 1))
    (let* ((bank (make-bank (make-space 5) '()))
           (class (add-leaf bank (var 'code (term-of :int)) column)))
      (check (eq class (lookup bank (copy-seq column) (term-of :int))))
      (check (eq class (add-leaf bank (var 'again (term-of :int)) (copy-seq column)))))
    ;; a term as a constant is quoted code: it has the term as its value, and it is one node
    (let ((quoted (const sum (term-of :int))))
      (check (eq sum (values (run-term quoted nil))))
      (check-equal '(quote (+ x y)) (term->sexp quoted))
      (check-equal 1 (nodes (term-size quoted)))
      (check (eq quoted (substitute-term quoted (list (cons x (const 1 :int))))))
      ;; it is written in the scope where it stands, and read back as itself
      (check (eq quoted (decode-term (encode-term quoted (list x y)) (term-of :int) (list x y)))))
    ;; a term with holes has a code wherever its holes are in scope
    (let ((scope (list x y k)))
      (check (eq open (decode-term (encode-term open scope) :int scope)))
      (check-equal (term-bits sum scope) (term-bits open scope) "a hole costs what a variable costs")
      (check (handler-case (progn (term-bits open (list x y)) nil) (error () t))))
    ;; a column of terms without free leaves has a description length
    (let ((closed (vector (parse-term '(+ 1 2) nil) (parse-term '(* 3 3) nil))))
      (check-equal (+ (term-bits (svref closed 0) nil) (term-bits (svref closed 1) nil))
                   (column-bits closed (term-of :int))))))

(deftest test-none-is-not-a-fault
  (let ((fault (make-fault 'at (list (vector) 0)))
        (env '((x . :int))))
    ;; a cell with nothing to hold and a cell where a computation failed are two cells
    (check (cell= *none* (make-none)))
    (check (not (cell= *none* fault)))
    (check (not (cell= fault *none*)))
    (check (/= (cell-hash *none*) (cell-hash fault)))
    (check (not (col= (vector 1 *none*) (vector 1 fault))))
    ;; so group-by keeps them apart
    (check-equal 3 (nth-value 1 (group-rows (list (vector 1 *none* fault *none*)) 4)))
    ;; a strict operator passes NONE on, as it passes any status
    (check (none-p (values (run-term (parse-term '(+ x 1) env) (list (cons 'x *none*))))))
    ;; TRY replaces a failure. NONE is not one, so it stays
    (check-equal 0 (values (run-term (parse-term '(try x 0) env) (list (cons 'x fault)))))
    (check (none-p (values (run-term (parse-term '(try x 0) env) (list (cons 'x *none*))))))
    ;; and the same on a column
    (let ((space (make-space 3)) (leaves (list (cons 'x (vector 1 *none* fault)))))
      (check (col= (vector 2 *none* fault) (term-column (parse-term '(+ x 1) env) space leaves)))
      (check (col= (vector 1 *none* 0) (term-column (parse-term '(try x 0) env) space leaves))))))

(deftest test-a-column-of-rows-is-a-map
  (let* ((rows (make-space 3 :name :rows))
         (sequences (vector (vector 5 6 7) (vector) (vector 8 9))))
    (multiple-value-bind (positions home index) (explode rows (map 'simple-vector #'length sequences) :name :positions)
      (let* ((elements (element-column (reindex home sequences) index))
             ;; an endomap that is not total: the position before this one in its sequence
             (previous (coerce (loop for i across index for r from 0
                                     collect (if (plusp i) (1- r) *none*))
                               'simple-vector))
             (before (reindex previous elements)))
        ;; the map that unnesting returns is a column of row references like any other
        (check (every (lambda (r) (value-of-type-p r (row-of rows))) home))
        (check (not (value-of-type-p 3 (row-of rows))))
        (check (col= sequences (collect home 3 elements)))
        ;; along the endomap: the element before. The first position of a sequence has no
        ;; position before it, so it holds NONE; reading before the start of a sequence is a fault
        (check-equal 2 (count-if #'none-p before))
        (loop for b across before for e across (element-column (reindex home sequences) index -1)
              do (check (if (none-p b) (fault-p e) (cell= b e))))
        ;; one map reindexed along another is the two composed: the row of the position before
        (check (col= (map 'simple-vector (lambda (r p) (if (none-p p) p r)) home previous)
                     (reindex previous home)))
        ;; a second map out of the same space, into a space made by group-by: the positions that
        ;; hold a value with the same remainder by 2
        (multiple-value-bind (groups count)
            (group-rows (list (map 'simple-vector (lambda (e) (mod e 2)) elements)) (space-n positions))
          (let ((parities (make-space count :name :parities)))
            (check-equal 2 count)
            (check (every (lambda (g) (value-of-type-p g (row-of parities))) groups))
            (check-equal (vector (vector 5 7 9) (vector 6 8)) (collect groups count elements))
            ;; a row without an image is gathered nowhere
            (check-equal 3 (reduce #'+ (map 'list #'length (collect previous (space-n positions) elements))))
            ;; a map costs the bits to name a row of the space it leads to, for each of its rows
            (check-equal (space-n positions) (column-bits groups (row-of parities)))
            (check-equal (* (space-n positions) 2) (column-bits home (row-of rows)))))))
    ;; two spaces of one size are two types: a variable over one is not a variable over the other
    (let ((a (make-space 4)) (b (make-space 4)))
      (check (not (eq (var 'm (row-of a)) (var 'm (row-of b)))))
      (check (eq b (second (term-type (var 'm (row-of b))))))
      (check (eq (var 'm (row-of a)) (var 'm (row-of a)))))))

(defun record-of (specs &key (budget 20000000))
  "Solve each of SPECS, a list of (name params returns rows), into one record. Returns the
record, the outcomes, and the outcomes of the same searches made without a record."
  (let* ((tasks (loop for spec in specs collect (apply #'read-task spec)))
         (plain (loop for task in tasks collect (solve-task task :budget budget)))
         (*record* (make-record)))
    (values *record* (loop for task in tasks collect (solve-task task :budget budget)) plain)))

(defparameter *record-specs*
  '((add-k ((x0 (:seq :int)) (x1 :int)) (:seq :int)
     (((() 2) ()) (((3) 1) (4)) (((1 3) 5) (6 8)) (((4 1 3) 0) (4 1 3)) (((2 2) 7) (9 9))))
    (keep-positive ((x0 (:seq :int))) (:seq :int)
     (((()) ()) (((3 -1 4)) (3 4)) (((-2 -5)) ()) (((1 2)) (1 2)) (((0 7 -3 9)) (7 9)) (((-6 5)) (5))))
    (total ((x0 (:seq :int))) :int
     (((()) 0) (((3 4)) 7) (((1 -3 5)) 3) (((6)) 6) (((2 2 2 2)) 8)))
    (both ((x0 :int) (x1 :int)) (:tuple :int :int)
     (((1 5) (6 5)) ((2 2) (4 4)) ((9 1) (10 9)) ((-3 4) (1 -12)) ((0 7) (7 0)) ((6 6) (12 36))))))

(deftest test-a-search-is-the-same-with-a-record
  (with-fresh-library
    (multiple-value-bind (record outcomes plain) (record-of *record-specs*)
      (loop for with in outcomes for without in plain
            do (check (eq (outcome-program with) (outcome-program without)))
               (check-equal (outcome-search-work without) (outcome-search-work with))
               (check-equal (outcome-status without) (outcome-status with)))
      ;; once a task is over the record holds cells only, and no problem
      (check (null (record-live record)))
      (check (null (record-fresh record)))
      (check (plusp (length (record-problems record)))))
    ;; and with no record nothing is written
    (let ((record (make-record)))
      (solve-task (apply #'read-task (first *record-specs*)))
      (check-equal 0 (length (record-problems record))))))

(deftest test-a-search-with-the-law-route-is-recorded
  ;; The law route is off by default, so the specs above never step it. Every route that a
  ;; search can step needs a number in the record (*ROUTE-NAMES*).
  (let* ((*library* '()) (*solvers* '()) (*law-solvers* (arithmetic-solvers)) (*use-laws* t)
         (task (read-task 'conserved '((x0 :int) (x1 :int)) :int *conserved-rows*))
         (without (solve-task task :budget 300000))
         (*record* (make-record))
         (with (solve-task task :budget 300000)))
    (check-equal :solved (outcome-status with))
    (check (eq (outcome-program without) (outcome-program with)))
    (check-equal (outcome-search-work without) (outcome-search-work with))
    (let ((step-columns (nth-value 3 (derivation *record*))))
      (check (find (position :law *route-names*) (column-named 'route step-columns))
             "a step of the law route is in the record"))))

(deftest test-the-record-is-two-spaces
  (with-fresh-library
    (multiple-value-bind (record outcomes) (record-of *record-specs*)
      (multiple-value-bind (problems problem-columns steps step-columns) (derivation record)
        (flet ((of-problem (name) (column-named name problem-columns))
               (of-step (name) (column-named name step-columns)))
          (let ((parent (of-problem 'parent)) (problem (of-step 'problem))
                (n (space-n problems)))
            ;; every cell is a value of its column's type, or NONE. No cell of a record is a fault
            (loop for (variable . column) in (append problem-columns step-columns)
                  do (check (every (lambda (cell) (or (none-p cell) (value-of-type-p cell (term-type variable))))
                                   column)
                            (format nil "the column ~a" variable)))
            (check-equal (list n (space-n steps)) (list (length parent) (length problem)))
            ;; PARENT is an endomap that is not total: one root for each task, and every other
            ;; problem was posed after the problem that posed it
            (check-equal (length *record-specs*) (count-if #'none-p parent))
            (check (loop for r below n always (or (none-p (svref parent r)) (< (svref parent r) r))))
            ;; the work of each search is the work of the steps of its root problem. The steps
            ;; of the roots are a sub-space, and the root of a step is read along two maps.
            (let* ((of-a-root (map 'simple-vector #'none-p (reindex problem parent)))
                   (root-steps (nth-value 1 (subspace steps of-a-root)))
                   (work (collect (reindex root-steps problem) n (reindex root-steps (of-step 'spent)))))
              (check-equal (mapcar #'outcome-search-work outcomes)
                           (loop for r below n
                                 when (none-p (svref parent r))
                                   collect (reduce #'+ (svref work r)))))
            ;; the classes of a root are all the classes that its search stored
            (check (loop for r below n
                         always (or (not (none-p (svref parent r)))
                                    (>= (svref (of-problem 'classes) r)
                                        (loop for q below n
                                              when (eql r (svref parent q))
                                                maximize (svref (of-problem 'classes) q))))))
            ;; how a problem was posed is a term, and the problem's own hole is one of its holes
            (loop for r below n
                  for construct = (svref (of-problem 'construct) r)
                  for requirement = (svref (of-problem 'requirement) r)
                  do (check (eq (none-p construct) (none-p (svref parent r))))
                     (unless (none-p construct)
                       (check (subsetp (term-holes requirement) (term-holes construct)))))
            (flet ((written (column) (map 'list (lambda (cell) (if (none-p cell) :none (term->sexp cell))) column)))
              (check (member '(= (tabulate ?n (lambda (v0) ?e)) wanted) (written (of-problem 'construct)) :test #'equal))
              (check (member '(= (tuple ?s0 ?s1) wanted) (written (of-problem 'construct)) :test #'equal))
              (check (member '(= ?s1 wanted) (written (of-problem 'requirement)) :test #'equal))
              (check (member '(= (fold ?init (lambda (v0 v1) ?step) x0) wanted) (written (of-problem 'requirement))
                             :test #'equal))
              ;; the answer of a solved problem is its requirement with nothing left open
              (check (member '(= (* x0 x1) wanted) (written (of-problem 'answer)) :test #'equal)))
            (loop for r below n
                  for answer = (svref (of-problem 'answer) r)
                  do (check (eq (= 1 (svref (of-problem 'outcome) r)) (not (none-p answer))))
                     (unless (none-p answer) (check (null (term-holes answer)))))
            (check-equal (loop for outcome in outcomes
                               collect (term->sexp (app '= (outcome-program outcome)
                                                        (wanted (term-type (outcome-program outcome))))))
                         (loop for r below n
                               when (none-p (svref parent r))
                                 collect (term->sexp (svref (of-problem 'answer) r))))
            ;; group-by reads the record: the steps by route, and the problems by requirement
            (check (< 1 (nth-value 1 (group-rows (list (of-step 'route)) (space-n steps))) 12))
            (check (< 1 (nth-value 1 (group-rows (list (of-problem 'requirement)) n)) n))))))))

(deftest test-a-search-reads-the-record
  (with-fresh-library
    (multiple-value-bind (problems problem-columns steps step-columns)
        (derivation (record-of *record-specs*))
      (declare (ignore problems))
      ;; the steps that had a route, with the rows of each step's problem brought along the map
      (multiple-value-bind (stepped back)
          (subspace steps (map 'simple-vector (lambda (r) (not (none-p r))) (column-named 'route step-columns)))
        (let* ((leaves (append
                        (loop for (variable . column) in step-columns
                              when (eq :int (term-type variable))
                                collect (cons variable (reindex back column)))
                        (list (cons (var 'rows :int)
                                    (reindex back (reindex (column-named 'problem step-columns)
                                                           (column-named 'rows problem-columns)))))))
               (predicted (cdr (assoc (var 'predicted :int) leaves)))
               (spent (cdr (assoc (var 'spent :int) leaves)))
               (*search* (make-search-state))
               (problem (make-problem :label "the record" :space stepped :leaves leaves :type :bool
                                      :target (map 'simple-vector (lambda (p s) (< p s)) predicted spent)))
               (answer (advance problem 5000000)))
          (check (> (space-n stepped) 50))
          (check-equal '(< predicted spent) (and answer (term->sexp answer))))))))

;;; --- the readers of the record (reflect.lisp) ---

(deftest test-a-tally-is-a-table-in-the-store
  ;; six rows in three groups, by two keys
  (let ((a (vector 1 1 2 2 1 3)) (b (vector 0 0 0 0 0 5)) (cells (vector 10 20 30 40 50 60)))
    (multiple-value-bind (table columns map)
        (tally (list (cons (var 'a :int) a) (cons (var 'b :int) b)) (list (cons (var 'cells :int) cells)) 6)
      (check-equal 3 (space-n table))
      (check (equalp (vector 1 2 3) (column-named 'a columns)) "the groups are in the order they first appear")
      (check (equalp (vector 0 0 5) (column-named 'b columns)))
      (check (equalp (vector 3 2 1) (column-named 'count columns)))
      (check (equalp (vector 80 70 60) (column-named 'cells columns)))
      ;; the third value is the map from the rows to the table: a column of the table moves along it
      (check (equalp (vector 0 0 1 1 0 2) map))
      (check (equalp (vector 80 80 70 70 80 60) (reindex map (column-named 'cells columns))))
      ;; a table is a space with columns, so it can be tallied again
      (multiple-value-bind (again again-columns)
          (tally (list (cons (var 'b :int) (column-named 'b columns)))
                 (list (cons (var 'cells :int) (column-named 'cells columns))) (space-n table))
        (check-equal 2 (space-n again))
        (check (equalp (vector 150 60) (column-named 'cells again-columns))))))
  (multiple-value-bind (column names) (coded '(leaf fold leaf (a b) (a b) fold))
    (check (equalp (vector 0 1 0 2 2 1) column))
    (check-equal '(leaf fold (a b)) names)))

(deftest test-the-readers-of-the-record
  (with-fresh-library
    (multiple-value-bind (record outcomes) (record-of *record-specs*)
      (multiple-value-bind (problems problem-columns steps step-columns) (derivation record)
        (let ((work (reduce #'+ outcomes :key #'outcome-search-work)))
          ;; what the steps of each route cost: every step is in one row, and so is every cell
          (multiple-value-bind (table columns kinds) (route-calibration record)
            (check (plusp (space-n table)))
            (check-equal (space-n steps) (reduce #'+ (column-named 'count columns)))
            (check-equal (reduce #'+ (column-named 'spent step-columns))
                         (reduce #'+ (column-named 'spent columns)))
            (check (every (lambda (kind) (< -1 kind (length kinds))) (column-named 'kind columns)))
            (check (member '(?h) kinds :test #'equal) "no root problem among the kinds")
            ;; the steps of the roots hold every cell of the searches, and their first steps are apart
            (multiple-value-bind (root move) (step-readings problems problem-columns step-columns)
              (check-equal work (loop for of-a-root across root
                                      for spent across (column-named 'spent step-columns)
                                      when of-a-root sum spent))
              (check-equal (length *record-specs*)
                           (loop for of-a-root across root for m across move
                                 count (and of-a-root (= m -1)))
                           "one first step for each task"))
            ;; a prediction is counted for a step that had a route, and for no other
            (check (every (lambda (route predicted) (or (>= route 0) (zerop predicted)))
                          (column-named 'route columns) (column-named 'predicted columns))))
          ;; which constructs pose problems that get solved: every problem but the roots
          (multiple-value-bind (table columns ways kinds) (construct-table record)
            (declare (ignore kinds))
            (check (plusp (space-n table)))
            (check-equal (- (space-n problems) (length *record-specs*))
                         (reduce #'+ (column-named 'count columns)))
            (check (every #'<= (column-named 'solved columns) (column-named 'count columns)))
            (check (member 'tabulate ways) "no problem was posed by a tabulate")
            (check (plusp (reduce #'+ (column-named 'solved columns)))))
          ;; the operators of the accepted answers, counted from the record and from the outcomes
          (let ((from-outcomes (make-hash-table :test 'eq)) (used (names-used record)))
            (labels ((walk (term)
                       (when (member (term-kind term) '(:app :lam))
                         (when (eq :app (term-kind term))
                           (incf (gethash (op-name (term-head term)) from-outcomes 0)))
                         (mapc #'walk (term-args term)))))
              ;; An underdetermined fit is visible in the derivation but
              ;; contributes no uses to a learned price.
              (dolist (outcome outcomes)
                (when (eq :solved (outcome-status outcome)) (walk (outcome-program outcome)))))
            (check-equal (count :solved outcomes :key #'outcome-status)
                         (length (accepted-instances record)))
            (check (plusp (length used)))
            (check-equal (hash-table-count from-outcomes) (length used))
            (check (every (lambda (entry) (eql (cdr entry) (gethash (car entry) from-outcomes))) used))
            (check (equal used (sort (copy-list used) #'> :key #'cdr)) "the most used name is not first")
            ;; it is the form from which a name is priced by its use: the most used name is
            ;; cheaper than a name that was never used
            (let* ((*name-counts* used) (prices (use-prices)))
              (check (< (gethash (car (first used)) prices) (gethash :unused prices))))))))))
