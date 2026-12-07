;;; Check of symmetry.md, Experiment 2: the conservation solver on tasks that were not
;;; written for it.
;;;
;;; SOLVE-BY-CONSERVATION returns the first unwound term that fits the rows. It does not apply
;;; the kernel's evidence rule, size-order rule or rival comparison. The note ran it on twelve
;;; tasks made for it. Here it runs, with the note's own settings for sequence tasks (51
;;; functions in scope, both sides up to size 3), on the 339 held-out tasks of X4, whose
;;; right answers are known, so that a wrong answer shows as an impostor.
(load "@S@/chk/defs2.lisp")
(in-package #:lisploop2)

(defun results-path (name)
  (merge-pathnames (concatenate 'string "results/" name) cl-user::*gates-directory*))

(defstruct btask name task held-out operators made-from held)

(defun read-battery (names)
  (let ((k -1))
    (loop for form in (read-forms (results-path "tasks/battery.sexp"))
          when (every (lambda (name) (member name names)) (getf form :uses))
            collect (let* ((task (read-task (getf form :name) (getf form :params)
                                            (getf form :returns) (getf form :rows)))
                           (types (mapcar #'term-type (task-params task))))
                      (make-btask :name (getf form :name) :task task
                                  :operators (getf form :operators)
                                  :made-from (getf form :made-from)
                                  :held (oddp (incf k))
                                  :held-out (loop for (inputs output) in (getf form :held-out)
                                                  collect (cons (mapcar #'read-value inputs types)
                                                                (read-value output
                                                                            (task-returns task)))))))))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (int-solvers (integer-solvers))
       (lib-inverses (discover-unary-lib-inverses names))
       (all-solvers (make-sym-solvers-from-reorient int-solvers lib-inverses))
       (held (remove-if-not #'btask-held (read-battery names))))
  (setf *solvers* int-solvers)
  (dolist (size '(3 4))
    (let ((counts (make-hash-table :test 'equal)) (cells 0) (impostors '()) (sound '()))
      (dolist (b held)
        (compact-terms)
        (let ((*library* (copy-list names)))
          (multiple-value-bind (prog work seconds law status)
              (solve-by-conservation (btask-task b) all-solvers :max-lhs size :max-rhs size
                                     :budget 20000000
                                     :ops (remove-duplicates (append *grammar* *library*)))
            (declare (ignore seconds status))
            (incf cells work)
            (let* ((total (length (btask-held-out b)))
                   (score (and prog (count-if (lambda (row)
                                                (cell= (cdr row)
                                                       (program-value prog (btask-task b) row)))
                                              (btask-held-out b))))
                   (v (cond ((null prog) :none) ((= score total) :sound) (t :impostor))))
              (incf (gethash (list (btask-operators b) v) counts 0))
              (incf (gethash v counts 0))
              (when (eq v :sound) (push (list (btask-name b) law prog) sound))
              (when (eq v :impostor)
                (push (list (btask-name b) (btask-made-from b) law prog score total) impostors))))))
      (format t "~%Conservation solver, both sides up to size ~d, 20M cells a task, 339 held-out tasks:~%"
              size)
      (format t "   sound ~d, impostor ~d, nothing returned ~d; ~:d cells~%"
              (gethash :sound counts 0) (gethash :impostor counts 0) (gethash :none counts 0) cells)
      (dolist (k '(1 2 3 4))
        (format t "   tasks made from ~d function~:p: sound ~d, impostor ~d, nothing ~d~%" k
                (gethash (list k :sound) counts 0) (gethash (list k :impostor) counts 0)
                (gethash (list k :none) counts 0)))
      (format t "   The impostors (a program that fits the task's rows and fails held-out rows):~%")
      (dolist (i (reverse impostors))
        (destructuring-bind (name made law prog score total) i
          (format t "     ~a, made from ~a~%        law ~a~%        returned ~a, right on ~d of ~d~%"
                  name made law prog score total)))
      (format t "   The first twelve sound answers and the laws they came from:~%")
      (loop for s in (reverse sound) repeat 12
            do (format t "     ~a: law ~a, returned ~a~%" (first s) (second s) (third s))))))
(finish-output)
