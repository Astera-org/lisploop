;;; Compare both exact decision problems to exhaustive enumeration.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defvar *scope-state* 21178805)
(defun next-scope-example (n)
  (mod (setf *scope-state* (mod (* 48271 *scope-state*) 2147483647)) n))

(defun scope-example (p n)
  (loop repeat n collect
    (cons (loop for k below (length *guard-feature-names*) collect
            (and (< k p) (zerop (next-scope-example 2))))
          (- (next-scope-example 5) 2))))

(defun scope-oracle (pairs p)
  (let* ((pos (loop for (x . z) in pairs when (plusp z) collect x))
         (neg (loop for (x . z) in pairs when (minusp z) collect x))
         (best nil))
    (when (and pos neg)
      (labels ((literal (k) (logbitp 0 k))
               (fits (k x) (eq (nth (floor k 2) x) (not (literal k))))
               (hit (i j flip)
                 (let* ((size (+ 1 (if (eq (literal i) flip) 0 1)
                                 (if j (+ 2 (if (eq (literal j) flip) 0 1)) 0))))
                   (when (and (or (not best) (< size best))
                              (every (lambda (x) (and (fits i x) (or (not j) (fits j x))))
                                     (if flip neg pos))
                              (notany (lambda (x) (and (fits i x) (or (not j) (fits j x))))
                                      (if flip pos neg)))
                     (setf best size)))))
        (dolist (flip '(t nil))
          (dotimes (i (* 2 p))
            (hit i nil flip)
            (loop for j from (1+ i) below (* p 2) do (hit i j flip))))))
    best))

(defun check-scope-example (observations p aggregate)
  (let* ((ledger (make-ledger))
         (cases (if aggregate
                    (loop for key in (remove-duplicates (mapcar #'car observations) :test #'equal)
                          collect (cons key (loop for (xs . z) in observations when (equal xs key) sum z)))
                    observations))
         (expected (scope-oracle cases p))
         (guard (separate-utilities observations ledger aggregate)))
    (assert (eq (not guard) (not expected)))
    (when guard
      (assert (= expected (term-size guard)))
      (let ((env (compile-entry-guard-sexp (term->sexp guard))) (*fuel* 100000) (*spent* 0))
        (loop for (x . y) in cases unless (zerop y) do
          (assert (eq (plusp y) (apply env x)))))
      (let ((work (ledger-total ledger)))
        (assert (not (learn-utility-boundary (make-entry :name 'anonymous) observations
                                             (1- work) (make-ledger))))))
    expected))

(let ((*kernel* (fresh-kernel)) (*library* nil) (*vocabulary* nil)
      (sizes (make-array 6 :initial-element 0)))
  (loop repeat 8 do
    (dolist (p '(1 2 3 4 5 8 12 24 30))
      (dolist (n '(0 1 2 3 4 6 10 18 32 64))
        (let ((observations (scope-example p n)))
          (dolist (aggregate '(nil t))
            (let ((*scope-learner* (if aggregate :balance :separate)))
              (incf (aref sizes (or (check-scope-example observations p aggregate) 0)))))))))
  (format t "Number consistent by minimum size, zero is no decision ~s~%" sizes))

