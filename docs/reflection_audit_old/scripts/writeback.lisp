;;; Experiment 2: what a search gains from the record of OTHER tasks, in three forms.
;;;   sbcl --dynamic-space-size 8000 --script exp/writeback.lisp CENSUS ARM [BUDGET] [LEAVE] [TASK ...]
;;; Each of the 61 library tasks is solved alone, from the primitives. What is learned for a task
;;; is learned from the census with that task left out (LEAVE = task, the default), or with its
;;; whole family left out (LEAVE = family: the tasks whose names share its first word, such as
;;; zip_ or map_adj_).
;;; ARM is one of
;;;   plain      nothing is learned: the kernel as it is
;;;   weights    a number for each route: its predicted cost is multiplied by how seldom that
;;;              route gave the answer of the other tasks (the form that X4 measured)
;;;   readings   the context route of the scratch kernel: the readings that two or more other
;;;              tasks share for this kind of problem are the leaves of a side problem
;;;   readings+  the same, and the side problem also keeps the leaves of the problem it serves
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

(defun family (name)
  "The first word of a task's name where the name has more than one, and the name otherwise."
  (let* ((text (symbol-name name)) (cut (position #\_ text :from-end t)))
    (if cut (subseq text 0 cut) text)))

(defun routes-of-program (program)
  "The routes that can give a program with this outermost operator."
  (case (and (consp program) (first program))
    (scan '(:scan)) (tabulate '(:tabulate)) (gather '(:select :aligned)) (fold '(:fold)) (t '(:leaf))))

(defun weights-from (census)
  "For each route, the leaf route's count over its own, where a route's count is one more than
the number of tasks of CENSUS whose program it can give."
  (let ((counts (loop for name in '(:leaf :tabulate :scan :fold :aggregate :aligned :select :where :index :tuple)
                      collect (cons name 1))))
    (dolist (form census)
      (when (getf form :program)
        (dolist (route (routes-of-program (getf form :program))) (incf (cdr (assoc route counts))))))
    (loop for (name . count) in counts
          collect (cons name (max 1 (round (cdr (assoc :leaf counts)) count))))))

(let* ((arguments (rest sb-ext:*posix-argv*))
       (census (read-census (first arguments)))
       (arm (intern (string-upcase (second arguments)) :keyword))
       (budget (if (third arguments) (parse-integer (third arguments)) 100000000))
       (leave (if (fourth arguments) (intern (string-upcase (fourth arguments)) :keyword) :task))
       (only (mapcar (lambda (a) (intern (string-upcase a) '#:lisploop2)) (nthcdr 4 arguments)))
       (task-forms (read-forms (results-path "tasks/library-tasks.sexp")))
       (params-of (lambda (name)
                    (loop for (param type) in (getf (find name task-forms :key (lambda (f) (getf f :name))) :params)
                          collect (cons param type))))
       (specs (library-specs))
       (support (let ((text (sb-ext:posix-getenv "SUPPORT"))) (if text (parse-integer text) 2)))
       (by-kind (not (sb-ext:posix-getenv "ANYKIND")))
       (census-out (sb-ext:posix-getenv "CENSUS_OUT"))
       (stream (and census-out (open census-out :direction :output :if-exists :supersede)))
       (t0 (get-internal-real-time)) (total 0) (sound 0) (wrong 0))
  (setf *solvers* (integer-solvers))
  ;; an arm whose name ends in -r also has the rule that a rival is no larger than the program
  (let ((text (symbol-name arm)))
    (when (and (> (length text) 2) (string= "-R" (subseq text (- (length text) 2))))
      (setf *rivals-by-true-size* t
            arm (intern (subseq text 0 (- (length text) 2)) :keyword))))
  (format t "Arm ~(~a~)~:[~;, a rival is no larger than the program~], ~:d cells for each task, learned with the ~(~a~) left out~%"
          arm *rivals-by-true-size* budget leave)
  (format t "A reading is shared by at least ~d other tasks~:[, and the kind of problem is ignored~;~]~%" support by-kind)
  (dolist (spec specs)
    (let* ((task (spec-task spec)) (name (task-name task)))
      (when (or (null only) (member name only))
        (let* ((others (remove-if (lambda (form)
                                    (if (eq leave :family)
                                        (string= (family (getf form :name)) (family name))
                                        (eq (getf form :name) name)))
                                  census))
               (readings (and (member arm '(:readings :readings+))
                              (learn-readings others params-of :support support :by-kind by-kind)))
               (params (funcall params-of name))
               (*route-weights* (and (eq arm :weights) (weights-from others)))
               (*context-keeps-leaves* (eq arm :readings+))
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
                          (loop for r in (readings-for readings kind hole)
                                append (instances r in-scope))))))
               (*record* (and stream (make-record)))
               (*library* '()))
          (compact-terms)
          (let* ((outcome (solve-task task :budget budget))
                 (program (outcome-program outcome))
                 (score (and program (held-out-score program spec)))
                 (verdict (verdict outcome score (length (spec-held-out spec)))))
            (incf total (outcome-work outcome))
            (when (eq verdict :sound) (incf sound))
            (when (eq verdict :impostor) (incf wrong))
            (format t "~15a ~28a ~12:d cells ~7,2f s  ~@[~a~]~%" (string-downcase name)
                    (string-downcase verdict) (outcome-work outcome) (outcome-seconds outcome) program)
            (when (and only (not (eq verdict :sound)))
              (format t "~{      note: ~a~%~}" (let ((notes (outcome-notes outcome)))
                                                (last notes 4))))
            (when stream (write-census-form stream name outcome verdict *record*))
            (finish-output))))))
  (when stream (close stream))
  (format t "~%~d sound, ~d impostors, ~:d cells, ~,1f s~%" sound wrong total (seconds-since t0)))
