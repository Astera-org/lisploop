;;; What the rival check makes of each alternate of a task's program: whether the program with
;;; that alternate in place is a program, fits the rows, and differs on a made-up row. FIND-RIVAL
;;; is defined again here with a line printed for each variant; the search is not changed.
;;;
;;;   sbcl --noinform --dynamic-space-size 8000 --script docs/symmetry_audit/panel/rivals_of.lisp NAME...
;;;
;;; The law route is on and a held term's own level is compared. NAME is a task of the panel or
;;; of X4's battery, as for one.lisp. It prints to the terminal and writes no file.

(defparameter cl-user::*panel-directory*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "../../../v2/gates/common.lisp" cl-user::*panel-directory*))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(defun find-rival (program task environments)
  (let ((answer nil))
    (dolist (variant (single-substitutions program))
      (let* ((bound (subsetp (term-variables variant) (task-params task)))
             (fits (and bound (fits-rows-p variant task (task-rows task))))
             (differs (and fits
                           (find-if-not (lambda (env)
                                          (cell= (run-term program env :fuel 200000)
                                                 (run-term variant env :fuel 200000)))
                                        environments))))
        (format t "  variant ~a~%     is a program: ~:[no~;yes~]; fits the rows: ~:[no~;yes~]; differs on a made-up row: ~:[no~;yes~]~%"
                variant bound fits differs)
        (when (and differs (null answer)) (setf answer (list variant differs)))))
    (and answer (values (first answer) (second answer)))))

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (words (rest sb-ext:*posix-argv*))
       (integer (integer-solvers))
       (solvers (law-solvers names integer))
       (plain (subseq solvers 0 (1+ (length integer)))))
  (setf *solvers* integer *compare-own-level* t)
  (dolist (form (append (read-forms (merge-pathnames "results/tasks/symmetry.sexp" cl-user::*gates-directory*))
                        (read-forms (merge-pathnames "results/tasks/battery.sexp" cl-user::*gates-directory*))))
    (when (member (string-downcase (getf form :name)) words :test #'string=)
      (format t "~%~(~a~): ~a~%" (getf form :name) (getf form :made-from))
      (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
             (library (not (eq :none (getf form :scope))))
             (*library* (if library (copy-list names) '()))
             (*use-laws* t)
             (*law-solvers* (if library solvers plain))
             (outcome (solve-task task :budget 50000000)))
        (format t "  status ~(~a~), program ~a~%" (outcome-status outcome) (outcome-program outcome))))))
