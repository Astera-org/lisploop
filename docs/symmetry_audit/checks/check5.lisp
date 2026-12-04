;;; Does the unified bank reach any task that the kernel leaves unsolved?
;;;
;;; The kernel's default search leaves 18 of the 339 held-out tasks unsolved at 50M cells, all of
;;; them made from four functions. The note's conservation solver is run on those, with both
;;; sides up to size 4 and then 5, at the same 50M cells. Its answers are scored on the held-out
;;; rows. It applies no acceptance rule, so this is the most that such a route could add.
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
       (held4 (remove-if-not (lambda (b) (and (btask-held b) (= 4 (btask-operators b))))
                             (read-battery names)))
       (unsolved '()))
  (setf *solvers* int-solvers)
  (dolist (b held4)
    (compact-terms)
    (let* ((*library* (copy-list names))
           (out (solve-task (btask-task b) :budget 50000000)))
      (unless (outcome-program out) (push b unsolved))))
  (setf unsolved (nreverse unsolved))
  (format t "The default search returns no program for ~d of the ~d held-out tasks of four functions.~%"
          (length unsolved) (length held4))
  (dolist (size '(4 5))
    (format t "~%The conservation solver on those, both sides up to size ~d, 50M cells a task:~%" size)
    (let ((sound 0) (impostor 0) (cells 0))
      (dolist (b unsolved)
        (compact-terms)
        (let ((*library* (copy-list names)))
          (multiple-value-bind (prog work seconds law)
              (solve-by-conservation (btask-task b) all-solvers :max-lhs size :max-rhs size
                                     :budget 50000000
                                     :ops (remove-duplicates (append *grammar* *library*)))
            (declare (ignore seconds))
            (incf cells work)
            (let* ((total (length (btask-held-out b)))
                   (score (and prog (count-if (lambda (row)
                                                (cell= (cdr row)
                                                       (program-value prog (btask-task b) row)))
                                              (btask-held-out b)))))
              (cond ((null prog))
                    ((= score total) (incf sound))
                    (t (incf impostor)))
              (format t "   ~a ~12:d cells  made from ~a~%      ~:[nothing returned~;~:*law ~a~%      returned ~a, right on ~d of ~d~]~%"
                      (btask-name b) work (btask-made-from b) (and prog law) prog score total)))))
      (format t "   in all: sound ~d, impostor ~d, ~:d cells~%" sound impostor cells))))
(finish-output)
