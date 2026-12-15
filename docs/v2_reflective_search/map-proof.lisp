;;; Exhaust all four-position binary targets and small partial maps.
;;; Keep the target fixed across changes of source and permit arbitrary
;;; padding where the map is undefined.
(load "gates/common.lisp")
(load "gates/x5-account.lisp")
(in-package #:lisploop2)

(defun small-columns (alphabet length)
  (if (zerop length)
      (list #())
      (loop for v in (small-columns alphabet (1- length)) append
        (loop for x in alphabet collect (concatenate 'simple-vector v (vector x))))))

(defun possible-pad (xs indices wanted)
  (every (lambda (s i y) (or (not (< -1 i (length s))) (cell= (svref s i) y)))
         xs indices wanted))

(defun sufficient-column (x y)
  (multiple-value-bind (groups count) (group-rows (list x) (length x))
    (and (= 1 (nth-value 1 (dependency y (list x) (length x))))
         (< count (length x))
         (or (min-group-size>=2-p groups count) (<= count (floor (* 2 (length x)) 3))))))

(defun check-small-maps (sources)
  (let ((bill (make-ledger)) (*use-conflict-cuts* t)
        (keys (small-columns '(-1 0 1 2 3) 4))
        (seen 0) (refuted 0) (columns 0) (pads 0) (later 0) (ok 0))
    (dolist (target (small-columns '(0 1) 4))
      (let ((p (%make-problem :target target :type :int :space (make-space 4))))
        (dolist (xs sources)
          (dolist (indices keys)
            (incf seen)
            (let ((early (address-conflict-p p xs indices bill))
                  (pad (possible-pad xs indices target)))
              (when pad (assert (not early)) (incf pads))
              (when early (incf refuted))
              (let ((x (pullback-column-for indices xs t target :int)))
                (when x
                  (incf columns)
                  (let ((valid (sufficient-column x target)))
                    (when valid (incf ok))
                    (if early
                        (assert (not valid))
                        (multiple-value-bind (groups count conflict)
                            (check-columns p (list x) bill (constantly nil))
                          (when (and conflict (null groups)) (incf later))
                          (assert (eq (not (null valid))
                                      (and (null conflict) (< count 4)
                                           (or (min-group-size>=2-p groups count) (<= count 2)))))))))))))))
    (assert (and (plusp ok) (plusp pads) (plusp refuted) (plusp later)))
    (x5-row *standard-output* seen pads columns ok refuted later (ledger-total bill))))

(let ((sources '(#(#(0 1) #(0 0) #(1) #(1 0)) #(#(1 0) #(1 0) #(0 1) #(1 0 1))
                 #(#(0 0 1) #(0 1) #(1 0) #(1 1)))))
  (x5-row *standard-output* 'trials 'possible-pad 'columns 'supported 'early 'later 'paid)
  (check-small-maps sources)
  (check-small-maps (reverse sources)))
