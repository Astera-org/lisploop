;;; Probe 2: (a) does a default SOLVE-TASK reach any code of the cluster?
;;; (b) the fold-gap regression task under the test's grammar and the default grammar.
(setf *compile-verbose* nil *load-verbose* nil)
(handler-bind ((warning #'muffle-warning))
  (load "/tmp/claude-1000/s/059147338321/scratchpad/work/v2/load.lisp"))
(in-package #:lisploop2)

(defvar *calls* (make-hash-table))
(dolist (f '(demand-route callback-route observation-route witness-route paced-witness-route
             demand-search split-quotient infer-answers forced-steps refine-demands
             affine-search forest-search witness-search continue-witness refine-productions
             check-call-observations refutes-obligation-p demand-grammar))
  (let ((name f))
    (sb-int:encapsulate name 'count
                        (lambda (fn &rest args)
                          (incf (gethash name *calls* 0))
                          (apply fn args)))))

(defun counts () (loop for k being the hash-keys of *calls* using (hash-value v) collect (cons k v)))

(defun fold-gap-task ()
  (read-task 'gap '((xs (:seq :int))) :int
             (loop for xs in '((-5 -5 -5 2) (-5 0 -2 2) (-5 4 2 -2) (-2 -5 4 2)
                               (-2 2 -5 0) (-2 7 -2 2) (0 -2 2 0) (0 2 4 0)
                               (2 -5 -5 2) (2 0 -2 2) (2 4 2 -2) (4 -5 4 0)
                               (4 2 -5 0) (4 7 -2 2) (7 -2 2 0) (7 2 4 0))
                   for y in '(0 1 -1 2 -1 2 0 1 0 1 -1 1 -1 2 0 1) collect (list (list xs) y))))

(defun simple-tasks ()
  (list (fold-gap-task)
        (read-task 'sum '((xs (:seq :int))) :int
                   '(((()) 0) (((1 2 3)) 6) (((2 9)) 11) (((1 2 4)) 7) (((5)) 5) (((3 3 3 3)) 12)))
        (read-task 'inc-all '((xs (:seq :int))) '(:seq :int)
                   '(((()) ()) (((1 2 3)) (2 3 4)) (((2 9)) (3 10)) (((7)) (8)) (((0 -1)) (1 0))))
        (read-task 'maxi '((xs (:seq :int))) :int
                   '((((-6 -4 -5)) -4) (((3 1 2)) 3) (((2 5 7)) 7)
                     (((-1 -2 -3)) -1) (((2 9 8 3)) 9) (((-4 6)) 6) (((5)) 5) (((1 1 0)) 1)))))

(format t "== (a) default solve-task, 1M cells each~%")
(let ((*kernel* (fresh-kernel)) (*library* nil))
  (dolist (task (simple-tasks))
    (clrhash *calls*)
    (let ((out (solve-task task :budget 1000000)))
      (format t "~a: ~a work ~d winner ~a program ~a~%   cluster calls: ~s~%"
              (task-name task) (outcome-status out) (outcome-work out) (outcome-winner out)
              (and (outcome-program out) (term->sexp (outcome-program out))) (counts)))))

(format t "== (b) fold-gap~%")
(dolist (grammar (list '(+ / length fold) nil))
  (dolist (mode '(nil t :guarded :select))
    (dolist (budget '(1000000 5000000))
      (let* ((*kernel* (fresh-kernel)) (*library* nil)
             (*grammar* (or grammar *grammar*))
             (*refine-requirements* mode) (*demand-meter* (make-ledger)))
        (clrhash *calls*)
        (let* ((task (fold-gap-task)) (out (solve-task task :budget budget))
               (tm (outcome-program out))
               (ok (and tm (every (lambda (xs)
                                    (let ((s 0))
                                      (loop for x across xs do (setf s (+ x (floor (1+ s) (length xs)))))
                                      (equal s (program-value tm task (list (list xs))))))
                                  '(#() #(-8) #(99 3) #(3 -1 11 -8 1 2) #(9 5 8 1))))))
          (format t "grammar ~a refine ~a budget ~d: ~a work ~d winner ~a true-fn ~a demand-paid ~d hit ~d~%   ~a~%"
                  (if grammar "test(+ / length fold)" "default") mode budget
                  (outcome-status out) (outcome-work out) (outcome-winner out) ok
                  (ledger-count *demand-meter* :paid) (ledger-count *demand-meter* :hit)
                  (and tm (term->sexp tm))))))))
