;;; Fresh laws and layouts. Keep the reference computation and data
;;; independent of the Lisp expressions proposed by the search.
(defvar cl-user::*transfer-runner-only* t)
(load (merge-pathnames "value-transfer.lisp" *load-truename*))
(in-package #:lisploop2)

(defun moved-axis (layout motion j)
  (case layout
    ((:all :cycle) motion)
    (:mixed (case j (0 motion) (1 (ecase motion (:next :even) (:even :twice) (:twice :next)))))
    (:pair (unless (= j 1) motion))
    (otherwise (and (= j layout) motion))))

(defun shifted-row (rank layout motion rule width i &optional test singleton)
  (let* ((rng (sb-ext:seed-random-state (+ 127841 i (* 257 rank) (* 41 width)
                                            (case test (:oracle 7001) ((t) 17303) (t 0)))))
         (alphabet (cond ((eq test :oracle) #(-3 0 2 3 5 6 9))
                         (test #(-12 -9 -4 -2 0 2 4 14 20))
                         ((= width 3) #(-1 0 1)) (t #(-3 -2 -1 0 1 2 3))))
         (axes (loop for j below rank collect
                 (if (eq layout :cycle) (mod (1+ j) rank) j)))
         (moves (loop for j below rank collect (moved-axis layout motion j)))
         (dimensions (loop for move in moves for j from 0
                           for n = (+ (if (eq test t) 5 2) (random 3 rng))
                           collect (cond ((eql singleton j) 1)
                                         ((eq move :even) (+ (* 2 n) (random 2 rng))) (t n))))
         (source (loop for j below rank collect (nth (position j axes) dimensions)))
         (outputs (loop for n in dimensions for move in moves collect
                    (case move (:even (floor n 2)) (:twice (* n 2)) (t n)))))
    (labels ((fill-array (shape)
               (if shape (loop repeat (first shape) collect (fill-array (cdr shape)))
                   (aref alphabet (random (length alphabet) rng))))
             (address (k move n)
               (ecase move ((nil) k) (:next (mod (1+ k) n)) (:even (* 2 k)) (:twice (floor k 2))))
             (fetch (x coords)
               (loop for j below rank do (setf x (nth (nth (position j axes) coords) x))
                     finally (return x)))
             (output (x shape indices)
               (if shape
                   (loop for k below (first shape) collect (output x (cdr shape) (cons k indices)))
                   (let* ((ks (reverse indices))
                          (a (fetch x (mapcar #'address ks moves dimensions)))
                          (b (fetch x (mapcar #'mod ks dimensions))))
                     (assert (and (integerp a) (integerp b)))
                     (reference-point rule a b)))))
      (let ((x (fill-array source))) (list (list x) (output x outputs nil))))))

(destructuring-bind (arm cap &optional mode) (remove "--rectangles" (rest sb-ext:*posix-argv*) :test #'equal)
  (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil)
        (a (intern (string-upcase arm) :keyword)))
    (format t "arm rank axis layout rule width verdict winner search charged judge route cpu rounds added oracle program~%")
    (loop for rank in '(2 3) do
      (dolist (layout (append (loop for i below rank collect i) '(:all :cycle :mixed)
                              (and (= rank 3) '(:pair))))
        (dolist (motion '(:next :even :twice))
          (dolist (rule '(:negate :square :add :min))
            (dolist (width '(3 7))
              (transfer-one a rank layout motion rule width (parse-integer cap)
                            (and mode (intern (string-upcase mode) :keyword)) #'shifted-row))))))))
