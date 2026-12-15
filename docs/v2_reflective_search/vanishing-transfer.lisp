;;; Independent extents, including singletons before the first search.
;;; The final inputs have every extent larger than in training or review
;;; by the referee. Index and point functions are hidden from the solver.
(defvar cl-user::*transfer-runner-only* t)
(load (merge-pathnames "value-transfer.lisp" *load-truename*))
(in-package #:lisploop2)

(defun vanishing-row (rank support action rule width i &optional test singleton)
  (let* ((rng (sb-ext:seed-random-state (+ 431967 i (* 509 rank) (* 71 width) (if test 19997 0))))
         (alphabet (cond ((eq test :oracle) #(-8 -1 0 1 3 4 6 9))
                         (test #(-14 -10 -7 -4 -2 0 2 7 9 12 17))
                         ((= width 3) #(-2 0 1)) (t #(-3 -2 -1 0 1 2 3))))
         (unit (or singleton (and (not test) (< i rank) i)))
         (shape (loop for j below rank collect
                  (cond ((eql unit j) 1) ((eq test t) (+ 9 (random 3 rng))) (t (+ 3 (random 6 rng)))))))
    (labels ((chosen (j) (or (eq support :all) (eql support j)))
             (array-at (dims)
               (if dims (loop repeat (car dims) collect (array-at (cdr dims)))
                   (aref alphabet (random (length alphabet) rng))))
             (output (a b dims j)
               (if dims
                   (loop for k below (if (chosen j) (floor (car dims) 2) (car dims))
                         for index = (if (chosen j)
                                         (ecase action (:even (* 2 k)) (:odd (1+ (* 2 k)))
                                                       (:repeat (mod k 2))) k)
                         collect (output (nth index a) (nth k b) (cdr dims) (1+ j)))
                   (if (eq rule :copy) a (reference-point rule a b)))))
      (let ((a (array-at shape))) (list (list a) (output a a shape 0))))))

(destructuring-bind (arm cap &optional mode) (remove "--rectangles" (rest sb-ext:*posix-argv*) :test #'equal)
  (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil)
        (a (intern (string-upcase arm) :keyword)))
    (format t "arm rank axis layout rule width verdict winner search charged judge route cpu rounds added oracle program~%")
    (loop for rank from 1 to 3 do
      (dolist (support (append (loop for j below rank collect j) (when (> rank 1) '(:all))))
        (dolist (action '(:even :odd :repeat))
          (dolist (rule '(:copy :negate :add :min))
            (dolist (width '(3 7))
              (transfer-one a rank support action rule width (parse-integer cap)
                            (and mode (intern (string-upcase mode) :keyword)) #'vanishing-row))))))))

