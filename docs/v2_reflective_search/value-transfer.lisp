;;; A cross-product of axis choices, expression types and data distributions.
;;; Neither the layout nor the label of the rule is passed to the learner.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defvar *inspect-ambiguity* (sb-ext:posix-getenv "LL2_REVIEW_FITS"))
(when *inspect-ambiguity* (load (merge-pathnames "axis-ambiguity.lisp" *load-truename*)))

(defparameter *transfer-contract*
  (when (member "--rectangles" sb-ext:*posix-argv* :test #'equal) '(:rectangles (x))))

(defun reference-point (rule x &optional y)
  (ecase rule
    (:increment (1+ x)) (:negate (- x)) (:square (* x x)) (:absolute (abs x))
    (:add (+ x y)) (:subtract (- x y)) (:multiply (* x y))
    (:min (min x y)) (:max (max x y))
    (:choose (if (plusp x) y 0)) (:equal (if (= x y) 1 0))))

(defun transport-value-row (rank axis layout rule width i &optional test singleton)
  (let* ((rng (sb-ext:seed-random-state (+ 34517 (* rank 163) (* width 31) (* axis 13)
                                            i (if test 1543 0))))
         (alphabet (cond ((eq test :oracle) #(-3 -1 0 1 2 3))
                         (test #(-9 -4 -2 -1 0 1 3 6 11))
                         ((= 3 width) #(-1 0 1))
                         (t #(-2 -1 0 1 2))))
         (shape (loop repeat rank collect (+ 2 (random 3 rng))))
         (n (cond ((eql singleton axis) 1) ((eq test t) (+ 5 (random 4 rng))) (t (+ 3 (random 4 rng))))))
    (when singleton (setf (nth singleton shape) 1))
    (setf (nth axis shape) (if (eq layout :zip) (* 2 n) n))
    (labels ((draw (extents)
               (if extents (loop repeat (car extents) collect (draw (cdr extents)))
                   (aref alphabet (random (length alphabet) rng))))
             (point (left &optional right)
               (cond ((atom left) (reference-point rule left right))
                     (right (mapcar #'point left right))
                     (t (mapcar #'point left))))
             (walk (a x)
               (if (plusp a)
                   (loop for y in x collect (walk (1- a) y))
                   (ecase layout
                     (:one (mapcar #'point x))
                     (:zip (mapcar #'point (subseq x 0 n) (nthcdr n x)))
                     (:outer (loop for u in x append (loop for v in x collect (point u v))))))))
      (let ((x (draw shape))) (list (list x) (walk axis x))))))

(defun transfer-one (arm rank axis layout rule width cap mode &optional (generator #'transport-value-row))
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*vocabulary* nil)
         (*record* nil) (*use-problem-memo* :task)
         (*coordinate-mode* (unless (eq arm :cold) arm))
         (*index-counts* (make-index-counts))
         (type (loop with ty = :int repeat rank do (setf ty (seq-of ty)) finally (return ty)))
         (params (list (list 'x type)))
         (train (loop for i below 12 collect (funcall generator rank axis layout rule width i)))
         (task (apply #'read-task 'anonymous params type train *transfer-contract*))
         (bill (make-ledger)) (check (make-ledger))
         (oracle (when mode
                   (task-rows
                    (read-task 'anonymous params type
                               (loop for j below (+ 5 rank)
                                     collect (funcall generator
                                              rank axis layout rule width (+ 40 j)
                                              (and (>= j 3) :oracle)
                                              (and (<= 3 j) (< j (+ rank 3)) (- j 3))))))))
         (t0 (get-internal-run-time))
         (trial (when mode
                  (if (eq mode :carry)
                      (solve-with-counterexamples task oracle :budget cap :mode :batch :ledger bill :reuse t)
                      (solve-with-counterexamples task oracle :budget cap :mode mode :ledger bill))))
         (out (if trial (refinement-outcome trial) (solve-task task :budget cap :account bill)))
         (cost (if trial (refinement-work trial) (outcome-work out)))
         (cpu (/ (- (get-internal-run-time) t0) (float internal-time-units-per-second 1d0)))
         (tm (and out (outcome-program out)))
         (status (if trial (refinement-status trial) (outcome-status out)))
         (test (loop for i below 8 collect (funcall generator rank axis layout rule width i t)))
         (rows (task-rows (read-task 'anonymous params type test)))
         (verdict (if (member status '(:consistent :solved)) (if (check-sample tm task rows check) :wrong :sound) status)))
    (when (and *inspect-ambiguity* trial (eq verdict :underdetermined))
      (funcall 'inspect-ambiguity (list rank axis layout rule width) trial oracle))
    (when (and out (not mode) (sb-ext:posix-getenv "REVIEW_TRACE"))
      (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil))
        (format *error-output* "~s~%" (list (outcome-status out) (outcome-rival out) (outcome-notes out)))))
    (assert (and (<= cost cap) (not (eq verdict :unverified))
                 (zerop (kernel-offers-refused *kernel*))))
    (format t "~{~a~^ ~}~%"
            (list arm rank axis layout rule width verdict (and out (outcome-winner out)) cost
                  (ledger-total bill) (ledger-total check) (index-counts-work *index-counts*)
                  cpu (if trial (refinement-rounds trial) 1) (if trial (length (refinement-examples trial)) 0)
                  (ledger-count bill :oracle) (or tm "-")))
    (finish-output)))

(defvar cl-user::*transfer-runner-only* nil)
(unless cl-user::*transfer-runner-only*
 (destructuring-bind (arm &optional (cap "2000000") strategy) (remove "--rectangles" (rest sb-ext:*posix-argv*) :test #'equal)
  (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil)
        (a (intern (string-upcase arm) :keyword)))
    (format t "arm rank axis layout rule width verdict winner search charged judge route cpu rounds added oracle program~%")
    (loop for rank from 1 to 3 do
      (dotimes (axis rank)
        (dolist (layout '(:one :zip :outer))
          (dolist (rule (if (eq layout :one) '(:increment :negate :square :absolute)
                           '(:add :subtract :multiply :min :max :choose :equal)))
            (dolist (width '(3 5))
              (transfer-one a rank axis layout rule width (parse-integer cap)
                            (and strategy (intern (string-upcase strategy) :keyword)))))))))))

