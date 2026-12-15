(in-package #:lisploop2)

;;; Which input partitions predict a regime in which unvalidated
;;; definitions have support? Fit a binary observation word by the
;;; leave-one-task-out advantage of a two-state chain over a uniformly
;;; permuted alphabet. This is a tentative scope policy. It cannot
;;; establish that a term is wrong, or withdraw an admitted operator.
;;; All counts are over given inputs, independent of their row order.

(defun word-value (word x ledger)
  (multiple-value-bind (v cost) (run-term word (list (cons 'w x)))
    (charge ledger :predicate (1+ cost))
    ;; Fuel exhaustion is uninformative, even for a tiny term.
    (when (fuel-out-p v) (throw 'unknown-language nil))
    (cell-label-key v)))

(defun symbol-statistics (p type word key ledger)
  ;; Binary counts for the first symbol and for each predecessor, then
  ;; marginal occurrence counts, equal and unequal transition counts.
  (let ((counts (make-array 10 :initial-element 0)))
    (loop for (nil . col) in (sequence-leaves p type) do
      (loop for row across col do
        (charge ledger :profile)
        (loop with state = 0 and old = nil for v across row
              for label = (if (eql (word-value word v ledger) key) 0 1) do
          (charge ledger :profile 4)
          (incf (aref counts (+ state label)))
          (incf (aref counts (+ 6 label)))
          (unless (zerop state) (incf (aref counts (if (eql old v) 8 9))))
          (setf state (+ 2 (* label 2)) old v))))
    counts))

(defun recoded-statistics (counts sizes)
  ;; Given an equal pair of symbols, both labels have to agree.
  ;; For a distinct pair draw without replacement from the two sides.
  (let* ((n (+ (svref sizes 0) (svref sizes 1)))
         (result (make-array 10 :initial-element 0)))
    (dotimes (b 2 result)
      (let ((p (/ (svref sizes b) n)))
        (setf (svref result b) (* p (+ (svref counts 0) (svref counts 1)))
              (svref result (+ 6 b)) (* p (+ (svref counts 6) (svref counts 7))))
        (dotimes (c 2)
          (let ((same (if (= b c) 1 0)))
            (setf (svref result (+ 2 (* 2 b) c))
                  (* p (+ (* same (svref counts 8))
                          (* (/ (- (svref sizes c) same) (1- n)) (svref counts 9)))))))))))

(defun code-advantage (observed sizes ledger)
  (let* ((null (recoded-statistics observed sizes)) (weights (make-array 8)))
    (flet ((p (table i)
             (/ (+ 0.5d0 (svref table i))
                (+ 1d0 (svref table i) (svref table (logxor 1 i))))))
      (charge ledger :estimate 64)
      (dotimes (i 8 weights)
        (setf (svref weights i) (log (/ (p observed i) (p null i)) 2d0))))))

(defun dot-window (counts model start end ledger)
  (charge ledger :estimate (* 2 (- end start)))
  (loop for i from start below end sum (* (svref counts i) (svref model i))))

(defun best-language (roots type alphabet ledger)
  (multiple-value-bind (words cost) (candidate-words alphabet type :max-labels 2)
    (charge ledger :vocabulary cost)
    (let (chain flat)
      (loop for (word) in words do
        (let* ((key (word-value word (svref alphabet 0) ledger))
               (hits (loop for x across alphabet count (eql (word-value word x ledger) key)))
               (sizes (vector hits (- (length alphabet) hits)))
               (observed (loop for p in roots collect (symbol-statistics p type word key ledger)))
               (counts (reduce (lambda (a b) (map 'simple-vector #'+ a b)) observed))
               (with-order 0d0) (without-order 0d0))
          (assert (every #'plusp sizes))
          (charge ledger :estimate (* 20 (length roots)))
          (dolist (hold observed)
            (let ((model (code-advantage (map 'simple-vector #'- counts hold) sizes ledger)))
              (incf with-order (dot-window hold model 0 6 ledger))
              (incf without-order (dot-window hold model 6 8 ledger))))
          (flet ((update (best score)
                   (if (or (not best) (> score (car best)))
                       (list score (term->sexp word) key (code-advantage counts sizes ledger)
                             (term-type word))
                       best)))
            (setf chain (update chain with-order)
                  flat (update flat without-order)))))
      (values chain flat))))

(defun observation-alphabets (roots ledger)
  (let ((sets (make-hash-table :test 'equal)))
    (dolist (p roots)
      (loop for (tm . col) in (sequence-leaves p)
            for type = (second (term-type tm))
            when (member (type-kind type) '(:int :bool :gf)) do
              (let ((h (or (gethash type sets) (setf (gethash type sets) (make-hash-table)))))
                (loop for xs across col do
                  (charge ledger :profile (1+ (length xs)))
                  (loop for x across xs do (setf (gethash x h) t))))))
    (loop for type being the hash-keys of sets using (hash-value h)
          when (> (hash-table-count h) 1) collect
            (cons type (if (eq type :bool) #(nil t)
                           (sort (coerce (loop for x being the hash-keys of h collect x)
                                         'simple-vector) #'<))))))

(defun learn-input-language (roots ledger)
  "Return a portable model for each supported scalar sequence type.
The second value is the order-independent experimental control."
  (when (cdr roots)
    (let ((*library* nil) chain flat)
      (loop for (type . alphabet) in (observation-alphabets roots ledger) do
        (multiple-value-bind (a b)
            (catch 'unknown-language (best-language roots type alphabet ledger))
          (when (and a (plusp (car a))) (push (cons type a) chain))
          (when (and b (plusp (car b))) (push (cons type b) flat))))
      (values chain flat))))

(defun input-language-score (root model ledger &optional unordered)
  "A positive number favors trying the provisional scope. An
unrepresented sequence type supplies no evidence in either direction."
  (let ((*library* nil))
    (catch 'unknown-language
      (loop for (type nil form key weights result) in model
            for word = (parse-term form (list (cons 'w type)) result)
            for counts = (symbol-statistics root type word key ledger)
            sum (if unordered (dot-window counts weights 6 8 ledger)
                    (dot-window counts weights 0 6 ledger))))))

(defun provisional-language (record ids ledger)
  (learn-input-language
   (loop for id being the hash-keys of ids
         for p = (gethash id (record-roots record))
         when (and p (gethash id (record-accepted record))) collect p)
   ledger))
