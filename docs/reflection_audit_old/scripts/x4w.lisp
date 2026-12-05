;;; Experiment 3, second half: on the X4 battery, a number for each route and the readings together.
;;;   sbcl --dynamic-space-size 8000 --script exp/x4w.lisp COUNTS-CENSUS [READINGS-CENSUS]
;;; The 339 held-out tasks in arm 2 of X4. Each route's predicted cost is multiplied by a weight:
;;; the leaf route's count over its own, where a route's count is one more than the number of
;;; tasks of COUNTS-CENSUS (the record of the other half of the battery) whose program it can
;;; give. This is the measurement of gates/anatomy.lisp in its mode "counts", with the counts
;;; taken again. With READINGS-CENSUS the context route is on as well, with the readings learned
;;; from that record.
(load "@ROOT@/v2/gates/common.lisp")
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load "@ROOT@/exp/tasks.lisp")
(load "@ROOT@/exp/learn.lisp")
(in-package #:lisploop2)

(defvar *route-weights* nil)
(defun route-key (route) (if (consp (route-name route)) (first (route-name route)) (route-name route)))
(sb-int:encapsulate 'make-routes 'weights
  (lambda (f p)
    (let ((routes (funcall f p)))
      (when *route-weights*
        (dolist (r routes)
          (let ((weight (or (cdr (assoc (route-key r) *route-weights*)) 1)) (cost (route-cost r)))
            (unless (= weight 1)
              (setf (route-cost r) (lambda () (min most-positive-fixnum (* weight (funcall cost)))))))))
      routes)))

(defun routes-of-program (program)
  (case (and (consp program) (first program))
    (scan '(:scan)) (tabulate '(:tabulate)) (gather '(:select :aligned)) (fold '(:fold)) (t '(:leaf))))

(defun weights-from (census)
  (let ((counts (loop for name in '(:leaf :tabulate :scan :fold :aggregate :aligned :select :where :index :tuple)
                      collect (cons name 1))))
    (dolist (form census)
      (when (getf form :program)
        (dolist (route (routes-of-program (getf form :program))) (incf (cdr (assoc route counts))))))
    (values (loop for (name . count) in counts
                  collect (cons name (max 1 (round (cdr (assoc :leaf counts)) count))))
            counts)))

(defun read-battery (names)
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
       (counts-census (read-census (first arguments)))
       (readings-census (and (second arguments) (read-census (second arguments))))
       (entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (battery (read-battery names))
       (tasks (remove-if-not (lambda (b) (getf b :held)) battery))
       (task-forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (params-of (lambda (name)
                    (let ((form (find name task-forms :key (lambda (f) (getf f :name)))))
                      (if form
                          (loop for (param type) in (getf form :params) collect (cons param type))
                          (getf (find name battery :key (lambda (b) (getf b :name))) :params)))))
       (readings (and readings-census (learn-readings readings-census params-of)))
       (t0 (get-internal-real-time)) (total 0) (counts '()))
  (setf *solvers* (integer-solvers))
  (multiple-value-bind (weights route-counts) (weights-from counts-census)
    (setf *route-weights* weights)
    (format t "Counts of the routes on the other half, each with one added: ~{~(~a~)~^, ~}~%"
            (loop for (name . count) in route-counts collect (format nil "~a ~d" name count)))
    (format t "Weights: ~{~(~a~)~^, ~}~@[; and ~d readings~]~%"
            (loop for (name . weight) in weights collect (format nil "~a ~d" name weight))
            (and readings (length readings))))
  (dolist (b tasks)
    (let* ((task (getf b :task)) (params (getf b :params))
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
      (format t "~15a ~28a ~12:d cells ~7,2f s  ~@[~a~]~%" (string-downcase (getf b :name))
              (string-downcase verdict) (outcome-work outcome) (outcome-seconds outcome) program)
      (finish-output)))
  (format t "~%~d tasks: ~{~(~a~) ~d~^, ~}; ~:d cells, ~,1f s~%" (length tasks) counts total (seconds-since t0)))
