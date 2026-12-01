;;; Not a gate: how the size-order rule should size a term that was found ahead of its size.
;;;
;;;   make tasks
;;;   sbcl --dynamic-space-size 20000 --script gates/sizes.lisp
;;;
;;; The rule accepts such a term, a conditional above all, once every smaller term has been ruled
;;; out. "Smaller" has been the count of nodes of the term as a tree. Two other sizes are tried
;;; (terms.lisp): the count of distinct sub-terms (:dag), and the distinct sub-terms that one
;;; evaluation computes (:path), which of a conditional's branches counts only the larger.
;;; Three sets of tasks are run under each: five small tasks whose answer is a conditional, the
;;; 16-spec ladder, and the 61 operators of the Python library, each alone.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defun read-task-file (path)
  (loop for form in (read-forms path)
        for task = (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows))
        for types = (mapcar #'term-type (task-params task))
        collect (make-spec :task task
                           :held-out (loop for (inputs output) in (getf form :held-out)
                                           collect (cons (mapcar #'read-value inputs types)
                                                         (read-value output (task-returns task)))))))

(defparameter *measures* '(:tree :dag :path))

;; The aligned selection route is left out here, so that these runs differ from the earlier
;; measurements of the library only in the size measure.
(setf *use-alignment* nil)

(format t "The size-order rule under three sizes of a term~%")

;;; --- five small conditional tasks, over the arithmetic operators only ---
(let* ((pairs '((3 5) (5 3) (-2 4) (4 -2) (0 0) (7 7) (-3 -8) (-8 -3) (1 2) (2 1) (6 -6) (-6 6) (9 1) (0 5) (5 0) (-1 -1)))
       (singles '((3) (-2) (0) (7) (-5) (1) (-1) (-9) (4) (-6)))
       (state (sb-ext:seed-random-state 20261201))
       (tasks (list (list 'magnitude '((x0 :int)) #'abs singles)
                    (list 'larger '((x0 :int) (x1 :int)) #'max pairs)
                    (list 'gap '((x0 :int) (x1 :int)) (lambda (p q) (abs (- p q))) pairs)
                    (list 'safe-div '((x0 :int) (x1 :int)) (lambda (p q) (if (zerop q) 0 (truncate p q))) pairs))))
  (format t "~%Small tasks whose answer is a conditional. Cells to accept it, and its three sizes.~%")
  (format t "~10a ~38a ~5a ~4a ~5a ~{~14a~}~%" "task" "answer under :tree" "tree" "dag" "path"
          (mapcar (lambda (m) (format nil "cells, ~(~a~)" m)) *measures*))
  (loop for (name params function inputs) in tasks
        do (let* ((*grammar* '(+ - * / mod < =)) (*library* '()) (*solvers* '())
                  (rows (loop for input in inputs collect (list input (apply function input))))
                  (held (loop repeat 200
                              collect (loop repeat (length params) collect (- (random 19 state) 9))))
                  (outcomes (loop for measure in *measures*
                                  collect (let ((*size-measure* measure))
                                            (solve-task (read-task name params :int rows) :budget 400000000))))
                  (task (read-task name params :int rows))
                  (program (outcome-program (first outcomes))))
             (format t "~10a ~38a ~5d ~4d ~5d ~{~14a~}~%" name (or program "none")
                     (if program (nodes (term-size program)) 0) (if program (term-dag-size program) 0)
                     (if program (term-path-size program) 0)
                     (loop for o in outcomes
                           for p = (outcome-program o)
                           collect (format nil "~:d~:[ WRONG~;~]" (outcome-work o)
                                           (and p (every (lambda (input)
                                                           (cell= (apply function input)
                                                                  (program-value p task (cons input nil))))
                                                         held))))))))

;;; --- the ladder and the library ---
(let ((ladder (read-specs))
      (library (read-task-file (results-path "tasks/library-tasks.sexp"))))
  (setf *solvers* (integer-solvers))
  (format t "~%The 16-spec ladder at 400,000,000 cells, and the 61 library tasks, each alone, at 100,000,000:~%")
  (let ((runs (loop for measure in *measures*
                    collect (let ((*size-measure* measure))
                              (list measure
                                    (run-ladder ladder :label (format nil "ladder, ~(~a~)" measure))
                                    (run-ladder library :budget 100000000 :ladder nil
                                                        :label (format nil "library, ~(~a~)" measure)))))))
    (loop for (measure on-ladder on-library) in runs
          do (format t "~%~(~a~)~%   ladder:  ~a~%   library: ~a~%" measure (summary-line on-ladder) (summary-line on-library)))
    (format t "~%Tasks whose verdict under :dag or :path differs from the one under :tree:~%")
    (loop for (measure on-ladder on-library) in (rest runs)
          do (loop for a in (append (second (first runs)) (third (first runs)))
                   for b in (append on-ladder on-library)
                   unless (eq (result-verdict a) (result-verdict b))
                     do (format t "   ~(~a~): ~(~a~) was ~(~a~), is ~(~a~)~@[ (held-out ~d)~]  ~a~%" measure
                                (result-name b) (result-verdict a) (result-verdict b) (result-score b)
                                (or (outcome-program (result-outcome b)) ""))))))
