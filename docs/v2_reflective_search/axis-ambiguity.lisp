;;; Invoked by value-transfer.lisp after the finite run has finished.
;;; Recreate the 200 environments used in review, in the same task,
;;; then change only the input contract. Nothing here influences search.
(in-package #:lisploop2)

(defun probe-differences (left right environments)
  (let ((values 0) (left-fault 0) (right-fault 0) (both 0) first)
    (loop for env in environments for i from 0
          for a = (run-term left env :fuel 200000)
          for b = (run-term right env :fuel 200000)
          unless (cell= a b) do
            (unless first (setf first i))
            (cond ((and (status-p a) (status-p b)) (incf both))
                  ((status-p a) (incf left-fault))
                  ((status-p b) (incf right-fault))
                  (t (incf values))))
    (list first values left-fault right-fault both)))

(defun inspect-ambiguity (key trial oracle)
  (let* ((out (refinement-outcome trial))
         (program (outcome-program out)) (rival (outcome-rival out))
         (task (refinement-task trial)) (product (copy-task task))
         (rows (append (task-rows task) oracle)))
    (assert (and program rival (fits-rows-p program task rows) (fits-rows-p rival task rows)))
    (setf (task-rectangles product) '(x))
    (let ((general (probe-differences program rival (task-probe-rows task 200)))
          (regular (probe-differences program rival (task-probe-rows product 200))))
      (assert (first general))
      (format *error-output* "~{~a~^	~}~%"
              (append key (list (refinement-rounds trial)) general regular (list program rival))))))

