(defvar cl-user::*tree-functions-only* t)
(load (merge-pathnames "trees.lisp" *load-truename*))
(in-package #:lisploop2)

(defun transfer-target (x code)
  (ecase code
    (0 (- x (* x x x)))
    (1 (+ x x 1))
    (2 (+ (* x x) 1))
    (3 (* (1+ x) (1+ x)))))

(defun branch-assignment (shape depth leaf switches state)
  (let ((flags (loop repeat switches collect (zerop (random 2 state)))))
    (ecase shape
      (:chain (loop for i below (min depth (1+ leaf)) do (setf (nth i flags) (= i leaf))))
      (:shared (dotimes (i depth) (setf (nth i flags) (logbitp i leaf))))
      (:local (let ((index 0))
                (dotimes (i depth)
                  (let ((bit (logbitp i leaf)))
                    (setf (nth index flags) bit index (+ (* 2 index) (if bit 1 2))))))))
    flags))

(defun unseen-tree (seed depth encoding test)
  (let* ((shape (ecase encoding
                  ((:shared-flag :shared-pair) :shared)
                  ((:local-flag :local-pair) :local)
                  ((:chain-flag :chain-pair) :chain)))
         (given (member encoding '(:shared-flag :local-flag :chain-flag)))
         (width (if (eq shape :chain) (1+ depth) (ash 1 depth)))
         (switches (if (eq shape :local) (1- width) depth))
         (state (sb-ext:seed-random-state (+ seed (* depth 19091)
                                             (ecase shape (:shared 78362) (:local 9733) (:chain 10037)))))
         (sizes (loop repeat width collect (+ 3 (random 9 state))))
         (codes (loop repeat width collect (random 4 state)))
         (keys (agenda-permutation width state))
         (inputs (+ 2 width (random 3 state)))
         (flags (+ 2 switches))
         (n (+ inputs (if given flags (* 2 switches))))
         (order (agenda-permutation n state))
         (params (loop for i from 0 for col in order collect
                   (list (intern (format nil "X~d" i)) (if (and given (>= col inputs)) :bool :int))))
         (alphabet #(-4 -1 0 2 3 5 7)) (data nil))
    (when test (setf state (sb-ext:seed-random-state (+ 16384 seed (* 2377 depth)))))
    (labels ((sample (leaf serial)
               (let* ((bits (branch-assignment shape depth leaf switches state))
                      (control
                        (if given
                            (append bits (loop repeat 2 collect (zerop (random 2 state))))
                            (loop for bit in bits for a = (- (random 159 state) 79)
                                  for b = (+ a (* (if bit 1 -1) (1+ (random 27 state))))
                                  append (list a b))))
                      (x (if test (- (random 63 state) 31) (svref alphabet (mod serial 7))))
                      (raw (loop repeat inputs collect
                                 (if test (- (random 63 state) 31) (svref alphabet (random 7 state)))))
                      (values (append raw control)))
                 (setf (nth (nth leaf keys) values) x)
                 (push (list (loop for i in order collect (nth i values)) (transfer-target x (nth leaf codes)))
                       data))))
      (if test (dotimes (i 257) (sample (random width state) i))
          (loop for size in sizes for i from 0 do (dotimes (j (* 7 size)) (sample i j)))))
    (let ((v (coerce data 'simple-vector)))
      (read-task 'anonymous params :int
                 (loop for i in (agenda-permutation (length v) state) collect (svref v i))))))

(defvar cl-user::*transfer-functions-only* nil)
(unless cl-user::*transfer-functions-only*
  (let ((*tree-generator* #'unseen-tree) (*tree-allowance* 1024))
    (run-trees)))
