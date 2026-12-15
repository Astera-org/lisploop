;;; Attribution harness (auditor "grids"). Read-only on the kernel copies.
;;;   sbcl --dynamic-space-size 12000 --script probe.lisp COPY TASKS EVERY OFFSET BUDGET OUT LIBRARY [FORM]
;;; COPY is the v2 directory to load. TASKS a task file in the gate format.
;;; LIBRARY is "none" (public gate convention) or "x4" (library.sexp in scope, tasks whose :uses are in it).
(setf *compile-verbose* nil *load-verbose* nil)
(defvar cl-user::*args* (rest sb-ext:*posix-argv*))
(defvar cl-user::*copy* (first cl-user::*args*))
(handler-bind ((warning #'muffle-warning))
  (load (concatenate 'string cl-user::*copy* "/gates/common.lisp"))
  (load (concatenate 'string cl-user::*copy* "/gates/ladder.lisp")))
(in-package #:lisploop2)

(defun arg (i) (nth i cl-user::*args*))

(defun probe-form (place form budget)
  (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
         (types (mapcar #'term-type (task-params task)))
         (held (loop for (inputs output) in (getf form :held-out)
                     collect (cons (mapcar #'read-value inputs types)
                                   (read-value output (task-returns task)))))
         (outcome (solve-task task :budget budget))
         (program (outcome-program outcome))
         (score (and program
                     (count-if (lambda (row) (cell= (cdr row) (program-value program task row))) held))))
    (list :place place :name (getf form :name)
          :verdict (verdict outcome score (length held)) :cells (outcome-work outcome)
          :search (outcome-search-work outcome)
          :winner (and (fboundp 'outcome-winner) (funcall 'outcome-winner outcome))
          :seconds (outcome-seconds outcome)
          :program (and program (princ-to-string program)))))

(let* ((every (parse-integer (arg 2))) (offset (parse-integer (arg 3)))
       (budget (parse-integer (arg 4))) (mode (arg 6)) (form (arg 7))
       (forms (read-forms (arg 1)))
       (names (when (equal mode "x4")
                (mapcar #'entry-name (let ((*library* '())) (load-library (library-path)))))))
  (setf *solvers* (integer-solvers))
  (when (equal mode "x4")
    ;; the X4 convention: the kernel's own library in scope, tasks whose operators are all in it
    (setf forms (remove-if-not (lambda (f) (subsetp (getf f :uses) names)) forms))
    (setf *library* (copy-list names)))
  (when (and form (plusp (length form))) (eval (read-from-string form)))
  (with-open-file (out (arg 5) :direction :output :if-exists :supersede)
    (loop for f in forms for place from 0
          when (= offset (mod place every))
            do (compact-terms)
               (let ((line (handler-case (probe-form place f budget)
                             (error (e) (list :place place :name (getf f :name) :verdict :error
                                              :cells 0 :note (princ-to-string e))))))
                 (prin1 line out) (terpri out) (finish-output out)))))
