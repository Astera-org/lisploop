;;; Transfer of the input alphabet. See v2_reflective_search/protocol.md.
(load (merge-pathnames "input-support.lisp" *load-truename*))
(in-package #:lisploop2)

(defun input-frequencies (roots ledger)
  "Ignore parameter and task names, order and shape. Count data by type."
  (let ((all (make-hash-table :test 'equal)))
    (labels ((add (type x)
               (charge ledger :profile)
               (case (type-kind type)
                 (:seq (loop for v across x do (add (second type) v)))
                 (:tuple (loop for v in x for tp in (cdr type) do (add tp v)))
                 ((:int :bool :gf)
                  (let ((h (or (gethash type all)
                               (setf (gethash type all) (make-hash-table :test 'eql)))))
                    (incf (gethash x h 0)))))))
      (dolist (p roots)
        (loop for (v . col) in (problem-leaves p) do
          (loop for x across col do (add (term-type v) x)))))
    (loop for tp being the hash-keys of all using (hash-value h)
          collect (list tp (loop for n being the hash-values in h sum n)
                        (loop for v being the hash-keys of h using (hash-value count)
                              collect (cons v count))))))

(defun fit-alphabet (rec entries ledger)
  (let* ((structural (remove :replay entries :key #'entry-origin))
         (ids (remove-duplicates (loop for e in structural when (listp (entry-work e))
                                       append (copy-list (entry-work e))))))
    (assert ids)
    (cons (length ids) (input-frequencies (loop for i in ids collect (gethash i (record-roots rec)))
                                           ledger))))

(defun open-alphabet (description)
  (cons (first description)
        (loop for (tp n counts) in (rest description) collect
          (let ((h (make-hash-table :test 'eql)))
            (loop for (x . k) in counts do (setf (gethash x h) k))
            (list tp n h)))))

(defun predictive-change (n base extra ledger)
  ;; log2 of the ratio of rising factorials. A sum over counts removes
  ;; any dependence on the order in which the cells appeared.
  (charge ledger :profile (* 4 n))
  (loop for i below n sum (log (+ 1d0 (/ extra (+ base i))) 2d0)))

(defun alphabet-savings (data alphabet ledger per-cell)
  (loop for (type n raw) in data for profile = (assoc type (rest alphabet) :test #'equal)
        when profile sum
          (destructuring-bind (tp count h) profile
            (declare (ignore tp))
            (let ((unit (/ 1d0 (if per-cell count (car alphabet)))))
              (- (loop for (x . k) in raw for m = (gethash x h) when m
                       sum (let ((bits (raw-value-bits x type)))
                             (charge ledger :profile bits)
                             (predictive-change k (scale-float 1d0 (- bits)) (* unit m) ledger)))
                 (predictive-change n 1d0 (* count unit) ledger))))))

(defun score-alphabet (root model ledger)
  (let ((data (input-frequencies (list root) ledger)))
    (values (alphabet-savings data model ledger nil)
            (alphabet-savings data model ledger t))))

(cond ((x7-flag-p "learn") (support-fit #'fit-alphabet))
      ((or (x7-flag-p "diagnose") (x7-flag-p "predict"))
       (predictive-worker #'open-alphabet #'score-alphabet)))
