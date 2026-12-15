(in-package #:lisploop2)

;;; A fixed row pair with different outputs must be separated by at
;;; least one argument of every deterministic explanation. A bit is set
;;; exactly when that input can separate the pair. The bit positions
;;; have meaning only in this particular sequence of observed columns.
(defun separation-mask (columns conflict ledger)
  (let* ((n (length columns)) (words (ceiling n 64))
         (bits (make-array words :element-type '(unsigned-byte 64) :initial-element 0)))
    (charge ledger :masks words)
    (dotimes (i n (cons conflict bits))
      (when (split-pair-p (svref columns i) conflict ledger)
        (multiple-value-bind (word bit) (floor i 64)
          (setf (aref bits word) (logior (aref bits word) (ash 1 bit))))))))

(defun narrow-choices (test left index pending ledger)
  "A single intersection can reject up to 64 right arguments."
  (let ((bits (cdr test)))
    (charge ledger :masks)
    (if (and left (logbitp (mod left 64) (aref bits (floor left 64))))
        pending
        (let ((kept (logand pending (aref bits index))))
          (charge ledger :masks)
          (incf (conflict-uses (car test)) (logcount (logxor kept pending)))
          kept))))

(defun visit-determinants (columns check ledger &key (old 0) (end (length columns)) conflicts)
  "Visit unary keys then ordered pairs I < J, omitting old-old pairs.
CHECK takes the indices (NIL J) or (I J), performs the exact test and
returns a new CONFLICT on failure, NIL on success. Recompile masks if
the available columns change. END restricts unary and left arguments."
  (let ((n (length columns)) (cuts (loop for c in conflicts collect (separation-mask columns c ledger))))
    (labels ((block-of-keys (left index lo hi)
               (charge ledger :masks)
               (let* ((base (* 64 index))
                      (pending (ash (1- (ash 1 (- hi lo))) (- lo base))))
                 (dolist (test cuts)
                   (setf pending (narrow-choices test left index pending ledger))
                   (when (zerop pending) (return-from block-of-keys nil)))
                 (loop for j = (+ base (1- (integer-length (logand pending (- pending)))))
                       until (zerop pending)
                       do (charge ledger :masks)
                          (setf pending (logand pending (1- pending)))
                          (let ((conflict (funcall check left j)))
                            (when conflict
                              (let ((test (separation-mask columns conflict ledger)))
                                (push test cuts)
                                (setf pending (narrow-choices test left index pending ledger))))))))
             (visit (left from to)
               (loop for word from (floor from 64) below (ceiling to 64)
                     for lo = (max from (* 64 word)) for hi = (min to (* 64 (1+ word)))
                     when (< lo hi) do (block-of-keys left word lo hi))))
      (visit nil old end)
      (dotimes (i end)
        (visit i (max old (1+ i)) n)))))
