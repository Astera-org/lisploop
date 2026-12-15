;;; Bound the local search by what is left on its external account.
(load "gates/common.lisp")
(in-package #:lisploop2)

(let ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil))
  (let* ((rows (loop for i from 1 to 40 collect (list (list (list i (+ i 4) (* i 2))) (mod (* i i i) 19))))
         (task (read-task nil '((xs (:seq :int))) :int rows :rectangles '(xs)))
         (bill (make-ledger)))
    (check-input-domain task (task-rows task) bill)
    (format t "domain cells: ~d~%" (ledger-total bill))
    (dolist (left '(0 1 40 100 1000 4096))
      (let* ((total (+ left (ledger-total bill))) (external (make-ledger))
             (result (with-work-limit (external total :cutoff)
                       (solve-task task :account external :budget total))))
        (format t "~d left for solving, search charged ~d local, ~d external. Overall ~d, ~a~%"
                left (ledger-total (kernel-last-ledger *kernel*)) (ledger-count external :solve)
                (ledger-total external) (if (keywordp result) result (outcome-status result)))))))
