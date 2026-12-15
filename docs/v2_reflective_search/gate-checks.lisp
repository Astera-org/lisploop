;;; Exactness and cost of the two views of the same gate set.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defvar *state-gate* 31267991)
(defun rand-gate (n)
  (mod (setf *state-gate* (mod (* *state-gate* 48271) 2147483647)) n))

(defun gate-fixture (n k m &key partial)
  (let* ((yes (make-array n :element-type 'bit :initial-element 0))
         (no (copy-seq yes))
         (keys (map 'simple-vector (lambda (i) (declare (ignore i)) (rand-gate (max 1 m))) yes)))
    (loop for i below n when (< (svref keys i) 2) do
      (setf (sbit (if (= 1 (svref keys i)) yes no) i) 1))
    (values (loop for j below k collect
              (%make-cls :term (var (intern (format nil "GATE-~D" j)) :bool) :type :bool
                         :col (map 'simple-vector
                                   (lambda (group)
                                     (declare (ignore group))
                                     (if (and partial (zerop (mod j 7)))
                                         (make-fault 'at nil)
                                         (plusp (rand-gate 2))))
                                   keys)))
            yes no)))

(defun gate-list (guards yes no project &optional (pairs t))
  (let* ((ledger (make-ledger)) (n (length yes))
         (gates (index-gates guards n ledger :project project)) (hits nil))
    (map-gate-covers gates yes no ledger
                     (lambda (i j) (push (cons i j) hits)) :pairs pairs)
    (values (nreverse hits) ledger gates)))

(defun ordinary-gate-test (cols yes no pairs)
  (let ((v (coerce cols 'vector)) (k (* 2 (length cols))) (hits nil))
    (labels ((active (i row)
               (if (svref (svref v (floor i 2)) row) (evenp i) (oddp i)))
             (test (i j)
               (when (loop for q below (length yes)
                           always (zerop (sbit (if (and (active i q) (or (not j) (active j q))) no yes) q)))
                 (push (cons i j) hits))))
      (loop for i below k do
        (test i nil)
        (when pairs (loop for j from (1+ i) below k do (test i j)))))
    (nreverse hits)))

(defun check-gates (size k m)
  (multiple-value-bind (all yes no) (gate-fixture size k m :partial t)
    (let ((cols (loop for c in all when (every (lambda (x) (or (eq t x) (null x))) (cls-col c))
                      collect (cls-col c))))
      (dolist (pairs '(nil t))
        (let* ((slow (ordinary-gate-test cols yes no pairs))
               (base (gate-list all yes no nil pairs)))
          (assert (equal slow base))
          (multiple-value-bind (got ledger index) (gate-list all yes no t pairs)
            (declare (ignore ledger))
            (assert (equal slow got))
            (when (and pairs (plusp size))
              (let ((i (rand-gate size)))
                (loop for (a . b) in got repeat 3
                      for tm = (gate-conditional index a b (const 7 :int) (const 9 :int))
                      for env = (loop for g across (gate-set-terms index) for col in cols
                                      collect (cons (term-head g) (svref col i)))
                      for actual = (run-term tm env)
                      for expected = (if (and (plusp (sbit (svref (gate-set-sides index) a) i))
                                              (or (not b) (plusp (sbit (svref (gate-set-sides index) b) i))))
                                         7 9)
                      do (assert (eql expected actual))))))
          (let ((rev (loop for c in all collect
                       (%make-cls :term (cls-term c) :type :bool :col (reverse (cls-col c))))))
            (assert (equal slow (gate-list rev (reverse yes) (reverse no) t pairs)))))))))

(let ((*kernel* (fresh-kernel)) (n 0))
  (dolist (s '(0 1 2 8 12 31 32 33 63 64 65 127 128 129))
    (dolist (k '(0 1 2 3 8 18 32 37 38 39 65 66 76))
      (dolist (m '(1 2 3 8 128))
        (check-gates s k m)
        (incf n))))
  (format t "Exact direct, indexed, emitted VM and reversed, ~d cases~%" n))
