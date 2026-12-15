;;; A synthetic concatenation with zero padding, no library or withheld data.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun stride-problem (n)
  (let ((rows
          (loop for i from 0 below n for k = (mod (+ (* i 5) 3) 9)
                for xs = (loop for j below k collect (- (mod (+ (* 3 i) (* 7 j) (* i j)) 19) 9))
                collect (list (list xs)
                              (append xs (make-list (max 0 (1- k)) :initial-element 0))))))
    (read-task 'stride-test '((xs (:seq :int))) '(:seq :int) rows)))

(let ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil) (*record* nil)
      (*use-problem-memo* :task) (*use-packed-witnesses* t) (*stage-witnesses* t)
      (*use-linear-pullbacks* nil) (*use-early-comparison* t))
  (dolist (n '(6 7 8 9 10 12 16 32))
    (let* ((*kernel* (fresh-kernel)) (task (stride-problem n))
           (out (solve-task task :budget 5000000)))
      (format t "~d~c~a~c~d~c~d~c~a~%" n #\Tab (outcome-status out) #\Tab (outcome-work out)
              #\Tab (kernel-offers-refused *kernel*) #\Tab
              (find-if (lambda (s) (search "DEFECT" s)) (outcome-notes out))))))
