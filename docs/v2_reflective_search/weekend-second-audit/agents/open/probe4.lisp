;;; Probe 4: the selection task that :select was written for, at the default grammar.
(setf *compile-verbose* nil *load-verbose* nil)
(handler-bind ((warning #'muffle-warning))
  (load "/tmp/claude-1000/s/059147338321/scratchpad/work/v2/load.lisp"))
(in-package #:lisploop2)
(defun tasks ()
  (list (read-task 'maxi '((xs (:seq :int))) :int
                   '((((-6 -4 -5)) -4) (((3 1 2)) 3) (((2 5 7)) 7) (((-1 -2 -3)) -1)
                     (((2 9 8 3)) 9) (((-4 6)) 6) (((5)) 5) (((1 1 0)) 1) (((0 4 -2 4 1)) 4) (((-9 -8)) -8)))
        (read-task 'count-pos '((xs (:seq :int))) :int
                   '((((-6 4 5)) 2) (((3 1 2)) 3) (((-2 -5 7)) 1) (((-1 -2 -3)) 0)
                     (((2 9 -8 3)) 3) (((-4 6)) 1) (((5)) 1) (((0 0 0)) 0) (((0 4 -2 4 1)) 3)))
        (read-task 'alt-sum '((xs (:seq :int))) :int
                   '((((6 4 5)) -3) (((3 1 2)) 0) (((2 5 7)) -10) (((1 2 3)) -4)
                     (((2 9 8 3)) -18) (((4 6)) -2) (((5)) -5) (((1 1 0)) 0) (((0 4 2 4 1)) -3)))))
(dolist (task (tasks))
  (dolist (mode '(nil t :guarded :joint :select))
    (let* ((*kernel* (fresh-kernel)) (*library* nil)
           (*refine-requirements* mode) (*demand-meter* (make-ledger))
           (out (solve-task task :budget 20000000)))
      (format t "~a refine ~a: ~a work ~d winner ~a demand-paid ~d hit ~d~%   ~a~%"
              (task-name task) mode (outcome-status out) (outcome-work out) (outcome-winner out)
              (ledger-count *demand-meter* :paid) (ledger-count *demand-meter* :hit)
              (and (outcome-program out) (term->sexp (outcome-program out)))))))
