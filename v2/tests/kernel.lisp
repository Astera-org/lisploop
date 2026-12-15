(in-package #:lisploop2)

(deftest test-transitive-library-scope
  (let ((*kernel* (fresh-kernel)) (*library* nil))
    (flet ((install (name program &optional (origin :found))
             (define-entry (make-entry :name name :params '((x :int)) :returns :int
                                       :program program :origin origin))))
      (install 'base-k '(+ x 1) :replay)
      (install 'middle-k '(+ (base-k x) 1))
      (install 'top-k '(middle-k (middle-k x)))
      (let* ((old (app 'top-k (var 'x :int))) (proof (attest :certified :axiom old)))
        (check (member 'top-k (active-library)))
        (let ((*library* '(middle-k top-k)))
          (check (null (active-library)))
          (check (null (op-instances '(top-k) '(:int)))))
        (let ((*use-replay* nil))
          (check (null (active-library)))
          (check (null (instantiate-by-leaves '(top-k %m0) (list (var 'x :int)) :int))))
        ;; The compiled TOP-K still closes over the old BASE-K. Re-parsing the
        ;; same body after a fork would give it a different meaning.
        (install 'base-k '(- x 1))
        (check-equal '(base-k) (active-library))
        (check (null (library-entry-ast 'top-k)))
        (check (not (licenses-elimination-p proof)))
        (check (not (licenses-elimination-p (attest :certified :axiom old))))))))

(deftest test-replay-is-a-complete-answer
  ;; The early comparison switch changes when we compare ordinary terms.
  ;; It must not change which terms the grammar licenses.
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

(deftest test-permissions-on-warm-memo
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* nil) (*constants* nil)
         (*use-evidence* nil) (*use-decode* nil) (*use-projection* nil) (*max-size* 6)
         (*use-problem-memo* t) (*use-replay* t) (*use-scope-guards* t)
         (e (make-entry :name 'succ-k :params '((x :int)) :returns :int :origin :found :program '(+ x 1)))
         (task (read-task 'two '((x :int)) :int
                          (loop for x from -8 to 8 collect (list (list x) (+ x 2))))))
    (define-entry e)
    (flet ((probe () (solve-task task :budget 400)))
      (check-equal '(succ-k (succ-k x)) (term->sexp (outcome-program (probe))))
      (check-equal :memo (outcome-winner (probe)))
      (setf (entry-origin e) :replay)
      (check-equal :unsolved (outcome-status (probe)))
      (setf (entry-origin e) :found)
      (check-equal :memo (outcome-winner (probe)))
      (setf (entry-guard e) 'false (entry-guard-fn e) (compile-entry-guard-sexp 'false))
      (let ((warm (probe)))
        ;; A vetoed operation becomes legal only in the unfiltered reserve.
        (check-equal :solved (outcome-status warm))
        (check (some (lambda (s) (search "plain reserve" s)) (outcome-notes warm)))
        (clrhash (kernel-problem-memo *kernel*))
        (check-equal (outcome-work (probe)) (outcome-work warm))))))

(deftest test-tentative-reserve-and-work-accounting
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*solvers* nil)
         (*record* (make-record)) (*use-scope-guards* t)
         (task (read-task 'sixth '((x :int)) :int
                          (loop for x from -8 to 8 collect (list (list x) (expt x 6))))))
    (define-entry (make-entry :name 'power6 :params '((x :int)) :returns :int
                              :program '(* (* (* x x) x) (* x (* x x))) :guard 'false))
    (let ((out (solve-task task :budget 2000)))
      (check-equal :solved (outcome-status out))
      (check-equal '(power6 x) (term->sexp (outcome-program out)))
      (check-equal 2 (hash-table-count (record-roots *record*)))
      (check (<= 1500 (outcome-work out) 2000))
      (multiple-value-bind (p pc s sc) (derivation *record*)
        (declare (ignore p pc s))
        (check-equal (outcome-work out) (reduce #'+ (cdr (car (last sc)))))))))

(deftest test-independent-library-state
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

(defun memo-price-sequences ()
  ;; In both comparisons only + and - can be enumerated. The code book
  ;; can include additional names that are available in other grammars.
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+ -))
         (*constants* nil) (*use-decode* nil) (*use-projection* nil)
         (*max-size* 5) (*use-evidence* t) (*use-problem-memo* t)
         (*scope-policy* (make-scope-policy))
         (task (read-task 'double '((x :int)) :int '(((1) 2) ((2) 4))))
         (policy (kernel-route-policy *kernel*)))
    (dotimes (i 128)
      (define-entry (make-entry :name (intern (format nil "UNUSED-~d" i))
                                :params '((x :int)) :returns :int :program '(+ 1 x))))
    (let ((other *library*) (*library* nil))
      (flet ((probe ()
               (let ((out (solve-task task :budget 100000)))
                 (list (outcome-status out) (outcome-winner out) (outcome-work out)))))
        (loop for cause in '(:policy :explicit :flat :usage)
              for *price-by-names* = (if (eq cause :flat) t :use)
              for counts = (list (cons '+ 128))
              for *name-counts* = (when (eq cause :explicit) counts)
              collect
              (let ((*library* nil))
                (clrhash (kernel-problem-memo *kernel*))
                (setf (gethash :name-counts policy) (when (eq cause :policy) counts))
                (let ((initial (probe)) (again (probe)))
                  (if (member cause '(:policy :explicit))
                      (setf (caar counts) '-)
                      (setf *library* other))
                  (let ((warm (probe)))
                    (clrhash (kernel-problem-memo *kernel*))
                    (list cause initial again warm (probe))))))))))

(deftest test-effective-prices-in-memo
  (loop for (nil initial again warm cold) in (memo-price-sequences) do
    (check (eq :solved (first initial)))
    (check (eq :memo (second again)))
    (check (eq :underdetermined (first cold)))
    (check-equal cold warm)))

(defun memo-leaf-prices ()
  ;; Like PROJECTED-PROBLEM, give a solved requirement a column
  ;; named by a term. The last two calls must charge a literal.
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+ -))
         (*constants* nil) (*use-projection* nil) (*use-decode* nil)
         (*use-evidence* t) (*price-by-names* t) (*use-problem-memo* t))
    (flet ((trial (leaf)
             (let* ((*search* (make-search-state :ledger (make-ledger)))
                    (p (make-problem :label "given" :space (make-space 1 :name 'view)
                                     :type :int :projected t :target #(1)
                                     :leaves (list (cons leaf #(1))))))
               (loop repeat 100 until (closed-p p) do (step-problem p 10000))
               (list (term->sexp leaf) (term-size leaf) (name-bits p leaf)
                     (problem-baseline p) (eq (problem-winner p) :memo)
                     (problem-evidence p) (problem-undetermined p)))))
      (list (trial (var 'x :int)) (trial (var 'y :int)) (trial (const 1 :int))
            (progn (clrhash (kernel-problem-memo *kernel*)) (trial (const 1 :int)))))))

(deftest test-memo-leaf-codes
  (destructuring-bind (first renamed warm cold) (memo-leaf-prices)
    (check-equal 2 (sixth first))
    (check (fifth renamed))
    (check (seventh cold))
    (check-equal warm cold)))

(deftest test-memo-conditional-support
  ;; A projected group can have a different confirmation rule from
  ;; an ordinary row, even if every column has the same contents.
  (let* ((*kernel* (fresh-kernel)) (*library* nil) (*grammar* '(+ - if))
         (*constants* nil) (*use-projection* nil) (*use-decode* nil)
         (*max-size* 3) (*use-evidence* t) (*use-problem-memo* t))
    (flet ((trial (projected)
             (let* ((*search* (make-search-state :ledger (make-ledger)))
                    (p (make-problem :label "given" :space (make-space 8 :name 'view) :type :int
                                     :projected projected
                                     :leaves (list (cons (var 'b :bool) #(t nil t t nil nil t nil))
                                                   (cons (var 'x :int) #(11 29 44 46 41 72 81 54))
                                                   (cons (var 'y :int) #(18 33 46 16 57 59 63 65)))
                                     :target #(11 33 44 46 57 59 81 65))))
               (loop repeat 1000 until (closed-p p) do (step-problem p 100000))
               (check-equal '(if b x y) (term->sexp (problem-solution p)))
               (eq (problem-winner p) :memo))))
      (check (not (trial t)))
      (check (not (trial nil)))
      (check (trial nil))
      (check (trial t))
      (let ((*min-macro-conditional-evidence* 64))
        (check (not (trial t)))))))

(deftest test-memo-across-search-bounds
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

(deftest test-generator-reuse-preserves-draws
  ;; Sharing the observation ranges across 200 probes must not share
  ;; the sampled structures themselves or change interleaved draws.
  (let* ((vars (list (var 'a '(:seq (:tuple :int (:seq :int)))) (var 'b :bool)
                     (var 'x :int) (var 'f '(:fn (:int) :bool))))
         (like '((a #((7 #(2 3)) (9 #()))) (f f0 f1 f2)))
         (state (sb-ext:seed-random-state 5262))
         (rows (made-up-rows vars 200 :like like :seed 5262)))
    (check-equal 200 (length rows))
    (check (not (eq (cdaar rows) (cdaar (rest rows)))))
    (dolist (row rows)
      (loop for v in vars for (name . value) in row do
        (check (eq name (term-head v)))
        (check (equalp value (made-up-value (term-type v) state (cdr (assoc name like)))))))
    (check (null (made-up-rows vars 0)))
    (check (every (lambda (env)
                    (let ((x (cdr (assoc 'a env))))
                      (and (<= 2 (length x) 5)
                           (every (lambda (v) (and (<= 7 (first v) 9)
                                                   (every (lambda (n) (<= 2 n 3)) (second v)))) x))))
                  rows))))
