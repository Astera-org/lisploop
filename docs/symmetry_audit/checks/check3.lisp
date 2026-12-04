;;; Check of symmetry.md, Experiment 3A part 2: the four library functions the kernel withholds.
;;;
;;; (a) The note's sequence solver is given two hand-made leaves, an arithmetic grammar and a
;;;     hand-written rule for the length. It was run on six tasks. Here it runs on all 61 library
;;;     tasks, to see what it returns where it was not aimed.
;;; (b) The kernel's notes say the kernel finds the right conditional for the four functions and
;;;     withholds it under the size-order rule. So the kernel is run on the four under its own
;;;     switches: the default, the size-order rule off, sizes counted with shared parts once, and
;;;     MIN and MAX in scope (both are found functions that come before these four in the library).
(load "@S@/chk/defs3.lisp")
(in-package #:lisploop2)
(setf *solvers* (integer-solvers))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (lib-specs (read-task-file (results-path "tasks/library-tasks.sexp"))))
  (declare (ignorable names))
  (flet ((score (prog spec)
           (count-if (lambda (r) (cell= (cdr r) (program-value prog (spec-task spec) r)))
                     (spec-held-out spec))))
    ;; (a)
    (format t "(a) The note's sequence solver on all ~d library tasks, no library in scope:~%"
            (length lib-specs))
    (let ((sound '()) (impostor '()) (none 0) (inapplicable 0) (cells 0))
      (dolist (spec lib-specs)
        (let ((*library* '()) (task (spec-task spec)))
          (compact-terms)
          (handler-case
              (multiple-value-bind (prog work) (solve-seq-task-by-symmetry task :budget 50000000)
                (incf cells work)
                (cond ((null prog) (incf none))
                      ((= (score prog spec) (length (spec-held-out spec)))
                       (push (list (task-name task) prog) sound))
                      (t (push (list (task-name task) prog (score prog spec)
                                     (length (spec-held-out spec)))
                               impostor))))
            (error () (incf inapplicable)))))
      (format t "   sound ~d, impostor ~d, nothing returned ~d, cannot be run ~d; ~:d cells~%"
              (length sound) (length impostor) none inapplicable cells)
      (dolist (s (reverse sound)) (format t "   sound: ~a  ~a~%" (first s) (second s)))
      (dolist (s (reverse impostor))
        (format t "   impostor: ~a  ~a, right on ~d of ~d~%" (first s) (second s) (third s)
                (fourth s))))
    ;; (b)
    (format t "~%(b) The kernel on the four withheld functions, 50M cells a task:~%")
    (dolist (arm (list (list "default (no library in scope)" (lambda (f) (funcall f)))
                       (list "size-order rule off"
                             (lambda (f) (let ((*use-size-order* nil)) (funcall f))))
                       (list "sizes count shared parts once (:dag)"
                             (lambda (f) (let ((*size-measure* :dag)) (funcall f))))
                       (list "MIN and MAX in scope"
                             (lambda (f) (let ((*library* '(min max))) (funcall f))))
                       (list "all 51 found functions in scope"
                             (lambda (f) (let ((*library* (copy-list names))) (funcall f))))))
      (format t " ~a:~%" (first arm))
      (dolist (name '(map_adj_min map_adj_max zip_min zip_max))
        (let* ((spec (find name lib-specs :key (lambda (s) (task-name (spec-task s)))))
               (task (spec-task spec))
               (*library* '())
               (out (progn (compact-terms)
                           (funcall (second arm) (lambda () (solve-task task :budget 50000000)))))
               (prog (outcome-program out))
               (total (length (spec-held-out spec)))
               (v (verdict out (and prog (score prog spec)) total)))
          (format t "   ~12a ~(~27a~) ~12:d cells  ~@[~a~]~%" name v (outcome-work out) prog))))))
(finish-output)
