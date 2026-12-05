;;; Experiment 3A (docs/reflection.md §3.3):
;;; Level-Crossing Map Discovery ((:row positions) Endomaps & Cross-Space Maps)
;;; on the Held-Out Symmetry Panel (v2/gates/results/tasks/symmetry.sexp).
;;;
;;; Usage:
;;;   sbcl --noinform --dynamic-space-size 3000 --script docs/reflection/exp3a-endomaps.lisp

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defstruct ptask name family held library task held-out made-from)

(defun load-panel-held-out (families)
  (loop for form in (read-forms-at (v2-file "gates/results/tasks/symmetry.sexp"))
        when (and (getf form :held) (member (getf form :family) families))
          collect (let* ((task (read-task (getf form :name) (getf form :params) (getf form :returns)
                                          (getf form :rows)))
                         (types (mapcar #'term-type (task-params task))))
                    (make-ptask :name (getf form :name) :family (getf form :family)
                                :held t :library (eq :library (getf form :scope))
                                :task task :made-from (getf form :made-from)
                                :held-out (loop for (inputs output) in (getf form :held-out)
                                                collect (cons (mapcar #'read-value inputs types)
                                                              (read-value output (task-returns task))))))))

(defvar *use-endomap* nil)

(defun solve-small-subproblem (space leaves bound type target ledger budget)
  "Solve an exact-target subproblem using v2's own MAKE-PROBLEM + ADVANCE within BUDGET."
  (when (and (plusp (space-n space)) (<= budget 0)) (return-from solve-small-subproblem nil))
  (let ((sub (make-problem :label "map-sub" :space space :leaves leaves :bound bound
                           :type type :target target :depth 1)))
    (advance sub budget)
    (when (and (null (problem-solution sub)) (problem-held sub) (not (fit-strict (problem-held sub))))
      (finalize sub))
    (values (problem-solution sub) (or (problem-evidence sub) 0) sub)))

(defun endomap-route (p)
  "Discover a well-founded endomap 0 <= c(i) < i on output positions (or cross-space index map
into an input sequence) from enumerated integer classes on POSITIONS + store DEPENDENCY."
  (let* ((target (problem-target p))
         (space (problem-space p))
         (lengths (map 'simple-vector #'length target))
         (elem-type (second (problem-type p)))
         (idx (bound-var (problem-depth p) :int))
         (len-prob (make-problem :label "map-len" :space space :leaves (problem-leaves p)
                                 :bound (problem-bound p) :type :int :target lengths
                                 :depth (problem-depth p) :hole (hole '?n :int)
                                 :construct (pull-back p (app 'tabulate (hole '?n :int)
                                                              (lam (list idx) (hole '?e elem-type))))))
         (tried nil))
    (make-route
     :name :tabulate
     :cost (lambda ()
             (cond (tried most-positive-fixnum)
                   ((not (problem-solution len-prob)) (problem-next-cost len-prob))
                   (t (* 500 (problem-n p)))))
     :bound (lambda () (if tried most-positive-fixnum (+ 3 (problem-lower-bound len-prob))))
     :step
     (lambda (budget)
       (cond
         (tried :exhausted)
         ((zerop (reduce #'+ lengths)) (setf tried t) :exhausted)
         ((not (problem-solution len-prob))
          (step-problem len-prob budget)
          (if (and (closed-p len-prob) (not (problem-solution len-prob)))
              (progn (setf tried t) :exhausted)
              :working))
         (t
          (setf tried t)
          (let* ((ledger (search-ledger *search*))
                 (start-work (ledger-total ledger))
                 (len-term (problem-solution len-prob)))
            (flet ((left-budget () (max 0 (- budget (- (ledger-total ledger) start-work)))))
              (multiple-value-bind (positions home idx-col) (explode space lengths :name :map-pos)
                (let* ((npos (space-n positions))
                       (target-elem (element-column (reindex home target) idx-col))
                       (pulled-p-leaves (pulled-leaves home (problem-leaves p)))
                       (pulled-bound (pulled-leaves home (context-variables p)))
                       (coord-bank (make-bank positions '(+ - * / mod) :types '(:int)))
                       (seq-leaves-p (sequence-leaves p elem-type)))
                  (add-leaf coord-bank idx idx-col)
                  (add-leaf coord-bank len-term (reindex home lengths))
                  (dolist (lf pulled-p-leaves)
                    (cond ((eq :int (term-type (car lf)))
                           (add-leaf coord-bank (car lf) (cdr lf)))
                          ((seq-type-p (term-type (car lf)))
                           (add-leaf coord-bank (app 'length (car lf))
                                     (map 'simple-vector #'length (cdr lf))))))
                  (add-constant coord-bank 0 :int)
                  (add-constant coord-bank 1 :int)
                  (enumerate coord-bank 5 ledger (min (left-budget) 250000))

                  (let ((starts (position-starts lengths)))
                    ;; A. Total cross-space index maps into each sequence leaf xs
                    (dolist (slf seq-leaves-p)
                      (when (and (active-p p) (> (left-budget) 1000))
                        (let* ((xs-term (car slf))
                               (xs-col-pos (reindex home (cdr slf))))
                          (loop for cls across (bank-all coord-bank)
                                when (and (active-p p) (eq :int (cls-type cls)) (> (cls-size cls) 1))
                                  do (let ((ccol (cls-col cls)))
                                       (when (loop for k below npos
                                                   for j = (svref ccol k)
                                                   for s = (svref xs-col-pos k)
                                                   always (and (integerp j) (<= 0 j) (< j (length s))))
                                         (let ((pulled-x (map 'simple-vector #'svref xs-col-pos ccol)))
                                           (charge ledger :dependency npos)
                                           (when (= 1 (nth-value 1 (dependency target-elem (list pulled-x) npos)))
                                             (let ((at-term (app 'at xs-term (cls-term cls))))
                                               (multiple-value-bind (m-sol m-ev)
                                                   (solve-small-subproblem
                                                    positions (list (cons at-term pulled-x))
                                                    (cons (cons idx idx-col) pulled-bound)
                                                    elem-type target-elem ledger (min (left-budget) 300000))
                                                 (when m-sol
                                                   (let ((full (app 'tabulate len-term (lam (list idx) m-sol))))
                                                     (offer p full
                                                            :evidence (+ (or (problem-evidence len-prob) 0) m-ev))))))))))))))

                    ;; B. Well-founded endomaps on POSITIONS: M = { k | 0 <= c[k] < idx[k] }
                    (loop for cls across (bank-all coord-bank)
                          when (and (active-p p) (eq :int (cls-type cls)) (> (left-budget) 2000))
                            do (let* ((ccol (cls-col cls))
                                      (cterm (cls-term cls))
                                      (total-int (every #'integerp ccol)))
                                 (when total-int
                                   (let* ((m-mask (map 'simple-vector
                                                       (lambda (c i) (and (<= 0 c) (< c i) t))
                                                       ccol idx-col))
                                          (m-count (count t m-mask))
                                          (base-count (- npos m-count)))
                                     (when (and (>= m-count 2) (>= base-count 2))
                                       (let* ((phi (map 'simple-vector
                                                        (lambda (m r c)
                                                          (if m (+ (svref starts r) c) *none*))
                                                        m-mask home ccol))
                                              (prev-all (reindex phi target-elem)))
                                         (multiple-value-bind (m-space m-back) (subspace positions m-mask :name :step-pos)
                                           (let* ((prev-m (reindex m-back prev-all))
                                                  (targ-m (reindex m-back target-elem))
                                                  (scalar-leaves
                                                    (loop for lf in pulled-p-leaves
                                                          when (eq :int (term-type (car lf)))
                                                            collect (cons (car lf) (reindex m-back (cdr lf)))))
                                                  (dep-cols (cons prev-m (mapcar #'cdr scalar-leaves))))
                                             (charge ledger :dependency (space-n m-space))
                                             (when (= 1 (nth-value 1 (dependency targ-m dep-cols (space-n m-space))))
                                               (let* ((one-step-p
                                                        (loop for k across m-back
                                                              for img = (svref phi k)
                                                              always (null (svref m-mask img))))
                                                      (deltas (map 'simple-vector #'-
                                                                   (reindex m-back idx-col)
                                                                   (reindex m-back ccol)))
                                                      (stride-term
                                                        (and (not one-step-p)
                                                             (loop for cand across (bank-all coord-bank)
                                                                   when (and (eq :int (cls-type cand))
                                                                             (binder-free-p (cls-term cand))
                                                                             (not (member idx (term-variables (cls-term cand))))
                                                                             (every (lambda (x) (and (integerp x) (plusp x)))
                                                                                    (cls-col cand))
                                                                             (every #'eql deltas (reindex m-back (cls-col cand))))
                                                                     return (cls-term cand)))))
                                                 (when (or one-step-p stride-term)
                                                   (let ((base-mask (map 'simple-vector #'not m-mask)))
                                                     (multiple-value-bind (b-space b-back) (subspace positions base-mask :name :base-pos)
                                                       (let ((b-leaves (cons (cons idx (reindex b-back idx-col))
                                                                             (pulled-leaves b-back pulled-p-leaves)))
                                                             (b-bound (pulled-leaves b-back pulled-bound)))
                                                         (multiple-value-bind (base-sol base-ev)
                                                             (solve-small-subproblem
                                                              b-space b-leaves b-bound elem-type
                                                              (reindex b-back target-elem)
                                                              ledger (min (floor (left-budget) 2) 400000))
                                                           (when base-sol
                                                             (let* ((prev-var (bound-var (1+ (problem-depth p)) elem-type))
                                                                    (s-leaves (cons (cons prev-var prev-m) scalar-leaves))
                                                                    (s-bound (pulled-leaves m-back pulled-bound)))
                                                               (multiple-value-bind (step-sol step-ev)
                                                                   (solve-small-subproblem
                                                                    m-space s-leaves s-bound elem-type targ-m
                                                                    ledger (min (left-budget) 400000))
                                                                 (when step-sol
                                                                   (let* ((elem-expr
                                                                            (cond
                                                                              (one-step-p
                                                                               (let* ((base-at-c (substitute-term base-sol (list (cons idx cterm))))
                                                                                      (stepped (substitute-term step-sol (list (cons prev-var base-at-c))))
                                                                                      (nonneg-p (every (lambda (v) (>= v 0)) ccol))
                                                                                      (cond-lt (app '< cterm idx)))
                                                                                 (if nonneg-p
                                                                                     (app 'if cond-lt stepped base-sol)
                                                                                     (app 'if (app '< (const -1 :int) cterm)
                                                                                          (app 'if cond-lt stepped base-sol)
                                                                                          base-sol))))
                                                                              (t
                                                                               (let* ((kvar (bound-var (+ 2 (problem-depth p)) :int))
                                                                                      (i0 (if (equal stride-term (const 1 :int))
                                                                                              (const 0 :int)
                                                                                              (app 'mod idx stride-term)))
                                                                                      (q (if (equal stride-term (const 1 :int))
                                                                                             idx
                                                                                             (app '/ idx stride-term)))
                                                                                      (base-0 (substitute-term base-sol (list (cons idx i0)))))
                                                                                 (app 'fold base-0
                                                                                      (lam (list prev-var kvar) step-sol)
                                                                                      (app 'tabulate q (lam (list kvar) kvar)))))))
                                                                          (full (app 'tabulate len-term (lam (list idx) elem-expr))))
                                                                     (offer p full
                                                                            :evidence (+ (or (problem-evidence len-prob) 0)
                                                                                         base-ev step-ev)))))))))))))))))))))))))))
          :exhausted))))))

(let ((orig-make-routes #'make-routes))
  (setf (fdefinition 'make-routes)
        (lambda (p)
          (let ((routes (funcall orig-make-routes p)))
            (when (and *use-endomap* (problem-target p) (values-only-p (problem-target p))
                       (seq-type-p (problem-type p)) (< (problem-depth p) 1))
              (setf routes (append routes (list (endomap-route p)))))
            routes))))

(let* ((entries (let ((*library* '())) (load-library (v2-file "gates/library.sexp"))))
       (lib-names (mapcar #'entry-name entries))
       (families '(step recur reflect period branch blunt))
       (tasks (load-panel-held-out families))
       (*solvers* (base-integer-solvers)))
  (format t "=== Experiment 3A: Endomap / Cross-Space Map Discovery on Held-Out Symmetry Panel (50M budget) ===~%")
  (format t "~12a | ~5a | ~24a | ~24a~%" "Family" "Tasks" "v2 Default (sound/cells)" "With Endomap (sound/cells)")
  (format t "~74,,,'-a~%" "")
  (dolist (fam families)
    (let ((ftasks (remove-if-not (lambda (pt) (eq fam (ptask-family pt))) tasks))
          (s0 0) (i0 0) (c0 0)
          (s1 0) (i1 0) (c1 0))
      (dolist (pt ftasks)
        (flet ((run-one (flag)
                 (compact-terms)
                 (let* ((*library* (if (ptask-library pt) (copy-list lib-names) '()))
                        (*use-endomap* flag)
                        (out (solve-task (ptask-task pt) :budget 50000000))
                        (prog (outcome-program out))
                        (hits (and prog
                                   (count-if (lambda (r) (cell= (cdr r) (program-value prog (ptask-task pt) r)))
                                             (ptask-held-out pt))))
                        (v (verdict out hits (length (ptask-held-out pt)))))
                   (list v (outcome-work out) prog))))
          (destructuring-bind (v0 w0 p0) (run-one nil)
            (declare (ignore p0))
            (destructuring-bind (v1 w1 p1) (run-one t)
              (declare (ignore p1))
              (when (eq v0 :sound) (incf s0))
              (when (eq v0 :impostor) (incf i0))
              (incf c0 w0)
              (when (eq v1 :sound) (incf s1))
              (when (eq v1 :impostor) (incf i1))
              (incf c1 w1)))))
      (format t "~12a | ~5d | ~2d (~d imp) ~11,2fM | ~2d (~d imp) ~11,2fM~%"
              fam (length ftasks) s0 i0 (/ c0 1d6) s1 i1 (/ c1 1d6)))))
