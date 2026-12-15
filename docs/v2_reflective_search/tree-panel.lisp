;;; Transfer after choosing the correlation score. The generator accepts
;;; no kernel state. Its label is constant and variable names are anonymous.
(defvar cl-user::*transfer-functions-only* t)
(load (merge-pathnames "tree-transfer.lisp" *load-truename*))
(in-package #:lisploop2)

(defun unique-leaf (x code)
  (ecase code
    (0 (1- (* x x)))
    (1 (+ x (* x (1+ x))))
    (2 (- (* x x) 1 x))
    (3 (* (1- x) (1- x)))
    (4 (- 1 (* x x)))))

(defun mixed-paths (depth)
  ;; Positive/negative entries set individual guards. Unspecified
  ;; guards get independent random values on this row.
  (ecase depth
    (2 '((1) (-1 2) (-1 -2)))
    (3 '((1 2) (1 -2) (-1 3) (-1 -3 4) (-1 -3 -4)))))

(defun panel-task (seed depth encoding test)
  (let* ((echo (member encoding '(:echo-flag :echo-pair)))
         (lists (member encoding '(:length-flag :length-pair)))
         (flags (member encoding '(:uneven-flag :echo-flag :length-flag)))
         (paths (mixed-paths depth)) (count (length paths)) (cuts (1- count))
         (terms (if echo 1 count))
         (state (sb-ext:seed-random-state (+ 3002381 (* 8371 depth) seed)))
         (codes (agenda-permutation 5 state)) (keys (agenda-permutation terms state))
         (sizes (loop repeat count collect (* 6 (+ 3 (random 8 state)))))
         (arity (+ terms 3 (if flags (+ cuts 2) (* 2 cuts))))
         (order (agenda-permutation arity state))
         (params (loop for i from 0 for pos in order collect
                   (list (intern (format nil "X~d" i))
                         (cond ((< pos (+ terms 3)) (if lists '(:seq :int) :int))
                               (flags :bool) (t :int)))))
         (alphabet #(0 1 3 4 7 9)) (rows nil))
    (when test (setf state (sb-ext:seed-random-state (+ 680173 (* 3881 depth) seed))))
    (labels ((draw (k) (if test (random 40 state) (svref alphabet k)))
             (as-input (x) (if lists (loop repeat x collect (- (random 101 state) 50)) x))
             (sample (leaf serial)
               (let* ((on (loop repeat cuts collect (zerop (random 2 state))))
                      (forced (nth leaf paths))
                      (x (draw (mod serial 6)))
                      (values (loop repeat (+ terms 3) collect (draw (random 6 state)))))
                 (dolist (g forced) (setf (nth (1- (abs g)) on) (plusp g)))
                 (setf (nth (if echo 0 (nth leaf keys)) values) x)
                 (let* ((tests (if flags (append on (loop repeat 2 collect (zerop (random 2 state))))
                                   (loop for b in on for a = (- (random 250 state) 125)
                                         for gap = (1+ (random 37 state))
                                         append (list a (if b (+ a gap) (- a gap))))))
                        (data (append (mapcar #'as-input values) tests)))
                   (push (list (loop for i in order collect (nth i data))
                               (unique-leaf x (nth leaf codes))) rows)))))
      (if test (dotimes (i 257) (sample (random count state) i))
          (loop for m in sizes for k from 0 do (dotimes (i m) (sample k i)))))
    (let ((v (coerce rows 'simple-vector)))
      (read-task 'anonymous params :int
                 (loop for i in (agenda-permutation (length v) state) collect (svref v i))))))

(defvar cl-user::*panel-functions-only* nil)
(unless cl-user::*panel-functions-only*
  (let ((*tree-generator* #'panel-task)
        (*tree-allowance* (if (equal "small" (fourth sb-ext:*posix-argv*)) 64 256)))
    (run-trees)))
