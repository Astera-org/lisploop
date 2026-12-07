;;; The fold and fold-seq tasks of the panel with library functions in scope. The panel poses
;;; these tasks with no library, so that only the kernel's own operators can answer them. The
;;; library the kernel found for itself (v2/gates/library.sexp) holds min, max and abs. This
;;; script asks what the tasks cost when names are in scope, with nothing else changed: the
;;; same rows, the default search, the panel's budget.
;;;
;;;   sbcl --noinform --dynamic-space-size 8000 --script docs/symmetry_audit/panel/scope.lisp SCOPE
;;;
;;; SCOPE is one of:
;;;   minmax      min, max and abs in scope and nothing else
;;;   all         all 51 functions of the library
;;;   folds       min, max, abs and the sequence folds that the kernel finds (see below)
;;;   all+folds   all 51 functions and those sequence folds
;;;
;;; The sequence folds are the four functions of the Python library that the kernel does not
;;; find when they are posed with no library: zip_min, zip_max, map_adj_min, map_adj_max. For
;;; the last two scopes the script first poses those four, as tasks of the library's own task
;;; file, with only min and max in scope. Each one that comes back sound on its held-out rows
;;; is defined as a library function from the program the search returned. Nothing is written
;;; by hand, and v2/gates/library.sexp is not changed: the definitions last for this process.
;;;
;;; It runs the held-out tasks of the two families and writes one line for each to
;;; v2/gates/results/laws/scope-SCOPE.txt, in the form of gates/results/symmetry-ARM.txt.
;;; `quotient.py compare SCOPE` sets them beside the tasks as the panel poses them.

(defparameter cl-user::*panel-directory*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "../../../v2/gates/common.lisp" cl-user::*panel-directory*))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun gate-file (name) (merge-pathnames name cl-user::*gates-directory*))

(defun read-held-out (form task)
  (let ((types (mapcar #'term-type (task-params task))))
    (loop for (inputs output) in (getf form :held-out)
          collect (cons (mapcar #'read-value inputs types)
                        (read-value output (task-returns task))))))

(defun run-form (form scope)
  "Solve the task of FORM with the functions SCOPE in scope. Returns the verdict, the outcome
and the task."
  (compact-terms)
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                          (getf form :rows)))
         (held-out (read-held-out form task))
         (*library* (copy-list scope))
         (outcome (solve-task task :budget 50000000))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                               held-out)))
         (verdict (verdict outcome score (length held-out))))
    (values (case verdict
              ((:underdetermined :underdetermined-with-a-fit) :undetermined)
              (t verdict))
            outcome task)))

(defun find-the-folds ()
  "Pose the four sequence folds with MIN and MAX in scope, define each that is found sound, and
return the names of those."
  (let ((wanted '("zip_min" "zip_max" "map_adj_min" "map_adj_max")) (found '()))
    (format t "The four sequence folds, posed with min and max in scope:~%")
    (dolist (form (read-forms (gate-file "results/tasks/library-tasks.sexp")))
      (when (member (string-downcase (getf form :name)) wanted :test #'string=)
        (multiple-value-bind (verdict outcome task) (run-form form '(min max))
          (format t "  ~(~a~): ~(~a~), ~:d cells~@[  ~a~]~%" (getf form :name) verdict
                  (outcome-work outcome) (outcome-program outcome))
          (when (eq verdict :sound)
            (let ((*library* '()))
              (push (define-entry (entry-from-task task (outcome-program outcome)
                                                   :work (outcome-work outcome)))
                    found))))))
    (nreverse found)))

(let* ((argument (car (last sb-ext:*posix-argv*)))
       (entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (few (remove-if-not (lambda (name)
                             (member (string-downcase name) '("min" "max" "abs") :test #'string=))
                           names))
       (scope nil))
  (setf *solvers* (integer-solvers))
  (setf scope (cond ((string= argument "minmax") few)
                    ((string= argument "all") names)
                    ((string= argument "folds") (append few (find-the-folds)))
                    ((string= argument "all+folds") (append names (find-the-folds)))
                    (t (error "the scope is one of minmax, all, folds, all+folds"))))
  (format t "in scope: ~d functions~%" (length scope))
  (reset-tallies)
  (with-open-file (stream (gate-file (format nil "results/laws/scope-~a.txt" argument))
                          :direction :output :if-exists :supersede)
    (dolist (form (read-forms (gate-file "results/tasks/symmetry.sexp")))
      (when (and (getf form :held)
                 (member (string-downcase (getf form :family)) '("fold" "fold-seq")
                         :test #'string=))
        (multiple-value-bind (verdict outcome) (run-form form scope)
          (format stream "~(~a~) ~(~a~) held-out ~(~a~) ~d ~,3f 0 | ~a | ~a~%"
                  (getf form :name) (getf form :family) verdict (outcome-work outcome)
                  (outcome-seconds outcome) (getf form :made-from)
                  (or (outcome-program outcome) ""))
          (format t "~(~a~) ~(~a~) ~(~a~) ~:d cells~%" (getf form :name) (getf form :family)
                  verdict (outcome-work outcome)))))))
