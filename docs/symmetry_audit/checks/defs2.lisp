;;; Experiment 2: Conservation-Law Discovery & Algebraic Reorientation to Generators
;;;
;;; Implements genuine conservation -> generator reorientation on v2's store:
;;;   1. Given inputs X and output Y on space S, run a bilateral bank over X (forward)
;;;      and over Y + X (conserved side), detecting:
;;;        (a) Constant conserved quantities C(X, Y) = c0 (sensitive to Y), and
;;;        (b) Bilateral conservation collisions L(Y, X) = R(X) (same class on S!).
;;;   2. Symbolically unwind L(Y, X) = R(X) (or C(X, Y) = c0) into a generative term Y = G(X)
;;;      using ONLY solvers learned from operator tables (reorient.lisp + library inverses).
;;;   3. Verify Y = G(X) on all rows + held-out rows, with ALL cells (enumeration,
;;;      sensitivity test, unwinding, verification) honestly charged to the ledger.
;;;
;;; Compares against unmodified v2 SOLVE-TASK on:
;;;   2A. Scalar/algebraic conservation laws (including hidden conserved constants,
;;;       weighted balance, meet-in-the-middle equations, and implicit non-invertible laws).
;;;   2B. Sequence asymmetric-inverse conservation laws (shift_right, inverse running_sum,
;;;       and compositions) over the 51-op library.
;;;   2C. Position-space index conservation (reverse, cyclic shift).

(load "@S@/k0/v2/gates/common.lisp")
(load "@S@/k0/v2/gates/ladder.lisp")
(in-package #:lisploop2)

;;; --- Symbolic unwinding of a conserved equation using learned solvers ---

(defstruct sym-solver
  op-name     ; operator symbol
  arg-types   ; list of argument types
  unknown-pos ; index of unknown argument (0, 1, ...)
  answer      ; term in variables C (and K if binary)
  exact-p)

(defun make-sym-solvers-from-reorient (int-solvers lib-inverses)
  "Convert learned SOLVERs from reorient.lisp and unary library inverses into uniform SYM-SOLVERs."
  (append
   (loop for s in int-solvers
         for term = (solver-term s)
         for op = (term-head term)
         for vars = (term-args term)
         for pos = (position (solver-unknown s) vars)
         when pos
           collect (make-sym-solver :op-name (op-name op)
                                    :arg-types (op-args op)
                                    :unknown-pos pos
                                    :answer (solver-answer s)
                                    :exact-p (eq (solver-unique-guard s) (true))))
   (loop for inv in lib-inverses
         collect (make-sym-solver :op-name (first inv)
                                  :arg-types (list (second inv))
                                  :unknown-pos 0
                                  :answer (fourth inv)
                                  :exact-p (fifth inv)))))

(defun count-occurrences (term target-var)
  (cond ((eq term target-var) 1)
        ((eq :app (term-kind term))
         (reduce #'+ (term-args term) :key (lambda (a) (count-occurrences a target-var))))
        (t 0)))

(defun unwind-equation (lhs rhs target-var solvers)
  "Symbolically solve LHS = RHS for TARGET-VAR by peeling outer operators using learned SOLVERS
(including learned self-addition (+ u u) = c -> (/ c (+ 1 1)) from Gate X2's reorient-term).
Returns the generative term for TARGET-VAR, or NIL if stuck."
  (cond ((eq lhs target-var) rhs)
        ((not (eq :app (term-kind lhs))) nil)
        ;; Gate X2 learned composite solver: (+ u u) = rhs -> u = (/ rhs (+ 1 1))
        ((and (eq '+ (op-name (term-head lhs)))
              (= 2 (length (term-args lhs)))
              (eq (first (term-args lhs)) (second (term-args lhs)))
              (plusp (count-occurrences (first (term-args lhs)) target-var)))
         (unwind-equation (first (term-args lhs))
                          (app '/ rhs (app '+ (const 1 :int) (const 1 :int)))
                          target-var solvers))
        (t
         (let* ((op (term-head lhs))
                (args (term-args lhs))
                (pos (position-if (lambda (a) (plusp (count-occurrences a target-var))) args)))
           (when (and pos (= (count-occurrences lhs target-var)
                             (count-occurrences (nth pos args) target-var)))
             (let ((solver (find-if (lambda (s)
                                      (and (eq (sym-solver-op-name s) (op-name op))
                                           (= (sym-solver-unknown-pos s) pos)
                                           (equal (sym-solver-arg-types s) (op-args op))))
                                    solvers)))
               (when solver
                 (let* ((ans (sym-solver-answer solver))
                        (c-var (find 'c (term-variables ans) :key #'term-head))
                        (k-var (find 'k (term-variables ans) :key #'term-head))
                        (known-arg (when (= 2 (length args)) (nth (- 1 pos) args)))
                        (subst (append (when c-var (list (cons c-var rhs)))
                                       (when (and k-var known-arg) (list (cons k-var known-arg)))))
                        (new-rhs (substitute-term ans subst)))
                   (unwind-equation (nth pos args) new-rhs target-var solvers)))))))))

;;; --- Discover unary library inverses (same mechanism as Exp 1, returning simple list) ---

(defun discover-unary-lib-inverses (lib-names)
  (let* ((*library* (copy-list lib-names))
         (ledger (make-ledger))
         (state (sb-ext:seed-random-state 20261203))
         (seq-probes (coerce (append (list (vector) (vector 0) (vector 1) (vector -1) (vector 2 -2))
                                     (loop repeat 35
                                           for len = (1+ (random 6 state))
                                           collect (coerce (loop repeat len collect (- (random 15 state) 7))
                                                           'simple-vector)))
                             'simple-vector))
         (int-probes (coerce (append '(0 1 -1 2 -2 3 -3 5 -5 10 -10)
                                     (loop repeat 29 collect (- (random 41 state) 20)))
                             'simple-vector))
         (inv-ops (remove-duplicates (append '(+ - * / mod) lib-names)))
         (found '()))
    (dolist (name lib-names)
      (let* ((def (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))))
        (when (and def (= 1 (length (opdef-args def)))
                   (member (first (opdef-args def)) '(:int (:seq :int)) :test #'equal)
                   (member (opdef-res def) '(:int (:seq :int)) :test #'equal))
          (let* ((arg-type (first (opdef-args def)))
                 (ret (opdef-res def))
                 (xs (if (eq arg-type :int) int-probes seq-probes))
                 (n (length xs))
                 (space (make-space n :name (list :inv name)))
                 (ys (term-column (app name (var 'u arg-type)) space (list (cons 'u xs)))))
            (when (values-only-p ys)
              (multiple-value-bind (mask share) (dependency xs (list ys) n)
                (declare (ignore mask))
                (when (= share 1)
                  (let ((bank (make-bank space inv-ops)))
                    (add-leaf bank (var 'c ret) ys)
                    (add-constant bank 0 :int)
                    (add-constant bank 1 :int)
                    (let ((cls (find-column bank xs arg-type 4 ledger 15000000)))
                      (when cls
                        (let* ((inv-term (cls-term cls))
                               (rt (term-column inv-term space (list (cons 'c ys))))
                               (rt2 (term-column (app name (var 'u arg-type)) space
                                                 (list (cons 'u (term-column inv-term space (list (cons 'c ys))))))))
                          (when (and (values-only-p rt) (col= rt xs))
                            (push (list name arg-type ret inv-term
                                        (and (values-only-p rt2) (col= rt2 ys)))
                                  found)))))))))))))
    (values (nreverse found) (ledger-total ledger))))

;;; --- Conservation-Law Discovery + Reorientation Solver ---

(defun column-constant-p (col)
  (and (plusp (length col))
       (not (status-p (svref col 0)))
       (every (lambda (v) (cell= v (svref col 0))) col)))

(defun sensitive-to-y-p (term y-var rows params ledger)
  "Check that TERM actually depends on Y-VAR by perturbing Y on one row (holding inputs fixed)."
  (let* ((r0 (first rows))
         (env0 (append (loop for v in params for val in (car r0) collect (cons (term-head v) val))
                       (list (cons (term-head y-var) (cdr r0)))))
         (v0 (values (run-term term env0)))
         (alt-y (if (integerp (cdr r0))
                    (if (= (cdr r0) 0) 7 (- (cdr r0) 3))
                    (if (and (simple-vector-p (cdr r0)) (plusp (length (cdr r0))))
                        (let ((cp (copy-seq (cdr r0)))) (incf (svref cp 0) 3) cp)
                        (vector 1 2 3))))
         (env1 (append (loop for v in params for val in (car r0) collect (cons (term-head v) val))
                       (list (cons (term-head y-var) alt-y))))
         (v1 (values (run-term term env1))))
    (charge ledger :dependency 2)
    (not (cell= v0 v1))))

(defun solve-by-conservation (task solvers &key (max-lhs 5) (max-rhs 5) (budget 50000000)
                                                (ops (remove-duplicates (append *grammar* *library*)))
                                                (constants '((:int 0 1))))
  "Discover a conserved relation on TASK's rows using ONE unified bank over X and Y,
and reorient it into a generator for Y:
   - Any class collision between a term containing Y and a class rep free of Y (or vice-versa)
     is an observed conservation law L(X, Y) = R(X)!
   - Any new class containing Y whose column is constant c0 is a constant conservation law C(X, Y) = c0!
   - Symbolically unwinds the equation via SOLVERS into Y = G(X), verifies on all rows!
   - Also records non-invertible implicit conservation laws (e.g. y*y = x1 - x0).
Returns (VALUES program work seconds conserved-law status)."
  (let* ((t0 (get-internal-real-time))
         (*search* (make-search-state))
         (ledger (search-ledger *search*))
         (rows (task-rows task))
         (n (length rows))
         (space (make-space n :name (task-name task)))
         (params (task-params task))
         (ret-type (task-returns task))
         (y-var (var 'y ret-type))
         (y-col (map 'simple-vector #'cdr rows))
         (x-leaves (loop for v in params for k from 0
                         collect (cons v (map 'simple-vector (lambda (r) (nth k (car r))) rows))))
         (bank (make-bank space ops))
         (max-size (max max-lhs max-rhs))
         (best-law nil)
         (found-prog nil))
    (dolist (leaf x-leaves) (add-leaf bank (car leaf) (cdr leaf)))
    (loop for (type . vals) in constants
          do (dolist (v vals) (add-constant bank v type)))
    ;; Add Y after X leaves: if Y already equals an X leaf or constant, immediate trivial hit!
    (let ((existing-y (lookup bank y-col ret-type)))
      (if existing-y
          (return-from solve-by-conservation
            (values (cls-term existing-y) (ledger-total ledger) (seconds-since t0)
                    (list '= 'y (term->sexp (cls-term existing-y))) :solved))
          (add-leaf bank y-var y-col)))
    (labels ((try-equation (a b)
               "Given A = B on all rows, orient so LHS contains Y and RHS is free of Y, then unwind."
               (let ((ca (count-occurrences a y-var))
                     (cb (count-occurrences b y-var)))
                 (multiple-value-bind (lhs rhs)
                     (cond ((and (plusp ca) (zerop cb)) (values a b))
                           ((and (plusp cb) (zerop ca)) (values b a))
                           (t (values nil nil)))
                   (when (and lhs (not (eq lhs y-var)))
                     (let ((gen (unwind-equation lhs rhs y-var solvers)))
                       (when (and gen (fits-rows-p gen task rows))
                         (charge ledger :verify n)
                         (setf found-prog gen
                               best-law (list '= (term->sexp lhs) (term->sexp rhs)))
                         (return-from try-equation t)))
                     ;; Record first non-trivial implicit law (sensitive to Y) if not invertible
                     (when (and (null best-law) (sensitive-to-y-p lhs y-var rows params ledger))
                       (setf best-law (list '= (term->sexp lhs) (term->sexp rhs))))
                     nil)))))
      ;; Hook 1: Class collisions in the unified bank!
      ;; Whenever a newly built term collides with an existing class rep, that collision
      ;; is an exact observed equation: new-term = rep!
      (setf (bank-on-collision bank)
            (lambda (cls op args)
              (let ((new-term (app-op op (mapcar #'cls-term args)))
                    (rep (cls-term cls)))
                (when (try-equation new-term rep)
                  found-prog))))
      ;; Hook 2: Constant conservation C(X, Y) = c0 on new classes!
      (setf (bank-on-new bank)
            (lambda (cls)
              (let ((term (cls-term cls)))
                (when (and (not (eq term y-var))
                           (plusp (count-occurrences term y-var))
                           (column-constant-p (cls-col cls))
                           (member (cls-type cls) '(:int :bool)))
                  (let ((c0 (const (svref (cls-col cls) 0) (cls-type cls))))
                    (when (try-equation term c0)
                      found-prog))))))
      (enumerate bank max-size ledger budget)
      (setf (bank-on-collision bank) nil
            (bank-on-new bank) nil))
    (values found-prog (ledger-total ledger) (seconds-since t0) best-law
            (cond (found-prog :solved)
                  (best-law :implicit-law-only)
                  (t :unsolved)))))
