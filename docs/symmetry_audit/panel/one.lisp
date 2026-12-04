;;; Named tasks of the panel, one at a time, with everything that the search notes about each:
;;; the term that is held, when it is accepted, and what the comparison of its own level came to.
;;;
;;;   sbcl --noinform --dynamic-space-size 8000 --script docs/symmetry_audit/panel/one.lisp \
;;;        [off|law|term] [own] [ratio=N] NAME...
;;;
;;; The first word is the panel's arm, as in v2/gates/symmetry.lisp (the default is law). The
;;; word `own` turns on the comparison of a held term's own level (*COMPARE-OWN-LEVEL*), and
;;; ratio=N sets *CONFIRM-RATIO*, which is 1 by default. NAME is a task's name, such as sym-0440.
;;; It prints to the terminal and writes no file.

(defparameter cl-user::*panel-directory*
  (make-pathname :name nil :type nil :defaults *load-truename*))
(load (merge-pathnames "../../../v2/gates/common.lisp" cl-user::*panel-directory*))
(load (merge-pathnames "ladder.lisp" cl-user::*gates-directory*))
(in-package #:lisploop2)

(let* ((entries (let ((*library* '())) (load-library (library-path))))
       (names (mapcar #'entry-name entries))
       (words (rest sb-ext:*posix-argv*))
       (arm (or (find-if (lambda (w) (member w '("off" "law" "term") :test #'string=)) words) "law"))
       (ratio (let ((w (find-if (lambda (w) (eql 0 (search "ratio=" w))) words)))
                (if w (parse-integer w :start 6) 1)))
       (integer (integer-solvers))
       (solvers (and (string/= arm "off") (law-solvers names integer)))
       (plain (and solvers (subseq solvers 0 (1+ (length integer))))))
  (setf *solvers* integer)
  (setf *compare-own-level* (and (member "own" words :test #'string=) t))
  (format t "arm ~a, own level compared: ~:[no~;yes~], confirm ratio ~d~%" arm *compare-own-level* ratio)
  (dolist (form (read-forms (merge-pathnames "results/tasks/symmetry.sexp" cl-user::*gates-directory*)))
    (when (member (string-downcase (getf form :name)) words :test #'string=)
      (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns) (getf form :rows)))
             (library (eq :library (getf form :scope)))
             (*library* (if library (copy-list names) '()))
             (*use-laws* (string/= arm "off"))
             (*law-size* (if (string= arm "term") :term :law))
             (*law-solvers* (if library solvers plain))
             (*confirm-ratio* ratio)
             (outcome (solve-task task :budget 50000000)))
        (format t "~%~(~a~): ~a~%  status ~(~a~), ~:d cells~%  program ~a~%  rival ~a~%"
                (getf form :name) (getf form :made-from) (outcome-status outcome)
                (outcome-work outcome) (outcome-program outcome) (outcome-rival outcome))
        (dolist (note (outcome-notes outcome))
          (format t "  note: ~a~%" (subseq note 0 (min 260 (length note)))))))))
