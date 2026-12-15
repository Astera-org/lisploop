;;; No learned entries or stored task data. Run from v2/.
(load "load.lisp")
(in-package #:lisploop2)
(let* ((*kernel* (fresh-kernel)) (tp (gf 3))
       (u (var 'u tp)) (k (var 'k tp)) (c (var 'c tp))
       (term (app '+ u k))
       (s (make-solver :term term :unknown u :result c :answer (app '- c k)
                       :guard (true) :unique-guard (true))))
  (flet ((report (title)
           (let ((r (certify-solver s)))
             (format t "~a sound=~s unknown=~s grade=~s licensed=~s~%"
                     title (getf r :sound) (getf r :undecided) (solver-grade s)
                     (licenses-elimination-p (solver-certificate s))))))
    (report "correct")
    (setf (solver-answer s) (const 0 tp))
    (format t "Edited certified solver eligible ~s~%" (solver-enabled-p s))
    (report "wrong")
    ;; The guard computes true in the absence of a resource limit.
    ;; It does not finish with the evaluator's default fuel.
    (define-function 'slow-check '(x) (list tp)
                     '(= x (fold x (lambda (a b) a) (tabulate 1100000 (lambda (i) x)))))
    (setf (solver-guard s) (app 'slow-check c))
    (assert (fuel-out-p (run-term (solver-guard s) '((c . 1)))))
    (report "wrong with interrupted guard")))
