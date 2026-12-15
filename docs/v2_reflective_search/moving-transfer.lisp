;;; Axis motion composed with a nontrivial operation on one or two
;;; readings. Build targets outside the kernel using ordinary lists.
(defvar cl-user::*transfer-runner-only* t)
(load (merge-pathnames "value-transfer.lisp" *load-truename*))
(in-package #:lisploop2)

(defun moving-row (rank axis motion rule width i &optional test singleton)
  (let* ((rng (sb-ext:seed-random-state (+ 75901 i (* 241 rank) (* 31 (or axis rank))
                                            (* 11 width) (if test 551 0))))
         (alphabet (cond ((eq test :oracle) #(-4 -2 0 1 2 3)) (test #(-15 -7 -3 0 1 4 5 17))
                         ((= width 3) #(-1 0 1)) (t #(-2 -1 0 1 2))))
         (outputs (loop repeat rank collect (+ (if (eq test t) 5 2) (random 3 rng))))
         (binary (member rule '(:subtract :max))))
    (labels ((selected (j) (or (null axis) (= j axis)))
             (extent (j n) (if (and (selected j) (eq motion :odd)) (* 2 n) n))
             (source (j k n)
               (if (selected j)
                   (ecase motion
                     (:reverse (- n k 1))
                     (:previous (mod (1- k) n))
                     (:odd (1+ (* 2 k))))
                   k))
             (material (shape)
               (if shape
                   (loop repeat (car shape) collect (material (rest shape)))
                   (aref alphabet (random (length alphabet) rng))))
             (image (j shape moved native)
               (if shape
                   (loop for k below (car shape) collect
                     (image (1+ j) (rest shape) (nth (source j k (car shape)) moved) (nth k native)))
                   (reference-point rule moved (and binary native)))))
      (let ((shape (loop for n in outputs for j from 0 collect (extent j n))))
        ;; The output on an axis of length one can be empty.
        (when singleton
          (setf (nth singleton shape) 1
                (nth singleton outputs) (if (and (selected singleton) (eq motion :odd)) 0 1)))
        (let ((x (material shape))) (list (list x) (image 0 outputs x x)))))))

(destructuring-bind (arm cap &optional mode) (remove "--rectangles" (rest sb-ext:*posix-argv*) :test #'equal)
  (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil)
        (a (intern (string-upcase arm) :keyword)))
    (format t "arm rank axis layout rule width verdict winner search charged judge route cpu rounds added oracle program~%")
    (loop for rank from 1 to 3 do
      (dolist (axis (append (loop for i below rank collect i) (and (> rank 1) (list nil))))
        (dolist (motion '(:reverse :previous :odd))
          (dolist (rule '(:increment :absolute :subtract :max))
            (dolist (width '(3 5))
              (transfer-one a rank axis motion rule width (parse-integer cap)
                            (and mode (intern (string-upcase mode) :keyword)) #'moving-row))))))))
