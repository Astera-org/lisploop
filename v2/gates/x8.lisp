;;; Exploratory self-description, plan_v2c §11.2. A problem contains
;;; just VM values. No pointers, callbacks or hidden aliases into a store.
;;; See docs/v2_reflective_search/protocol.md, "X8 exploratory self-description".
(load (merge-pathnames "common.lisp" *load-truename*))
(in-package #:lisploop2)

(defparameter *x8-operations* '(:reindex :partial :collect :subspace :dependency))

(defun x8-task (op)
  (let* ((ints (seq-of :int)) (mask (seq-of :bool))
         (types (ecase op
                  ((:reindex :dependency) (list ints ints))
                  ((:partial :collect) (list ints ints :int))
                  (:subspace (list mask))))
         (params (mapcar #'var '(x0 x1 x2) types))
         (returns (case op (:dependency mask) (:collect (seq-of ints)) (t ints))))
    (make-task :name 'anonymous :params params :returns returns)))

(defun x8-map (indices)
  (map 'simple-vector (lambda (r) (if (= r -1) *none* r)) indices))

(defun x8-host (op inputs)
  ;; Secondary result counts one call, and one visit per row of the
  ;; explicit main passes. Include status conversions and the final
  ;; population count in DEPENDENCY. This is a linear model. It omits
  ;; allocation, hashing, equality, collisions and incidental loop setup.
  (let* ((xs (first inputs)) (i (second inputs)) (d (third inputs)) (n (length xs)))
    (ecase op
      (:reindex (values (reindex i xs) (1+ (length i))))
      (:partial
       (values (map 'simple-vector (lambda (x) (if (none-p x) d x)) (reindex (x8-map i) xs))
               (1+ (* 3 (length i)))))
      (:collect
       ;; Decode map, scatter, gather rows, reverse and convert live lists.
       (let ((groups (collect (x8-map i) d xs)))
         (values groups (+ 1 (* 2 n) d (* 2 (loop for g across groups sum (length g)))))))
      (:subspace
       (let ((back (nth-value 1 (subspace (make-space n) xs))))
         (values back (+ 1 n (length back)))))
      (:dependency (values (dependency i (list xs) n) (1+ (* 4 n)))))))

(defun x8-input (op state large)
  (let ((limit (if large 33 8)) (span (if large 501 9)))
    (labels ((pick (n) (random n state))
             (word () (- (pick (* 2 span)) span))
             (vec (n fn) (coerce (loop repeat n collect (funcall fn)) 'simple-vector))
             (idx (n) (if (or (zerop n) (zerop (pick 4))) -1 (pick n))))
      (let ((n (pick limit)) (m (pick limit)))
        (ecase op
          (:subspace (list (vec n (lambda () (zerop (pick 2))))))
          (:reindex (list (vec n #'word) (vec (if (zerop n) 0 m) (lambda () (pick n)))))
          (:partial (list (vec n #'word) (vec m (lambda () (idx n))) (word)))
          (:collect (list (vec n #'word) (vec n (lambda () (idx m))) m))
          (:dependency
           (let* ((domain (vec (1+ (pick limit)) #'word))
                  (keys (vec n (lambda () (svref domain (pick (length domain))))))
                  (table (make-hash-table))
                  (noise (pick 4)))
             (list keys (map 'simple-vector
                             (lambda (k)
                               (if (< (pick 4) noise) (word)
                                   (or (gethash k table) (setf (gethash k table) (word)))))
                             keys)))))))))

(defun x8-examples (op inputs)
  (let ((cost 0))
    (values (loop for args in inputs
                  collect (multiple-value-bind (y visits) (x8-host op args)
                            (incf cost visits)
                            (cons args y)))
            cost)))

(defun x8-search (op seed &optional aligned)
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (state (sb-ext:seed-random-state seed)) (task (x8-task op)) (ledger (make-ledger))
         (budget 50000000))
    (assert (zerop (hash-table-count (kernel-library-entries *kernel*))))
    (when aligned
      (let ((vars (task-params task)))
        (setf (task-domain task) (app '= (app 'length (first vars)) (app 'length (second vars))))))
    (multiple-value-bind (rows cost)
        (x8-examples op (loop repeat 64 collect (x8-input op state nil)))
      (setf (task-rows task) rows)
      (let* ((out (solve-task task :budget budget :account ledger)) (tm (outcome-program out))
             (answer (and (eq :solved (outcome-status out)) (term->sexp tm))))
        (assert (and (<= (outcome-work out) budget) (not (eq :unverified (outcome-status out)))
                     (zerop (kernel-offers-refused *kernel*)) (or (null answer) (fits-rows-p tm task rows))))
        (format t "~&~s~%" (list :acquire op :seed seed :aligned aligned :examples (length rows) :host cost
                                 :status (outcome-status out) :route (outcome-winner out)
                                 :search (outcome-work out) :paid (ledger-total ledger)
                                 :wall (outcome-seconds out) :answer answer
                                 :withheld (when (and tm (not answer)) (term->sexp tm))
                                 :rival (when (outcome-rival out) (term->sexp (outcome-rival out)))))
        (finish-output)
        ;; Only printed data cross the boundary to the checker.
        (list op seed answer (when (and tm (not answer)) (term->sexp tm))
              (when (outcome-rival out) (term->sexp (outcome-rival out))))))))

(let* ((mode (second sb-ext:*posix-argv*))
       (attempts (if mode
                     (progn
                       (assert (member mode '("control" "aligned") :test #'equal))
                       (loop for op in '(:collect :dependency) append
                         (loop for seed from 9701 to 9710 collect (x8-search op seed (equal mode "aligned")))))
                     (loop for op in *x8-operations* for seed from 9701 collect (x8-search op seed)))))
  (load (merge-pathnames "x8-check.lisp" cl-user::*gates-directory*))
  (mapc #'x8-check attempts))
