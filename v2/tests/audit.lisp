(in-package #:lisploop2)

;;; One test for each defect that the audit of 2026-12-02 (plan_v2c_x4_audit.md, section 4.2)
;;; named and that was confirmed on the kernel as it then stood. Each test failed before its fix.

(deftest test-classes-are-kept-apart-by-type
  ;; an integer column and a field column with the same cells are two classes
  (let* ((space (make-space 3)) (bank (make-bank space '(+)))
         (x (add-leaf bank (var 'x :int) (vector 0 1 2)))
         (a (add-leaf bank (var 'a (gf 5)) (vector 0 1 2))))
    (check-equal :int (cls-type x))
    (check-equal (gf 5) (cls-type a) "a leaf of another type did not join the class of the first")
    (check-equal 2 (bank-size bank))
    (check (eq a (lookup bank (vector 0 1 2) (gf 5))))
    (check (eq x (lookup bank (vector 0 1 2) :int)))
    (check (null (lookup bank (vector 0 1 2) :bool))))
  ;; two sequence types meet in a column of empty sequences, and a search for one must not be
  ;; handed the other
  (let* ((space (make-space 2)) (bank (make-bank space '(length)))
         (empty (vector (vector) (vector))))
    (add-leaf bank (var 'xs (seq-of :int)) empty)
    (add-leaf bank (var 'bs (seq-of :bool)) (copy-seq empty))
    (check-equal 1 (length (classes bank (seq-of :int) 1)))
    (check-equal 1 (length (classes bank (seq-of :bool) 1)))))

(deftest test-a-subspace-holds-the-rows-where-the-mask-is-true
  ;; a status in the mask is not true: IF gives no value there, and neither does the subspace
  (multiple-value-bind (sub back) (subspace (make-space 4) (vector t (make-fault '/ '(1 0)) nil t))
    (check-equal 2 (space-n sub))
    (check-equal (vector 0 3) back)))

(deftest test-function-cells-that-hold-equal-sequences-are-equal
  (let* ((term (parse-term '(lambda (i) (at xs i)) '((xs . (:seq :int))) '(:fn (:int) :int)))
         (f (make-closure term (list (cons 'xs (vector 1 2 3)))))
         (g (make-closure term (list (cons 'xs (vector 1 2 3)))))
         (h (make-closure term (list (cons 'xs (vector 1 2 4))))))
    (check (cell= f g) "two closures of one term over equal sequences")
    (check (= (cell-hash f) (cell-hash g)))
    (check (not (cell= f h))))
  (check (cell= (make-pending (list 'f (vector 1 2))) (make-pending (list 'f (vector 1 2)))))
  (check (not (cell= (make-pending (list 'f (vector 1 2))) (make-pending (list 'f (vector 1 3)))))))

(deftest test-an-operator-of-any-number-of-arguments
  (define-function 'aud-four '(a b c d) '(:int :int :int :int) '(+ (+ a b) (* c d)))
  (define-op 'aud-zero '() :int (lambda (bindings) (declare (ignore bindings)) (lambda () 7)))
  (let ((buffer (make-array 3)) (bad (make-fault '/ '(1 0))))
    (apply-op-column (find-op 'aud-four '(:int :int :int :int))
                     (list (vector 1 2 3) (vector 10 20 30) (vector 2 2 bad) (vector 5 6 7)) buffer 3)
    (check-equal 21 (svref buffer 0))
    (check-equal 34 (svref buffer 1))
    (check (fault-p (svref buffer 2)) "a status among four arguments is passed through")
    (apply-op-column (find-op 'aud-zero '()) '() buffer 3)
    (check-equal (vector 7 7 7) buffer))
  ;; and through enumeration: the bank builds a term with it
  (let* ((rows (xyz-rows 8 5)) (bank (rows-bank rows '(x y z) '(aud-four))))
    (check-equal :done (enumerate bank 5 (make-ledger) 1000000))
    (check (lookup bank (map 'simple-vector (lambda (r) (+ (first r) (second r) (* (third r) (first r)))) rows)
                   :int))))

(deftest test-a-function-value-keeps-the-laziness-of-its-operator
  (let ((try (primitive-fnval 'try :int :int)) (minus (primitive-fnval '- :int :int))
        (bad (make-fault '/ '(1 0))))
    (check-equal 7 (funcall (fnval-fn try) bad 7) "TRY as a function value still catches a fault")
    (check-equal 3 (funcall (fnval-fn try) 3 7))
    (check (fault-p (funcall (fnval-fn minus) bad 7)) "a strict operator still passes it through")))

(deftest test-an-element-at-an-index-that-has-no-value
  (let ((out (element-column (vector (vector 1 2) (vector 3)) (vector (make-fault 'at '(1)) 0))))
    (check (fault-p (svref out 0)))
    (check-equal 3 (svref out 1))))

(deftest test-constant-sequences-read-as-they-are-written
  (let ((env '((bs . (:seq :bool)) (xss . (:seq (:seq :int))))))
    (dolist (sexp '((= bs (seq true false true))
                    (= xss (seq (seq 1 2) (seq) (seq 3)))))
      (let ((term (parse-term sexp env)))
        (check (equal sexp (term->sexp term)) (format nil "~s does not print as written" sexp))
        (check (value-of-type-p (term-head (second (term-args term))) (term-type (second (term-args term))))
               (format nil "the constant of ~s is not a value of its type" sexp))))
    (check-equal t (values (run-term (parse-term '(= bs (seq true false)) env) (list (cons 'bs (vector t nil))))))))

(deftest test-a-held-term-is-confirmed-for-as-long-as-it-took-to-find
  ;; The rule (synth.lisp): a held term is accepted once the work since it was found reaches
  ;; *CONFIRM-RATIO* times the work that found it. The work that found it includes the step in
  ;; which it was found. So after every step in which a term comes to be held, the limit is
  ;; that much above what has been spent. Before the fix the limit was worked out from the
  ;; work before that step, and a step that cost more than all before it left no confirmation.
  (with-fresh-library
    (dolist (case '((size ((x0 (:seq :int))) :int
                     ((((3 1 4)) 3) (((2 7)) 2) ((()) 0) (((5)) 1) (((9 9 9 9 2)) 5) (((0 0 6 1)) 4)))
                    (add-k ((x0 (:seq :int)) (x1 :int)) (:seq :int)
                     (((() 2) ()) (((3) 1) (4)) (((1 3) 5) (6 8)) (((4 1 3) 0) (4 1 3)) (((2 2) 7) (9 9))))
                    (total ((x0 (:seq :int))) :int
                     ((((3 1 4)) 8) (((2 7)) 9) ((()) 0) (((5)) 5) (((9 9 9 9 2)) 38) (((0 0 6 1)) 7)))))
      (destructuring-bind (name params returns rows) case
        (let* ((task (read-task name params returns rows))
               (ledger (make-ledger)) (*search* (make-search-state :ledger ledger))
               (root (root-problem task (task-rows task)))
               (holds 0))
          (loop until (or (closed-p root) (> (ledger-total ledger) 5000000))
                do (let ((held (problem-held root)))
                     (step-problem root 1000000)
                     (when (and (problem-held root) (not (eq held (problem-held root))))
                       (incf holds)
                       (check-equal (+ (problem-spent root)
                                       (* *confirm-ratio* (max (problem-spent root) (problem-n root))))
                                    (problem-confirm-limit root)
                                    (format nil "~a: after the step that held ~a" name (held-term root))))))
          (check (plusp holds) (format nil "~a: no term came to be held" name))
          (check (problem-solution root)))))))

(deftest test-the-look-ahead-counts-prices-and-types-still-to-come
  ;; the nodes from a type to the goal are counted in the prices of the operators on the way
  (let* ((space (make-space 2)) (bank (make-bank space '(length +))))
    (add-leaf bank (var 'xs (seq-of :int)) (vector (vector 1) (vector 2 3)))
    (add-leaf bank (var 'n :int) (vector 4 5))
    (check-equal 1d0 (cdr (assoc (seq-of :int) (type-reach bank :int 2) :test #'equal)))
    (let ((*prices* '((length . 0.5))))
      (let ((priced (make-bank space '(length +))))
        (add-leaf priced (var 'xs (seq-of :int)) (vector (vector 1) (vector 2 3)))
        (add-leaf priced (var 'n :int) (vector 4 5))
        (check-equal 0.5d0 (cdr (assoc (seq-of :int) (type-reach priced :int 2) :test #'equal))))))
  ;; a type that no class has yet, and that an operator of the bank can build, is not counted
  ;; as out of reach: a term of it is at least as large as the level in hand
  (define-function 'aud-upto '(n) '(:int) '(tabulate n (lambda (i) i)))
  (let* ((space (make-space 2)) (bank (make-bank space '(aud-upto =))))
    (add-leaf bank (var 'n :int) (vector 2 3))
    (add-leaf bank (var 'm :int) (vector 2 4))
    ;; (= (aud-upto n) (aud-upto m)) is a Boolean of five nodes; from a sequence, three more
    (check-equal 3d0 (cdr (assoc (seq-of :int) (type-reach bank :bool 2) :test #'equal)))))

(deftest test-enumeration-stops-at-its-budget-whatever-charges-the-ledger
  ;; a DEFER function that charges for what it reads: the charges count against the budget
  (flet ((bank-with-readings (ledger)
           (let ((bank (rows-bank (xyz-rows 6 7) '(x y z) '(+ *))))
             (setf (bank-defer bank)
                   (lambda (op args) (declare (ignore op args)) (charge ledger :label 10) 1))
             bank)))
    (let* ((ledger (make-ledger)) (bank (bank-with-readings ledger)))
      (check-equal :cutoff (enumerate bank 3 ledger 50))
      (check (<= (ledger-total ledger) 60) (format nil "spent ~d of a budget of 50" (ledger-total ledger))))
    ;; and the classes do not depend on how the budget was sliced
    (let* ((whole-ledger (make-ledger)) (whole (bank-with-readings whole-ledger))
           (sliced-ledger (make-ledger)) (sliced (bank-with-readings sliced-ledger)))
      (loop until (eq :done (enumerate whole 5 whole-ledger 100000000)))
      (loop for calls from 0 below 100000 until (eq :done (enumerate sliced 5 sliced-ledger 37)))
      (check-equal (bank-size whole) (bank-size sliced))
      (check-equal (ledger-total whole-ledger) (ledger-total sliced-ledger))
      (check (every (lambda (a b) (and (eq (cls-term a) (cls-term b)) (col= (cls-col a) (cls-col b))))
                    (bank-all whole) (bank-all sliced))))))

(deftest test-a-solver-is-certified-only-with-its-uniqueness-claim
  ;; c = (u * k) * 0 on GF(5): the answer c is a solution wherever the guard holds, and every
  ;; value of u is another. A uniqueness guard that says "always" is false, and the solver must
  ;; not be certified with it.
  (let* ((type (gf 5)) (env `((u . ,type) (k . ,type)))
         (term (parse-term '(* (* u k) 0) env)) (u (var 'u type)) (c (var 'c type))
         (solver (make-solver :term term :unknown u :result c :answer c
                              :guard (replay-guard term u c c) :unique-guard (true))))
    (let ((report (certify-solver solver)))
      (check (getf report :sound))
      (check (not (getf report :unique)))
      (check (not (eq :certified (solver-grade solver))))
      (check (not (licenses-elimination-p (solver-certificate solver))))))
  ;; a guard that never holds puts no claim to the test, and passing no test is not a grade
  (let* ((env '((u . :int) (k . :int)))
         (term (parse-term '(+ u k) env)) (u (var 'u :int)) (c (var 'c :int))
         (solver (make-solver :term term :unknown u :result c :answer c :guard (false)
                              :unique-guard (true))))
    (let ((report (test-solver solver :count 200)))
      (check-equal 0 (getf report :rows-guarded))
      (check (null (solver-grade solver)) "a solver whose guard held on no row was graded as tested"))))

(deftest test-the-code-of-a-name-counts-only-the-definitions-in-scope
  ;; AUD-OVER has a definition of its own and a second one entered from a task. AUD-SOLO has
  ;; one definition. While the library does not name AUD-OVER, a call of it costs what a call
  ;; of AUD-SOLO costs; while it does, one bit more, to say which definition is meant.
  (flet ((plus-one (bindings) (declare (ignore bindings)) (lambda (a) (+ a 1))))
    (define-op 'aud-over '(:int) :int #'plus-one)
    (define-op 'aud-solo '(:int) :int #'plus-one)
    (define-op 'aud-over (list (seq-of :int)) :int
      (lambda (bindings) (declare (ignore bindings)) (lambda (s) (length s)))
      :library t))
  (let* ((scope (list (var 'x :int)))
         (over (parse-term '(aud-over x) '((x . :int))))
         (solo (parse-term '(aud-solo x) '((x . :int)))))
    (let ((*library* '()))
      (check-equal (term-bits solo scope) (term-bits over scope)
                   "a definition that is out of scope added to the code")
      (check (eq over (decode-term (encode-term over scope) :int scope))))
    (let ((*library* '(aud-over)))
      (check-equal (1+ (term-bits solo scope)) (term-bits over scope)
                   "in scope, the second definition costs one bit")
      (check (eq over (decode-term (encode-term over scope) :int scope)))))
  ;; a new definition under a name leaves the terms built on its other definitions as they were
  (let ((before (parse-term '(aud-solo x) '((x . :int)))))
    (define-op 'aud-solo (list :bool) :int
      (lambda (bindings) (declare (ignore bindings)) (lambda (b) (if b 1 0))))
    (check (eq before (parse-term '(aud-solo x) '((x . :int))))))
  ;; a function constant is decoded only at the type it has
  (let* ((minus (const (primitive-fnval '- :int :int) '(:fn (:int :int) :int)))
         (bits (encode-term minus '())))
    (check (eq 'error (handler-case (decode-term bits '(:fn (:int :int) :bool) '())
                        (error () 'error)))
           "- was decoded as a function to a Boolean")))

(deftest test-held-back-rows
  (with-fresh-library
    ;; one row alone shows that the output is never below 1: without it the search returns x0,
    ;; which does not predict it. The rows do not determine the answer (task.lisp, part 3).
    (let* ((*grammar* '(+ - * < =))
           (task (read-task 'at-least-one '((x0 :int)) :int
                            '(((1) 1) ((2) 2) ((3) 3) ((4) 4) ((5) 5) ((6) 6) ((7) 7) ((8) 8) ((-5) 1))))
           (plain (solve-task task :budget 20000000))
           (held (solve-task task :budget 20000000 :hold-back t)))
      (check-equal :solved (outcome-status plain))
      (check-equal :underdetermined (outcome-status held))
      (check (search "held back" (format nil "~{~a~}" (outcome-notes held)))))
    ;; rows that every one of which is predicted from the others stay solved
    (let* ((*grammar* '(+ - * < =))
           (task (read-task 'next '((x0 :int)) :int '(((1) 2) ((2) 3) ((5) 6) ((-3) -2) ((0) 1) ((9) 10))))
           (held (solve-task task :budget 20000000 :hold-back t)))
      (check-equal :solved (outcome-status held)))))

(deftest test-every-collision-follows-from-the-laws-kept
  ;; x0 and x1 over GF(3) with + and *, to five nodes. A collision is dropped as an instance of
  ;; a law already kept only when it follows from those laws. Before the fix it was dropped
  ;; when any law rewrote its later side, and x1 + x1 + x1 = x0 + x0 + x0, whose later side
  ;; associativity rewrites, was lost though no kept law gave it.
  (let* ((type (gf 3)) (variables (list (var 'x0 type) (var 'x1 type))))
    (multiple-value-bind (space leaves) (exhaustive-space variables)
      (let ((bank (make-bank space '(+ *))))
        (loop for v in variables for (nil . column) in leaves do (add-leaf bank v column))
        (let ((book (collect-laws bank :every t)))
          (enumerate bank 5 (make-ledger) most-positive-fixnum)
          (check (plusp (law-book-instances book)))
          (let ((lost 0))
            (maphash (lambda (new rep)
                       (unless (follows-p new rep book) (incf lost)))
                     (law-book-table book))
            (check-equal 0 lost "collisions that do not follow from the laws kept"))
          ;; that law is kept, once, and it gives no rewrite rule
          (check-equal 1 (length (law-book-loose book)))
          ;; and each kept law is true: it is certified on all nine assignments
          (check (every (lambda (law) (eq :certified (certify-equation (law-lhs law) (law-rhs law))))
                        (law-book-laws book))))))))

(deftest test-certification-needs-values-and-a-field-needs-a-prime
  ;; two sides that both run out of fuel are equal as cells, and that proves nothing
  (define-function 'aud-long '(a) (list (gf 3)) '(fold a (lambda (acc e) (+ acc e)) (tabulate 400 (lambda (i) a))))
  (let ((*cell-fuel* 50))
    (check-equal :undecided
                 (values (certify-equation (parse-term '(aud-long x0) `((x0 . ,(gf 3))))
                                           (parse-term '(aud-long (+ x0 0)) `((x0 . ,(gf 3))))))))
  (check-equal :certified
               (values (certify-equation (parse-term '(aud-long x0) `((x0 . ,(gf 3))))
                                         (parse-term '(aud-long (+ x0 0)) `((x0 . ,(gf 3)))))))
  (check (eq 'error (handler-case (find-op '+ (list (gf 4) (gf 4))) (error () 'error)))
         "the integers modulo 4 were taken for a field"))

(deftest test-staged-work-is-paid-once-under-a-work-limit
  ;; ten units are owed and the limit allows four: four are charged and six are still owed.
  ;; Before the fix the four were charged and all ten were still owed.
  (let ((ledger (make-ledger)) (debt 10))
    (check-equal :cut (with-work-limit (ledger 4 :cut) (pay-debt debt 100 ledger :c) :finished))
    (check-equal 4 (ledger-total ledger))
    (check-equal 6 debt)
    (check-equal 6 (pay-debt debt 100 ledger :c))
    (check-equal 10 (ledger-total ledger))
    (check-equal 0 debt)))

(defvar *audit-flag* nil "Set only if the reader evaluates a form of a library file.")

(deftest test-a-library-file-is-data-and-reads-back
  (let ((path (format nil "~a/lisploop2-audit-~d-~d.sexp"
                      (or (sb-ext:posix-getenv "TMPDIR") "/tmp") (get-universal-time) (random 1000000)))
        (*library* '()))
    (unwind-protect
         (progn
           ;; an entry written to a file and read back defines the same function
           (save-library path (list (make-entry :name 'aud-twice :params '((a :int)) :returns :int
                                                :program '(+ a a) :origin :found :work 7
                                                :evidence 3.5 :note "kept")))
           (let ((entries (load-library path)))
             (check-equal 1 (length entries))
             (check-equal '(+ a a) (entry-program (first entries)))
             (check-equal :found (entry-origin (first entries)))
             (check-equal "kept" (entry-note (first entries)))
             (check (member 'aud-twice *library*))
             (check-equal 10 (values (run-term (parse-term '(aud-twice x0) '((x0 . :int))) '((x0 . 5))))))
           ;; a form that asks the reader to evaluate something is an error, and nothing is evaluated
           (with-open-file (out path :direction :output :if-exists :supersede)
             (format out "(:name aud-evil :params ((a :int)) :returns :int :program #.(setf lisploop2::*audit-flag* t))~%"))
           (check (eq 'error (handler-case (progn (load-library path) 'read) (error () 'error))))
           (check (null *audit-flag*) "the reader evaluated a form of a library file"))
      (when (probe-file path) (delete-file path)))))

(deftest test-a-computation-that-was-cut-off-neither-agrees-nor-refutes
  ;; a added to itself 400 times: 401 a on the integers, 2 a on GF(3), and too slow for a small fuel
  (define-function 'aud-slow3 '(a) (list (gf 3)) '(fold a (lambda (acc e) (+ acc e)) (tabulate 400 (lambda (i) a))))
  (define-function 'aud-slow '(a) (list :int) '(fold a (lambda (acc e) (+ acc e)) (tabulate 400 (lambda (i) a))))
  (let ((slow (parse-term '(aud-slow3 x0) `((x0 . ,(gf 3)))))
        (fast (parse-term '(+ x0 x0) `((x0 . ,(gf 3))))))
    (check-equal :certified (values (certify-equation slow fast)))
    ;; one side cut off and the other not: this was a refutation of a true law
    (let ((*cell-fuel* 50))
      (check-equal :undecided (values (certify-equation slow fast)))))
  (let ((slow (parse-term '(aud-slow x0) '((x0 . :int))))
        (same (parse-term '(aud-slow (+ x0 0)) '((x0 . :int))))
        (fast (parse-term '(* x0 401) '((x0 . :int)))))
    (check-equal :tested (values (fuzz-equal slow fast :count 20)))
    (check-equal :undecided (values (fuzz-equal slow fast :count 20 :fuel 50))
                 "a term that was cut off refuted a true equality")
    (check-equal :undecided (values (fuzz-equal slow same :count 20 :fuel 50))
                 "two terms that were both cut off were counted as agreeing")
    ;; a real difference is still a refutation
    (check-equal :refuted (values (fuzz-equal fast (parse-term '(* x0 400) '((x0 . :int))) :count 20)))))

(deftest test-a-conditional-larger-than-the-search-can-confirm-is-not-accepted
  ;; (if (< x0 0) (- 0 x0) x0) has eight nodes. With the size-order rule strict, a bank that
  ;; enumerates to six nodes cannot rule out the terms of seven, so the conditional stays held
  ;; and the task ends unsolved. (The README has listed this defect, with "each has a test now",
  ;; since the rows measurement.) The rule is off by default since 7 December 2026.
  (let ((*library* '()) (*solvers* '()) (*grammar* '(+ - * < =)) (*max-size* 6)
        (*use-size-order* t))
    (let ((outcome (solve-task (read-task 'magnitude '((x0 :int)) :int *abs-rows*) :budget 5000000)))
      (check (null (outcome-program outcome)))
      (check-equal :unsolved (outcome-status outcome))
      (check (find-if (lambda (note) (search "(if " note)) (outcome-notes outcome))
             "the conditional was not even found"))))

(deftest test-a-rival-with-a-variable-of-another-problem-is-not-a-program
  ;; an alternate is recorded in the bank where it was seen, so the alternate of a term may be
  ;; a variable that is bound only somewhere else in the search. Such a variant is passed over.
  (let* ((task (read-task 'aud-inc '((x0 :int)) :int '(((1) 2) ((5) 6) ((-3) -2))))
         (x0 (first (task-params task)))
         (program (app '+ x0 (const 1 :int)))
         (*search* (make-search-state :alternates (make-hash-table :test 'eq))))
    (setf (gethash x0 (search-alternates *search*)) (list (var 'v9 :int)))
    (check-equal 1 (length (single-substitutions program)))
    (check (null (find-rival program task (task-probe-rows task 20))))))

(deftest test-a-factor-is-proposed-only-when-multiplication-is-in-the-grammar
  (let ((*library* '()) (*solvers* '())
        (rows '(((1) 5) ((2) 10) ((3) 15) ((-4) -20) ((7) 35) ((0) 0) ((-1) -5) ((6) 30))))
    (flet ((program (grammar)
             (let ((*grammar* grammar))
               (outcome-program (solve-task (read-task 'aud-five '((x0 :int)) :int rows) :budget 2000000)))))
      (check (search "(* " (format nil "~a" (program '(+ - * < =)))))
      (let ((without (program '(+ - < =))))
        (check (not (and without (search "(* " (format nil "~a" without))))
               "a program multiplies though * is not among its operators")))))


(deftest test-the-decode-row-writes-with-the-operators-of-the-search
  ;; The row once returned (decode m r): one node that added a whole sequence, and one unit of
  ;; work. It now writes the corrected term with + and tabulate, at the size those have, and it
  ;; proposes nothing when + is not among the operators. The operator itself is removed.
  (check (null (gethash 'decode (kernel-opdefs *kernel*))) "the operator decode is still defined")
  (check (not (member 'decode (scope-names))))
  (let ((*library* '()) (*solvers* '()) (*use-scan* nil)
        (rows '(((()) ()) (((3)) (10)) (((1 3)) (8 10)) (((4 1 3)) (11 8 10)) (((5 5)) (12 12)))))
    (flet ((program (grammar)
             (let ((*grammar* grammar))
               (outcome-program (solve-task (read-task 'aud-add-seven '((x0 (:seq :int))) '(:seq :int) rows)
                                            :budget 2000000)))))
      (let ((with (program *grammar*)))
        (check-equal '(tabulate (length x0) (lambda (v0) (+ (at x0 v0) 7))) (and with (term->sexp with)))
        ;; seven nodes of tabulate, length, at and +, and two for the constant 7
        (check-equal 9 (and with (nodes (term-size with)))))
      (let ((without (program (remove '+ *grammar*))))
        (check (not (and without (search "(+ " (format nil "~a" without))))
               "a program adds though + is not among its operators")
        (check (not (and without (search "decode" (string-downcase (format nil "~a" without))))))))))

(deftest test-a-constant-that-is-not-listed-is-priced-by-its-bits
  ;; A constant in *CONSTANTS* counts what its entry says. An integer that is not listed there is
  ;; one that a route read off the rows. It counts one node for as many bits as the constant 1
  ;; takes in the code for terms, and never less than one node (the owner's ruling of 2 December
  ;; 2026). Until then it counted one node whatever its value.
  (check-equal 1 (nodes (term-size (const 0 :int))))
  (check-equal 1 (nodes (term-size (const 1 :int))))
  (check-equal 1 (nodes (term-size (const -1 :int))))
  (check-equal 1.25d0 (term-size (const 2 :int)))
  (check-equal 1.25d0 (term-size (const -3 :int)))
  (check-equal 2 (nodes (term-size (const 7 :int))))
  (check-equal 3.5d0 (term-size (const 100 :int)))
  ;; the count of bits is the codec's own
  (loop for n from -300 to 300
        do (check-equal (literal-bits n) (integer-code-bits n)))
  ;; a listed constant keeps its listed size, whatever its bits
  (let ((*constants* '((:int 0 1 (7 . 3)))))
    (check-equal 3 (nodes (term-size (const 7 :int)))))
  ;; a constant of another type counts one node, and the size of a term adds its constants in
  (check-equal 1 (nodes (term-size (const t :bool))))
  (check-equal 4 (nodes (term-size (app '+ (var 'x0 :int) (const 7 :int))))))

(deftest test-the-word-grammar-lists-its-constants
  ;; The grammar of words has the constants 0, 1 and 2, and each counts one node there, though 2
  ;; is not among the constants of programs. When an unlisted constant came to be priced by its
  ;; bits, the 2 of this grammar counted a node and a quarter, words of five nodes that hold it
  ;; were no longer candidates, and the vocabulary changed without anyone asking it to.
  (let ((words (candidate-words (vector 1 2 3 4 5 6 7 8 -1 -2 0 12) :int)))
    (check (some (lambda (word) (search " 2" (format nil "~a" (first word)))) words)
           "no candidate word uses the constant 2")
    ;; the size of a word is read under the constants of the grammar of words
    (let ((*constants* *word-constants*))
      (check (every (lambda (word) (= (term-size (first word)) (ffloor (term-size (first word))))) words)
             "a candidate word has a size that is not a whole number of nodes")
      (check (some (lambda (word) (and (search " 2" (format nil "~a" (first word)))
                                       (= 5 (term-size (first word)))))
                   words)
             "no candidate word of five nodes uses the constant 2"))))

(deftest test-names-priced-by-use
  ;; The measure :USE of *PRICE-BY-NAMES* (plan section 7.1, change 5): a name costs minus the
  ;; logarithm of its share of the uses, each name in scope starting with one use. The prices
  ;; are the lengths of a complete prefix code, a name used more is cheaper, and the size of a
  ;; term does not depend on the counts, so the enumeration cannot either.
  (let* ((*library* '()) (*name-counts* '((+ . 30) (at . 10)))
         (names (scope-names)) (prices (use-prices)))
    (check (< (abs (- 1 (loop for name in names sum (expt 2 (- (gethash name prices)))))) 1d-9)
           "the prices by use are not the lengths of a complete prefix code")
    (check (< (gethash '+ prices) (gethash 'at prices) (gethash '* prices)))
    (check-equal (gethash '+ prices) (gethash t prices))
    (check-equal (gethash '* prices) (gethash :unused prices))
    (let* ((*names-in-scope* names) (*name-prices* prices)
           (x (var 'x0 :int)) (flat (index-width (length (typed-names-in-scope :int)))))
      (dolist (tp '(:int :bool (:seq :int)))
        (check (< (abs (- 1 (loop for nm in (typed-names-in-scope tp)
                                  sum (expt 2 (- (typed-use-price nm tp prices))))))
                  1d-9)
               "the type-conditioned prices by use are not the lengths of a complete prefix code"))
      (check (< (abs (- (use-adjustment (app '+ x x)) (- (typed-use-price '+ :int prices) flat))) 1d-9))
      (check (< (use-adjustment (app '+ x x)) (use-adjustment (app '* x x))))
      (check-equal (term-size (app '+ x x)) (term-size (app '* x x)))))
  ;; a search under the measure gives the program that the search by place gives
  (let ((*library* '()) (*solvers* '())
        (rows '(((1 2) 3) ((2 2) 4) ((-3 5) 2) ((0 7) 7) ((4 4) 8) ((9 -1) 8))))
    (flet ((program (measure counts)
             (let ((*price-by-names* measure) (*name-counts* counts))
               (outcome-program (solve-task (read-task 'aud-sum-of-two '((x0 :int) (x1 :int)) :int rows)
                                            :budget 2000000)))))
      (let ((by-place (program nil '())) (by-use (program :use '((+ . 30)))) (flat (program t '())))
        (check by-place)
        (check (eq by-place by-use))
        (check (eq by-place flat))))))
