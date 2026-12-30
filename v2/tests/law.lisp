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

(deftest test-structural-induction-and-equational-proofs
  ;; Structural induction & equational theorem prover over infinite domains (:INT, :SEQ, :FN):
  ;;   1. Proves Stage-0 polymorphic functor laws from scratch (no :FUNCTOR-AXIOM stamp) and chains them.
  ;;   2. Proves quantified Peano arithmetic shortcuts (Gauss sum, sum of odd numbers = n^2, ring laws).
  ;;   3. Proves Snoc sequence / HOF fusion, homomorphisms, cat/fold laws, filter-count fusion, & rev laws.
  ;;   4. Rejects unguarded/false/partial conjectures, preserves :TESTED fallback, & lapses on redefinition.
  (with-fresh-library
    (let ((*kernel* (fresh-kernel)) (*library* '()))
      ;; Clear any inherited simp rules so Stage-0 functor proofs run strictly from scratch!
      (clrhash (kernel-simp-rules *kernel*))
      (clrhash (kernel-reflect-rules *kernel*))
      ;; 1. Stage-0 polymorphic functor laws proved by Peano & Snoc induction, then chained
      (let* ((*rigid-type-vars* '(?t0 ?t1))
             (n (var 'n :int)) (f (var 'f '(:fn (:int) ?t0)))
             (g-nn (app '< (const -1 :int) n))
             (l-tab (make-law (app 'length (app 'tabulate n f)) n :observed g-nn))
             (init (var 'init '?t0)) (step (var 'step '(:fn (?t0 ?t1) ?t0))) (xs (var 'xs '(:seq ?t1)))
             (l-scan (make-law (app 'length (app 'scan init step xs)) (app 'length xs) :observed)))
        ;; Unguarded TABULATE length MUST NOT be certified (n = -1 faults)
        (check-equal :undecided (certify-law (make-law (app 'length (app 'tabulate n f)) n :observed)))
        ;; Guarded (< -1 n) TABULATE length IS proved by Peano natural induction
        (multiple-value-bind (v1 w1) (certify-law l-tab)
          (check-equal :certified v1)
          (check-equal :structural-induction (certificate-method (law-certificate l-tab)))
          (check-equal :nat-induction (getf w1 :method))
          (check (current-law-p l-tab)))
        ;; SCAN length IS proved by Snoc sequence induction
        (multiple-value-bind (v2 w2) (certify-law l-scan)
          (check-equal :certified v2)
          (check-equal :structural-induction (certificate-method (law-certificate l-scan)))
          (check-equal :snoc-induction (getf w2 :method))
          (check (current-law-p l-scan)))
        ;; Register both certified laws and chain them on LENGTH(SCAN(INIT, STEP, TABULATE(N, F))) = N
        (check (register-simp-law l-tab))
        (check (register-simp-law l-scan))
        (let* ((f2 (var 'f2 '(:fn (:int) ?t1)))
               (l-chain (make-law (app 'length (app 'scan init step (app 'tabulate n f2))) n :observed g-nn)))
          (check-equal :certified (certify-law l-chain))
          (check-equal :equational-proof (certificate-method (law-certificate l-chain)))))
      ;; 2. Quantified Peano arithmetic: Gauss's sum, sum of odd numbers = n^2, integer ring laws
      (let* ((env '((n . :int) (a . :int) (b . :int) (c . :int)))
             (g-nn (parse-term '(< -1 n) env :bool))
             (l-gauss (make-law
                       (parse-term '(* 2 (fold 0 (lambda (acc i) (+ acc i)) (tabulate n (lambda (i) i)))) env :int)
                       (parse-term '(* n (- n 1)) env :int)
                       :observed g-nn))
             (l-odds (make-law
                      (parse-term '(fold 0 (lambda (acc i) (+ acc (+ (* 2 i) 1))) (tabulate n (lambda (i) i))) env :int)
                      (parse-term '(* n n) env :int)
                      :observed g-nn))
             (l-dist (make-law (parse-term '(* a (+ b c)) env :int)
                               (parse-term '(+ (* a b) (* a c)) env :int)))
             (l-false (make-law (parse-term '(* n n) env :int)
                                (parse-term '(* 2 n) env :int)
                                :observed g-nn))
             (l-div (make-law (parse-term '(* (/ a 0) 0) env :int)
                              (parse-term '0 env :int))))
        (multiple-value-bind (vg wg) (certify-law l-gauss)
          (check-equal :certified vg "Gauss's sum failed Peano induction")
          (check-equal :nat-induction (getf wg :method)))
        (multiple-value-bind (vo wo) (certify-law l-odds)
          (check-equal :certified vo "Sum of odd numbers = n^2 failed Peano induction")
          (check-equal :nat-induction (getf wo :method)))
        (check-equal :certified (certify-law l-dist))
        (check-equal :equational-proof (certificate-method (law-certificate l-dist)))
        (check-equal :undecided (certify-law l-false))
        (check-equal :undecided (certify-law l-div)))
      ;; 3. Sequence / HOF fusion, homomorphisms, cat/fold laws, filter-count fusion, & rev laws
      (define-function 'ind_map '(f xs) '((:fn (:int) :int) (:seq :int))
        '(tabulate (length xs) (lambda (i) (call f (at xs i)))))
      (define-function 'ind_sum '(xs) '((:seq :int))
        '(fold 0 (lambda (a x) (+ a x)) xs))
      (define-function 'ind_inc '(xs) '((:seq :int))
        '(tabulate (length xs) (lambda (i) (+ (at xs i) 1))))
      (define-function 'ind_dbl '(xs) '((:seq :int))
        '(tabulate (length xs) (lambda (i) (* 2 (at xs i)))))
      (define-function 'ind_cat '(a b) '((:seq :int) (:seq :int))
        '(tabulate (+ (length a) (length b)) (lambda (i) (try (at a i) (at b (- i (length a)))))))
      (define-function 'ind_rev '(xs) '((:seq :int))
        '(tabulate (length xs) (lambda (i) (at xs (- (- (length xs) 1) i)))))
      (define-function 'ind_filter '(p xs) '((:fn (:int) :bool) (:seq :int))
        '(tabulate (length (where (length xs) (lambda (i) (call p (at xs i)))))
           (lambda (k) (at xs (at (where (length xs) (lambda (i) (call p (at xs i)))) k)))))
      (let* ((*library* '(ind_map ind_sum ind_inc ind_dbl ind_cat ind_rev ind_filter))
             (env '((xs . (:seq :int)) (a . (:seq :int)) (b . (:seq :int))
                    (init . :int) (f . (:fn (:int) :int)) (g . (:fn (:int) :int))
                    (p . (:fn (:int) :bool)) (step . (:fn (:int :int) :int))))
             (l-len-fold (make-law (parse-term '(fold 0 (lambda (acc x) (+ acc 1)) xs) env :int)
                                   (parse-term '(length xs) env :int)))
             (l-map-fuse (make-law (parse-term '(ind_map f (ind_map g xs)) env '(:seq :int))
                                   (parse-term '(ind_map (lambda (u) (call f (call g u))) xs) env '(:seq :int))))
             (l-fold-map (make-law (parse-term '(fold init step (ind_map f xs)) env :int)
                                   (parse-term '(fold init (lambda (acc x) (call step acc (call f x))) xs) env :int)))
             (l-sum-inc  (make-law (parse-term '(ind_sum (ind_inc xs)) env :int)
                                   (parse-term '(+ (ind_sum xs) (length xs)) env :int)))
             (l-sum-dbl  (make-law (parse-term '(ind_sum (ind_dbl xs)) env :int)
                                   (parse-term '(* 2 (ind_sum xs)) env :int)))
             (l-sum-cat  (make-law (parse-term '(ind_sum (ind_cat a b)) env :int)
                                   (parse-term '(+ (ind_sum a) (ind_sum b)) env :int)))
             (l-fold-cat (make-law (parse-term '(fold init step (ind_cat a b)) env :int)
                                   (parse-term '(fold (fold init step a) step b) env :int)))
             (l-cnt-fuse (make-law (parse-term '(length (ind_filter p xs)) env :int)
                                   (parse-term '(fold 0 (lambda (acc x) (if (call p x) (+ acc 1) acc)) xs) env :int)))
             (l-acc-shft (make-law (parse-term '(fold init (lambda (acc x) (+ acc x)) xs) env :int)
                                   (parse-term '(+ init (fold 0 (lambda (acc x) (+ acc x)) xs)) env :int)))
             (l-rev-inv  (make-law (parse-term '(ind_rev (ind_rev xs)) env '(:seq :int))
                                   (parse-term 'xs env '(:seq :int))))
             (l-map-rev  (make-law (parse-term '(ind_map f (ind_rev xs)) env '(:seq :int))
                                   (parse-term '(ind_rev (ind_map f xs)) env '(:seq :int))))
             (l-bad-inc  (make-law (parse-term '(ind_sum (ind_inc xs)) env :int)
                                   (parse-term '(ind_sum xs) env :int))))
        (dolist (pair (list (cons "len-fold" l-len-fold)
                            (cons "map-fusion" l-map-fuse)
                            (cons "fold-map-fusion" l-fold-map)
                            (cons "sum-inc" l-sum-inc)
                            (cons "sum-dbl" l-sum-dbl)
                            (cons "sum-cat" l-sum-cat)
                            (cons "fold-cat" l-fold-cat)
                            (cons "count-where-fusion" l-cnt-fuse)
                            (cons "acc-shift" l-acc-shft)
                            (cons "rev-involution" l-rev-inv)
                            (cons "map-rev-naturality" l-map-rev)))
          (check-equal :certified (certify-law (cdr pair))
                       (format nil "Structural induction failed to prove ~a" (car pair)))
          (check (current-law-p (cdr pair))))
        (check-equal :undecided (certify-law l-bad-inc))
        ;; 4. REGISTER-REFLECT-LAW auto-upgrades a :TESTED provable law to :CERTIFIED
        (let ((l-up (make-law (parse-term '(ind_rev (ind_rev xs)) env '(:seq :int))
                              (parse-term 'xs env '(:seq :int)) :tested)))
          (setf (law-certificate l-up) (apply #'attest :tested :experiment (law-statement l-up)))
          (register-reflect-law l-up)
          (check-equal :certified (law-grade l-up))
          (check (current-law-p l-up)))
        ;; 5. Redefining IND_INC immediately lapses L-SUM-INC's inductive certificate!
        (define-function 'ind_inc '(xs) '((:seq :int))
          '(tabulate (length xs) (lambda (i) (+ (at xs i) 2))))
        (check (not (current-law-p l-sum-inc)))))))

(deftest test-bounded-horn-induction-and-scatter-order-by
  ;; Step A.1: bounded-index guards, SCATTER/ORDER_BY totality & reduction, and guarded Horn
  ;; implication proofs (PROVE-IMPLICATION-BY-INDUCTION), plus adversarial negative soundness checks.
  (let* ((*kernel* (fresh-kernel))
         (*library* '())
         (env '((xs . (:seq :int)) (ys . (:seq :int)) (i . :int) (j . :int) (v . :int)
                (fb . :int) (pad . :int) (a . :int) (b . :int)
                (f . (:fn (:int) :int)) (f2 . (:fn (:int :int) :int)) (p . (:fn (:int) :bool)))))
    ;; 1. Bounded-index equational proofs + SCATTER + ORDER_BY
    (dolist (spec
             (list
              (list :certified '(at (map f xs) i) '(call f (at xs i)) '(both (< -1 i) (< i (length xs))))
              (list :undecided '(at (map f xs) i) '(call f (at xs i)) nil)
              (list :certified '(length (tabulate (length xs) (lambda (v0) (call f2 (at xs v0) (at ys v0)))))
                    '(length xs) '(= false (< (length ys) (length xs))))
              (list :undecided '(length (tabulate (length xs) (lambda (v0) (call f2 (at xs v0) (at ys v0)))))
                    '(length xs) nil)
              (list :certified '(length (set_at xs i v)) '(length xs) '(both (< -1 i) (< i (length xs))))
              (list :undecided '(length (set_at xs i v)) '(length xs) nil)
              (list :certified '(at (set_at xs i v) i) 'v '(both (< -1 i) (< i (length xs))))
              (list :certified '(at (set_at xs i v) j) '(at xs j)
                    '(both (both (< -1 i) (< i (length xs)))
                           (both (both (< -1 j) (< j (length xs))) (= false (= i j)))))
              (list :certified '(length (update_at xs i f)) '(length xs) '(both (< -1 i) (< i (length xs))))
              (list :certified '(at (update_at xs i f) i) '(call f (at xs i)) '(both (< -1 i) (< i (length xs))))
              (list :certified '(length (order_by xs f)) '(length xs) nil)
              (list :certified '(fold false (lambda (acc x) (if (= x i) true acc)) (where (length xs) p))
                    '(call p i) '(both (< -1 i) (< i (length xs))))
              (list :certified '(fold false (lambda (acc x) (if (= x (at xs i)) true acc)) (filter p xs))
                    '(call p (at xs i)) '(both (< -1 i) (< i (length xs))))))
      (destructuring-bind (want l r g) spec
        (check-equal want (prove-equation-by-induction
                           (parse-term l env) (parse-term r env)
                           :guard (and g (parse-term g env :bool))))))
    ;; 2. Guarded Horn implications + adversarial negatives
    (dolist (spec
             (list
              (list :certified '(< (count_where p xs) 1) '(= (call p (at xs i)) false) '(both (< -1 i) (< i (length xs))))
              (list :certified '(= (count_where p xs) (length xs)) '(= (call p (at xs i)) true) '(both (< -1 i) (< i (length xs))))
              (list :undecided '(< (count_where p xs) 2) '(= (call p (at xs i)) false) '(both (< -1 i) (< i (length xs))))
              (list :certified '(< i (at (where (length xs) p) 0)) '(= (call p i) false)
                    '(both (< 0 (length (where (length xs) p))) (both (< -1 i) (< i (length xs)))))
              (list :certified '(= i (at (where (length xs) p) 0)) '(= (call p i) true)
                    '(both (< 0 (length (where (length xs) p))) (both (< -1 i) (< i (length xs)))))
              (list :certified '(< i (try (at (where (length xs) p) 0) fb)) '(= (call p i) false)
                    '(both (< -1 i) (< i (length xs))))
              (list :certified '(< (try (at (where (length xs) p) 0) fb) 0) '(= (call p i) false)
                    '(both (< -1 i) (< i (length xs))))
              (list :certified '(if (= i (try (at (where (length xs) p) 0) fb))
                                    (= false (= fb (try (at (where (length xs) p) 0) fb))) false)
                    '(= (call p i) true) '(both (< -1 i) (< i (length xs))))
              (list :certified '(< (fold fb (lambda (v0 v1) v1) (where (length xs) p)) i) '(= (call p i) false)
                    '(both (< -1 i) (< i (length xs))))
              (list :certified '(= false (< (fold fb (lambda (v0 v1) v1) (where (length xs) p)) (length xs)))
                    '(= (call p i) false) '(both (< -1 i) (< i (length xs))))
              (list :certified '(if (= i (fold fb (lambda (v0 v1) v1) (where (length xs) p)))
                                    (= false (= fb (fold fb (lambda (v0 v1) v1) (where (length xs) p)))) false)
                    '(= (call p i) true) '(both (< -1 i) (< i (length xs))))
              (list :certified '(= false (= pad (at (tabulate (length xs) (lambda (v0) (try (at xs (call f v0)) pad))) i)))
                    '(both (both (< -1 (call f i)) (< (call f i) (length xs)))
                           (= (at xs (call f i)) (at (tabulate (length xs) (lambda (v0) (try (at xs (call f v0)) pad))) i)))
                    '(both (< -1 i) (< i (length xs))))
              (list :certified '(< (if (= b (min_by f a b)) 0 1) (if (= a (min_by f a b)) 0 1))
                    '(= false (< (call f a) (call f b))) '(= false (= a b)))
              (list :certified '(< 0 (if (= a (min_by f a b)) 0 1))
                    '(< (call f b) (call f a)) '(= false (= a b)))
              (list :undecided '(< (if (= a (min_by f a b)) 0 1) (if (= b (min_by f a b)) 0 1))
                    '(< (call f a) (call f b)) '(= false (= a b)))))
      (destructuring-bind (want ant cons g) spec
        (check-equal want (prove-implication-by-induction
                           (parse-term ant env :bool) (parse-term cons env :bool)
                           :guard (and g (parse-term g env :bool))))))))
