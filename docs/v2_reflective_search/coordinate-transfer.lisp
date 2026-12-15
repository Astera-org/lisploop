;;; Independent generator, outside the VM. No formula or task name
;;; enters search. Invoke via sbcl --script .../coordinate-transfer.lisp ARM.
(load "gates/common.lisp")
(in-package #:lisploop2)

(defparameter *transfer-contract*
  (when (member "--rectangles" sb-ext:*posix-argv* :test #'equal) '(:rectangles (x))))

(defun axis-cases ()
  (let ((ops '(:identity :reverse :next :repeat :stretch :even)))
    (append
     (loop for op in ops collect (list '(0) (list op)))
     (loop for order in '((0 1) (1 0)) append
       (loop for x in ops append
         (loop for y in ops collect (list order (list x y)))))
     (loop for order in '((0 1 2) (0 2 1) (1 0 2) (1 2 0) (2 0 1) (2 1 0)) append
       (loop for i below (length ops)
             collect (list order (loop for j below 3 collect (nth (mod (+ i j) 6) ops))))))))

(defun axis-test-row (order ops repeat row test &optional singleton)
  (let* ((state (sb-ext:seed-random-state (+ 7361 row (if test 985 0))))
         (sizes (loop repeat (length ops) collect (+ (if test 7 2) (random 5 state))))
         (id 0))
    (when singleton (setf (nth singleton sizes) 1))
    (labels ((axis (op n)
               (let ((all (loop for i below n collect i)))
                 (ecase op
                   (:identity all) (:reverse (reverse all))
                   (:next (append (cdr all) (list 0)))
                   (:repeat (append all all))
                   (:stretch (loop for i in all append (list i i)))
                   (:even (loop for i below n by 2 collect i)))))
             (generate (ns)
               (if ns (loop repeat (car ns) collect (generate (cdr ns)))
                   (let ((x (if repeat (random 4 state) (incf id))))
                     (if test (+ 100003 (* 7 x)) (- -11 (* 3 x)))))))
      (let ((xs (generate sizes)) (loc (make-list (length order))))
        (labels ((answer (perm methods)
                   (if perm
                       (loop for i in (axis (car methods) (nth (car perm) sizes))
                             do (setf (nth (car perm) loc) i)
                             collect (answer (cdr perm) (cdr methods)))
                       (reduce (lambda (x j) (nth j x)) loc :initial-value xs))))
          (list (list xs) (answer order ops)))))))

(defun axis-oracle (order ops repeat)
  ;; No large test extents or test alphabet. The first three are
  ;; ordinary non-boundary examples, then each axis has a unit case.
  (loop for j below (+ 3 (length order))
        collect (axis-test-row order ops repeat (+ j 40) nil (and (>= j 3) (- j 3)))))

(defun axis-experiment (arm mode)
  (let ((*coordinate-mode* (ecase arm (:cold nil)
                             ((:pullback :product :prefix :factor :factor-single :factor-direct :factor-scan
                               :factor-wide) arm))))
    (format t "rank id repeats arm verdict winner cells charged judge route complete cuts eliminated blocked rounds added oracle cpu program~%")
    (loop for (order ops) in (axis-cases) for id from 0 do
      (dolist (repeat '(nil t))
        (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil) (*use-problem-memo* :task)
               (*index-counts* (make-index-counts))
               (rank (length order)) (type (loop with ty = :int repeat rank do (setf ty (seq-of ty))
                                                 finally (return ty)))
               (params (list (list 'x type)))
               (rows (loop for i below 6 collect (axis-test-row order ops repeat i nil)))
               (tk (apply #'read-task 'anonymous params type rows *transfer-contract*))
               (ledger (make-ledger)) (judge (make-ledger)) (t0 (get-internal-run-time))
               (oracle (when mode (task-rows (read-task 'anonymous params type (axis-oracle order ops repeat)))))
               (attempt (when mode
                          (solve-with-counterexamples tk oracle :budget 2000000 :mode mode :ledger ledger)))
               (out (if mode (refinement-outcome attempt) (solve-task tk :budget 2000000 :account ledger)))
               (status (if mode (refinement-status attempt) (outcome-status out)))
               (cost (if mode (refinement-work attempt) (outcome-work out)))
               (cpu (/ (- (get-internal-run-time) t0) (float internal-time-units-per-second 1d0)))
               (term (and out (outcome-program out)))
               (test (loop for i below 8 collect (axis-test-row order ops repeat i t)))
               (checks (task-rows (read-task 'anonymous params type test)))
               (verdict (if (member status '(:solved :consistent))
                            (if (check-sample term tk checks judge) :wrong :sound)
                            status)))
          (when (and out (not mode) (sb-ext:posix-getenv "REVIEW_TRACE"))
            (let ((*print-pretty* nil) (*print-level* nil) (*print-length* nil))
              (format *error-output* "~s~%" (list (outcome-status out) (outcome-rival out) (outcome-notes out)))))
          (assert (and (not (eq verdict :unverified)) (<= cost 2000000)
                       (zerop (kernel-offers-refused *kernel*))))
          (format t "~{~a~^ ~}~%"
                  (list rank id (if repeat 1 0) arm verdict (and out (outcome-winner out)) cost
                        (ledger-total ledger) (ledger-total judge) (index-counts-work *index-counts*)
                        (index-counts-complete *index-counts*) (index-counts-cuts *index-counts*)
                        (index-counts-eliminated *index-counts*) (index-counts-blocked *index-counts*)
                        (if mode (refinement-rounds attempt) 1)
                        (if mode (length (refinement-examples attempt)) 0)
                        (ledger-count ledger :oracle) cpu (or term "-")))
          (finish-output))))))
(destructuring-bind (arm &optional mode) (remove "--rectangles" (rest sb-ext:*posix-argv*) :test #'equal)
  (axis-experiment (intern (string-upcase arm) :keyword)
                   (and mode (intern (string-upcase mode) :keyword))))

