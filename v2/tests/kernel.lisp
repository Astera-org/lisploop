(in-package #:lisploop2)

;;; The two structs that hold what used to be variables of the process: a KERNEL (kernel.lisp)
;;; and the state of one search (SEARCH-STATE, synth.lisp).

(deftest test-a-kernel-of-its-own
  ;; A piece of code can bind a kernel of its own, define a function and build terms there, and
  ;; leave the kernel it came from as it was.
  (let ((outer *kernel*) (terms-before (kernel-term-count *kernel*)))
    (let ((*kernel* (fresh-kernel)) (*library* '()))
      (check (find-op '+ '(:int :int) nil) "a fresh kernel has the primitives")
      (define-function 'own-double '(n) '(:int) '(+ n n))
      (check (find-op 'own-double '(:int) nil))
      (check-equal 6 (values (run-term (pt '(own-double x)) (list (cons 'x 3)))))
      (check (eq (pt '(+ x 1)) (pt '(+ x 1))) "a term is stored once in its kernel")
      (check (> (kernel-term-count *kernel*) terms-before))
      (check-equal 1 (definition-version 'own-double)))
    (check (eq outer *kernel*))
    (check (null (find-op 'own-double '(:int) nil)) "the function is defined in the outer kernel as well")
    (check-equal 0 (definition-version 'own-double))
    (check-equal terms-before (kernel-term-count *kernel*) "the outer kernel gained terms")))

(deftest test-a-search-inside-a-search
  ;; A search that is made while another is in hand has a state of its own, and leaves the
  ;; state of the outer one as it was.
  (with-fresh-library
    (let* ((*search* (make-search-state)) (outer *search*)
           (task (read-task 'inner '((x0 :int) (x1 :int)) :int '(((1 5) 6) ((2 2) 4) ((9 1) 10) ((-3 4) 1)))))
      (push "a note of the outer search" (search-notes outer))
      (let ((outcome (solve-task task)))
        (check-equal :solved (outcome-status outcome))
        (check (plusp (outcome-search-work outcome))))
      (check (eq outer *search*))
      (check-equal '("a note of the outer search") (search-notes outer))
      (check-equal 0 (ledger-total (search-ledger outer)) "the inner search charged the outer ledger")
      (check-equal 0 (search-classes outer))
      (check (null (search-problems outer)))
      (check (null (search-banks outer))))))

(defparameter *thread-specs*
  '((running-sum ((x0 (:seq :int))) (:seq :int)
     (((()) ()) (((3)) (3)) (((1 3)) (1 4)) (((4 1 3)) (4 5 8)) (((5 6 7 8)) (5 11 18 26)) (((2 9)) (2 11))))
    (pairs ((x0 (:seq :int))) :int
     (((()) 0) (((9)) 0) (((4 9)) 1) (((1 4 9)) 2) (((5)) 0) (((2 5)) 1) (((1 2 5)) 2) ((()) 0)))
    (both ((x0 :int) (x1 :int)) (:tuple :int :int)
     (((1 5) (6 5)) ((2 2) (4 4)) ((9 1) (10 9)) ((-3 4) (1 -12)) ((0 7) (7 0)) ((6 6) (12 36))))
    (three-steps ((x0 (:seq :int))) :int
     ((((3 1 4)) 19) (((2 7)) 20) (((5)) 11) (((1 1 9 2)) 30) (((0 -3 6)) 9) (((4 4 -1 0 2)) 23) (((8 -8)) 2)))))

(defun solved-in-a-kernel-of-its-own (spec)
  "Solve the task SPEC in a fresh kernel. Returns what does not depend on the kernel: the status,
the program as it is written, the cells of search, and the notes."
  (let ((*kernel* (fresh-kernel)) (*library* '()) (*solvers* '()) (*record* nil))
    (let* ((outcome (solve-task (apply #'read-task spec) :budget 20000000))
           (program (outcome-program outcome)))
      (list (outcome-status outcome) (and program (term->sexp program))
            (outcome-search-work outcome) (outcome-notes outcome)))))

#+sb-thread
(deftest test-searches-in-threads-with-a-kernel-each
  ;; Four searches at once, each in a thread that binds a kernel of its own. Each gives the
  ;; program, the count of cells and the notes that the same search gives alone. A thread sees
  ;; the global value of every special variable and none of this thread's bindings, so the
  ;; kernel, the library and the solvers are bound inside it.
  (let* ((base *kernel*)
         (alone (mapcar #'solved-in-a-kernel-of-its-own *thread-specs*))
         (threads (loop for spec in *thread-specs*
                        collect (let ((spec spec))
                                  (sb-thread:make-thread
                                   (lambda () (let ((*kernel* base)) (solved-in-a-kernel-of-its-own spec)))))))
         (together (mapcar #'sb-thread:join-thread threads)))
    (check (every #'second alone) "a task of the test was not solved")
    (check (some (lambda (result) (> (third result) 100000)) alone) "no search of the test is long enough to overlap")
    (loop for spec in *thread-specs* for one in alone for other in together
          do (check (equal one other) (format nil "~a differs in a thread" (first spec))))))
