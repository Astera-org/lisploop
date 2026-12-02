;;; Not a gate: the record of a search, read with the store's own operations (plan section 7.4).
;;;
;;;   sbcl --dynamic-space-size 8000 --script gates/record.lisp [TASKS]
;;;
;;; The first part solves one small task with a record kept, and prints the record in full: the
;;; problems that were posed and the steps that were taken (record.lisp names the columns).
;;;
;;; The second part runs the held-out tasks of the X4 battery in the default search (the early
;;; comparison, no vocabulary: arm 2 of X4), TASKS of them or all, with one record for the whole
;;; run, and reads it. A step is joined to its problem, and a problem to the problem that posed
;;; it, by moving columns along the two maps; the steps of the root problems are a sub-space;
;;; and each table is one group-by. Its first table is the one that gates/anatomy.lisp prints
;;; under "The steps of the root problem, by route", which that script gets by wrapping four
;;; functions of the kernel.
(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-battery (names)   ; as in gates/anatomy.lisp
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (list :name (getf form :name) :task task :held (oddp (incf k))
                            :held-out (loop for (inputs output) in (getf form :held-out)
                                            collect (cons (mapcar #'read-value inputs types)
                                                          (read-value output (task-returns task)))))))))

(defun column-named (name columns)
  (cdr (or (find name columns :key (lambda (c) (term-head (car c)))) (error "No column ~a" name))))

(defun print-space (title space columns)
  (format t "~%~a: ~d rows~%   row | ~{~a~^ | ~}~%" title (space-n space)
          (mapcar (lambda (c) (term-head (car c))) columns))
  (dotimes (r (space-n space))
    (format t "   ~3d | ~{~a~^ | ~}~%" r
            (mapcar (lambda (c) (let ((cell (svref (cdr c) r))) (if (status-p cell) "-" cell))) columns))))

(defun table (title keys n name-of sums &key (least 0))
  "Group N rows by the columns KEYS and add up each of the two columns SUMS, the cells predicted
and the cells spent. NAME-OF gives the name of a group from one of its rows."
  (multiple-value-bind (groups count) (group-rows keys n)
    (let ((steps (make-array count :initial-element 0))
          (totals (loop repeat (length sums) collect (make-array count :initial-element 0)))
          (first-row (make-array count :initial-element nil)))
      (dotimes (r n)
        (let ((g (svref groups r)))
          (unless (svref first-row g) (setf (svref first-row g) r))
          (incf (svref steps g))
          (loop for sum in sums for total in totals do (incf (svref total g) (svref sum r)))))
      (format t "~%~a~%" title)
      (let ((lines (loop for g below count
                         collect (list (funcall name-of (svref first-row g)) (svref steps g)
                                       (mapcar (lambda (total) (svref total g)) totals)))))
        (dolist (line (sort lines #'string< :key #'first))
          (when (>= (second line) least)
            (destructuring-bind (p s) (third line)
              (format t "   ~44a ~8:d ~16:d ~16:d ~8@a~%" (first line) (second line) p s
                      (if (plusp p) (format nil "~,1f" (/ s p)) "-")))))))))

(defun kind-of-problem (requirement)
  "A short name for what a problem is asked for, read off its requirement: the hole it fills,
and whether the requirement is the solved form (= hole wanted) or was pulled back through a
construct."
  (let ((holes (term-holes requirement)))
    (format nil "~{~(~a~)~^ ~}~:[, pulled back~;~]" (mapcar #'term-head holes)
            (eq :hole (term-kind (first (term-args requirement)))))))

(defun kind-of-construct (construct library)
  "A short name for how a problem was posed, read off the construct: its outermost operator, or
`aggregate' where that is one of the functions named in LIBRARY."
  (let ((inner (first (term-args construct))))
    (cond ((eq :hole (term-kind inner)) "the same hole, on another space")
          ((member (op-name (term-head inner)) library) "aggregate")
          (t (string-downcase (op-name (term-head inner)))))))

(defparameter *verdicts* '(:sound :impostor :underdetermined :underdetermined-with-a-fit :unsolved
                           :rejected-by-fuzzing :defect))

;;; --- one small task, in full ---

(let* ((*library* '()) (*record* (make-record))
       (task (read-task 'both '((x0 :int) (x1 :int)) '(:tuple :int :int)
                        '(((1 5) (6 5)) ((2 2) (4 4)) ((9 1) (10 9)) ((-3 4) (1 -12)) ((0 7) (7 0)) ((6 6) (12 36)))))
       (outcome (solve-task task)))
  (format t "A. One small task: the sum and the product of two integers, as a tuple.~%")
  (format t "   returned ~a, after ~:d cells of search~%" (outcome-program outcome) (outcome-search-work outcome))
  (multiple-value-bind (problems problem-columns steps step-columns) (derivation *record*)
    (print-space "The problems" problems problem-columns)
    (print-space (format nil "The steps (route: ~{~(~a~)~^, ~} are 0, 1, ...)" *route-names*) steps step-columns)))

;;; --- the held-out tasks of the X4 battery ---

(let* ((limit (and (second sb-ext:*posix-argv*) (parse-integer (second sb-ext:*posix-argv*))))
       (entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (tasks (remove-if-not (lambda (b) (getf b :held)) (read-battery names)))
       (*record* (make-record))
       (verdict-of-row '()) (t0 (get-internal-real-time)) (total-work 0))
  (when limit (setf tasks (subseq tasks 0 (min limit (length tasks)))))
  (setf *solvers* (integer-solvers))
  (dolist (b tasks)
    (let* ((before (length (record-problems *record*)))
           (outcome (let ((*library* (copy-list names)) (*use-early-comparison* t) (*defer-mode* nil))
                      (compact-terms)
                      (solve-task (getf b :task) :budget 50000000)))
           (program (outcome-program outcome))
           (score (and program
                       (count-if (lambda (row) (cell= (cdr row) (program-value program (getf b :task) row)))
                                 (getf b :held-out))))
           (verdict (verdict outcome score (length (getf b :held-out)))))
      (incf total-work (outcome-search-work outcome))
      ;; the verdict is known only outside the search: it is a column given to the record
      (loop repeat (- (length (record-problems *record*)) before)
            do (push (or (position verdict *verdicts*) (error "No number for ~s" verdict)) verdict-of-row))))
  (multiple-value-bind (problems problem-columns steps step-columns) (derivation *record*)
    (let* ((n (space-n steps))
           (parent (column-named 'parent problem-columns))
           (problem (column-named 'problem step-columns))
           (route (column-named 'route step-columns))
           (spent (column-named 'spent step-columns))
           ;; columns of the problems, moved to the steps along the map PROBLEM
           (verdict (reindex-along problem (coerce (reverse verdict-of-row) 'simple-vector)))
           (of-a-root (map 'simple-vector #'status-p (reindex-along problem parent)))
           (kinds '())
           (kind (reindex-along problem
                                (map 'simple-vector
                                     (lambda (requirement)
                                       (let ((name (kind-of-problem requirement)))
                                         (or (position name kinds :test #'string=)
                                             (progn (setf kinds (append kinds (list name)))
                                                    (1- (length kinds))))))
                                     (column-named 'requirement problem-columns))))
           ;; the first step of a root problem is the one that made its routes. The anatomy
           ;; script counts it apart, as `setup', and so does this: route number -1.
           (seen (make-array (space-n problems) :initial-element nil))
           (move (map 'simple-vector
                      (lambda (p r root)
                        (prog1 (if (or (status-p r) (and root (not (svref seen p)))) -1 r)
                          (setf (svref seen p) t)))
                      problem route of-a-root))
           (predicted (map 'simple-vector
                           (lambda (m cost) (if (minusp m) 0 (min cost 100000000)))
                           move (column-named 'predicted step-columns))))
      (flet ((move-name (m) (if (minusp m) "setup" (string-downcase (nth m *route-names*)))))
        (format t "~%~%B. ~d held-out tasks of the X4 battery: ~:d cells of search, ~,1f s~%"
                (length tasks) total-work (seconds-since t0))
        (format t "   the record: ~:d problems, ~:d steps~%" (space-n problems) n)
        (let* ((root-steps (subspace steps of-a-root :name :root-steps))
               (m (space-n root-steps))
               (v (reindex root-steps verdict)) (r (reindex root-steps move))
               (sums (list (reindex root-steps predicted) (reindex root-steps spent))))
          ;; every cell of a search is spent inside some step of its root problem
          (format t "   cells in the steps of the root problems: ~:d~%" (reduce #'+ (second sums)))
          (format t "~%Columns of the tables: steps, cells predicted, cells spent, spent over predicted~%")
          (table "1. The steps of the root problem, by verdict and route (the table of gates/anatomy.lisp)"
                 (list v r) m
                 (lambda (row) (format nil "~28a ~a" (string-downcase (nth (svref v row) *verdicts*))
                                       (move-name (svref r row))))
                 sums)
          (table "2. The steps of the root problem, by route alone"
                 (list r) m (lambda (row) (move-name (svref r row))) sums))
        (table "3. Every step, by what its problem is asked for and by route (at least 200 steps)"
               (list kind move) n
               (lambda (row) (format nil "~28a ~a" (nth (svref kind row) kinds) (move-name (svref move row))))
               (list predicted spent)
               :least 200))
      ;; the problems themselves: how each was posed, and what became of it
      (let* ((construct (column-named 'construct problem-columns))
             (outcome (column-named 'outcome problem-columns))
             (posed (subspace problems (map 'simple-vector (lambda (c) (not (status-p c))) construct)
                              :name :posed))
             (how '())
             (how-column (map 'simple-vector
                              (lambda (c requirement)
                                (let ((name (format nil "~28a ~a" (kind-of-construct c names)
                                                    (kind-of-problem requirement))))
                                  (or (position name how :test #'string=)
                                      (progn (setf how (append how (list name))) (1- (length how))))))
                              (reindex posed construct)
                              (reindex posed (column-named 'requirement problem-columns))))
             (solved (map 'simple-vector (lambda (o) (if (= o 1) 1 0)) (reindex posed outcome))))
        (format t "~%Columns of the next table: problems posed, of them solved, cells spent under them, cells for each one solved~%")
        (table "4. The problems that a construct posed, by the construct and by what the problem is asked for"
               (list how-column) (space-n posed)
               (lambda (row) (nth (svref how-column row) how))
               (list solved (reindex posed (column-named 'spent problem-columns))))))))
