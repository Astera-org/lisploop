;;; A check of the kernel as it is (no experiment switched on): a task whose output is a sequence
;;; and is determined by one cheap column, so that the projection route applies at the root.
;;;   sbcl --script exp/projected-seq.lisp
;;; The output is the positions of the input, (0 1 ... n-1). Every length occurs twice or more.
(load "@ROOT@/v2/gates/common.lisp")
(in-package #:lisploop2)

(let* ((inputs '((4 4 4) (7 1 2) (5) (9) (1 2 3 4) (8 8 1 0) (2 6) (3 3) () ()))
       (rows (loop for xs in inputs
                   collect (list (list xs) (loop for i below (length xs) collect i))))
       (task (read-task 'positions '((x0 (:seq :int))) '(:seq :int) rows))
       (*library* '()))
  (handler-case
      (let ((outcome (solve-task task :budget 20000000)))
        (format t "~(~a~), ~:d cells: ~a~%~{   note: ~a~%~}" (outcome-status outcome) (outcome-work outcome)
                (outcome-program outcome) (outcome-notes outcome)))
    (error (e) (format t "ERROR: ~a~%" e))))
