;;; Optional experiment for coarsening §4.5. In a private build only.
(in-package #:lisploop2)
(defvar *position-vb* nil)
(defvar *probe-position-labels* nil)
(defvar *mask-counts* (vector 0 0 0 0)) ; requests, positions, restricted, setup cells

(defun make-probe-positions (vb full)
  "Index integer observations by (sequence state, exact length, offset).
A wild element contributes the entire range to that offset."
  (let* ((table (make-hash-table)) (sk (kw-kind-idx vb '(:seq :int)))
         (ik (kw-kind-idx vb :int)) (work 0))
    (loop for s across (svref (vb-pools vb) sk) when (simple-vector-p s) do
      (multiple-value-bind (id cost) (kw-cell-label vb sk s)
        (incf work (1+ cost))
        (when (< id (svref (vb-merged-sizes vb) sk))
          (let ((m (or (assoc id (gethash (length s) table))
                       (car (push (cons id (make-array (length s) :initial-element 0))
                                  (gethash (length s) table))))))
            (loop for v across s for i from 0 do
              (multiple-value-bind (lab cost) (kw-cell-label vb ik v)
                (incf work (1+ cost))
                (setf (svref (cdr m) i)
                      (logior (svref (cdr m) i)
                              (if (< lab (svref (vb-merged-sizes vb) ik)) (ash 1 lab) full)))))))))
    (kw-charge work)
    (incf (aref *mask-counts* 3) work)
    (setf *position-vb* vb *probe-position-labels* table)))

(defun position-targets (masks counts n full)
  "An empirical proposal only. A missing group, unsupported parent
or wholly unconstrained preimage leaves every child bit set."
  (let* ((vb (vocabulary-vbundle *vocabulary*)) (all (svref (vb-full-masks vb) 0))
         (out (make-array n :initial-element full)) (offset 0))
    (when (and *use-wake* masks)
      (incf (aref *mask-counts* 0))
      (incf (aref *mask-counts* 1) n)
      (unless (eq vb *position-vb*) (make-probe-positions vb full))
      (loop for allowed across masks for k across counts do
        (unless (or (zerop k) (= allowed all))
          (let ((candidates (gethash k *probe-position-labels*)) (found nil))
            (kw-charge (1+ (length candidates)))
            (dolist (pair candidates)
              (when (logbitp (car pair) allowed)
                (kw-charge k)
                (loop for v across (cdr pair) for i from offset do
                  (setf (svref out i) (if found (logior (svref out i) v) v)))
                (setf found t)))))
        (incf offset k))
      (assert (= offset n))
      (incf (aref *mask-counts* 2) (count full out :test-not #'eql)))
    out))
