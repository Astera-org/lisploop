(in-package #:lisploop2)

;;; Contracts of the law route (law.lisp). A law of a task that has the wanted value in it is
;;; found from classes, solved for the wanted value by composing solvers, and accepted under
;;; the rules that every other term is accepted under. With the switch off nothing changes.

(defvar *arithmetic-solvers* nil "The solvers of + - * in each argument, found once.")

(defun arithmetic-solvers ()
  (or *arithmetic-solvers*
      (setf *arithmetic-solvers*
            (flet ((range (lo hi) (loop for v from lo to hi collect v)))
              (let ((inner (range -6 6)) (wide (range -12 12)))
                (loop for name in '(+ - *)
                      append (loop for position below 2
                                   collect (reorient name '(:int :int) position
                                                     :ranges (if (= position 0)
                                                                 (list wide inner)
                                                                 (list inner wide))
                                                     :inner inner :op-names '(+ - * / mod < = if)
                                                     :constants '((:int 0 1)) :max-size 7))))))))

(deftest test-a-law-is-solved-from-the-outside-inward
  (let ((*law-solvers* (arithmetic-solvers))
        (env '((x0 . :int) (x1 . :int) (wanted . :int)))
        (y (wanted :int)))
    (flet ((solved (left right)
             (let ((term (solve-for (parse-term left env) y (parse-term right env))))
               (and term (term->sexp term)))))
      ;; one solver undoes the +, and the next the *
      (check-equal '(/ (- 12 x1) x0) (solved '(+ x1 (* x0 wanted)) 12))
      (check-equal '(+ x0 x1) (solved '(- wanted x0) 'x1))
      (check-equal '(- x0 (* x1 x1)) (solved '(- x0 wanted) '(* x1 x1)))
      ;; the law wanted = T is solved by T itself
      (check-equal '(* x0 x1) (solved 'wanted '(* x0 x1)))
      ;; no solver undoes mod, so the law gives no program
      (check (null (solved '(mod wanted x0) 'x1)))
      ;; and none of these has the wanted value on both sides of its operator
      (check (null (solved '(+ wanted (* x0 wanted)) 'x1))))))

(defparameter *conserved-rows*
  ;; x0 * y + x1 = 12, with the output y
  '(((2 4) 4) ((3 15) -1) ((-1 9) -3) ((5 2) 2) ((4 -8) 5) ((-2 0) -6) ((1 5) 7) ((-3 30) 6)
    ((6 -6) 3) ((7 12) 0)))

(deftest test-a-conserved-constant-becomes-a-program
  (let ((*library* '()) (*solvers* '()) (*law-solvers* (arithmetic-solvers))
        (task (read-task 'conserved '((x0 :int) (x1 :int)) :int *conserved-rows*)))
    (flet ((solve (laws)
             (reset-tallies)
             (let* ((*use-laws* laws)
                    (outcome (solve-task task :budget 300000)))
               (list (outcome-status outcome)
                     (and (outcome-program outcome) (term->sexp (outcome-program outcome)))
                     (ledger-count (kernel-last-ledger *kernel*) :law)
                     (copy-list (kernel-law-counts *kernel*))))))
      ;; 12 is not a leaf, and no route of the default search writes it
      (destructuring-bind (status program probes counts) (solve nil)
        (check-equal :unsolved status)
        (check (null program))
        (check-equal 0 probes "with the switch off no bank is probed for a law")
        (check-equal '(0 0 0) counts))
      ;; with the route, (+ x1 (* x0 wanted)) has one value on every row: a law, and its
      ;; solution is the program
      (destructuring-bind (status program probes counts) (solve t)
        (check-equal :solved status)
        (check-equal '(/ (- 12 x1) x0) program)
        (check (plusp probes))
        (check (plusp (third counts)) "a term from a law met the requirement")
        (check (>= (first counts) (second counts) (third counts)))))))

(deftest test-a-law-through-a-library-function
  (define-function 't3-inc '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
  (define-function 't3-dec '(s) (list (seq-of :int))
    '(tabulate (length s) (lambda (i) (- (at s i) 1))))
  (let* ((*library* '(t3-inc t3-dec)) (*solvers* '())
         (table (list (vector) (vector 0) (vector 1) (vector -1) (vector 2 -2) (vector 3 1 4)
                      (vector 5 5) (vector -7 0 2 6) (vector 9) (vector 1 2 3 4 5)
                      (vector -3 -3 8) (vector 6 -1)))
         ;; the solver comes from the function's own table, as those of + - * do
         (solver (reorient 't3-inc (list (seq-of :int)) 0 :ranges (list table)
                           :op-names '(+ - t3-inc t3-dec) :constants '((:int 0 1)) :max-size 3))
         (env `((x0 . ,(seq-of :int)) (wanted . ,(seq-of :int)))))
    (check-equal '(t3-dec c) (and (solver-answer solver) (term->sexp (solver-answer solver))))
    (check-equal 1 (solver-share solver))
    (let* ((*law-solvers* (list solver))
           (term (solve-for (parse-term '(t3-inc (t3-inc wanted)) env) (wanted (seq-of :int))
                            (parse-term 'x0 env))))
      (check-equal '(t3-dec (t3-dec x0)) (and term (term->sexp term))))))

(deftest test-the-own-level-of-a-term-from-a-law-is-compared
  (define-function 't5-neg '(x) '(:int) '(- 0 x))
  (define-function 't5-abs '(x) '(:int) '(if (< x 0) (- 0 x) x))
  (define-function 't5-low '(s) (list (seq-of :int))
    '(fold (try (at s 0) 0) (lambda (a v) (if (< v a) v a)) s))
  ;; The output is the least element negated. The least element is never positive on these
  ;; rows, so its absolute value fits them as well, and it is a term of the same size.
  (let* ((*library* '(t5-neg t5-abs t5-low)) (*solvers* '())
         (solver (reorient 't5-neg '(:int) 0 :ranges (list (loop for v from -12 to 12 collect v))
                           :op-names '(+ - t5-neg t5-abs) :constants '((:int 0 1)) :max-size 3))
         (*law-solvers* (cons solver (arithmetic-solvers)))
         (task (read-task 'least-negated '((xs (:seq :int))) :int
                          '((((-1 -4 -8 -2 -6 7 -5)) 8) (((3 -4 6)) 4) (((-2 -2 5 8 2)) 2)
                            (((-7 -7 9)) 7) (((-4 -1 8 -8 -2)) 8) (((-9 0)) 9) (((5 -4 -9 -9)) 9)
                            (((4 -5 -1 2)) 5)))))
    (flet ((solve () (solve-task task :budget 2000000))
           (sexp (term) (and term (term->sexp term))))
      ;; the default search meets both terms in one comparison and says that the rows do not decide
      (let ((outcome (solve)))
        (check-equal :underdetermined (outcome-status outcome))
        (check-equal '(t5-abs (t5-low xs)) (sexp (outcome-rival outcome))))
      ;; The law route finds the term from the law (t5-neg wanted) = (t5-low xs), ahead of its
      ;; size. While the route is on, the level of the term's own size is compared before the
      ;; term is accepted: that is the default, which the owner ruled on 4 December 2026. So
      ;; the rival is met, and the verdict is the default search's. The comparison is made for
      ;; a term held under the size-order rule, so it needs that rule on (*USE-SIZE-ORDER*,
      ;; which is off by default since 7 December 2026).
      (check-equal :with-laws *compare-own-level*)
      (let* ((*use-laws* t) (*use-size-order* t) (compared (solve)))
        (check-equal :underdetermined (outcome-status compared))
        (check-equal '(t5-neg (t5-low xs)) (sexp (outcome-program compared)))
        (check-equal '(t5-abs (t5-low xs)) (sexp (outcome-rival compared)))
        (check (find-if (lambda (note) (search "own size (3 nodes) was compared: a rival is on record" note))
                        (outcome-notes compared)))
        ;; without the comparison the term is accepted once the smaller terms are ruled out,
        ;; and its rival is not met
        (let* ((*compare-own-level* nil) (plain (solve)))
          (check-equal :solved (outcome-status plain))
          (check-equal '(t5-neg (t5-low xs)) (sexp (outcome-program plain)))
          (check (null (outcome-rival plain)))
          ;; the comparison is allowed the work that the term took to find, and no more
          (check (< (outcome-work plain) (outcome-work compared) (* 2 (outcome-work plain)))))
        ;; and with no work allowed the term is accepted as it is without the comparison
        (let* ((*confirm-ratio* 0) (unpaid (solve)))
          (check-equal :solved (outcome-status unpaid))
          (check-equal '(t5-neg (t5-low xs)) (sexp (outcome-program unpaid)))
          (check (null (outcome-rival unpaid))))))))

(deftest test-a-term-from-a-law-is-sized-by-the-law
  (let ((term (parse-term '(/ (- x1 x0) x0) '((x0 . :int) (x1 . :int)))))
    ;; the size-order rule reads the size that a fit carries, and the term's own otherwise
    (check-equal 5 (rule-size (make-fit :term term :strict t)))
    (check-equal 3 (rule-size (make-fit :term term :strict t :size 3)))
    (check-equal 5 (term-size term) "the term itself has the size it had")))

(deftest test-unified-symmetry-catalog-and-search-couplings
  (with-fresh-library
    (define-function 'sym-imax '(a b) '(:int :int) '(if (< a b) b a))
    (define-function 'sym-inc '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (+ (at s i) 1))))
    (define-function 'sym-dec '(s) (list (seq-of :int)) '(tabulate (length s) (lambda (i) (- (at s i) 1))))
    (define-function 'sym-sum '(s) (list (seq-of :int)) '(fold 0 (lambda (a e) (+ a e)) s))
    (define-function 'sym-cat '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (+ (length a) (length b)) (lambda (i) (try (at a i) (at b (- i (length a)))))))
    (define-function 'sym-zadd '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (if (< (length b) (length a)) (length b) (length a))
                 (lambda (i) (+ (at a i) (at b i)))))
    (define-function 'sym-asym-mul '(a b) (list (seq-of :int) (seq-of :int))
      '(tabulate (length a) (lambda (i) (* (at a i) (at b i)))))
    (let* ((*library* '(sym-imax sym-inc sym-dec sym-sum sym-cat sym-zadd sym-asym-mul))
           (cat (scope-sym-catalog))
           (comm (sym-catalog-comm-ops cat))
           (idem (sym-catalog-idem-ops cat))
           (diag (sym-catalog-diag-ops cat))
           (kr (sym-catalog-kr-classes cat)))
      ;; 1. Algebraic binary symmetry & Krohn-Rhodes classification from operator tables
      (check (gethash (find-op '+ '(:int :int)) comm))
      (check (gethash (find-op '* '(:int :int)) comm))
      (check (gethash (find-op '= '(:int :int)) comm))
      (check (gethash (find-op 'sym-imax '(:int :int)) comm))
      (check (gethash (find-op 'sym-zadd (list (seq-of :int) (seq-of :int))) comm))
      (check (not (gethash (find-op '- '(:int :int)) comm)))
      (check (not (gethash (find-op '< '(:int :int)) comm)))
      ;; Unequal-length fault asymmetry is caught immediately on sym-asym-mul
      (check (not (gethash (find-op 'sym-asym-mul (list (seq-of :int) (seq-of :int))) comm)))
      (check (gethash (find-op 'sym-imax '(:int :int)) idem))
      (check-equal '(:int . 0) (gethash (find-op '- '(:int :int)) diag))
      (check-equal '(:bool . t) (gethash (find-op '= '(:int :int)) diag))
      (check-equal '(:bool . nil) (gethash (find-op '< '(:int :int)) diag))
      (check-equal :group (gethash 'sym-inc kr))
      (check-equal :prefix-quotient (gethash 'sym-zadd kr))
      (check-equal :reset (gethash 'sym-sum kr))
      ;; Verified sequence->int homomorphisms discovered automatically
      (check (find-if (lambda (a) (and (eq 'sym-cat (getf a :op1)) (eq '+ (getf a :op2))))
                      (sym-catalog-analogies cat)))
      ;; 2. Self-initializing gated conservation solves *conserved-rows* with *law-solvers* = '(),
      ;;    while spending 0 :law cells on a 1-input sequence task with an empty library.
      (let* ((*library* '()) (*solvers* '()) (*law-solvers* '())
             (ctask (read-task 'auto-conserved '((x0 :int) (x1 :int)) :int *conserved-rows*))
             (cout (solve-task ctask :budget 300000)))
        (check-equal :solved (outcome-status cout))
        (check-equal '(/ (- 12 x1) x0) (term->sexp (outcome-program cout)))
        (let* ((stask (read-task 'no-law-tax '((xs (:seq :int))) '(:seq :int)
                                 '((((1 2 3)) (2 3 4)) (((-1 0)) (0 1)) (((5)) (6)))))
               (sout (solve-task stask :budget 200000)))
          (check-equal :solved (outcome-status sout))
          (check-equal 0 (ledger-count (kernel-last-ledger *kernel*) :law))))
      ;; 3. Pre-evaluation commutative + diagonal orbit quotienting reduces candidates/work
      (let* ((*library* '(sym-imax))
             (atask (read-task 'orbit-arith '((x0 :int) (x1 :int) (x2 :int)) :int
                               '(((2 3 5) 31) ((-1 4 2) 13) ((3 -2 6) 17) ((0 5 1) 6)
                                 ((4 1 -3) 13) ((-2 -3 4) 22))))
             (w-off (let ((*use-symmetry* nil)) (outcome-work (solve-task atask :budget 180000))))
             (w-on (let ((*use-symmetry* t)) (outcome-work (solve-task atask :budget 180000)))))
        (check (< w-on w-off)))
      ;; 4. Wreath row x leaf-permutation memoization hits across both row & argument permutations
      (clrhash (kernel-problem-memo *kernel*))
      (let* ((*library* '()) (*use-problem-memo* t)
             (rows1 '(((4 1) 11) ((2 5) 1) ((-1 3) -6) ((5 -2) 17) ((0 4) -4) ((3 2) 7)))
             (rows2 '(((5 2) 1) ((-2 5) 17) ((2 3) 7) ((1 4) 11) ((4 0) -4) ((3 -1) -6)))
             (t1 (read-task 'memo-ab '((a :int) (b :int)) :int rows1))
             (t2 (read-task 'memo-ba '((u :int) (v :int)) :int rows2))
             (o1 (solve-task t1 :budget 200000))
             (o2 (solve-task t2 :budget 200000)))
        (check-equal :solved (outcome-status o1))
        (check-equal :solved (outcome-status o2))
        (check (< (outcome-search-work o2) 500))
        (check-equal 23 (run-on (outcome-program o2) t2 7 10))))))
