;;; Check the evaluator of position sets against the emitted DSL.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defparameter *sample-pos* 19005077)

(defun draw-array (dims)
  (if dims (coerce (loop repeat (first dims) collect (draw-array (cdr dims))) 'simple-vector)
      (aref #(-13 -1 0 0 0 4 15)
            (mod (setf *sample-pos* (mod (* 48271 *sample-pos*) 2147483647)) 7))))

(defun check-section-group (shapes)
  (let* ((*kernel* (fresh-kernel)) (*reserved-inputs* '(v0)) (ledger (make-ledger))
         (rank (length (first shapes)))
         (type (loop with tail = :int repeat rank do (setf tail (list :seq tail)) finally (return tail)))
         (xs (var 'v0 type)) (col (map 'simple-vector #'draw-array shapes))
         (space (make-space (length col))) (axes (rectangular-axes col type ledger))
         (inputs (extent-leaves xs axes))
         (vars (loop for j below rank collect (bound-var j :int))) (total 0))
    (multiple-value-bind (home coords cells) (explode-axes space col axes ledger)
      (let* ((at (reduce (lambda (p q) (app 'at p q)) vars :initial-value xs))
             (keys (cons (cons at cells)
                         (loop for v in '(-1 0 4 101) collect
                           (cons (const v :int) (make-array (length cells) :initial-element v)))))
             (readings (section-readings xs inputs vars coords home cells keys ledger))
             (bindings (loop for x in (cons xs vars) collect (cons (term-head x) (term-type x)))))
        (assert (= (length readings) (* rank (+ 2 (* 10 (length keys))))))
        (loop for (tm . ys) in readings
              for parsed = (parse-term (term->sexp tm) bindings :int) do
          (loop for row across home for want across ys for i from 0
                for env = (cons (cons 'v0 (svref col row))
                                (loop for v in vars for c in coords collect (cons (term-head v) (svref c i))))
                do (assert (eql want (run-term parsed env))) (incf total)))
        (format t "~d dimensions, ~d positions, ~d expressions, ~d VM values~%"
                rank (length cells) (length readings) total)
        total))))

(format t "All ~d outputs matched~%"
        (loop for shapes in '(((1) (2) (7) (32) (63) (64) (65) (127) (128) (129))
                              ((1 1) (2 5) (7 3) (1 19) (64 2) (4 65))
                              ((1 5 3) (4 2 5) (4 4 4) (3 2 1))
                              ((1 1 1 2) (3 2 4 5) (2 2 1 3)))
              sum (check-section-group shapes)))
