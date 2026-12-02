(in-package #:lisploop2)

;;; Contracts of the two kinds of cell that reflection needs, and of the record of a search
;;; (plan sections 5.2 and 7.4): a cell may hold a term; a cell may refer to a row of a space,
;;; so that a column may be a map; and a search is written down as two spaces joined by maps,
;;; which the store reads with the operations it has for any space.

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

(deftest test-a-column-of-rows-is-a-map
  (let* ((rows (make-space 3 :name :rows))
         (sequences (vector (vector 5 6 7) (vector) (vector 8 9)))
         (missing (make-fault 'previous nil)))
    (multiple-value-bind (positions index) (explode rows (map 'simple-vector #'length sequences) :name :positions)
      (let* ((home (space-pmap positions))
             (elements (element-column (reindex positions sequences) index))
             ;; an endomap that is not total: the position before this one in its sequence
             (previous (coerce (loop for i across index for r from 0
                                     collect (if (plusp i) (1- r) missing))
                               'simple-vector)))
        ;; the map a space keeps is a column of row references like any other
        (check (every (lambda (r) (value-of-type-p r (row-of rows))) home))
        (check (not (value-of-type-p 3 (row-of rows))))
        (check (col= (reindex positions sequences) (reindex-along home sequences)))
        (check (col= (collect positions elements) (collect-along home 3 elements)))
        (check (col= sequences (collect-along home 3 elements)))
        ;; along the endomap: the element before, and no value where there is no position before
        (check (col= (element-column (reindex positions sequences) index -1)
                     (reindex-along previous elements)))
        (check-equal 2 (count-if #'status-p (reindex-along previous elements)))
        ;; one map reindexed along another is the two composed: the row of the position before
        (check (col= (map 'simple-vector (lambda (r p) (if (status-p p) p r)) home previous)
                     (reindex-along previous home)))
        ;; a second map out of the same space, into a space made by group-by: the positions that
        ;; hold a value with the same remainder by 2
        (multiple-value-bind (groups count)
            (group-rows (list (map 'simple-vector (lambda (e) (mod e 2)) elements)) (space-n positions))
          (let ((parities (make-space count :name :parities)))
            (check-equal 2 count)
            (check (every (lambda (g) (value-of-type-p g (row-of parities))) groups))
            (check-equal (vector (vector 5 7 9) (vector 6 8)) (collect-along groups count elements))
            ;; a row without an image is gathered nowhere
            (check-equal 3 (reduce #'+ (map 'list #'length (collect-along previous (space-n positions) elements))))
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

(defun column-named (name columns)
  (cdr (or (find name columns :key (lambda (c) (term-head (car c))))
           (error "No column ~a" name))))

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

(deftest test-the-record-is-two-spaces
  (with-fresh-library
    (multiple-value-bind (record outcomes) (record-of *record-specs*)
      (multiple-value-bind (problems problem-columns steps step-columns) (derivation record)
        (flet ((of-problem (name) (column-named name problem-columns))
               (of-step (name) (column-named name step-columns)))
          (let ((parent (of-problem 'parent)) (problem (of-step 'problem))
                (n (space-n problems)))
            ;; every cell is a value of its column's type, or a status
            (loop for (variable . column) in (append problem-columns step-columns)
                  do (check (every (lambda (cell) (or (status-p cell) (value-of-type-p cell (term-type variable))))
                                   column)
                            (format nil "the column ~a" variable)))
            (check-equal (list n (space-n steps)) (list (length parent) (length problem)))
            ;; PARENT is an endomap that is not total: one root for each task, and every other
            ;; problem was posed after the problem that posed it
            (check-equal (length *record-specs*) (count-if #'status-p parent))
            (check (loop for r below n always (or (status-p (svref parent r)) (< (svref parent r) r))))
            ;; the work of each search is the work of the steps of its root problem. The steps
            ;; of the roots are a sub-space, and the root of a step is read along two maps.
            (let* ((of-a-root (map 'simple-vector #'status-p (reindex-along problem parent)))
                   (root-steps (subspace steps of-a-root))
                   (work (collect-along (reindex root-steps problem) n (reindex root-steps (of-step 'spent)))))
              (check-equal (mapcar #'outcome-search-work outcomes)
                           (loop for r below n
                                 when (status-p (svref parent r))
                                   collect (reduce #'+ (svref work r)))))
            ;; the classes of a root are all the classes that its search stored
            (check (loop for r below n
                         always (or (not (status-p (svref parent r)))
                                    (>= (svref (of-problem 'classes) r)
                                        (loop for q below n
                                              when (eql r (svref parent q))
                                                maximize (svref (of-problem 'classes) q))))))
            ;; how a problem was posed is a term, and the problem's own hole is one of its holes
            (loop for r below n
                  for construct = (svref (of-problem 'construct) r)
                  for requirement = (svref (of-problem 'requirement) r)
                  do (check (eq (status-p construct) (status-p (svref parent r))))
                     (unless (status-p construct)
                       (check (subsetp (term-holes requirement) (term-holes construct)))))
            (flet ((written (column) (map 'list (lambda (cell) (if (status-p cell) :none (term->sexp cell))) column)))
              (check (member '(= (tabulate ?n (lambda (v0) ?e)) wanted) (written (of-problem 'construct)) :test #'equal))
              (check (member '(= (tuple ?s0 ?s1) wanted) (written (of-problem 'construct)) :test #'equal))
              (check (member '(= ?s1 wanted) (written (of-problem 'requirement)) :test #'equal))
              (check (member '(= (fold ?init (lambda (v0 v1) ?step) x0) wanted) (written (of-problem 'requirement))
                             :test #'equal))
              ;; the answer of a solved problem is its requirement with nothing left open
              (check (member '(= (* x0 x1) wanted) (written (of-problem 'answer)) :test #'equal)))
            (loop for r below n
                  for answer = (svref (of-problem 'answer) r)
                  do (check (eq (= 1 (svref (of-problem 'outcome) r)) (not (status-p answer))))
                     (unless (status-p answer) (check (null (term-holes answer)))))
            (check-equal (loop for outcome in outcomes
                               collect (term->sexp (app '= (outcome-program outcome)
                                                        (wanted (term-type (outcome-program outcome))))))
                         (loop for r below n
                               when (status-p (svref parent r))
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
      (let* ((stepped (subspace steps (map 'simple-vector (lambda (r) (not (status-p r)))
                                           (column-named 'route step-columns))))
             (leaves (append
                      (loop for (variable . column) in step-columns
                            when (eq :int (term-type variable))
                              collect (cons variable (reindex stepped column)))
                      (list (cons (var 'rows :int)
                                  (reindex stepped (reindex-along (column-named 'problem step-columns)
                                                                  (column-named 'rows problem-columns)))))))
             (predicted (cdr (assoc (var 'predicted :int) leaves)))
             (spent (cdr (assoc (var 'spent :int) leaves)))
             (problem (make-problem :label "the record" :space stepped :leaves leaves :type :bool
                                    :target (map 'simple-vector (lambda (p s) (< p s)) predicted spent)))
             (*task-problems* '()) (*task-notes* '()) (*alternates* nil) (*classes-stored* 0)
             (answer (advance problem (make-ledger) 5000000)))
        (check (> (space-n stepped) 50))
        (check-equal '(< predicted spent) (and answer (term->sexp answer)))))))
