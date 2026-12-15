;;; Exhaust flags of internal occurrences. Each entry in TABLE contains
;;; the union of all (operator . size) pairs in all trees of *exactly*
;;; the specified size and type, plus :leaf to mark a reachable entry.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defun tree-flags (ops leaves target limit)
  (let ((table (make-hash-table :test 'equal)) (root nil))
    (dolist (tp leaves) (setf (gethash (cons tp 1) table) '(:leaf)))
    (labels ((arguments (op types size remaining flags)
               (cond (types
                      (loop for n from 1 to remaining
                            for use = (gethash (cons (car types) n) table)
                            when use do (arguments op (cdr types) size (- remaining n)
                                                   (union flags use :test #'equal))))
                     ((zerop remaining)
                      (let ((dest (cons (op-res op) size)))
                        (setf (gethash dest table)
                              (union (gethash dest table) (cons (cons op size) flags) :test #'equal)))))))
      (loop for n from 2 to limit do
        (dolist (op ops)
          (arguments op (op-args op) n (- n (round (price (op-name op)))) nil))))
    (loop for n from 1 to limit do
      (setf root (union root (gethash (cons target n) table) :test #'equal)))
    (remove :leaf root)))

(defun bound-comparison (ops inputs goal size ledger)
  (let* ((bank (make-bank (make-space 1) nil))
         (flags (tree-flags ops inputs goal size)))
    (dolist (tp inputs)
      (vector-push-extend (%make-cls :type tp) (bank-all bank)))
    (setf (bank-operators bank) ops)
    (let* ((room (bounded-operators bank goal size ledger))
           (filter (outside-grammar bank goal size ledger)))
      (dolist (op ops)
        (let ((valid (loop for (tag . n) in flags when (eq tag op) collect n))
              (bounds (gethash op room)))
          (assert (eq (not valid) (not bounds)))
          (when valid
            (assert (= (car bounds) (apply #'min valid)))
            (dolist (n valid) (assert (not (funcall filter op n)))))))
      (values (length flags) (hash-table-count room)))))

(defun bound-reference (n)
  (let* ((seed (sb-ext:seed-random-state 202612139))
         (types '(:int :bool (:seq :int) (:tuple :int :bool) (:seq (:seq :int))))
         (uses 0) (kept 0) (total 0) (bill (make-ledger)))
    (dotimes (i n)
      (let ((active (+ 2 (random 4 seed))) (*type-bounds* (make-hash-table :test 'equal)))
        (flet ((tp () (nth (random active seed) types)))
          (let* ((inputs (loop repeat (1+ (random active seed)) collect (tp)))
                 (names (loop repeat (+ 5 (random 6 seed)) collect (gensym)))
                 (ops (loop for name in names for k = (1+ (random 3 seed))
                            collect (%make-op :name name :arity k :args (loop repeat k collect (tp)) :res (tp))))
                 (limit (+ 3 (random 8 seed))))
            (dotimes (j 3)
              (let ((*prices* (when (plusp j) (loop for op in names collect (cons op (1+ (random 3 seed)))))))
                (loop for goal in types repeat active do
                  (multiple-value-bind (freq present) (bound-comparison ops inputs goal limit bill)
                    (incf uses freq)
                    (incf kept present)
                    (incf total (length ops))))))))))
    (format t "~d grammars. ~d of ~d operator uses reachable. ~d operator and size combinations. All covered.~%"
            n kept total uses)))

(bound-reference 1000)
