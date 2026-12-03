;;; Not a gate: the record of a search, read with the store's own operations (plan section 7.4).
;;;
;;;   sbcl --dynamic-space-size 8000 --script gates/record.lisp [TASKS]
;;;
;;; The first part solves one small task with a record kept, and prints the record in full: the
;;; problems that were posed and the steps that were taken (record.lisp names the columns).
;;;
;;; The second part runs the held-out tasks of the X4 battery in the default search (the early
;;; comparison, no vocabulary: arm 2 of X4), TASKS of them or all, with one record for the whole
;;; run, and prints what the kernel's readers of the record give (reflect.lisp). Each table is a
;;; space that TALLY made. Tables 3 and 4 are the readers ROUTE-CALIBRATION and CONSTRUCT-TABLE
;;; as they stand. Tables 1 and 2 are tallies of the steps of the root problems, which are a
;;; sub-space of the steps; the first has the verdict of each task as a key, which only this
;;; script knows. Table 1 is the one that gates/anatomy.lisp prints under "The steps of the root
;;; problem, by route", which that script gets by wrapping four functions of the kernel. This
;;; script only prints: it holds no group-by of its own.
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

(defun print-space (title space columns)
  (format t "~%~a: ~d rows~%   row | ~{~a~^ | ~}~%" title (space-n space)
          (mapcar (lambda (c) (term-head (car c))) columns))
  (dotimes (r (space-n space))
    (format t "   ~3d | ~{~a~^ | ~}~%" r
            (mapcar (lambda (c) (let ((cell (svref (cdr c) r))) (if (none-p cell) "-" cell))) columns))))

(defun print-tally (title columns name-of &key (least 0))
  "Print a table that TALLY made, in order of the names that NAME-OF gives its rows: the name,
the count, the two sums, which are the last two columns, and the second sum over the first. A row
whose count is under LEAST is left out."
  (let* ((count (column-named 'count columns))
         (sums (mapcar #'cdr (last columns 2)))
         (lines (loop for g below (length count)
                      collect (list (funcall name-of g) (svref count g)
                                    (svref (first sums) g) (svref (second sums) g)))))
    (format t "~%~a~%" title)
    (dolist (line (sort lines #'string< :key #'first))
      (when (>= (second line) least)
        (destructuring-bind (name rows first-sum second-sum) line
          (format t "   ~44a ~8:d ~16:d ~16:d ~8@a~%" name rows first-sum second-sum
                  (if (plusp first-sum) (format nil "~,1f" (/ second-sum first-sum)) "-")))))))

(defun kind-name (kind)
  "A kind of problem (PROBLEM-KIND) as this script prints it."
  (format nil "~{~(~a~)~^ ~}~:[~;, pulled back~]" (remove :pulled-back kind) (member :pulled-back kind)))

(defun way-name (way)
  "A way of posing a problem (CONSTRUCT-KIND) as this script prints it."
  (case way
    (:same-hole "the same hole, on another space")
    (:aggregate "aggregate")
    (t (string-downcase way))))

(defun move-name (move) (if (minusp move) "setup" (string-downcase (nth move *route-names*))))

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
    (format t "~%~%B. ~d held-out tasks of the X4 battery: ~:d cells of search, ~,1f s~%"
            (length tasks) total-work (seconds-since t0))
    (format t "   the record: ~:d problems, ~:d steps~%" (space-n problems) (space-n steps))
    ;; the steps of the root problems, as the map from them into the steps
    (multiple-value-bind (root move predicted) (step-readings problems problem-columns step-columns)
      (let* ((root-steps (nth-value 1 (subspace steps root :name :root-steps)))
             ;; a column of the problems, moved to the steps along the map PROBLEM, and from
             ;; there to the steps of the roots
             (verdict (reindex root-steps
                               (reindex (column-named 'problem step-columns)
                                        (coerce (reverse verdict-of-row) 'simple-vector))))
             (route (reindex root-steps move))
             (sums (list (cons (var 'predicted :int) (reindex root-steps predicted))
                         (cons (var 'spent :int) (reindex root-steps (column-named 'spent step-columns))))))
        ;; every cell of a search is spent inside some step of its root problem
        (format t "   cells in the steps of the root problems: ~:d~%" (reduce #'+ (cdr (second sums))))
        (format t "~%Columns of the tables: steps, cells predicted, cells spent, spent over predicted~%")
        (multiple-value-bind (table columns)
            (tally (list (cons (var 'verdict :int) verdict) (cons (var 'route :int) route)) sums (length root-steps))
          (declare (ignore table))
          (print-tally "1. The steps of the root problem, by verdict and route (the table of gates/anatomy.lisp)"
                       columns
                       (lambda (g) (format nil "~28a ~a"
                                           (string-downcase (nth (svref (column-named 'verdict columns) g) *verdicts*))
                                           (move-name (svref (column-named 'route columns) g))))))
        (multiple-value-bind (table columns)
            (tally (list (cons (var 'route :int) route)) sums (length root-steps))
          (declare (ignore table))
          (print-tally "2. The steps of the root problem, by route alone"
                       columns (lambda (g) (move-name (svref (column-named 'route columns) g))))))))
  (multiple-value-bind (table columns kinds) (route-calibration *record*)
    (declare (ignore table))
    (print-tally "3. Every step, by what its problem is asked for and by route (at least 200 steps)"
                 columns
                 (lambda (g) (format nil "~28a ~a" (kind-name (nth (svref (column-named 'kind columns) g) kinds))
                                     (move-name (svref (column-named 'route columns) g))))
                 :least 200))
  (format t "~%Columns of the next table: problems posed, of them solved, cells spent under them, cells for each one solved~%")
  (multiple-value-bind (table columns ways kinds) (construct-table *record* :library names)
    (declare (ignore table))
    (print-tally "4. The problems that a construct posed, by the construct and by what the problem is asked for"
                 columns
                 (lambda (g) (format nil "~28a ~a" (way-name (nth (svref (column-named 'how columns) g) ways))
                                     (kind-name (nth (svref (column-named 'kind columns) g) kinds))))))
  (let ((used (names-used *record*)))
    (format t "~%5. The operators used in the answers of the root problems that were solved: ~d names, ~:d uses~%"
            (length used) (reduce #'+ used :key #'cdr))
    (format t "   ~{~a~^  ~}~%" (loop for (name . count) in used collect (format nil "~(~a~) ~d" name count)))))
