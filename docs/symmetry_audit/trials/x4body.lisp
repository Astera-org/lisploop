;;; The 339 held-out tasks of X4 under one setting of the law route. The file that loads this
;;; one sets CL-USER::*ARM* to (LAWS SIZE INVERSES): whether the route is on, how a term it
;;; finds is sized for the size-order rule, and whether the kernel's inverse row stays on.
;;; One line is written for each task, and a summary.
(load "@S@/k1/v2/gates/common.lisp")
(load "@S@/k1/v2/gates/ladder.lisp")
(in-package #:lisploop2)

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (int-solvers (integer-solvers))
       (k -1) (counts (make-hash-table :test 'equal)) (cells 0) (by-law 0)
       (start (get-internal-real-time)))
  (setf *solvers* int-solvers)
  (destructuring-bind (laws size inverses) cl-user::*arm*
    (when laws
      (let* ((u (var 'u :int))
             (double (reorient-term (app '+ u u) u
                                    :ranges (list (loop for v from -12 to 12 collect v))
                                    :op-names '(+ - * / mod) :constants '((:int 0 1)) :max-size 7)))
        (setf *law-solvers* (append int-solvers (list double) (library-solvers names)))))
    (dolist (form (read-forms (merge-pathnames "results/tasks/battery.sexp"
                                               cl-user::*gates-directory*)))
      (when (and (every (lambda (name) (member name names)) (getf form :uses))
                 (oddp (incf k)))
        (compact-terms)
        (setf *law-counts* (list 0 0 0 0 0))
        (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                (getf form :rows)))
               (types (mapcar #'term-type (task-params task)))
               (held-out (loop for (inputs output) in (getf form :held-out)
                               collect (cons (mapcar #'read-value inputs types)
                                             (read-value output (task-returns task)))))
               (*library* (copy-list names))
               (*use-laws* laws) (*law-size* size) (*use-inverses* inverses)
               (out (solve-task task :budget 50000000))
               (prog (outcome-program out))
               (score (and prog (count-if (lambda (r) (cell= (cdr r) (program-value prog task r)))
                                          held-out)))
               (v (verdict out score (length held-out)))
               (v (case v ((:underdetermined :underdetermined-with-a-fit) :undetermined) (t v))))
          (incf (gethash (list (getf form :operators) v) counts 0))
          (incf (gethash v counts 0))
          (incf cells (outcome-work out))
          (when (plusp (third *law-counts*)) (incf by-law))
          (format t "~a ~d ~(~a~) ~d ~a | ~a~%" (getf form :name) (getf form :operators) v
                  (outcome-work out) *law-counts* prog))))
    (format t "SUMMARY ~a: sound ~d, impostor ~d, not determined ~d, unsolved ~d; ~:d cells; ~,0f s~%"
            cl-user::*arm* (gethash :sound counts 0) (gethash :impostor counts 0)
            (gethash :undetermined counts 0) (gethash :unsolved counts 0) cells
            (/ (- (get-internal-real-time) start) (float internal-time-units-per-second)))
    (dolist (n '(2 3 4))
      (format t "SUMMARY   ~d functions: sound ~d, impostor ~d, not determined ~d, unsolved ~d~%" n
              (gethash (list n :sound) counts 0) (gethash (list n :impostor) counts 0)
              (gethash (list n :undetermined) counts 0) (gethash (list n :unsolved) counts 0)))
    (format t "SUMMARY   tasks on which a law gave a term that met the rows: ~d~%" by-law)))
(finish-output)
