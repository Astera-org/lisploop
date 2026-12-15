;;; Measure three sources of cost separately. The independent pool
;;; usually refutes every signed literal with the positive rows alone.
;;; The supported pool admits many tests, but residuals vary. The last
;;; pool changes the tests on free rows while repeating the same eight
;;; restrictions on the negative set. Each pool includes one cover.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defparameter *gate-scaling* 945887)

(defun coin ()
  (< (setf *gate-scaling* (mod (* *gate-scaling* 48271) 2147483647)) 1073741824))

(defun scale-guards (n k mode)
  (let ((yes (make-array n :element-type 'bit :initial-element 0)))
    (let ((no (copy-seq yes)) (patterns (make-array (list n 8))))
      (dotimes (r n)
        (case (mod r 3) (0 (setf (sbit yes r) 1)) (1 (setf (sbit no r) 1)))
        (dotimes (g 8)
          (setf (aref patterns r g) (case g (0 (evenp r)) (1 (oddp r)) (t (coin))))))
      (values
       (loop for i below k collect
         (%make-cls
          :term (var (intern (format nil "GATE-~D" i)) :bool) :type :bool
          :col (coerce
                (loop for r below n collect
                  (cond ((and (>= i 2) (eq mode :independent)) (coin))
                        ((= 1 (sbit yes r)) t)
                        ((zerop (sbit no r)) (coin))
                        ((or (< i 2) (eq mode :shared)) (aref patterns r (mod i 8)))
                        (t (coin))))
                'simple-vector)))
       yes no))))

(defun scale-view (guards yes no indexed)
  (let* ((ledger (make-ledger)) (found nil)
         (start (get-internal-run-time)) (bytes (sb-ext:get-bytes-consed))
         (gates (index-gates guards (length yes) ledger :project indexed))
         (setup (ledger-total ledger)))
    (map-gate-covers gates yes no ledger (lambda (i j) (push (cons i j) found)))
    (values found (list setup (- (ledger-total ledger) setup) (ledger-total ledger)
                        (ledger-count ledger :residue) (- (sb-ext:get-bytes-consed) bytes)
                        (- (get-internal-run-time) start)))))

(defun scale-pair (n k mode)
  (multiple-value-bind (gs pos neg) (scale-guards n k mode)
    (multiple-value-bind (slow a) (scale-view gs pos neg nil)
      (multiple-value-bind (fast b) (scale-view gs pos neg t)
        (assert (and (equal slow fast) (member '(0 . 2) slow :test #'equal)))
        (format t "~{~a~^~c~}~%" (loop for x in (append (list n k mode (length slow)) a b)
                                        for i from 0 if (zerop i) collect x else append (list #\Tab x)))
        (finish-output)))))

(let ((*kernel* (fresh-kernel)))
  (format t "n	k	mode	hits	prep	visit	total	residue	bytes	ticks	i_prep	i_visit	i_total	i_residue	i_bytes	i_ticks~%")
  (dolist (n '(48 384 3072))
    (dolist (k '(16 64 256 768))
      (dolist (mode '(:independent :supported :shared)) (scale-pair n k mode)))))
