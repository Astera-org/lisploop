(in-package #:lisploop2)

;;; Contract tests for docs/reflection_datasets/extensions.lisp.

(deftest test-two-mode-correction-bits-kraft-and-sequence-locality
  (let* ((have (vector (vector 10 20 30 40 50)
                       (vector 1 2 3 4 5)
                       (vector -3 0 8 9)
                       (vector 7 7 7 7 7)))
         ;; One single cell changed by +1 in row 0, pos 0
         (one-cell (vector (vector 11 20 30 40 50)
                           (vector 1 2 3 4 5)
                           (vector -3 0 8 9)
                           (vector 7 7 7 7 7)))
         ;; Dense +1 delta across every cell of every row
         (all-plus1 (vector (vector 11 21 31 41 51)
                            (vector 2 3 4 5 6)
                            (vector -2 1 9 10)
                            (vector 8 8 8 8 8)))
         (old-sparse (let ((*two-mode-residuals* nil))
                       (correction-bits one-cell have '(:seq :int))))
         (new-sparse (two-mode-correction-bits one-cell have '(:seq :int)))
         (old-dense (let ((*two-mode-residuals* nil))
                      (correction-bits all-plus1 have '(:seq :int))))
         (new-dense (two-mode-correction-bits all-plus1 have '(:seq :int))))
    ;; Exact equality costs 1 bit
    (check-equal 1 (two-mode-correction-bits have have '(:seq :int)))
    ;; Single-cell sequence error is strictly cheaper than rewriting the whole vector
    (check (< new-sparse old-sparse))
    ;; Dense +1 offset across all cells is strictly cheaper than sparse row-by-row vector rewrites
    (check (< new-dense old-dense))
    ;; Exhaustive Kraft inequality check over a finite domain of 2-row (:gf 3) -> :intdeltas:
    ;; For any fixed have = #(0 0), sum_{y in [-8..8]^2} 2^{-two-mode-correction-bits(y, have, :int)} <= 1
    (let ((base #(0 0)) (kraft-sum 0d0))
      (loop for a from -8 to 8
            do (loop for b from -8 to 8
                     for y = (vector a b)
                     for l = (two-mode-correction-bits y base :int)
                     do (incf kraft-sum (expt 2d0 (- l)))))
      (check (<= kraft-sum 1.0000001d0)))))

(deftest test-bounded-residual-mdl-recovers-under-single-cell-noise
  (with-fresh-library
    (define-function 't-inc-all '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (+ (at x0 i) 1))))
    (define-function 't-rev '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (at x0 (- (length x0) (+ i 1))))))
    (let* ((*library* '(t-inc-all t-rev))
           ;; Truth is (t-rev (t-inc-all xs)), with row 2's first output cell corrupted by +1 (9 -> 10)
           (rows '((((1 2 3 4)) (5 4 3 2))
                   (((0 -2 5)) (6 -1 1))
                   (((-3 1 8)) (10 2 -2))
                   (((7 0 2 9 1)) (2 10 3 1 8))
                   (((4 4 1)) (2 5 5))
                   (((-5 -1 0 3)) (4 1 0 -4))
                   (((6 2 9 4)) (5 10 3 7))
                   (((2 -4 6 1)) (2 7 -3 3))))
           (task (read-task 'noisy-rev-inc '((xs (:seq :int))) '(:seq :int) rows)))
      ;; Default 0-exception search fails to find the 3-node truth
      (let ((plain (let ((*residual-mdl* nil)) (solve-task task :budget 500000))))
        (check (not (member (and (outcome-program plain) (term->sexp (outcome-program plain)))
                            '((t-rev (t-inc-all xs)) (t-inc-all (t-rev xs))) :test #'equal))))
      ;; With *residual-mdl* enabled, exact truth is recovered and verified on clean input
      (let* ((*residual-mdl* t)
             (robust (solve-task task :budget 500000))
             (prog (outcome-program robust)))
        (check-equal :solved (outcome-status robust))
        (check (member (and prog (term->sexp prog))
                       '((t-rev (t-inc-all xs)) (t-inc-all (t-rev xs))) :test #'equal))
        (check-equal #(4 3 2) (run-on prog task #(1 2 3)))))))

(deftest test-prefix-quotient-reorientation-discovers-zip-add-inverse
  (with-fresh-library
    (define-function 't-neg-all '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (- 0 (at x0 i)))))
    (define-function 't-zip-sub '(x0 x1) (list (seq-of :int) (seq-of :int))
      '(tabulate (if (< (length x1) (length x0)) (length x1) (length x0))
                 (lambda (i) (- (at x0 i) (at x1 i)))))
    (define-function 't-zip-add '(x0 x1) (list (seq-of :int) (seq-of :int))
      '(t-zip-sub x0 (t-neg-all x1)))
    (define-function 't-rev '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (at x0 (- (length x0) (+ i 1))))))
    (define-function 't-inc-all '(x0) (list (seq-of :int))
      '(tabulate (length x0) (lambda (i) (+ (at x0 i) 1))))
    (clrhash *scope-solver-cache*)
    (let* ((*library* '(t-neg-all t-zip-sub t-zip-add t-rev t-inc-all))
           (qsolvers (active-qsolvers)))
      ;; Prefix-quotient reorientation must discover a :prefix solver for t-zip-add
      (check (find-if (lambda (q) (and (eq :prefix (qsolver-kind q))
                                       (eq 't-zip-add (qsolver-op q))))
                      qsolvers))
      ;; And solve a truncating zip_add task where |xs| != |ys| across rows
      (let* ((*use-prefix-inverses* t)
             (rows '((((1 2 3 4) (10 20)) (15 24))
                     (((5 0 -1) (2 3 4 9)) (2 4 10))
                     (((2 8) (1 1 1 1)) (10 4))
                     (((-3 4 2 1) (5 -2 0)) (7 1 5))
                     (((0 1 2) (9 8)) (12 10))
                     (((7 3 1 0 2) (4 5 6)) (7 6 8))))
             (task (read-task 'trunc-zip '((xs (:seq :int)) (ys (:seq :int))) '(:seq :int) rows))
             (out (solve-task task :budget 1000000)))
        (check-equal :solved (outcome-status out))
        (check-equal #(14 23) (run-on (outcome-program out) task #(1 2 3) #(10 20)))))))

(deftest test-staged-residual-breaks-past-max-size
  (with-fresh-library
    (let* ((*grammar* '(+ - *))
           (*max-size* 8)
           ;; x0^3 + x1^3 + x2 = (+ (+ (* x0 (* x0 x0)) (* x1 (* x1 x1))) x2) -> 13 nodes (> *max-size* = 8!)
           ;; Dominant x0^3 has 5 nodes (<= 7), residual x1^3 + x2 has 7 nodes (<= 8)!
           (rows (loop for (a b c) in '((5 1 0) (6 -1 1) (-5 2 -1) (7 0 2) (-6 1 -2)
                                        (4 -2 1) (8 1 0) (-7 2 1) (3 1 -1) (-4 0 2))
                       collect (list (list a b c) (+ (* a a a) (* b b b) c))))
           (task (read-task 'cubic-plus-res '((x0 :int) (x1 :int) (x2 :int)) :int rows)))
      (let ((plain (let ((*use-staged-residuals* nil)) (solve-task task :budget 500000))))
        (check-equal :unsolved (outcome-status plain)))
      (let* ((*use-staged-residuals* t)
             (staged (solve-task task :budget 1500000)))
        (check-equal :solved (outcome-status staged))
        (check (> (nodes (term-size (outcome-program staged))) 8))
        (check-equal (+ (* 9 9 9) (* -3 -3 -3) 4)
                     (run-on (outcome-program staged) task 9 -3 4))))))
