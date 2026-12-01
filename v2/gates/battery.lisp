;;; Not a gate: plain search on the composition battery, with the library that the kernel found
;;; in scope. This is arm 1 of experiment X4 (plan section 11.2) on tasks made as the Python
;;; experiments made theirs, and it is the number that the other arms will be compared with.
;;;
;;;   make tasks library      (the task files, and gates/results/library.sexp)
;;;   sbcl --dynamic-space-size 20000 --script gates/battery.lisp [TASKS [BUDGET]]
;;;
;;; A task is 8 rows whose output was computed by a term of 2, 3 or 4 operators of the Python
;;; library over the inputs xs and ys. The kernel is shown the rows only. It has in scope the
;;; functions of gates/results/library.sexp, which it found itself. An operator that it did not
;;; find is not in scope, so a task that was made with such an operator has to be solved some
;;; other way or is not solved. Each program is scored on 100 held-out rows.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun numbers-on-command-line ()
  (loop for argument in (rest sb-ext:*posix-argv*)
        for n = (ignore-errors (parse-integer argument))
        when n collect n))

(let* ((numbers (numbers-on-command-line))
       (count (or (first numbers) 60))
       (budget (or (second numbers) 50000000))
       (forms (subseq (read-forms (results-path "tasks/battery.sexp")) 0 count))
       (entries (let ((*library* '())) (load-library (results-path "library.sexp"))))
       (names (mapcar #'entry-name entries))
       (rows '()))
  (setf *solvers* (integer-solvers))
  (format t "Plain search on ~d composition tasks, ~:d cells each, with the ~d functions the kernel found in scope~%"
          count budget (length names))
  (format t "~%~10a ~3a ~6a ~14a ~12a ~7a  ~a~%" "task" "ops" "found" "verdict" "cells" "s" "made from, and the program returned")
  (dolist (form forms)
    (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
           (types (mapcar #'term-type (task-params task)))
           (held-out (loop for (inputs output) in (getf form :held-out)
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output (task-returns task)))))
           ;; whether every operator the task was made with is one the kernel found
           (in-scope (every (lambda (name) (member name names)) (getf form :uses)))
           (outcome (let ((*library* (copy-list names)))
                      (compact-terms)
                      (solve-task task :budget budget)))
           (program (outcome-program outcome))
           (score (and program
                       (count-if (lambda (row) (cell= (cdr row) (program-value program task row))) held-out)))
           (verdict (verdict outcome score (length held-out))))
      (push (list (getf form :operators) in-scope verdict (outcome-work outcome) (outcome-seconds outcome)) rows)
      (format t "~10a ~3d ~6a ~14a ~12:d ~7,2f  ~a~@[   ->   ~a~]~%" (string-downcase (task-name task))
              (getf form :operators) (if in-scope "yes" "no") (string-downcase verdict)
              (outcome-work outcome) (outcome-seconds outcome) (getf form :made-from) program)))
  (setf rows (nreverse rows))
  (format t "~%~28a ~6a ~6a ~10a ~9a ~9a ~14a ~8a~%" "tasks" "count" "sound" "impostors" "underdet." "unsolved" "cells" "seconds")
  (flet ((line (label chosen)
           (format t "~28a ~6d ~6d ~10d ~9d ~9d ~14:d ~8,1f~%" label (length chosen)
                   (count :sound chosen :key #'third) (count :impostor chosen :key #'third)
                   (count-if (lambda (r) (member (third r) '(:underdetermined :underdetermined-with-a-fit))) chosen)
                   (count :unsolved chosen :key #'third)
                   (reduce #'+ chosen :key #'fourth) (reduce #'+ chosen :key #'fifth))))
    (line "all" rows)
    (dolist (n '(2 3 4))
      (line (format nil "made with ~d operators" n) (remove n rows :key #'first :test-not #'eql)))
    (line "every operator was found" (remove nil rows :key #'second))
    (line "some operator was not found" (remove-if #'second rows))))
