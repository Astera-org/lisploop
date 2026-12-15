(in-package #:lisploop2)

;;; Learning to order open problems. Fit on the result of a paid retry,
;;; using only the record left by the attempt immediately before it.
;;; The posterior orders work. It never licenses a cut or an answer.

(defvar *rank-retries* nil)

(defstruct retry-history last models)
(defstruct retry-partition (weight 0d0) bins)

(defun retry-features (details work ledger)
  ;; No task ids, terms, target values, elapsed time or judging rows.
  ;; Collapse counts by bit length so unseen magnitudes can share data.
  (let ((traces (getf details :witnesses)))
    (charge ledger :forecast (+ 15 (* 6 (length traces))))
    (flet ((meter (key) (ledger-count work key))
           (packing (key) (loop for tr in traces sum (getf (getf tr :packing) key 0))))
      (concatenate 'simple-vector
                   (vector :constant (getf details :status) (getf details :regime))
                   (map 'list #'integer-length
                        (list (getf details :given) (length (getf details :added))
                              (meter :oracle) (meter :verify) (meter :solve)
                              (getf details :conflicts) (length traces)
                              (loop for tr in traces sum (max 0 (1- (length (getf tr :rows)))))
                              (loop for tr in traces sum (getf tr :cells))
                              (packing :links) (packing :traversals) (packing :calls)))))))

(defun retry-partitions (n ledger)
  ;; One common rate vs the equal mixture of feature-specific rates.
  ;; Store log weights, ignoring the common normalizing constant.
  (charge ledger :forecast (1+ n))
  (let ((parts (make-array n)))
    (dotimes (i n) (setf (svref parts i) (make-retry-partition)))
    (setf (retry-partition-weight (svref parts 0)) (log (float (1- n) 1d0)))
    parts))

(defun retry-bin (part key ledger)
  (let ((bins (retry-partition-bins part)))
    (charge ledger :forecast (1+ (length bins)))
    (assoc key bins)))

(defun retry-probability (bin)
  ;; Bernoulli predictive probability with a Beta(1/2,1/2) prior.
  (if bin (/ (+ 0.5d0 (second bin)) (1+ (third bin))) 0.5d0))

(defun retry-update (book visit features hit ledger)
  (let* ((models (retry-history-models book))
         (model (or (assoc visit models)
                    (car (push (cons visit (retry-partitions (length features) ledger))
                               (retry-history-models book))))))
    (charge ledger :forecast (+ (length models) (* 7 (length features))))
    (loop for part across (cdr model) for key across features
          for bin = (or (retry-bin part key ledger)
                        (car (push (list key 0 0) (retry-partition-bins part))))
          for p = (retry-probability bin) do
      (incf (retry-partition-weight part) (log (if hit p (- 1d0 p))))
      (incf (third bin))
      (when hit (incf (second bin))))))

(defun retry-observe (book id visit details work ledger)
  (let* ((last (retry-history-last book)) (features (svref last id))
         (hit (eq (getf details :status) :consistent)))
    (charge ledger :forecast 3)
    (when features (retry-update book visit features hit ledger))
    (setf (svref last id) (unless hit (retry-features details work ledger)))))

(defun retry-score (book item ledger)
  ;; ITEM is (id . attempts). Only compare scores for the same visit.
  (let* ((models (retry-history-models book))
         (parts (cdr (assoc (1+ (cdr item)) models)))
         (features (svref (retry-history-last book) (car item))))
    (charge ledger :forecast (+ 2 (length models)))
    (if (and parts features)
        (let ((offset (reduce #'max parts :key #'retry-partition-weight)))
          (charge ledger :forecast (1+ (* 9 (length parts))))
          (loop for part across parts for key across features
                for weight = (exp (- (retry-partition-weight part) offset))
                for p = (retry-probability (retry-bin part key ledger))
                sum (* p weight) into hit sum weight into total
                finally (return (/ hit total))))
        0.5d0)))

(defun order-retries (book items catalog ledger)
  "Retain the slots for catalog revisits, visit order and shuffled tie order."
  (charge ledger :forecast (* 3 (length items)))
  (let ((work (loop for item in items when (>= (car item) catalog)
                    collect (cons (retry-score book item ledger) item))))
    (setf work (stable-sort work
                           (lambda (x y)
                             (charge ledger :forecast 2)
                             (or (< (cddr x) (cddr y))
                                 (and (= (cddr x) (cddr y)) (> (car x) (car y)))))))
    (loop for item in items
          collect (if (< (car item) catalog) item (cdr (pop work))))))
