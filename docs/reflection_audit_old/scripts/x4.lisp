;;; Experiment 3: the same write-back on the X4 battery, where every answer is a composition of
;;; library functions. The search is arm 2 of X4 (the early comparison, no vocabulary), with the
;;; 51 functions of the pinned library in scope and 50 million cells for each task.
;;;   sbcl --dynamic-space-size 8000 --script exp/x4.lisp census OUT [LIMIT]
;;;       the 340 tasks kept for counts, with a record, written as exp/census.lisp writes one
;;;   sbcl --dynamic-space-size 8000 --script exp/x4.lisp plain - [LIMIT]
;;;   sbcl --dynamic-space-size 8000 --script exp/x4.lisp readings CENSUS [LIMIT]
;;;       the 339 held-out tasks, without and with the context route. CENSUS is the record that
;;;       the readings are learned from: that of the library tasks (exp/census.sexp), or that of
;;;       the other half of the battery.
(load "@ROOT@/v2/gates/common.lisp")
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load "@ROOT@/exp/tasks.lisp")
(load "@ROOT@/exp/learn.lisp")
(in-package #:lisploop2)

(defun read-battery (names)   ; as in gates/record.lisp, and it keeps the written parameters
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                            (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (list :name (getf form :name) :task task :held (oddp (incf k))
                            :params (loop for (param type) in (getf form :params) collect (cons param type))
                            :held-out (loop for (inputs output) in (getf form :held-out)
                                            collect (cons (mapcar #'read-value inputs types)
                                                          (read-value output (task-returns task)))))))))

(let* ((arguments (rest sb-ext:*posix-argv*))
       (mode (intern (string-upcase (first arguments)) :keyword))
       (file (second arguments))
       (limit (and (third arguments) (parse-integer (third arguments))))
       (entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (battery (read-battery names))
       (tasks (remove-if-not (lambda (b) (if (eq mode :census) (not (getf b :held)) (getf b :held))) battery))
       (task-forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (census (and (eq mode :readings) (read-census file)))
       ;; the parameters of a task of the census: a library task, or a task of the battery
       (params-of (lambda (name)
                    (let ((form (find name task-forms :key (lambda (f) (getf f :name)))))
                      (if form
                          (loop for (param type) in (getf form :params) collect (cons param type))
                          (getf (find name battery :key (lambda (b) (getf b :name))) :params)))))
       (readings (and census (learn-readings census params-of)))
       (t0 (get-internal-real-time)) (total 0) (counts '()) (used 0)
       (stream (and (eq mode :census) (open file :direction :output :if-exists :supersede))))
  (when limit (setf tasks (subseq tasks 0 (min limit (length tasks)))))
  (setf *solvers* (integer-solvers))
  (format t "Mode ~(~a~): ~d tasks~@[, ~d readings learned~]~%" mode (length tasks) (and readings (length readings)))
  (dolist (b tasks)
    (let* ((task (getf b :task)) (params (getf b :params))
           (*record* (and (eq mode :census) (make-record)))
           (*readings-of*
             (and readings
                  (lambda (p)
                    (let* ((construct (problem-construct p))
                           (kind (sexp-kind (and construct (term->sexp construct))
                                            (term->sexp (problem-requirement p))))
                           (hole (term-head (problem-hole p)))
                           (in-scope (remove-if-not
                                      (lambda (param)
                                        (find (car param) (problem-leaves p)
                                              :key (lambda (leaf) (and (eq :var (term-kind (car leaf)))
                                                                       (term-head (car leaf))))))
                                      params)))
                      (loop for r in (readings-for readings kind hole) append (instances r in-scope))))))
           (outcome (let ((*library* (copy-list names)) (*use-early-comparison* t) (*defer-mode* nil))
                      (compact-terms)
                      (solve-task task :budget 50000000)))
           (program (outcome-program outcome))
           (score (and program
                       (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                 (getf b :held-out))))
           (verdict (verdict outcome score (length (getf b :held-out)))))
      (incf total (outcome-work outcome))
      (incf (getf counts verdict 0))
      (when (and program (search "shared readings" (format nil "~{~a~}" (outcome-notes outcome)))) (incf used))
      (format t "~15a ~28a ~12:d cells ~7,2f s  ~@[~a~]~%" (string-downcase (getf b :name))
              (string-downcase verdict) (outcome-work outcome) (outcome-seconds outcome) program)
      (finish-output)
      (when stream
        (multiple-value-bind (problems columns) (derivation *record*)
          (let ((*print-pretty* nil) (*package* (find-package '#:lisploop2)))
            (format stream "(:name ~(~a~) :status ~(~s~) :verdict ~(~s~) :work ~d :program ~(~s~)~% :problems (~%"
                    (getf b :name) (outcome-status outcome) verdict (outcome-work outcome)
                    (and program (term->sexp program)))
            (dotimes (r (space-n problems))
              (flet ((cell (name) (svref (column-named name columns) r))
                     (written (cell) (if (none-p cell) nil (term->sexp cell))))
                ;; only the solved problems are read later, and the file is large otherwise
                (when (= 1 (cell 'outcome))
                  (format stream "  (:row ~d :parent ~(~s~) :rows ~d :context ~d :spent ~d :outcome ~d~%   :construct ~(~s~)~%   :requirement ~(~s~)~%   :answer ~(~s~))~%"
                          r (if (none-p (cell 'parent)) nil (cell 'parent)) (cell 'rows) (cell 'context)
                          (cell 'spent) (cell 'outcome)
                          (written (cell 'construct)) (written (cell 'requirement)) (written (cell 'answer))))))
            (format stream " ))~%"))))))
  (when stream (close stream))
  (format t "~%~d tasks: ~{~(~a~) ~d~^, ~}; ~:d cells, ~,1f s~%" (length tasks) counts total (seconds-since t0)))
