;;; Does a cheap VM observation suggest which operation produced a target?
;;; Use only independent forward samples, without a corpus of solved tasks.
(in-package #:lisploop2)

(defstruct image-test name word weights gain)
(defun probability (hits size labels &optional (held 0))
  (/ (+ 0.5d0 (- hits held)) (+ (- size held) (* 0.5d0 labels))))

(defun contrast (hist total pool n labels ledger)
  ;; Score each observed output without its own count on either side.
  (let* ((weights (make-array labels)) (sum 0d0))
    (dotimes (k labels)
      (let ((count (svref hist k)) (other (svref pool k)))
        (flet ((bits (h)
                 (charge ledger :price 8)
                 (log (/ (probability count total labels h)
                         (probability other n labels h)) 2d0)))
          (setf (svref weights k) (bits 0))
          (when (plusp count) (incf sum (* count (bits 1)))))))
    (values sum weights)))

(defun image-fit (type rows ledger)
  (let* ((id-map (make-hash-table :test 'equalp))
         (values (make-array 256 :adjustable t :fill-pointer 0)))
    (loop for (nil . indexes) in rows do
      (dotimes (i (length indexes))
        (let ((x (svref indexes i)))
          (setf (svref indexes i)
                (or (gethash x id-map) (setf (gethash x id-map) (vector-push-extend x values)))))))
    (let* ((n (loop for (nil . v) in rows sum (length v)))
           (best (make-hash-table)))
      (charge ledger :profile n)
      (multiple-value-bind (words cost) (candidate-words (coerce values 'simple-vector) type)
        (charge ledger :vocabulary cost)
        (loop for (tm groups table) in words
              for labels = (hash-table-count table)
              for word = (make-word :by-type (list (list* type tm table)))
              for pool = (make-array labels :initial-element 0)
              for histograms =
                (loop for (nil . indexes) in rows
                      for hist = (make-array labels :initial-element 0) do
                  (loop for i across indexes for k = (svref groups i) do
                    (incf (svref hist k)) (incf (svref pool k)))
                      collect hist) do
          (charge ledger :profile (* 3 n))
          (loop for (name . idx) in rows for hist in histograms for old = (gethash name best) do
            (multiple-value-bind (sum weights) (contrast hist (length idx) pool n labels ledger)
              (when (and (plusp sum) (or (null old) (> sum (image-test-gain old))))
                (setf (gethash name best)
                      (make-image-test :name name :word word :gain sum :weights weights)))))))
      (loop for (nm) in rows when (gethash nm best) collect (gethash nm best)))))

(defun image-index (names ledger)
  (multiple-value-bind (table cells) (observe-library names)
    (charge ledger :vocabulary cells)
    (let ((by-type nil))
      (dolist (name names)
        (maphash (lambda (op samples)
                   (when (eq name (op-name op))
                     (let ((data (loop for (nil . col) across samples append
                                   (loop for v across col unless (status-p v) collect v))))
                       (when data
                         (push (cons name (coerce data 'simple-vector))
                               (cdr (or (assoc (op-res op) by-type :test #'equal)
                                        (car (push (list (op-res op)) by-type)))))))))
                 table))
      (loop for (tp . obs) in by-type collect (cons tp (image-fit tp obs ledger))))))

(defun target-prior (p index ledger)
  (let* ((tp (problem-type p)) (heads (cdr (assoc tp index :test #'equal)))
         (cache (make-hash-table)) (scores (make-hash-table)))
    (loop for test in heads
          for w = (image-test-word test)
          for beta = (image-test-weights test)
          for f = (or (gethash w cache)
                      (setf (gethash w cache)
                            (let ((h (make-array (length beta) :initial-element 0)))
                              (loop for v across (problem-target p) do
                                (multiple-value-bind (k cost) (value-label w v tp)
                                  (charge ledger :profile (+ cost 2))
                                  (when (< k (length h)) (incf (svref h k)))))
                              h))) do
      (charge ledger :profile (* 2 (length f)))
      (setf (gethash (image-test-name test) scores)
            (loop for n across f for b across beta sum (* b n))))
    scores))

(defun reorder-heads (p names prior reverse-order ledger)
  ;; Keep the slots for other types exactly as they were.
  (let* ((tp (problem-type p))
         (heads (remove-if-not (lambda (n) (equal tp (entry-returns (archive-entry n)))) names))
         (sorted (stable-sort (copy-list heads) (if reverse-order #'< #'>)
                             :key (lambda (n) (charge ledger :price) (gethash n prior 0d0)))))
    (charge ledger :price (length names))
    (values (loop for nm in names
                  collect (if (equal tp (entry-returns (archive-entry nm))) (pop sorted) nm))
            heads)))

(defun prior-rank (nm heads prior)
  (let ((cut (gethash nm prior 0)))
    (loop for h in heads unless (eq h nm) sum
      (let ((s (gethash h prior 0))) (cond ((> s cut) 1d0) ((= s cut) 0.5d0) (t 0d0))))))


