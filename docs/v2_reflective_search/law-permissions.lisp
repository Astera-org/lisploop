;;; A measured equation retains its meaning across role changes.
;;; Its instantiated programs may still be out of scope.
(load "load.lisp")
(in-package #:lisploop2)
(setf *print-case* :downcase *print-pretty* nil)
(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (*grammar* '(+)) (*constants* nil) (*use-problem-memo* nil)
       (*use-evidence* nil) (*use-decode* nil) (*use-projection* nil)
       (*max-size* 8) (*use-replay* t) (*use-scope-guards* t)
       (task (read-task 'increase '((x :int)) :int
                        (loop for x from -8 to 8 collect (list (list x) (+ 2 x)))))
       (e (make-entry :name 'increment :params '((x :int)) :returns :int
                      :program '(+ x 1) :origin :found)))
  (define-entry e)
  (let* ((v (var 'a :int))
         (frame (function-rows (list v) '((1) (15) (20))))
         (law (make-law (app 'increment (app 'increment (app '+ v (const 0 :int))))
                        (app 'increment (app 'increment v))))
         (*function-laws* (list law)))
    (assert (test-function-equation law frame (make-ledger)))
    (dolist (mode '(:found :replay :guard :restore))
      (setf (entry-origin e) (if (eq mode :replay) :replay :found))
      (install-guard e (and (eq mode :guard) 'false) :fit)
      (assert (tested-templates law))
      (let* ((out (solve-task task :budget 3000)) (tm (outcome-program out)))
        (format t "~a ~a ~a ~a cells ~d reserve ~s~%" mode (outcome-status out) (outcome-winner out)
                (and tm (term->sexp tm)) (outcome-work out)
                (not (null (some (lambda (n) (search "plain reserve" n)) (outcome-notes out)))))))))

