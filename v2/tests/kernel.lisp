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

;;; Repairs to the contracts of the kernel. Both documents cited here and in the kernel are on the
;;; record branch weekend-astra: docs/v2_integration_audit.md, for the defects it names by letter,
;;; and docs/v2_reflective_search/weekend-second-audit.md, whose section 9 lists the repairs.

(deftest test-independent-library-state
  ;; Defect B. A forked kernel annotates its own copy of a library entry: a guard or a support
  ;; list edited in the child is not edited in the parent, and each has its own AST cache.
  (let* ((*kernel* (fresh-kernel)) (*library* nil)
         (entry (make-entry :name 'fork-inc :params '((x :int)) :returns :int
                            :program '(+ x 1) :work '(7 9) :guard 'true)))
    (define-entry entry)
    (let* ((parent-ast (library-entry-ast 'fork-inc))
           (*kernel* (fresh-kernel))
           (child (gethash 'fork-inc (kernel-library-entries *kernel*))))
      (check (not (eq parent-ast (library-entry-ast 'fork-inc))))
      (setf (first (entry-work child)) 11
            (entry-guard child) 'false
            (entry-guard-fn child) (compile-entry-guard-sexp 'false))
      (check-equal '(7 9) (entry-work entry))
      (check-equal 'true (entry-guard entry))
      (check (eq (cdr (entry-ast entry)) parent-ast))
      (check (apply (entry-guard-fn entry) (make-list (length *guard-feature-names*)))))))

(deftest test-memo-across-search-bounds
  ;; Defect A. A search that failed under a small size bound says nothing to one under a larger
  ;; bound, and a solution found under a large bound, or other prices, is no answer under a small
  ;; one. The same search asked again is answered from the memo, with nothing enumerated.
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+)) (*constants* nil)
         (*use-evidence* nil) (*use-decode* nil) (*use-projection* nil)
         (*use-problem-memo* t)
         (task (read-task 'double '((x :int)) :int '(((2) 4) ((3) 6) ((5) 10) ((7) 14) ((11) 22)))))
    (flet ((at-size (cap)
             (let ((*max-size* cap)) (outcome-status (solve-task task :budget 100000)))))
      (check-equal :unsolved (at-size 1))
      (check-equal :solved (at-size 5))
      (check-equal :unsolved (at-size 1))
      (let ((*prices* '((+ . 10)))) (check-equal :unsolved (at-size 5)))
      (check-equal :solved (at-size 5))
      (check (zerop (ledger-count (kernel-last-ledger *kernel*) :enumerate))))))

(deftest test-replay-is-a-complete-answer
  ;; A replay entry answers a whole task and is never an operator of the grammar. Whether
  ;; candidates are compared early or after they are stored changes when a term is compared, and
  ;; must not change which terms may be built (weekend-second-audit.md section 9.2).
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+)) (*constants* nil)
         (*use-evidence* nil) (*use-decode* nil) (*use-projection* nil) (*max-size* 6)
         (*use-problem-memo* nil) (*use-replay* t))
    (define-entry (make-entry :name 'increment-k :params '((x :int)) :returns :int
                              :origin :replay :program '(+ x 1)))
    (flet ((attempt (f)
             (let ((task (read-task 'step '((x :int)) :int
                                    (loop for x from -8 to 8 collect (list (list x) (funcall f x))))))
               (solve-task task :budget 100000))))
      (dolist (*use-early-comparison* '(nil t))
        (check-equal '(increment-k x) (term->sexp (outcome-program (attempt #'1+))))
        (dolist (f (list (lambda (x) (1+ (* 2 x))) (lambda (x) (* 2 (1+ x)))))
          (check-equal :unsolved (outcome-status (attempt f))))))))

(deftest test-no-bank-builds-on-a-replay-entry
  ;; A replay entry is a production in no bank (weekend-second-audit.md section 9.2 on branch
  ;; weekend-astra; DIRECT-REPLAY-P in synth.lisp). At 2e896cd the bank's filter left one out only
  ;; when the bank's problem had a target, so a bank made for a problem without one enumerated
  ;; terms over replay entries. In the replay arms of gate X7 on 1D-ARC that cost three tasks
  ;; their rival: the rows did not decide between two programs, cold search said so, and with
  ;; replay entries in scope the same program was reported as decided (v2/README.md, the
  ;; paragraph on the repairs of 14 December).
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*use-replay* t)
         (*search* (make-search-state)))
    (define-entry (make-entry :name 'increment-k :params '((x :int)) :returns :int
                              :origin :replay :program '(+ x 1)))
    (let ((op (first (op-instances '(increment-k) '(:int)))))
      (check op)
      (dolist (target (list nil #(2 3 4)))
        ;; The bare constructor, as MAKE-CLIQUE-BANK uses it: a bank for a space and its leaves.
        (let* ((p (%make-problem :label "probe" :space (make-space 3) :type :int :target target
                                 :leaves (list (cons (var 'x :int) #(1 2 3)))))
               (bank (ensure-bank p)))
          (check (funcall (bank-skip-candidate bank) op '())))))))

(deftest test-transitive-library-scope
  ;; Scope follows the definitions a compiled function closes over, all the way down: TOP-K calls
  ;; MIDDLE-K, which calls BASE-K. Without BASE-K in the library, or with replay entries off,
  ;; neither caller is offered. When BASE-K is defined again the callers still compute with the
  ;; old one, so they are out of scope, they have no AST to read, and a certificate about a term
  ;; built on them has lapsed (weekend-second-audit.md section 9.2).
  (let ((*kernel* (fresh-kernel)) (*library* nil))
    (flet ((install (name program &optional (origin :found))
             (define-entry (make-entry :name name :params '((x :int)) :returns :int
                                       :program program :origin origin))))
      (install 'base-k '(+ x 1) :replay)
      (install 'middle-k '(+ (base-k x) 1))
      (install 'top-k '(middle-k (middle-k x)))
      (let* ((old (app 'top-k (var 'x :int))) (proof (attest :certified :axiom old)))
        (check (member 'top-k (active-library)))
        (check (licenses-elimination-p proof))
        (let ((*library* '(middle-k top-k)))
          (check (null (active-library)))
          (check (null (op-instances '(top-k) '(:int)))))
        (let ((*use-replay* nil))
          (check (null (active-library)))
          (check (null (instantiate-by-leaves '(top-k %m0) (list (var 'x :int)) :int))))
        (install 'base-k '(- x 1))
        (check-equal '(base-k) (active-library))
        (check (null (library-entry-ast 'top-k)))
        (check (not (licenses-elimination-p proof)))
        (check (not (licenses-elimination-p (attest :certified :axiom old))))))))
