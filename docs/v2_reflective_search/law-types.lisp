;;; Run from v2/. No training, task names or stored solutions.
(load "load.lisp")
(in-package #:lisploop2)

(let* ((*kernel* (fresh-kernel))
       (x (var 'x (gf 3))) (y (var 'y (gf 3)))
       (z (var 'x (gf 5))) (zero (const 0 (gf 3)))
       (gf-zero (app '- x x))
       (wrong (make-law gf-zero (const 0 :int)))
       (alias (make-law (app '= x zero) (app '= z (const 0 (gf 5)))))
       (recover (app 'try x y))
       (input (app 'try (app '/ x zero) y))
       (law (make-law recover x)))
  (format t "Different result types ~s rules ~d, normalized type ~s~%"
          (certify-law wrong) (length (law-rules wrong))
          (term-type (normalize-by-rules gf-zero (law-rules wrong))))
  (format t "Different input types, one symbol ~s, rules ~d~%"
          (certify-law alias) (length (law-rules alias)))
  (assert (eq :certified (certify-law law)))
  (let ((rules (law-rules law))
        (env '((x . 2) (y . 1))))
    (assert (eq input (normalize-by-rules input rules)))
    (setf (law-lhs law) (app '+ x zero))
    (assert (eq :certified (certify-law law)))
    (let ((out (normalize-by-rules input rules)))
      (format t "Old rule, new statement ~s -> ~s, old value ~s, new faults ~s~%"
              (term->sexp input) (term->sexp out) (run-term input env) (fault-p (run-term out env))))))
