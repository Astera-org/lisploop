;;; The default search on the quotient tasks that quotient.py writes: tasks of the panel with
;;; their symmetry divided out. No library is in scope, as for the tasks they come from, and
;;; the budget is the panel's.
;;;
;;;   sbcl --noinform --dynamic-space-size 8000 --script docs/symmetry_audit/panel/quotient.lisp
;;;
;;; It reads v2/gates/results/laws/quotient.sexp and writes one line for each task to
;;; v2/gates/results/laws/quotient.txt, in the form of gates/results/symmetry-ARM.txt. With
;;; the word `added` at the end of the command the two files are quotient-added.sexp and
;;; quotient-added.txt: the tasks in which the folded coordinates are given beside the inputs.

(defparameter cl-user::*panel-directory*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "../../../v2/gates/common.lisp" cl-user::*panel-directory*))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(let* ((stem (if (member "added" sb-ext:*posix-argv* :test #'string=) "quotient-added" "quotient"))
       (in (merge-pathnames (format nil "results/laws/~a.sexp" stem) cl-user::*gates-directory*))
       (out (merge-pathnames (format nil "results/laws/~a.txt" stem) cl-user::*gates-directory*)))
  ;; the library is loaded and left out of scope, as gates/symmetry.lisp does for these tasks
  (let ((*library* '())) (load-library (library-path)))
  (setf *solvers* (integer-solvers))
  (reset-tallies)
  (with-open-file (stream out :direction :output :if-exists :supersede)
    (dolist (form (read-forms in))
      (compact-terms)
      (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                              (getf form :rows)))
             (types (mapcar #'term-type (task-params task)))
             (held-out (loop for (inputs output) in (getf form :held-out)
                             collect (cons (mapcar #'read-value inputs types)
                                           (read-value output (task-returns task)))))
             (*library* '())
             (outcome (solve-task task :budget 50000000))
             (program (outcome-program outcome))
             (score (and program
                         (count-if (lambda (row) (cell= (cdr row) (program-value program task row)))
                                   held-out)))
             (verdict (verdict outcome score (length held-out)))
             (verdict (case verdict
                        ((:underdetermined :underdetermined-with-a-fit) :undetermined)
                        (t verdict))))
        (format stream "~(~a~) ~(~a~) held-out ~(~a~) ~d ~,3f 0 | ~a | ~a~%"
                (getf form :name) (getf form :family) verdict (outcome-work outcome)
                (outcome-seconds outcome) (getf form :made-from) (or program ""))
        (format t "~(~a~) ~(~a~) ~(~a~) ~:d cells~%" (getf form :name) (getf form :family)
                verdict (outcome-work outcome))))))
