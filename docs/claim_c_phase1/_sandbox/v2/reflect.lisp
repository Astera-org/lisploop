(in-package #:lisploop2)

;;; Readers of the record of a search (plan section 7.4).
;;;
;;; The record is two spaces, the problems and the steps (record.lisp). A reader is a function
;;; from those to a table, and a table is again a space with columns: one row for each group of
;;; rows of the record, with the cells that the group shares and the sums over it. So what a
;;; reader returns can be read by another reader, enumerated in a bank, or given to a problem as
;;; its leaves, with the operations that read anything else in the store.
;;;
;;; Every table is made by TALLY, which is the store's group-by (GROUP-ROWS) followed by its
;;; move of a column back along a map (COLLECT). Two readers are built on it:
;;;   ROUTE-CALIBRATION  what the steps of a route cost, beside what the route said they would
;;;   CONSTRUCT-TABLE    which constructs pose problems that get solved, and at what cost
;;; A third reader does not return a table. It walks the answers and returns a list:
;;;   NAMES-USED         how often each operator is used in the answers that were accepted
;;; No search reads any of them yet. They are what the order of the routes and the price of a
;;; name by use would be set from. The scheduler's predictions are not set from them: a search
;;; corrects those from its own steps (CELL-COST in store.lisp).

(defun column-named (name columns)
  "The column of the variable named NAME among COLUMNS, an alist from a variable to its column."
  (cdr (or (find name columns :key (lambda (c) (term-head (car c)))) (error "No column ~a" name))))

(defun coded (values &key (test #'equal))
  "A column of whole numbers for VALUES, a sequence of anything: equal values get one number, and
the numbers go from 0 in the order in which the values first appear. Returns the column and the
list of the values in the order of their numbers. A cell cannot hold a name (README, decision
15), so this is how a name becomes the key of a table."
  (let ((seen '()))
    (values (map 'simple-vector
                 (lambda (value)
                   (or (position value seen :test test)
                       (progn (setf seen (append seen (list value))) (1- (length seen)))))
                 values)
            seen)))

(defun tally (keys sums n)
  "Group N rows by the columns KEYS and add up each of the columns SUMS within a group. KEYS and
SUMS are alists from a variable to its column, as the leaves of a problem are. Returns the table:
a space with one row for each group, in the order in which the groups first appear, and its
columns, which are the keys, then COUNT, the number of rows in the group, then the sums. The
third value is the map from the N rows to the rows of the table. A cell of SUMS must be a number."
  (multiple-value-bind (groups count) (group-rows (mapcar #'cdr keys) n)
    (flet ((gathered (column reduce)
             (map 'simple-vector reduce (collect groups count column))))
      (values (make-space count :name :groups)
              (append (loop for (variable . column) in keys
                            ;; every row of a group has the same cell here: the first stands for all
                            collect (cons variable
                                          (let ((cells (make-array count :initial-element nil))
                                                (filled (make-array count :initial-element nil)))
                                            (dotimes (r n cells)
                                              (let ((g (svref groups r)))
                                                (unless (svref filled g)
                                                  (setf (svref filled g) t (svref cells g) (svref column r))))))))
                      (list (cons (var 'count :int)
                                  (let ((counts (make-array count :initial-element 0)))
                                    (dotimes (r n counts) (incf (svref counts (svref groups r)))))))
                      (loop for (variable . column) in sums
                            collect (cons variable (gathered column (lambda (cells) (reduce #'+ cells))))))
              groups))))

;;; --- what a problem is asked for, and how it was posed ---

(defun problem-kind (requirement)
  "What a problem is asked for, read off its requirement: the names of its holes, and :PULLED-BACK
when the requirement is not the solved form (= hole wanted) but was pulled back through a
construct. A list, such as (ELEMENT) or (KEEP :PULLED-BACK)."
  (append (mapcar #'term-head (term-holes requirement))
          (unless (eq :hole (term-kind (first (term-args requirement)))) '(:pulled-back))))

(defun construct-kind (construct library)
  "How a problem was posed, read off the construct, which is the parent's requirement with the
construct chosen in its hole: the name of the construct's outermost operator, :AGGREGATE where
that is one of the functions named in LIBRARY, and :SAME-HOLE where the parent's hole was not
filled at all and the problem is the parent's on another space."
  (let ((inner (first (term-args construct))))
    (cond ((eq :hole (term-kind inner)) :same-hole)
          ((member (op-name (term-head inner)) library) :aggregate)
          (t (op-name (term-head inner))))))

;;; --- the three readers ---

(defun step-readings (problems problem-columns step-columns &key (cap 100000000))
  "Three columns over the steps, from which the tables of steps are made. ROOT is true for a
step of a root problem. MOVE is the route of the step as its number in *ROUTE-NAMES*, and -1 for
a step that had no route and for the first step of a root problem: that step makes the problem's
bank and its routes, and its cost is not the route's. PREDICTED is what the route said the step
would cost, counted up to CAP, since a route with nothing cheap left to try predicts a very large
cost; it is 0 where MOVE is -1."
  (let* ((problem (column-named 'problem step-columns))
         (root (map 'simple-vector #'none-p (reindex problem (column-named 'parent problem-columns))))
         (seen (make-array (space-n problems) :initial-element nil))
         (move (map 'simple-vector
                    (lambda (p route root)
                      (prog1 (if (or (none-p route) (and root (not (svref seen p)))) -1 route)
                        (setf (svref seen p) t)))
                    problem (column-named 'route step-columns) root))
         (predicted (map 'simple-vector
                         (lambda (m cost) (if (minusp m) 0 (min cost cap)))
                         move (column-named 'predicted step-columns))))
    (values root move predicted)))

(defun route-calibration (record &key (cap 100000000))
  "What the steps of each route cost, beside what the route said they would, by what the step's
problem was asked for. Returns a table with one row for each kind of problem and route that
occur, and its columns: KIND, a number; ROUTE, as STEP-READINGS gives a move; COUNT, the steps;
PREDICTED and SPENT, in cells. The third value is the list of the kinds (PROBLEM-KIND) in the
order of their numbers. SPENT over PREDICTED is the factor by which that route's predictions
were off for that kind of problem. This is the count of moves of plan section 7.4."
  (multiple-value-bind (problems problem-columns steps step-columns) (derivation record)
    (multiple-value-bind (root move predicted) (step-readings problems problem-columns step-columns :cap cap)
      (declare (ignore root))
      (multiple-value-bind (kind kinds)
          (coded (map 'list #'problem-kind (column-named 'requirement problem-columns)))
        (multiple-value-bind (table columns)
            (tally (list (cons (var 'kind :int) (reindex (column-named 'problem step-columns) kind))
                         (cons (var 'route :int) move))
                   (list (cons (var 'predicted :int) predicted)
                         (cons (var 'spent :int) (column-named 'spent step-columns)))
                   (space-n steps))
          (values table columns kinds))))))

(defun construct-table (record &key (library *library*))
  "Which constructs pose problems that get solved. Returns a table with one row for each way a
problem was posed and each kind of problem posed that way, and its columns: HOW and KIND,
numbers; COUNT, the problems posed; SOLVED, how many of them were solved; and SPENT, the cells
spent under them. The third and fourth values are the lists of the ways (CONSTRUCT-KIND, with
LIBRARY) and of the kinds (PROBLEM-KIND), in the order of their numbers. A root problem was posed
by no construct and is not in the table. This is a first form of the table from a problem to the
move that succeeded (plan section 7.4)."
  (multiple-value-bind (problems problem-columns) (derivation record)
    (let* ((construct (column-named 'construct problem-columns))
           ;; the problems that a construct posed, as the map from them into the problems
           (posed (nth-value 1 (subspace problems (map 'simple-vector (lambda (c) (not (none-p c))) construct)
                                         :name :posed))))
      (multiple-value-bind (how ways)
          (coded (map 'list (lambda (c) (construct-kind c library)) (reindex posed construct)))
        (multiple-value-bind (kind kinds)
            (coded (map 'list #'problem-kind (reindex posed (column-named 'requirement problem-columns))))
          (multiple-value-bind (table columns)
              (tally (list (cons (var 'how :int) how) (cons (var 'kind :int) kind))
                     (list (cons (var 'solved :int)
                                 (map 'simple-vector (lambda (outcome) (if (= outcome 1) 1 0))
                                      (reindex posed (column-named 'outcome problem-columns))))
                           (cons (var 'spent :int) (reindex posed (column-named 'spent problem-columns))))
                     (length posed))
            (values table columns ways kinds)))))))

(defun names-used (record)
  "How often each operator is used in the answers of the root problems that were solved: a list
of (name . count), the most used first, and by name among equals. This is the form of
*NAME-COUNTS*, from which a name is priced by its use (plan section 7.1, change 5), and the
counts of use of plan section 7.4."
  (multiple-value-bind (problems columns) (derivation record)
    (declare (ignore problems))
    (let ((counts (make-hash-table :test 'eq)))
      (labels ((walk (term)
                 (case (term-kind term)
                   (:app (incf (gethash (op-name (term-head term)) counts 0))
                    (mapc #'walk (term-args term)))
                   (:lam (mapc #'walk (term-args term))))))
        (loop for parent across (column-named 'parent columns)
              for outcome across (column-named 'outcome columns)
              for answer across (column-named 'answer columns)
              ;; the answer of a root is its requirement (= ?h wanted) with the program in the hole
              do (when (and (none-p parent) (= outcome 1)) (walk (first (term-args answer))))))
      (sort (loop for name being the hash-keys of counts using (hash-value count)
                  collect (cons name count))
            (lambda (a b)
              (or (> (cdr a) (cdr b))
                  (and (= (cdr a) (cdr b)) (string< (symbol-name (car a)) (symbol-name (car b))))))))))
