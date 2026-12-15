;;; The first occurrence of these programs in the running image follows
;;; all five attempts. Reparse even the found answers in a pristine kernel.
(in-package #:lisploop2)

(defun x8-body (op)
  (ecase op
    (:reindex '(tabulate (length x1) (lambda (i) (at x0 (at x1 i)))))
    (:partial '(tabulate (length x1) (lambda (i) (try (at x0 (at x1 i)) x2))))
    (:subspace '(where (length x0) (lambda (i) (at x0 i))))
    (:collect '(tabulate x2 (lambda (k) (gather x0 (where (length x1) (lambda (i) (= (at x1 i) k)))))))
    (:dependency
     '(tabulate (length x0)
       (lambda (i)
         (= 0 (length
               (where (length x0)
                      (lambda (j) (if (= (at x0 i) (at x0 j))
                                      (if (= (at x1 i) (at x1 j)) false true)
                                      false))))))))))

(defun x8-words (letters n)
  (if (zerop n) (list #())
      (loop for suffix in (x8-words letters (1- n))
            append (loop for x in letters collect (concatenate 'simple-vector (list x) suffix)))))

(defun x8-small (op)
  (loop for n from 0 to 3 append
    (case op
      (:subspace (mapcar #'list (x8-words '(nil t) n)))
      (:dependency
       (loop for x in (x8-words '(-1 1) n) append
         (loop for y in (x8-words '(-1 1) n) collect (list x y))))
      (t
       (loop for m from 0 to 3 append
         (loop for x in (x8-words '(-1 1) n) append
           (ecase op
             (:reindex (loop for y in (x8-words (loop for i below n collect i) m) collect (list x y)))
             (:partial
              (loop for y in (x8-words (loop for i from -1 below n collect i) m)
                    append (loop for d in '(-1 2) collect (list x y d))))
             (:collect (loop for i in (x8-words (loop for k from -1 below m collect k) n)
                             collect (list x i m))))))))))

(defun x8-wide (op seed)
  ;; Guarantee a new shape relative to the entire generator of givens.
  (let ((rng (sb-ext:seed-random-state (+ seed 65537))) (seen (make-hash-table :test 'equalp)))
    (loop until (= 512 (hash-table-count seen))
          for v = (x8-input op rng t)
          when (and (some (lambda (x) (and (vectorp x) (> (length x) 7))) v)
                    (not (gethash v seen))) collect v and do (setf (gethash v seen) t))))

(defun x8-clock (rows fn)
  ;; Run equal batches until at least 50ms for stable units. Timing
  ;; ignores printing, task construction and correctness comparisons.
  (let ((start (get-internal-run-time)) (count 0))
    (loop do
      (dolist (row rows) (funcall fn (car row)))
      (incf count)
      (let ((ticks (- (get-internal-run-time) start)))
        (when (> ticks (* 1/20 internal-time-units-per-second))
          (return (/ (* 1d6 ticks) count (length rows) internal-time-units-per-second)))))))

(defun x8-run (tm compiled vars args fuel)
  (multiple-value-bind (v work) (run-term tm (pairlis vars args) :fuel fuel)
    (let* ((*spent* 0) (*fuel* fuel) (w (apply compiled args)))
      (assert (and (cell= v w) (= work *spent*)))
      (values v (1+ work)))))

(defun x8-challenge (op tm fn vars inputs)
  ;; These cases have no host precondition. Never pass an out-of-bounds
  ;; address to SVREF. Test the separate VM boundary, reporting behavior
  ;; beyond the contract of a learned answer separately.
  (multiple-value-bind (v work) (x8-run tm fn vars inputs 0)
    (assert (and (= work 2) (fuel-out-p v))))
  (case op
    (:reindex (if (fault-p (x8-run tm fn vars '(#(9) #(1)) 1000)) :fault :other))
    (:partial (if (cell= #(4 4) (x8-run tm fn vars '(#(9) #(-2 1) 4) 1000)) :fill :other))
    (:collect (if (fault-p (x8-run tm fn vars '(#() #() -1) 1000)) :fault :other))
    (:dependency (if (fault-p (x8-run tm fn vars '(#(0 0) #(1)) 1000)) :fault :other))
    (:subspace :fuel-only)))

(defun x8-compare (op kind expr task small wide)
  (let* ((params (task-params task)) (vars (mapcar #'term-head params))
         (types (pairlis vars (mapcar #'term-type params))) (expected (task-returns task))
         (tm (parse-term expr types expected)) (code (encode-term tm params))
         (back (decode-term code expected params)) (fn (compile-term-fn back vars))
         (bad 0) (small-work 0) (wide-work 0))
    ;; The prefix codec stores binding positions, not binder spellings.
    (assert (and (eq (canonical-term tm 0 vars) back)
                 (equalp (encode-term back params) code)
                 (eq tm (parse-term (term->sexp tm) types expected))))
    (dolist (sample (list small wide))
      (dolist (row sample)
        (multiple-value-bind (v effort) (x8-run tm fn vars (car row) 1000000)
          (unless (cell= v (cdr row)) (incf bad))
          (if (eq sample small) (incf small-work effort) (incf wide-work effort)))))
    (let ((probe (x8-challenge op tm fn vars (caar wide))))
      (when (eq kind :written)
        (assert (and (zerop bad) (not (eq :other probe)))))
      (format t "~&~s~%" (list :program op :source kind :expr expr :bits (length code)
                               :errors bad :small-cells small-work :wide-cells wide-work
                               :fuel :stopped :outside probe
                               :interp-us (x8-clock wide (lambda (a) (run-term tm (pairlis vars a))))
                               :native-us (x8-clock wide (lambda (a)
                                                          (let ((*spent* 0) (*fuel* 1000000))
                                                            (apply fn a)))))))))

(defun x8-check (attempt)
  (destructuring-bind (op seed expr withheld rival) attempt
    (let* ((*kernel* (fresh-kernel)) (*library* nil) (task (x8-task op)))
      (multiple-value-bind (small c1) (x8-examples op (x8-small op))
        (multiple-value-bind (wide c2) (x8-examples op (x8-wide op seed))
          (assert (= 512 (length wide)))
          (format t "~&~s~%" (list :host op :small (length small) :wide (length wide)
                                   :small-visits c1 :wide-visits c2
                                   :host-us (x8-clock wide (lambda (a) (x8-host op a)))))
          (x8-compare op :written (x8-body op) task small wide)
          (when expr (x8-compare op :search expr task small wide))
          (when withheld (x8-compare op :withheld withheld task small wide))
          (when rival (x8-compare op :rival rival task small wide))
          ;; The host only defines COLLECT on equal lengths. A default
          ;; probe may independently choose a longer map. Run just the VM.
          (when (and (eq op :collect) withheld rival)
            (let* ((args '(#(9) #(0 0) 1)) (vars (mapcar #'term-head (task-params task)))
                   (types (pairlis vars (mapcar #'term-type (task-params task))))
                   (outputs (loop for e in (list withheld rival)
                                  collect (run-term (parse-term e types (task-returns task))
                                                    (pairlis vars args)))))
              (format t "~&~s~%" (list :outside op :args args :results outputs
                                       :distinct (not (cell= (first outputs) (second outputs))))))))))))
