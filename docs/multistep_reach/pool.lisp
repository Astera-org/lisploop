(in-package #:lisploop2)

(defun task-pool (forms)
  "The sequences of integers and the integers among the inputs of the given rows of FORMS, each
as often as it occurs, and with the integers the elements and lengths of those sequences."
  (let ((seqs '()) (ints '()))
    (dolist (form forms)
      (loop for (inputs) in (getf form :rows)
            do (dolist (input inputs)
                 (cond ((integerp input) (push input ints))
                       ((and (listp input) (every #'integerp input))
                        (push (coerce input 'simple-vector) seqs)
                        (push (length input) ints)
                        (dolist (e input) (push e ints)))))))
    (cons (coerce (nreverse seqs) 'simple-vector) (coerce (nreverse ints) 'simple-vector))))
