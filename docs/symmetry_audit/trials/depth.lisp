;;; How deep does the kernel's own bank get, at the root of a task, in 50 million cells?
;;; The six tasks are those of the kernel's 18 unsolved ones for which the note's solver
;;; returned a sound program with sides up to 5 nodes (check5). For each, with the law route
;;; off and on, print the largest cost that the root's bank enumerated in full, the level it
;;; was in when the budget ended, and the classes it holds at each cost.
(load "@S@/k1/v2/gates/common.lisp")
(load "@S@/k1/v2/gates/ladder.lisp")
(in-package #:lisploop2)

(defvar *roots* '() "The root problem of each search, newest first.")
(let ((old #'solve-rows))
  (setf (fdefinition 'solve-rows)
        (lambda (&rest args)
          (multiple-value-bind (program root) (apply old args)
            (push root *roots*)
            (values program root)))))

(defun describe-bank (bank)
  (let ((by-cost (make-hash-table :test 'eql)))
    (maphash (lambda (key classes) (incf (gethash (cdr key) by-cost 0) (length classes)))
             (bank-by bank))
    (format t "      done through cost ~a, next level ~a, ~:d classes, ~:d candidates, ~:d cells~%"
            (bank-done bank) (next-level bank) (bank-size bank) (bank-candidates bank)
            (bank-cells bank))
    (format t "      classes at each cost:~{ ~a~}~%"
            (loop for cost in (sort (loop for k being the hash-keys of by-cost collect k) #'<)
                  collect (format nil "~a:~:d" cost (gethash cost by-cost))))))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (int-solvers (integer-solvers))
       (wanted '("task-0074" "task-0122" "task-0464" "task-0740" "task-0902" "task-0938"))
       (u (var 'u :int))
       (double (reorient-term (app '+ u u) u
                              :ranges (list (loop for v from -12 to 12 collect v))
                              :op-names '(+ - * / mod) :constants '((:int 0 1)) :max-size 7)))
  (setf *solvers* int-solvers
        *law-solvers* (append int-solvers (list double) (library-solvers names)))
  (dolist (form (read-forms (merge-pathnames "results/tasks/battery.sexp"
                                             cl-user::*gates-directory*)))
    (when (member (string-downcase (princ-to-string (getf form :name))) wanted :test #'string=)
      (format t "~%~a  made from ~a~%" (getf form :name) (getf form :made-from))
      (dolist (laws '(nil t))
        (compact-terms)
        (setf *roots* '() *law-counts* (list 0 0 0 0 0))
        (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                (getf form :rows)))
               (*library* (copy-list names))
               (*use-laws* laws) (*law-size* :law)
               (out (solve-task task :budget 50000000))
               (root (car (last *roots*))))
          (format t "   law route ~:[off~;on ~]: ~(~a~), ~:d cells, program ~a~%" laws
                  (outcome-status out) (outcome-work out) (outcome-program out))
          (format t "      the work by category:~{ ~a~}~%"
                  (loop for (category . amount)
                          in (sort (copy-list (ledger-counts (kernel-last-ledger *kernel*)))
                                   #'> :key #'cdr)
                        collect (format nil "~(~a~) ~:d" category amount)))
          (when (and root (problem-shared root))
            (describe-bank (shared-bank (problem-shared root)))))))))
(finish-output)
