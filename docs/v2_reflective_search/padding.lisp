;;; Two failing pilot jobs, reduced to the learned coordinates that trigger
;;; the original failure. These definitions are regression inputs only.
;;; From v2 after make x5-tasks. Supply 1096 or 1750 as an optional argument.
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(in-package #:lisploop2)
(let* ((all (x5-cases "x5/stream.sexp" 61))
       (arg (second sb-ext:*posix-argv*)))
  (dolist (k (if arg (list (parse-integer arg)) '(1096 1750)))
    (let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-order-transport* (= k 1750))
           (c (nth (ecase k (1096 784) (1750 241)) all))
           (budget (if (= k 1096) 20000000 5000000)))
      (dolist (entry (ecase k
                       (1096 '((disc00039 ((x0 :int)) (+ x0 -1))
                               (disc00160 ((ys (:seq :int)))
                                (fold (disc00039 0) (lambda (v0 v1) (disc00039 (at ys 0))) ys))))
                       (1750 '((disc00167 ((xs (:seq :int))) (+ (length xs) -1))))))
        (destructuring-bind (name params body) entry
          (define-entry (make-entry :name name :params params :returns :int :program body))))
      (let* ((*record* (make-record)) (*use-problem-memo* :task)
             (out (solve-with-counterexamples (learning-case-task c) (learning-case-oracle c) :budget budget)))
        (format t "job ~d ~a work ~d of ~d~%" k (refinement-status out) (refinement-work out) budget)
        (assert (<= (refinement-work out) budget))))))
