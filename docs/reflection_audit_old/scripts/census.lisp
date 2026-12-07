;;; Experiment 1, first half: the record of the 61 library tasks, each solved alone from the
;;; primitives, written to a file of forms that the later scripts read.
;;;   sbcl --dynamic-space-size 8000 --script exp/census.lisp OUT [BUDGET]
;;; One form for each task: its name, status, verdict on the held-out rows, cells, program, and
;;; one list for each problem of its record (the columns of record.lisp, terms as s-expressions).
(load "@ROOT@/v2/gates/common.lisp")
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(load "@ROOT@/exp/tasks.lisp")
(in-package #:lisploop2)

(let* ((out (second sb-ext:*posix-argv*))
       (budget (if (third sb-ext:*posix-argv*) (parse-integer (third sb-ext:*posix-argv*)) 100000000))
       (specs (library-specs))
       (t0 (get-internal-real-time)) (total 0) (sound 0))
  (setf *solvers* (integer-solvers))
  (with-open-file (s out :direction :output :if-exists :supersede)
    (dolist (spec specs)
      (let* ((*library* '()) (*record* (make-record)) (task (spec-task spec)))
        (compact-terms)
        (let* ((outcome (solve-task task :budget budget))
               (program (outcome-program outcome))
               (score (and program (held-out-score program spec)))
               (verdict (verdict outcome score (length (spec-held-out spec)))))
          (incf total (outcome-work outcome))
          (when (eq verdict :sound) (incf sound))
          (format t "~15a ~28a ~12:d cells ~7,2f s  ~@[~a~]~%" (string-downcase (task-name task))
                  (string-downcase verdict) (outcome-work outcome) (outcome-seconds outcome) program)
          (finish-output)
          (multiple-value-bind (problems columns) (derivation *record*)
            (let ((*print-pretty* nil) (*package* (find-package '#:lisploop2)))
              (format s "(:name ~(~a~) :status ~(~s~) :verdict ~(~s~) :work ~d :program ~(~s~)~% :problems (~%"
                      (task-name task) (outcome-status outcome) verdict (outcome-work outcome)
                      (and program (term->sexp program)))
              (dotimes (r (space-n problems))
                (flet ((cell (name) (svref (column-named name columns) r))
                       (written (cell) (if (none-p cell) nil (term->sexp cell))))
                  (format s "  (:row ~d :parent ~(~s~) :rows ~d :context ~d :spent ~d :outcome ~d~%   :construct ~(~s~)~%   :requirement ~(~s~)~%   :answer ~(~s~))~%"
                          r (if (none-p (cell 'parent)) nil (cell 'parent)) (cell 'rows) (cell 'context)
                          (cell 'spent) (cell 'outcome)
                          (written (cell 'construct)) (written (cell 'requirement)) (written (cell 'answer)))))
              (format s " ))~%"))))))
    (format t "~%~d tasks, ~d sound, ~:d cells, ~,1f s~%" (length specs) sound total (seconds-since t0))))
