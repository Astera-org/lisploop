;;; Can the prices of independent searches be factored over two views?
(load "gates/common.lisp")
(load "gates/discovery.lisp")
(load "gates/x5-data.lisp")
(in-package #:lisploop2)

(defun reserve-for (method spent cap)
  (assert (<= spent (floor cap 4)))
  (ecase method
    (:exact spent)
    (:doubling (if (zerop spent) 0 (min (floor cap 4) (ash 1 (integer-length (1- spent))))))
    (:quarter (floor cap 4))))

(defstruct price-table (saved (make-hash-table :test 'equal)) (hits 0) (idle 0)
           (repeated (make-ledger)) (paid (make-ledger)) (replay-time 0))

(defun ordinary-price (case cap table)
  ;; The surrounding scope is fixed for the entire panel. Key on case
  ;; identity (both given and judging rows) AND exact remaining allowance.
  (let* ((*scope-policy* nil) (key (cons case cap))
         (stored (gethash key (price-table-saved table))))
    (charge (price-table-paid table) :lookup)
    (flet ((pay (ledger) (first (passive-trials (list case) nil cap ledger))))
      (if stored
          (let ((start (get-internal-run-time)))
            ;; Independently execute every putative hit. Separate the
            ;; bill so no saving is inferred from a changed result.
            (assert (equal stored (pay (price-table-repeated table))))
            (incf (price-table-replay-time table) (- (get-internal-run-time) start))
            (incf (price-table-hits table))
            stored)
          (setf (gethash key (price-table-saved table)) (pay (price-table-paid table)))))))

(defun factor-case (case names method cap table)
  (let* ((*scope-policy* (make-scope-policy :witnesses names :witness-only t))
         (trial (if names (first (passive-trials (list case) names (floor cap 4) (price-table-paid table)))
                    (cons :miss 0))))
    ;; The checker can say :wrong only after the solver accepted a
    ;; program. Neither that verdict nor any judging row triggers retry.
    (if (eq :miss (car trial))
        (let* ((slot (if names (reserve-for method (cdr trial) cap) 0))
               (ordinary (ordinary-price case (- cap slot) table)))
          (incf (price-table-idle table) (- slot (cdr trial)))
          (cons (car ordinary) (+ slot (cdr ordinary))))
        trial)))

(defun factor-vector (cases names method cap table)
  (if (eq method :regular)
      (let ((*scope-policy* (make-scope-policy :witnesses names)))
        (passive-trials cases names cap (price-table-paid table)))
      (loop for case in cases collect (factor-case case names method cap table))))

(defun prices (table start)
  (let* ((paid (price-table-paid table))
         (recheck (price-table-repeated table))
         (time (- (get-internal-run-time) start (price-table-replay-time table))))
    (list :paid (ledger-total paid) :reserved (price-table-idle table)
          :repeated (ledger-total recheck) :hits (price-table-hits table)
          :lookup (ledger-count paid :lookup) :cpu (/ time (float internal-time-units-per-second 1d0)))))

(defun factor-study (shop names method)
  (let* ((panel (workshop-panel shop)) (now (get-internal-run-time))
         (table (make-price-table)) (a (workshop-state shop))
         (full (factor-vector panel names method 1000000 table))
         (base (factor-vector panel nil method 1000000 table)))
    (format t "~s~%" (list :full full :base base :improves (acceptable-trials-p full base)))
    (dolist (name names)
      (let ((alt (factor-vector panel (dictionary-minus names name) method 1000000 table)))
        (format t "~s~%" (list :omit name :helps (acceptable-trials-p full alt) :trials alt))))
    (format t "~s~%" (list :validation (prices table now)))
    (finish-output)
    (let* ((tasks (loop for i from (agenda-catalog-size a) repeat 192
                        for c = (aref (workshop-cases shop) i)
                        collect (make-validation :task (learning-case-task c) :checks (learning-case-checks c))))
           (tab (make-price-table)) (start (get-internal-run-time))
           (v (factor-vector tasks names method 5000000 tab)))
      (format t "~s~%" (list :stream (prices tab start) :trials v)))))

(destructuring-bind (seed mode file) (rest sb-ext:*posix-argv*)
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil)
         (*use-packed-witnesses* t) (*composition-only* t) (*nominate-solutions* #'identity)
         (*use-problem-memo* :task)
         (shop (x5-workshop (parse-integer seed) "paired" 24 24 5000000 1000000 nil))
         (a (workshop-state shop)) (old (read-forms file))
         (names (getf (getf (third old) :finish) :admitted)))
    (assert (= (getf (first old) :seed) (parse-integer seed)))
    (loop until (agenda-campaign a) do (assert (discovery-step shop)))
    (assert (and names (equal names (dictionary-scope a names))))
    (format t "~s~%" (list :seed seed :mode mode :names names))
    (factor-study shop names (intern (string-upcase mode) :keyword))))
