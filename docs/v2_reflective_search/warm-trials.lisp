;;; A position specialization belongs to a service instance. A passive
;;; price is expected to survive a checkpoint in a fresh process.
(load "load.lisp")
(in-package #:lisploop2)

(let* ((*kernel* (fresh-kernel)) (*library* nil) (*print-pretty* nil)
       (*stage-witnesses* t) (*use-packed-witnesses* t)
       (a (initial-agenda 157 "passive" 1 1))
       (n (register-proposal a (make-entry :params '((x (:seq :int))) :returns '(:seq :int)
                                          :program '(gather x (where (length x) (lambda (i) (< 0 i)))))))
       (*library* (list n)) (*scope-policy* (make-scope-policy :witnesses *library*))
       (tk (read-task 0 '((x (:seq :int))) '(:seq :int)
                      (loop for i from 1 to 12 for xs = (loop for j below 10 collect (+ i j))
                            collect (list (list xs) (cddr xs)))))
       (c (make-validation :task tk :checks (task-rows tk)))
       (shop (make-workshop :state a :validation (make-array 3 :initial-element c) :panel-size 1
                            :trial-budget 20000))
       (scope (list nil *library*)))
  (setf (agenda-composed a) *library* (agenda-campaign a) (make-campaign :channel :paired))
  (flet ((table () (make-position-table *library* (make-ledger)))
         (measure () (first (candidate-trials shop scope (make-ledger)))))
    (let* ((*position-table* (table)) (measured (measure)) (reuse (measure))
           (*share-validation-prices* nil) (*use-validation-witnesses* nil)
           (actual (measure)) (*position-table* (table)) (fresh (measure))
           (*position-table* nil) (off (measure)))
      (format t "passive cold ~s saved ~s fresh trial on warm table ~s new table ~s absent ~s~%"
              measured reuse actual fresh off))
    ;; Confirm that service outside passive appraisal can use the table.
    (let* ((*position-table* (table)) (one (solve-task tk :budget 20000))
           (two (solve-task tk :budget 20000)))
      (format t "service ~a ~d ~a ~d~%"
              (outcome-status one) (outcome-work one) (outcome-status two) (outcome-work two)))))
