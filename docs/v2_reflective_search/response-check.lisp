;;; Exercise symbolic and compiled execution side by side on finite
;;; small grammars. All definitions below are fixtures, not supplied to
;;; the development or confirmation workloads.
(load "gates/common.lisp")
(in-package #:lisploop2)
(defparameter *integrated-observations* (fboundp 'observation-route))
(unless *integrated-observations*
  (load (merge-pathnames "response.lisp" *load-truename*)))

(defun site-input (x) (if *integrated-observations* (list x) x))

(defun trial-relation (post values frame target)
  (let ((system (conditions-on-calls (call-frame-ledger frame))))
    (loop for v across values for y across target
          do (constrain-fiber system (affine-apply post (site-input v) frame) y))
    (values system (exact-call-target system (hash-table-count (call-frame-classes frame))))))

(defun fixture-operation (name args out code)
  (define-entry (make-entry :name name :params args :returns out :program code :origin :found)))

(defun fixture-site (code ledger &optional outer)
  (let* ((params (if outer '((s (:seq :int))) '((f (:fn (:int) :int)) (s (:seq :int)))))
         (name (fixture-operation (gensym "CONTEXT-") params nil code)))
    (or (affine-site-for name ledger) (error "Not recognized ~a" code))))

(defun short-vectors (n)
  (if (zerop n) (list #())
      (loop for r in (short-vectors (1- n)) append
        (loop for x from -1 to 1 collect (concatenate 'simple-vector r (list x))))))

(defun exercise-projections (inner posts inputs bodies ledger)
  (let* ((leaf (cons (var 'x '(:seq :int)) inputs))
         (frame (make-call-frame :ledger ledger))
         (formal-rows (map 'simple-vector (lambda (x) (affine-apply inner (site-input x) frame)) inputs))
         (count 0))
    (let* ((args (reverse (call-frame-arguments frame)))
           (columns (loop for body in bodies collect
                      (map 'simple-vector (lambda (r) (run-term body (pairlis '(v) r))) args))))
      (dolist (post posts count)
        (let ((targets
                (loop for body in bodies
                      for f = (lam (list (var 'v :int)) body)
                      for tm = (affine-operation post (site-input (affine-operation inner (site-input (car leaf)) f)))
                      collect (map 'simple-vector
                                   (lambda (x) (run-term tm (list (cons 'x x)))) inputs))))
          (loop for y in targets for col in columns do
            (assert (and (values-only-p y) (values-only-p col)))
            (loop for formal across formal-rows for expected across y
                  for image = (affine-apply post (site-input formal) frame)
                  do (flet ((check (v concrete)
                              (incf count)
                              (assert (= concrete (+ (response-offset-of v)
                                                     (linear-projection (coefficients v) col ledger))))))
                       (if (integerp expected) (check image expected)
                           (progn (assert (= (length expected) (length image)))
                                  (map nil #'check image expected)))))
            (multiple-value-bind (system exact) (trial-relation post formal-rows frame y)
              (loop for target in targets for alt in columns do
                (incf count)
                (assert (eq (col= target y) (fits-projection-p system alt ledger)))
                (when exact (assert (eq (col= target y) (col= exact alt))))))))))))

(defun small-frames (ledger)
  (let* ((inputs (coerce (loop for n from 0 to 3 append (short-vectors n)) 'simple-vector))
         (bodies (loop for code in '(0 1 -1 v (+ v 1) (* v v) (- 0 v) (if (< v 0) 0 v)
                                      (try (/ 1 v) 0) (try (mod 1 v) 1))
                       collect (parse-term code '((v . :int)) :int)))
         (posts (cons nil
                      (loop for code in '((fold 0 (lambda (a x) (+ a x)) s)
                                           (scan 1 (lambda (a x) (- a x)) s)
                                           (scan 0 (lambda (a x) (+ (* a 2) x)) s)
                                           (length s) (try (at s 0) 0) (fold 0 (lambda (a x) x) s)
                                           (fold 1 (lambda (a x) (- x (* 2 a))) s)
                                           (gather s (where (length s) (lambda (i) (< 0 i))))
                                           (tabulate (length s)
                                             (lambda (i) (- (at s i) (try (at s (- i 1)) 0)))))
                            collect (fixture-site code ledger t)))))
    (loop for code in '((tabulate (length s) (lambda (i) (call f (at s i))))
                         (scan 0 (lambda (a x) (call f x)) s)
                         (scan 1 (lambda (a x) (+ a (call f x))) s)
                         (tabulate (length s) (lambda (i) (call f (mod i 2))))
                         (tabulate (length s)
                           (lambda (i) (if (< (at s i) 0) (call f (+ i 1)) (call f (at s i)))))
                         (tabulate (+ 1 (length s)) (lambda (i) (try (call f (at s i)) (call f 3))))
                         (scan 0 (lambda (a x) (+ (call f x) (call f x))) s)
                         (scan 0 (lambda (a x) (- (call f x) (call f x))) s)
                         (scan 0 (lambda (a x) (right (tuple x (call f x)))) s))
          sum (exercise-projections (fixture-site code ledger) posts inputs bodies ledger))))

(defun equation-cases (ledger)
  (flet ((probe (rows n)
           (let ((s (conditions-on-calls ledger)))
             (catch 'inconsistent
               (loop for (b . weights) in rows do (constrain-response s (response 0 weights) b))
               (exact-call-target s n)))))
    (assert (eq t (probe '((3 (0 . 2))) 1)))
    (assert (eq t (probe '((3 (0 . 2) (1 . 1)) (2 (0 . 2) (1 . 1))) 2)))
    (assert (eq t (probe '((1 (0 . 1) (1 . 1)) (0 (0 . 1) (1 . -1))) 2)))
    (assert (col= #(2 1) (probe '((3 (0 . 1) (1 . 1)) (1 (0 . 1) (1 . -1))) 2)))
    (assert (null (probe '((3 (0 . -1) (1 . 2))) 2)))
    (loop for a from -3 to 3 sum
      (loop for b from -3 to 3 sum
        (loop for c from -3 to 3 sum
          (loop for d from -3 to 3
                when (and (not (zerop (* a b c d))) (/= (* a d) (* b c)))
                  sum (let ((rhs (list (list (- (* 5 a) (* 3 b)) (cons 0 a) (cons 1 b))
                                        (list (- (* 5 c) (* 3 d)) (cons 0 c) (cons 1 d)))))
                        (assert (col= #(5 -3) (probe rhs 2)))
                        1)))))))

(defun check-response-boundaries (ledger)
  (dolist (code '((* (call f 0) (call f 1))
                  (if (< (call f 0) 0) 1 0)
                  (call f (call f 1))
                  (try (at s (call f 0)) 0)
                  (where (length s) (lambda (i) (< (call f i) 1)))
                  (tabulate (call f 1) (lambda (i) i))
                  (try (/ 1 (call f 1)) 0)
                  (scan 0 (lambda (a x) (call f a)) s)))
    (let ((site (fixture-site code ledger)))
      (assert (not (catch 'no-response
                     (affine-apply site (site-input #(0 1 2)) (make-call-frame :ledger ledger))
                     t)))))
  ;; If the actual body fails and TRY recovers, our defined-calls
  ;; restriction may miss it. It must never offer a spurious solution.
  (let* ((s (fixture-site '(try (call f 0) 14) ledger))
         (tm (affine-operation s (site-input (var 'x '(:seq :int)))
                               (parse-term '(lambda (v) (/ 1 v)) nil '(:fn (:int) :int)))))
    (assert (= 14 (run-term tm (list (cons 'x #()))))))
  (let* ((name (fixture-operation 'gate-experiment '((x :int)) :int '(+ x 1)))
         (old (archive-entry name)))
    (assert (checked-body old ledger))
    (let ((*library* nil)) (assert (not (checked-body old ledger))))
    (let ((*kernel* (fresh-kernel)))
      (let ((local (archive-entry name)))
        (setf (entry-program local) '(- x 1))
        (assert (not (checked-body local ledger)))))
    (assert (checked-body old ledger))
    (fixture-operation name '((x :int)) :int '(- x 1))
    (assert (not (checked-body old ledger)))
    (assert (checked-body (archive-entry name) ledger)))
  (let ((*kernel* (fresh-kernel)) (*library* (copy-list *library*)))
    (fixture-operation '+ '((x :int) (y :int)) :int '(- x y))
    ;; Earlier generic integer addition still wins at (:int :int).
    (assert (not (checked-body (archive-entry '+) ledger)))
    (fixture-operation 'earlier-test '((x :int)) :int '(+ x 1))
    (assert (checked-body (archive-entry 'earlier-test) ledger))
    ;; A distinct overload has the same printed name and new semantics.
    (fixture-operation '+ '((x :int) (y :bool)) :int '(if y x 0))
    (fixture-operation 'shadow-test '((x :int)) :int '(+ x true))
    (assert (member (entry-definition (archive-entry '+))
                    (opdef-requires (entry-definition (archive-entry 'shadow-test)))))
    (assert (not (checked-body (archive-entry 'shadow-test) ledger)))))

(let ((*kernel* (fresh-kernel)) (*library* nil) (ledger (make-ledger)))
  (format t "~d image and constraint comparisons.~%" (small-frames ledger))
  (format t "~d full-rank integer systems plus singular and incompatible cases.~%" (equation-cases ledger))
  (check-response-boundaries ledger)
  (format t "Control, faults, redefinition and scope checks passed.~%"))
