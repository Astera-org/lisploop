(in-package #:lisploop2)

;;; The law route: a conserved relation of a task, turned into a generator.
;;;
;;; A law of a problem is an equation L = R that holds on every row, in which L reads the wanted
;;; value and R does not. The term that every other route looks for is the law whose left side
;;; is the wanted value alone: wanted = T. This route looks for the others.
;;;
;;; The right sides are there already: they are the classes of the problem's own bank. The route
;;; keeps a second bank on the same space for the left sides. Its leaves are the wanted column,
;;; under the name that requirements already give it (WANTED), and the problem's leaves. Its
;;; operators are those that reorientation has found a solver for (reorient.lisp), and it
;;; evaluates only the candidates that read the wanted value. So its terms are the wanted value
;;; with operators around it that can each be undone: (dec wanted), (reverse (dec_all wanted)),
;;; (+ x1 (* x0 wanted)).
;;;
;;; A law is then two classes with one column, one in each bank. Nothing is compared to find it.
;;; Each new class of either bank is looked up in the table of the other, which is one probe. A
;;; left side that has the same value on every row is a law as well, with that value for its
;;; right side; this is how a conserved constant that is not among the leaves is found.
;;;
;;; A law says what the wanted value satisfies, and a program must say how to compute it.
;;; SOLVE-FOR turns the one into the other with the solvers, one operator at a time, from the
;;; outside of L inward. The term that results is offered like any other. OFFER evaluates it
;;; against the requirement on every row, and the evidence rule, the size-order rule and the
;;; comparison of rivals apply to it as they do to a conditional.
;;;
;;; The route is made for a problem only while *USE-LAWS* is true (synth.lisp), and it is off
;;; by default: at the owner's ruling of 3 December 2026 it is in the kernel behind that switch.
;;; With the switch off a search does exactly what it did before this file existed.

(defvar *law-solvers* '()
  "The solvers that the law route may undo an operator with: SOLVER structures (reorient.lisp).
The route uses those whose term is one operator applied to variables, and whose table determined
the unknown on nine rows in ten at least.")

(defvar *law-size* :law
  "How the size-order rule sizes a term that the law route found, when it asks whether every
smaller term has been ruled out. :LAW: by the size of the law it was solved from, on the scale
of ordinary terms: the nodes of both sides, less the one for the wanted value, so that the law
wanted = T has the size of T. :TERM: by the term's own size, as for the inverse row. The term is
held under the size-order rule either way.")

(defun effective-law-solvers ()
  "Solvers active for conservation: caller-bound *LAW-SOLVERS* when non-empty, or the cached
Krohn-Rhodes :GROUP solvers from SCOPE-SYM-CATALOG when conservation is active."
  (cond (*law-solvers* *law-solvers*)
        ((and *use-symmetry* (or (eq *use-laws* t) (eq *use-laws* :auto)))
         (remove-if-not #'solver-enabled-p (sym-catalog-law-solvers (scope-sym-catalog))))
        (t '())))

(defun solve-for (term unknown result &optional (solvers (effective-law-solvers)))
  "A term for the variable UNKNOWN that makes TERM equal to RESULT, or nil. TERM reads UNKNOWN and
RESULT does not. Each solver is a pattern: its term, with its own unknown standing for the part
of TERM that reads UNKNOWN and its other variables for parts that do not. Where one matches, its
answer gives what that part must equal, and the same question is asked of the part. No guard is
evaluated here: the caller checks the term that comes back against the rows."
  (when (eq term unknown) (return-from solve-for result))
  (loop for raw in solvers
        for (bindings tbindings) = (multiple-value-list (match-pattern (solver-term raw) term nil t))
        for solver = (unless (eq bindings :fail) (specialize-solver-types raw tbindings))
        for inner = (and solver (cdr (assoc (solver-unknown raw) bindings)))
        when inner when (member unknown (term-variables inner))
        when (every (lambda (vp) (or (eq (car vp) (solver-unknown raw))
                                     (not (member unknown (term-variables (cdr vp))))))
                    bindings)
          do (let* ((ibind (if tbindings
                               (mapcar (lambda (vp) (cons (instantiate-term-types (car vp) tbindings) (cdr vp)))
                                       bindings)
                               bindings))
                    (solved (solve-for inner unknown
                                       (substitute-term (solver-answer solver)
                                                        (acons (solver-result solver) result ibind))
                                       solvers)))
               (if solved (return solved)))))

(defun peel-invertible-to-y-term (term unknown result solvers)
  "Peel invertible outer SOLVERS off TERM = RESULT until the remaining left side reads UNKNOWN alone."
  (when (equal (list unknown) (term-variables term))
    (return-from peel-invertible-to-y-term (values term result)))
  (loop for raw in solvers
        for (bindings tbindings) = (multiple-value-list (match-pattern (solver-term raw) term nil t))
        for solver = (unless (eq bindings :fail) (specialize-solver-types raw tbindings))
        for inner = (and solver (cdr (assoc (solver-unknown raw) bindings)))
        when (and inner (member unknown (term-variables inner))
                  (every (lambda (vp)
                           (or (eq (car vp) (solver-unknown raw))
                               (not (member unknown (term-variables (cdr vp))))))
                         bindings))
          do (let* ((ibind (if tbindings
                               (mapcar (lambda (vp)
                                         (cons (instantiate-term-types (car vp) tbindings) (cdr vp)))
                                       bindings)
                               bindings))
                    (next-res (substitute-term (solver-answer solver)
                                               (acons (solver-result solver) result ibind))))
               (multiple-value-bind (yl yr) (peel-invertible-to-y-term inner unknown next-res solvers)
                 (when yl (return (values yl yr)))))))

(defun collect-law-solvables (solvers target-type)
  (let ((solvable '()) (any-on-y nil))
    (loop for solver in solvers for term = (solver-term solver)
          when (>= (solver-share solver) 9/10)
          unless (position :var (term-args term) :key #'term-kind :test-not #'eq) do
            (unless (eq :fail (match-type (term-type (solver-unknown solver)) target-type nil))
              (setf any-on-y t))
            (pushnew (cons (op-name (term-head term))
                           (position (solver-unknown solver) (term-args term)))
                     solvable :test #'equal))
    (values (nreverse solvable) any-on-y)))

(defun propose-law-term (p y solvers left right place &optional col)
  (let ((counts (kernel-law-counts *kernel*))
        (term (and (active-p p) (solve-for left y right solvers))))
    (incf (first counts))
    (unless term
      (when (and *blackboard* (active-p p) (null (problem-parent p))
                 (member y (term-variables left) :test #'eq)
                 (not (member y (term-variables right) :test #'eq)))
        (multiple-value-bind (yl yr) (peel-invertible-to-y-term left y right solvers)
          (when (and yl (not (eq yl y)))
            (bb-park-conserved-law! *blackboard* p y yl yr (and (eq yl left) col)))))
      (return-from propose-law-term nil))
    (incf (second counts))
    (when (and (or (null (problem-held p)) (< (term-size term) (term-size (held-term p))))
               (satisfies-p p term))
      (incf (third counts))
      (offer p term :alternatives place :strict t
                    :size (and (eq *law-size* :law)
                               (- (+ (term-size left) (term-size right)) (term-size y)))))))

(defun handle-new-law-class (p y solvers class own reads ledger)
  (incf (search-classes *search*))
  (setf (gethash class reads) t)
  (charge ledger :law 1)
  (let* ((column (cls-col class)) (first (svref column 0))
         (ctp (cls-type class)) (right (lookup own column ctp)))
    (cond (right
           (propose-law-term p y solvers (cls-term class) (cls-term right)
                             (* (1+ (cls-id class)) (1+ (cls-id right))) column))
          ((and (member (type-kind ctp) '(:int :bool :gf))
                (not (status-p first)) (not (position first column :test-not #'cell=)))
           (propose-law-term p y solvers (cls-term class) (const first ctp)
                             (* (1+ (cls-id class)) (expt 2 (raw-value-bits first ctp))) column))))
  (not (active-p p)))

(defun init-law-side-bank (p y own solvers solvable reads ledger)
  (let* ((bank (make-bank (problem-space p) (remove-duplicates (mapcar #'car solvable))
                          :types (list (problem-type p) :int :bool)))
         (shared (make-shared :bank bank :space (problem-space p))))
    (setf (bank-costs bank) (search-costs *search*))
    (loop for (term . column) in (problem-leaves p)
          do (stage-or-enter-bank-leaf bank (term-size term) term column))
    (loop for (type . entries) in *constants* do
      (loop for entry in entries for val = (constant-entry-value entry)
            when (= 1 (term-size (const val type))) do (add-constant bank val type)))
    (let ((class (add-leaf bank y (problem-target p))))
      (unless (eq y (cls-term class)) (return-from init-law-side-bank nil))
      (setf (gethash class reads) t))
    (setf (bank-skip-candidate bank)
          (lambda (op args)
            (let ((k (position-if (lambda (a) (gethash a reads)) args)))
              (not (and k (member (cons (op-name op) k) solvable :test #'equal)))))
          (bank-on-new bank)
          (lambda (class) (handle-new-law-class p y solvers class own reads ledger))
          (bank-on-collision bank)
          (lambda (class op args)
            (unless (gethash class reads)
              (propose-law-term p y solvers (app-op op (mapcar #'cls-term args)) (cls-term class)
                                (* (1+ (cls-id class)) (bank-size bank)) (cls-col class)))
            (not (active-p p))))
    (push (lambda (class)
            (when (active-p p)
              (charge ledger :law 1)
              (let ((left (lookup bank (cls-col class) (cls-type class))))
                (when (and left (gethash left reads))
                  (propose-law-term p y solvers (cls-term left) (cls-term class)
                                    (* (1+ (cls-id left)) (1+ (cls-id class))) (cls-col class)))))
            nil)
          (shared-goals (problem-shared p)))
    (cons bank shared)))

(defun try-one-dataset-io-law (p y solvers subst leaves law)
  (when (and (active-p p) (law-mentions-var-p law 'wanted))
    (let* ((a (substitute-term (law-lhs law) subst))
           (b (substitute-term (law-rhs law) subst))
           (a-y (and (member y (term-variables a) :test #'eq) t))
           (b-y (and (member y (term-variables b) :test #'eq) t)))
      (when (and (not (eq a-y b-y))
                 (dataset-law-holds-on-space-p (make-law a b :observed) (problem-space p) leaves))
        (let ((left (if a-y a b)) (right (if a-y b a)))
          (propose-law-term p y solvers left right
                            (expt 2 (ceiling (+ (term-size left) (term-size right))))))))))

(defun try-dataset-io-laws (p y solvers)
  "Check cross-task :DATASET-IO-LAWS of P's dataset on P's own rows and solve any matching
conserved equation L(X, Y) = R(X) via SOLVE-FOR + PROPOSE-LAW-TERM (IRAE.md §14.7)."
  (let* ((ds (and (null (problem-parent p)) (problem-dataset p)))
         (pvars (and ds (mapcar #'car (problem-leaves p))))
         (laws (and pvars (dataset-io-laws ds (mapcar #'term-type pvars) (problem-type p)))))
    (when (and laws (problem-target p) (values-only-p (problem-target p)))
      (let ((subst (acons (var 'wanted (problem-type p)) y
                          (loop for v in pvars for k from 0
                                collect (cons (dataset-io-var k (term-type v)) v))))
            (leaves (acons (term-head y) (problem-target p)
                           (loop for (v . col) in (problem-leaves p) collect (cons (term-head v) col)))))
        (dolist (l laws) (try-one-dataset-io-law p y solvers subst leaves l))))))

(defun law-homomorphism-projections (p y)
  "Bounded set of pure Y-only non-invertible homomorphism projections w(Y) for O(1) conserved law
matching against P's own forward bank (covering sequences, 2D grids, :INT, and unary *LIBRARY* ops)."
  (let ((tp (problem-type p))
        (out '())
        (lib-cnt 0))
    (cond
      ((seq-type-p tp)
       (when (gethash 'length (kernel-opdefs *kernel*))
         (push (app 'length y) out)
         (when (and (seq-type-p (second tp)) (gethash 'at (kernel-opdefs *kernel*)))
           (push (app 'length (app 'at y (const 0 :int))) out))))
      ((eq :int tp)
       (when (gethash 'mod (kernel-opdefs *kernel*))
         (push (app 'mod y (const 2 :int)) out))
       (when (gethash '< (kernel-opdefs *kernel*))
         (push (app '< y (const 0 :int)) out))))
    (dolist (nm *library*)
      (when (>= lib-cnt 4) (return))
      (let* ((e (gethash nm (kernel-library-entries *kernel*)))
             (op (and (not (and e (eq :l1 (entry-tier e))))
                      (find-op nm (list tp) nil))))
        (when (and op (member (op-res op) '(:int :bool) :test #'eq)
                   (or (not *use-scope-guards*) (entry-admitted-on-root-p p nm)))
          (push (app-op op (list y)) out)
          (incf lib-cnt))))
    (nreverse out)))

(defun install-law-projection-watcher (p &optional (y (wanted (problem-type p))) (own (ensure-bank p)))
  "Layer-1 O(n) Y-projection table + O(1) OWN-bank hash watcher: catches conserved homomorphisms
w(Y) = f(X) and conserved constants w(Y) = c with zero side-bank enumeration even when no invertible
solvers exist for (PROBLEM-TYPE P)."
  (unless (and *blackboard* p (null (problem-parent p))
               (problem-target p) (values-only-p (problem-target p))
               (>= (problem-n p) 2)
               (not (assoc :law-proj (problem-guards p) :test #'eq)))
    (return-from install-law-projection-watcher nil))
  (push (cons :law-proj t) (problem-guards p))
  (let ((projs (law-homomorphism-projections p y))
        (proj-ht (make-hash-table))
        (leaves (list (cons (term-head y) (problem-target p))))
        (sp (problem-space p))
        (any nil))
    (dolist (wtm projs)
      (multiple-value-bind (col work) (term-column wtm sp leaves)
        (let ((ledger (ledger-in-hand)))
          (when ledger (charge ledger :law work)))
        (when (and col (values-only-p col))
          (let* ((ctp (term-type wtm))
                 (first (svref col 0))
                 (right (lookup own col ctp)))
            (cond (right
                   (bb-park-conserved-law! *blackboard* p y wtm (cls-term right) col))
                  ((and (member (type-kind ctp) '(:int :bool :gf))
                        (not (position first col :test-not #'cell=)))
                   (bb-park-conserved-law! *blackboard* p y wtm (const first ctp) col)))
            (when (non-constant-col-p col)
              (push (cons wtm col) (gethash (col-hash col) proj-ht))
              (setf any t))))))
    (when any
      (push (lambda (class)
              (when (and *blackboard* (active-p p))
                (let ((hits (gethash (col-hash (cls-col class)) proj-ht)))
                  (dolist (wc hits)
                    (when (and (equal (term-type (car wc)) (cls-type class))
                               (col= (cdr wc) (cls-col class)))
                      (bb-park-conserved-law! *blackboard* p y (car wc) (cls-term class) (cdr wc))))))
              nil)
            (shared-goals (problem-shared p))))
    any))

(defun law-route (p &key gated)
  "The route that looks for a law of P between a term around the wanted value and a class of P's
own bank, and offers P the term that the law gives when it is solved for the wanted value."
  (let* ((ledger (search-ledger *search*)) (y (wanted (problem-type p)))
         (own (ensure-bank p)) (solvers (effective-law-solvers))
         (reads (make-hash-table :test 'eq))
         (bank nil) (shared nil) (dead nil) (solvable nil) (watched nil))
    (unless gated
      (setf watched t)
      (install-law-projection-watcher p y own))
    (multiple-value-bind (sv any-on-y) (collect-law-solvables solvers (problem-type p))
      (setf solvable sv
            dead (or (not any-on-y) (member (problem-target p) (problem-leaves p) :key #'cdr :test #'col=))))
    (flet ((ensure-law-bank ()
             (unless watched
               (setf watched t)
               (install-law-projection-watcher p y own))
             (when (and (not dead) (null bank))
               (try-dataset-io-laws p y solvers)
               (let ((pair (and (active-p p) (init-law-side-bank p y own solvers solvable reads ledger))))
                 (if pair (setf bank (car pair) shared (cdr pair)) (setf dead t))))))
      (unless gated (ensure-law-bank))
      (make-route
       :name :law
       :targetless (if gated (constantly t) (constantly nil))
       :cost (lambda ()
               (when (and (not watched) (not dead) (null (problem-held p)) (hof-bank-ready-p p own 3))
                 (setf watched t)
                 (install-law-projection-watcher p y own))
               (cond (dead most-positive-fixnum)
                     ((and gated (not (hof-bank-ready-p p own 3))) (defer-behind-leaf-cost p))
                     (t (ensure-law-bank)
                        (if dead most-positive-fixnum (predicted-level-cost shared (problem-n p))))))
       :bound (lambda ()
                (cond (dead most-positive-fixnum)
                      ((null bank) 2)
                      (t (or (next-level bank) most-positive-fixnum))))
       :step (lambda (budget)
               (ensure-law-bank)
               (let ((next (and bank (next-level bank)))
                     (max-lvl (if gated (min *max-size* 5) *max-size*))
                     (max-cls (if gated 2500 *max-classes*)))
                 (cond ((or dead (not (active-p p)) (null next) (> next max-lvl)
                            (> (bank-size bank) max-cls) (> (search-classes *search*) *max-classes*))
                        :exhausted)
                       (t (enumerate bank next ledger (if gated (min budget 250000) budget))
                          :working))))))))
