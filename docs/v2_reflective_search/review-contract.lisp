;;; Does solving the very same task through a record or a validation
;;; case preserve its declared input space?
(load "load.lisp")
(in-package #:lisploop2)

(defun audit-reconstructed (task)
  (let* ((*record* (make-record))
         (out (solve-task task :budget 100000))
         (instance (car (accepted-instances *record*)))
         (stored (instance-task instance))
         (bill (make-ledger))
         (*record* nil)
         (review (solve-task stored :budget 100000))
         (*kernel* (fresh-kernel))
         (c (support-case instance bill))
         (probe (validation-task c)))
    (format t "original ~a recovered ~a support ~a~%"
            (outcome-status out) (outcome-status review)
            (car (validation-trial c 100000 bill)))
    (dolist (tk (list task stored probe))
      (format t "  domain ~s rectangles ~s~%"
              (and (task-domain tk) (term->sexp (task-domain tk))) (task-rectangles tk)))
    (format t "  checks ~d verify cells incl. generation ~d~%"
            (length (validation-checks c)) (ledger-count bill :verify))))

(let* ((*kernel* (fresh-kernel)) (*library* nil)
       (paired (read-task 'paired '((x :int) (y :int)) :int
                          (loop for i from -8 to 8 collect (list (list i i) i))
                          :domain '(= x y)))
       (grid (read-task 'grid '((x (:seq (:seq :int)))) '(:seq (:seq :int))
                        (loop for j from 1 to 10
                              for row = (list (list j 0) (list (- j) 0))
                              collect (list (list row) row)) :rectangles '(x)))
       (valid (read-task 'double '((x :int)) :int
                         (loop for i from -14 to -1 collect (list (list i) (* 2 i)))
                         :domain '(< x 0)))
       (invalid (read-task 'double '((x :int)) :int
                           (loop for i from -13 to 0 collect (list (list i) (* 2 i)))
                           :domain '(< x 0))))
  (audit-reconstructed paired)
  (audit-reconstructed grid)
  (dolist (tasks (list (list valid valid) (list invalid valid) (list valid invalid)))
    (let ((case (make-validation :task (car tasks) :checks (task-rows (second tasks)))))
      (format t "invalid given ~s invalid checks ~s -> ~a~%"
              (eq (car tasks) invalid) (eq (second tasks) invalid)
              (handler-case (car (validation-trial case 100000 (make-ledger)))
                (error (e) (princ-to-string e)))))))
