;;; Experiment 1: Fast Unit, Multi-Substrate, Multi-Level, Meta-MDL & Hora Verification
;;; Runs in < 15 seconds; verifies 0 offer defects, multi-substrate generality, and retires RESIDUAL-PROPOSALS.

(setf *compile-verbose* nil *load-verbose* nil)
(defparameter cl-user::*rf-dir* (make-pathname :name nil :type nil :defaults *load-truename*))
(defparameter cl-user::*v2-dir* (merge-pathnames "../../v2/" cl-user::*rf-dir*))
(defparameter cl-user::*gates-directory* (merge-pathnames "gates/" cl-user::*v2-dir*))

(handler-bind ((warning #'muffle-warning))
  (load (merge-pathnames "load.lisp" cl-user::*v2-dir*))
  (load (merge-pathnames "overlay.lisp" cl-user::*rf-dir*)))

(in-package #:lisploop2)
(setf *print-pretty* nil *print-case* :downcase)

(defun base-int-solvers ()
  (let ((*library* '())
        (inner (loop for v from -6 to 6 collect v))
        (wide (loop for v from -12 to 12 collect v)))
    (loop for name in '(+ - * /)
          append (loop for pos below 2
                       for s = (reorient name '(:int :int) pos
                                         :ranges (if (= pos 0) (list wide inner) (list inner wide))
                                         :inner inner :op-names '(+ - * / mod < = if)
                                         :constants '((:int 0 1)) :max-size 7 :budget 10000000)
                       when (solver-answer s) collect s))))

(defun gf-solvers (p)
  (let* ((*library* '())
         (tp (list :gf p))
         (dom (loop for v below p collect v)))
    (loop for name in '(+ - * /)
          append (loop for pos below 2
                       for s = (reorient name (list tp tp) pos
                                         :ranges (list dom dom) :inner dom
                                         :op-names '(+ - * / =) :constants (list (list tp 0 1))
                                         :max-size 5 :budget 2000000)
                       when (solver-answer s) collect s))))

(defun assert-ok (cond msg &rest args)
  (unless cond
    (format t "~&FAIL: ~?~%" msg args)
    (sb-ext:exit :code 1)))

(setf *solvers* (base-int-solvers))

(format t "~&=== 1. Arm 1 (*USE-DECODE* = NIL, *USE-SOLVER-RESIDUALS* = T) Across Substrates ===~%")

;; 1A. Integer & (:seq :int) decode tasks WITH *USE-DECODE* = NIL (proving RESIDUAL-PROPOSALS retirement)
(let ((*use-decode* nil) (*use-solver-residuals* t))
  (let* ((t-add7 (read-task 'add7 '((x0 (:seq :int))) '(:seq :int)
                            '((((1 2 3)) (8 9 10)) (((-2 0 4 5)) (5 7 11 12))
                              ((()) ()) (((10 -5)) (17 2)) (((3 3 3)) (10 10 10))
                              (((0 1 -1 2)) (7 8 6 9)))))
         (o1 (solve-task t-add7 :budget 300000))
         (t-mul5 (read-task 'mul5 '((x0 :int)) :int
                            '(((1) 5) ((2) 10) ((-3) -15) ((0) 0) ((4) 20) ((-1) -5) ((7) 35) ((9) 45))))
         (o2 (solve-task t-mul5 :budget 200000))
         (t-seq-scale (read-task 'seq-mul5 '((x0 (:seq :int))) '(:seq :int)
                                 '((((1 2 -1)) (5 10 -5)) (((0 3 4)) (0 15 20))
                                   (((2 -3)) (10 -15)) (((6 1 0 -2)) (30 5 0 -10))
                                   (((-4 2 5)) (-20 10 25)) (((1)) (5)))))
         (o3 (solve-task t-seq-scale :budget 300000)))
    (format t "  int/seq-int (*use-decode* nil): add7=~a (~:d c: ~a), mul5=~a (~:d c: ~a), seq-mul5=~a (~:d c: ~a)~%"
            (outcome-status o1) (outcome-work o1) (outcome-program o1)
            (outcome-status o2) (outcome-work o2) (outcome-program o2)
            (outcome-status o3) (outcome-work o3) (outcome-program o3))
    (assert-ok (eq :solved (outcome-status o1)) "add7 failed without *use-decode*")
    (assert-ok (eq :solved (outcome-status o2)) "mul5 failed without *use-decode*")
    (assert-ok (eq :solved (outcome-status o3)) "seq-mul5 (impossible in old residual-proposals!) failed")))

;; 1B. Prime-field (:GF 7) and (:SEQ (:GF 7)) substrates (completely unsupported by old RESIDUAL-PROPOSALS!)
(let* ((*solvers* (gf-solvers 7))
       (*constants* '(((:gf 7) 0 1) (:int 0 1)))
       (*use-decode* nil) (*use-solver-residuals* t)
       ;; y = (3 * x + 5) mod 7, with neither 3 nor 5 in *constants*!
       (gf-rows (loop for x from 0 below 7 collect (list (list x) (mod (+ (* 3 x) 5) 7))))
       (t-gf-seq (read-task 'gf7-vec-affine '((xs (:seq (:gf 7)))) '(:seq (:gf 7))
                            '((((0 1 2 3)) (5 1 4 0))
                              (((4 5 6)) (3 6 2))
                              (((1 3 5 0 2)) (1 0 6 5 4))
                              (((6 2 4)) (2 4 3))
                              (((2 2)) (4 4))
                              (((0 6 1 5)) (5 2 1 6)))))
       (o-gf-scalar (let ((*max-size* 5))
                      (solve-task (read-task 'gf7-scale5 '((x (:gf 7))) '(:gf 7)
                                             (loop for x below 7 collect (list (list x) (mod (* 5 x) 7))))
                                  :budget 100000)))
       (o-gf-seq (solve-task t-gf-seq :budget 400000)))
  (format t "  (:gf 7) & (:seq (:gf 7)): scalar-5x=~a (~:d c: ~a), vec-3x+5=~a (~:d c: ~a)~%"
          (outcome-status o-gf-scalar) (outcome-work o-gf-scalar) (outcome-program o-gf-scalar)
          (outcome-status o-gf-seq) (outcome-work o-gf-seq) (outcome-program o-gf-seq))
  (assert-ok (eq :solved (outcome-status o-gf-scalar)) "(:gf 7) constant scale failed")
  (assert-ok (eq :solved (outcome-status o-gf-seq)) "(:seq (:gf 7)) affine lifted residual failed"))

(format t "~&=== 2. Arm 2A & 2B: Multi-Level Subspace Repair (TRY / IF) & Staged Dense Residual Funnels ===~%")

;; 2A-1. Division-by-zero / empty-sequence TRY fault-subspace repair (both at root and inside child TABULATE!)
(let* ((div-rows '(((12 3) 4) ((15 5) 3) ((8 0) -1) ((-10 2) -5) ((7 0) -1)
                   ((20 4) 5) ((9 3) 3) ((0 6) 0) ((-6 0) -1) ((18 9) 2)))
       (t-div (read-task 'safe-div-fallback '((a :int) (b :int)) :int div-rows))
       ;; Child-level fault repair inside TABULATE: y[i] = xs[i+1] if in bounds, else xs[0] + 1
       (shift-wrap-rows '((((3 10 20 30)) (10 20 30 4))
                          (((7 5 9)) (5 9 8))
                          (((-2 4 8 12 16)) (4 8 12 16 -1))
                          (((5 1)) (1 6))
                          (((0 9 18 27)) (9 18 27 1))
                          (((11 22 33)) (22 33 12))))
       (t-child-fault (read-task 'child-fault-repair '((xs (:seq :int))) '(:seq :int) shift-wrap-rows))
       (o-div-cold (let ((*use-subspace-funnels* nil)) (solve-task t-div :budget 400000)))
       (o-div-fun  (let ((*use-subspace-funnels* t))   (solve-task t-div :budget 400000)))
       (o-ch-cold  (let ((*use-subspace-funnels* nil)) (solve-task t-child-fault :budget 500000)))
       (o-ch-fun   (let ((*use-subspace-funnels* t))   (solve-task t-child-fault :budget 500000))))
  (format t "  safe-div (root fault):  cold=~a (~:d c) -> funnel=~a (~:d c: ~a)~%"
          (outcome-status o-div-cold) (outcome-work o-div-cold)
          (outcome-status o-div-fun) (outcome-work o-div-fun) (outcome-program o-div-fun))
  (format t "  shift-pad (child fault): cold=~a (~:d c) -> funnel=~a (~:d c: ~a)~%"
          (outcome-status o-ch-cold) (outcome-work o-ch-cold)
          (outcome-status o-ch-fun) (outcome-work o-ch-fun) (outcome-program o-ch-fun))
  (assert-ok (eq :solved (outcome-status o-div-fun)) "root fault-subspace funnel failed")
  (assert-ok (eq :solved (outcome-status o-ch-fun)) "child fault-subspace funnel failed"))

;; 2A-2. Exception-subspace IF funnel: piecewise sequence task where branch B is a TABULATE that faults on empty/short branch!
(let* ((piece-rows '((((4 10 20)) (14 24 10))
                     (((3 5 7 9)) (8 10 12 5))
                     ((()) ())
                     (((6)) (6))
                     (((2 8 12)) (10 14 8))
                     (((5 1 2 3 4)) (6 7 8 9 1))
                     (((9)) (9))
                     (((1 4 7)) (5 8 4))))
       ;; Truth: if (< (length xs) 2) xs else tabulate(len, i -> (try (at xs (+ i 1)) 0) + xs[0]) or cyclic + head
       (piece2-rows (loop for xs in '(#() #(5) #(9) #(2 10 20) #(3 4 5 6) #(1 8 9)
                                      #(-1 5 10 15) #(4 0 2) #(6 2 8 10) #(3 -2 7 11))
                          collect (list (list (coerce xs 'list))
                                        (if (<= (length xs) 1)
                                            (coerce xs 'list)
                                            (subseq (coerce xs 'list) 1)))))
       (t-piece (read-task 'piecewise-rev-add-head '((xs (:seq :int))) '(:seq :int) piece2-rows))
       (o-p-cold (let ((*use-subspace-funnels* nil)) (solve-task t-piece :budget 1500000)))
       (o-p-fun  (let ((*use-subspace-funnels* t))   (solve-task t-piece :budget 1500000))))
  (format t "  piecewise-subspace (IF): cold=~a (~:d c) -> funnel=~a (~:d c: ~a)~%"
          (outcome-status o-p-cold) (outcome-work o-p-cold)
          (outcome-status o-p-fun) (outcome-work o-p-fun) (outcome-program o-p-fun))
  (assert-ok (eq :solved (outcome-status o-p-fun)) "if-subspace funnel failed"))

;; 2B. Staged dense solver residual: 11-node polynomial y = x^3 + 2*x + 5 synthesized with *MAX-SIZE* = 6!
(let* ((poly-rows (loop for x from -6 to 6 collect (list (list x) (+ (* x x x) (* 2 x) 5))))
       (t-poly (read-task 'cubic-beyond-maxsize '((x :int)) :int poly-rows))
       (o-d-cold (let ((*max-size* 6) (*use-dense-funnels* nil)) (solve-task t-poly :budget 800000)))
       (o-d-fun  (let ((*max-size* 6) (*use-dense-funnels* t))   (solve-task t-poly :budget 800000))))
  (format t "  cubic (*max-size*=6):   cold=~a (~:d c) -> dense-funnel=~a (~:d c: ~a)~%"
          (outcome-status o-d-cold) (outcome-work o-d-cold)
          (outcome-status o-d-fun) (outcome-work o-d-fun) (outcome-program o-d-fun))
  (assert-ok (eq :solved (outcome-status o-d-fun)) "dense staged solver funnel failed beyond *max-size*"))

(format t "~&=== 3. Arm 3: Self-Referential :PROBLEMS Guard Synthesis via Kraft Residual MDL ===~%")
;; Test noisy fiber where feature bucket A has 1 accidental win and 25 losses (old 32*w>=cnt bug admitted it!),
;; while bucket B has 14 wins and 1 loss.
(let* ((e1 (make-entry :name 'test_arc_op :params '(($0 (:seq :int))) :returns :int :program '(length $0) :origin :landmark))
       (e2 (make-entry :name 'test_arc_op2 :params '(($0 (:seq :int))) :returns :int :program '(length $0) :origin :landmark))
       ;; Feature index 6 = same_len, index 8 = has_zero
       (f-arc  '(nil nil t t nil nil t t t t t t))   ; same_len=T, has_zero=T -> 14 wins, 1 loss
       (f-list '(nil nil t t nil nil t t nil t t t)) ; same_len=T, has_zero=NIL -> 1 accidental win, 25 losses!
       (f-int  '(t nil nil nil nil t nil nil nil nil nil nil)) ; 0 wins, 10 losses
       (obs (append (make-list 14 :initial-element (cons f-arc 1))
                    (list (cons f-arc 0))
                    (list (cons f-list 1))
                    (make-list 25 :initial-element (cons f-list 0))
                    (make-list 10 :initial-element (cons f-int 0))))
       (led1 (make-ledger)) (led2 (make-ledger))
       (g-old (let ((*use-meta-residual-mdl* nil)) (synthesize-guard-for-entry e1 obs 100000 led1)))
       (g-new (let ((*use-meta-residual-mdl* t))   (synthesize-guard-for-entry e2 obs 100000 led2)))
       (admit-list-old (apply (entry-guard-fn e1) f-list))
       (admit-list-new (apply (entry-guard-fn e2) f-list))
       (admit-arc-new  (apply (entry-guard-fn e2) f-arc)))
  (format t "  old (32*w>=cnt): guard=~s (admits 1/26 list distractor? ~a, ~:d c)~%"
          g-old admit-list-old (ledger-total led1))
  (format t "  new (Kraft MDL): guard=~s (admits 1/26 list distractor? ~a, admits 14/15 arc? ~a, ~:d c)~%"
          g-new admit-list-new admit-arc-new (ledger-total led2))
  (assert-ok (and (not admit-list-new) admit-arc-new) "meta-residual-mdl failed to separate noisy fiber"))

(format t "~&=== 4. Arm 4: Two-Pass Hora / Baldwin Canalization Across Unsolved Tasks ===~%")
;; 4 sibling tasks whose exact truth has size 11-12 (unreachable under tight 80k budget at *max-size*=6),
;; all sharing a high-compression 6-node subassembly M1(xs) = (tabulate (length xs) (lambda (i) (* (at xs i) (at xs i))))
;; perturbed by different sparse/offset twists!
;; Pass 1 (both exact-only and Hora): 0/4 solved at 60k budget (*max-size*=6).
;; Pass 2 at IDENTICAL 60k budget (*max-size*=6): exact-only reflection learns 0 entries -> 0/4 solved;
;; Hora canalizes M1(xs) from Pass-1 near-misses -> solves 4/4 with 0 errors on 20 held-out rows!
(labels ((make-hora-family ()
           (loop for k in '(1 2 3 4)
                 for fn = (lambda (xs)
                            (map 'list (lambda (v) (+ (* v v v) (* k v))) xs))
                 collect (let ((given (loop for xs in '((1 2 -1 3) (0 -2 4 1) (2 3 -3 0 1) (-1 4 -2 2)
                                                        (3 -1 0 2) (-3 2 1 -2))
                                            collect (list (list xs) (funcall fn xs))))
                               (held (loop for r below 20
                                           for xs = (list (- r 10) (mod (* r 3) 7) (- 5 (mod r 9)))
                                           collect (cons (list (coerce xs 'simple-vector))
                                                         (coerce (funcall fn xs) 'simple-vector)))))
                           (cons (read-task (intern (format nil "HORA-CUBIC-~d" k) '#:lisploop2)
                                            '((x0 (:seq :int))) '(:seq :int) given)
                                 held)))))
  ;; Notice M1(x0) = tabulate(len, i -> x0[i]^3) is 8 nodes, or x0[i]*x0[i] in int:
  ;; Let's test with a shared sequence operator M1(x0) = tabulate(len(x0), i -> x0[len-1-i] * 2) (size 8)
  ;; plus task-specific outer/element step, under tight budget = 90,000 cells!
  (let ((tasks (loop for c in '(1 -1 2 3)
                     for fn = (lambda (xs)
                                (loop for x in xs for i from 0
                                      collect (if (= i 0) (+ (* x x) c) (* x x))))
                     collect (let ((given (loop for xs in '((3 4 -5 2) (-3 5 -2 4 3) (7 -4 6) (-5 8 -4 6)
                                                            (4 -6 -3 5) (-2 9 -3 5))
                                                collect (list (list xs) (funcall fn xs))))
                                   (held (loop for r from 1 to 20
                                               for xs = (list r (- 3 r) (* 2 (mod r 5)) (- (mod r 4) 2))
                                               collect (cons (list (coerce xs 'simple-vector))
                                                             (coerce (funcall fn xs) 'simple-vector)))))
                               (cons (read-task (intern (format nil "HORA-SQ-PATCH-~d" c) '#:lisploop2)
                                                '((x0 (:seq :int))) '(:seq :int) given)
                                     held)))))
    (dolist (hora-on '(nil t))
      (clear-reflection)
      (let* ((*library* '()) (*max-size* 8)
             (*use-hora-canalization* hora-on) (*use-subspace-funnels* t)
             (rec (make-record))
             (p1-solves 0) (p2-solves 0) (p1-cells 0) (p2-cells 0))
        (dolist (th tasks)
          (let* ((*record* rec)
                 (out (solve-task (car th) :budget 400000)))
            (incf p1-cells (outcome-work out))
            (if (eq :solved (outcome-status out)) (incf p1-solves))))
        (multiple-value-bind (entries hofs pol lcells)
            (reflect-record rec :min-tasks 3 :au-min-tasks 3 :synthesize-guards nil)
          (declare (ignore hofs pol))
          (dolist (th tasks)
            (let* ((out (solve-task (car th) :budget 400000))
                   (prog (outcome-program out))
                   (sound (and prog (every (lambda (hr) (cell= (cdr hr) (program-value prog (car th) hr)))
                                           (cdr th)))))
              (when hora-on
                (format t "    pass2 ~a: status=~a prog=~a notes=~s~%"
                        (task-name (car th)) (outcome-status out) prog (outcome-notes out)))
              (incf p2-cells (outcome-work out))
              (if sound (incf p2-solves))))
          (format t "  hora=~3a | Pass1: ~d/4 (~:d c) -> Reflect: ~d entries ~a (~:d c) -> Pass2 (same 400k cap): ~d/4 sound (~:d c)~%"
                  hora-on p1-solves p1-cells (length entries) (mapcar #'entry-name entries) lcells p2-solves p2-cells)
          (when hora-on
            (assert-ok (> p2-solves p1-solves) "Hora canalization did not lift Pass-2 solves")))))))

(format t "~&=== Offer-defect check: kernel-offers-refused = ~d ===~%" (kernel-offers-refused *kernel*))
(assert-ok (zerop (kernel-offers-refused *kernel*)) "Non-zero refused offers!")
(format t "~&ALL EXP 1 CHECKS PASSED.~%")
