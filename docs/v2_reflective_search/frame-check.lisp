;;; Assert that alignment preserves the entire ordered stream of
;;; candidate bodies *before* applying any parent-specific price or VM.
;;; The single hook is restored even when an assertion fails.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defvar *group-method* :both)
(defvar *proposals* nil)

(defun record-body (ctx job outer term alternatives &optional pieces)
  (declare (ignore job outer))
  (incf (affine-context-checks ctx))
  (push (list term alternatives (or pieces (list term))) *proposals*)
  ;; Simulate a parent rejecting every proposal on evidence.
  nil)

(defun frame-job (rows types ledger)
  (let ((frame (make-call-frame :ledger ledger)))
    (loop for row in rows do (record-coordinate frame row))
    (assert (= (length rows) (hash-table-count (call-frame-classes frame))))
    (make-affine-job :inner (make-affine-site :type (fn-type types :int)) :frame frame)))

(defun align-probe (ctx job system n)
  (let ((*proposals* nil) (*group-method* :both))
    (response-refinement ctx job nil system (exact-call-target system n))
    (nreverse *proposals*)))

(defun probe-query (n k ledger)
  (let ((sys (conditions-on-calls ledger)))
    (case k
      (0 (constrain-response sys (response 0 (loop for i below n collect (cons i 1))) 0))
      (1 (constrain-response sys (response 0 (list (cons 0 1) (cons (1- n) -1))) 1))
      (otherwise
       (dotimes (i n)
         (constrain-response sys (response 0 (list (cons i 1)))
                             (case k (2 i) (3 0) (4 (- i)) (5 (- 1000000007 i)))))))
    sys))

(defun frame-rows (k n)
  (values
   (loop for i below n collect
     (case k
       (0 (list i))
       (1 (list (vector i (1+ i))))
       (2 (list (make-array (1+ i) :initial-element (evenp i))))
       (3 (list (list i (- i))))
       (4 (list i (- 1 (* i i))))
       (5 (list i (evenp i)))))
   (nth k '((:int) ((:seq :int)) ((:seq :bool)) ((:tuple :int :int))
            (:int :int) (:int :bool)))))

(defun align-check (rows types ledger)
  (let* ((n (length rows)) (shared (make-affine-context :ledger ledger))
         (base (frame-job rows types ledger)) (total 0))
    (align-probe shared base (probe-query n 0 ledger) n)
    (dotimes (shift n)
      (let* ((changed (append (nthcdr shift rows) (subseq rows 0 shift)))
             (order (if (evenp shift) changed (reverse changed)))
             (job (frame-job order types ledger))
             (other (frame-job order types ledger))
             (separate (make-affine-context :ledger ledger)))
        (dotimes (k 6)
          (let* ((goal (probe-query n k ledger))
                 (expected (align-probe separate other goal n))
                 (found (align-probe shared job goal n)))
            (assert (equal expected found))
            (assert (equal expected (align-probe shared job goal n)))
            (incf total (length expected))))
        (assert (eq (affine-job-inquiry job) (affine-job-inquiry base)))))
    total))

(defun frame-collisions (ledger)
  ;; The sum of the four argument hashes agrees. The last two actual
  ;; calls disagree. Replacing the calls by a subset is unsafe too.
  (let* ((ctx (make-affine-context :ledger ledger))
         (base (frame-job '((1) (2) (5) (8)) '(:int) ledger))
         (other (frame-job '((1) (2) (6) (7)) '(:int) ledger))
         (fewer (frame-job '((1) (2) (5)) '(:int) ledger))
         (goal (probe-query 4 5 ledger)))
    (assert (= (loop for arg in (call-frame-arguments (affine-job-frame base)) sum (cell-hash arg))
               (loop for arg in (call-frame-arguments (affine-job-frame other)) sum (cell-hash arg))))
    (assert (not (eq (indexed-inquiry ctx base) (indexed-inquiry ctx other))))
    (assert (not (eq (indexed-inquiry ctx base) (indexed-inquiry ctx fewer))))
    (let* ((isolated (make-affine-context :ledger ledger))
           (tried (with-work-limit (ledger 75 :limited) (align-probe isolated base goal 4))))
      (assert (eq tried :limited))
      (assert (zerop (hash-table-count (affine-context-bodies isolated))))
      (assert (not (align-probe isolated base goal 4)))
      (assert (plusp (hash-table-count (affine-context-bodies isolated)))))))

(let* ((*kernel* (fresh-kernel)) (*library* nil) (ledger (make-ledger))
       (*search* (make-search-state :ledger ledger))
       (old (symbol-function 'try-affine-body)))
  (unwind-protect
       (progn
         (setf (symbol-function 'try-affine-body) #'record-body)
         (let ((total (loop for k below 6 sum
                        (loop for n from 3 to 8 sum
                          (multiple-value-bind (rows types) (frame-rows k n)
                            (align-check rows types ledger))))))
           (frame-collisions ledger)
           (assert (every (lambda (key) (plusp (ledger-count ledger key))) '(:frame-hit :permuted :empty-hit)))
           (format t "~d candidate occurrences, 1188 original queries and 1188 repeats.~%" total)
           (format t "Aligned hits ~d, permuted ~d, empty ~d. All orders and prices agree.~%"
                   (ledger-count ledger :frame-hit) (ledger-count ledger :permuted)
                   (ledger-count ledger :empty-hit))))
    (setf (symbol-function 'try-affine-body) old)))
