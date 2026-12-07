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

(defvar *law-solvers* '()
  "The solvers that the law route may undo an operator with: SOLVER structures (reorient.lisp).
The route uses those whose term is one operator applied to variables, and whose table determined
the unknown on nine rows in ten at least.")

(defvar *law-size* :law
  "How the size-order rule sizes a term that the law route found, when it asks whether every
smaller term has been ruled out. :TERM: by the term's own size, as for the inverse row. :LAW: by
the size of the law it was solved from, on the scale of ordinary terms: the nodes of both sides,
less the one for the wanted value, so that the law wanted = T has the size of T. NIL: the term is
not held under the size-order rule at all. A switch for measurement.")

(defvar *law-counts* (list 0 0 0 0 0)
  "For measurement: laws seen, laws solved for the wanted value, terms that then met the
requirement, candidates that the route's banks evaluated, and probes of one bank for a class of
the other.")

(defun solve-for (term unknown result)
  "A term for the variable UNKNOWN that makes TERM equal to RESULT, or nil. TERM reads UNKNOWN and
RESULT does not. Each solver is a pattern: its term, with its own unknown standing for the part
of TERM that reads UNKNOWN and its other variables for parts that do not. Where one matches, its
answer gives what that part must equal, and the same question is asked of the part. No guard is
evaluated here: the caller checks the term that comes back against the rows."
  (if (eq term unknown)
      result
      (dolist (solver *law-solvers*)
        (let ((bindings (match-pattern (solver-term solver) term nil)))
          (unless (eq bindings :fail)
            (let ((inner (cdr (assoc (solver-unknown solver) bindings))))
              (when (and (member unknown (term-variables inner))
                         (loop for (variable . part) in bindings
                               always (or (eq variable (solver-unknown solver))
                                          (not (member unknown (term-variables part))))))
                (let ((solved (solve-for inner unknown
                                         (substitute-term (solver-answer solver)
                                                          (acons (solver-result solver) result
                                                                 bindings)))))
                  (when solved (return solved))))))))))

(defun law-route (p)
  "The route that looks for a law of P between a term around the wanted value and a class of P's
own bank, and offers P the term that the law gives when it is solved for the wanted value."
  (let* ((ledger (search-ledger *search*))
         (y (wanted (problem-type p)))
         (own (ensure-bank p))
         (solvable '())      ; (operator name . position): an argument that a solver can undo
         (reads (make-hash-table :test 'eq))   ; the classes here whose term reads the wanted value
         (bank nil) (shared nil) (dead nil))
    (dolist (solver *law-solvers*)
      (let ((term (solver-term solver)))
        (when (and (>= (solver-share solver) 9/10)
                   (every (lambda (a) (eq :var (term-kind a))) (term-args term)))
          (pushnew (cons (op-name (term-head term))
                         (position (solver-unknown solver) (term-args term)))
                   solvable :test #'equal))))
    (setf solvable (nreverse solvable)
          bank (make-bank (problem-space p) (remove-duplicates (mapcar #'car solvable))
                          :types (list (problem-type p) :int :bool))
          shared (make-shared :bank bank :space (problem-space p))
          (bank-costs bank) (search-costs *search*))
    (loop for (term . column) in (problem-leaves p) do (add-leaf bank term column))
    (loop for (type . entries) in *constants*
          do (dolist (entry entries)
               (when (= 1 (term-size (const (constant-entry-value entry) type)))
                 (add-constant bank (constant-entry-value entry) type))))
    ;; a wanted column that a leaf already has is the leaf route's to find
    (let ((class (add-leaf bank y (problem-target p))))
      (if (eq y (cls-term class)) (setf (gethash class reads) t) (setf dead t)))
    (labels ((propose (left right place)
               ;; LEFT = RIGHT on every row, and only LEFT reads the wanted value
               (incf (first *law-counts*))
               (let ((term (and (active-p p) (solve-for left y right))))
                 (when term
                   (incf (second *law-counts*))
                   (when (and (or (null (problem-held p))
                                  (< (term-size term) (term-size (held-term p))))
                              (satisfies-p p term))
                     (incf (third *law-counts*))
                     (offer p term :alternatives place :strict (and *law-size* t)
                                   :size (and (eq *law-size* :law)
                                              (- (+ (term-size left) (term-size right))
                                                 (term-size y))))))))
             (probe (class other)
               ;; the class of the bank OTHER that has the column of CLASS, if there is one
               (incf (fifth *law-counts*))
               (charge ledger :law 1)
               (lookup other (cls-col class) (cls-type class))))
      (unless dead
        (setf (bank-skip-candidate bank)
              (lambda (op args)
                (let ((k (position-if (lambda (a) (gethash a reads)) args)))
                  (not (and k (member (cons (op-name op) k) solvable :test #'equal)))))
              (bank-on-evaluate bank)
              (lambda (op args column)
                (declare (ignore op args column))
                (incf (fourth *law-counts*)))
              (bank-on-new bank)
              (lambda (class)
                (incf (search-classes *search*))
                (setf (gethash class reads) t)
                (let* ((column (cls-col class)) (first (svref column 0))
                       (right (probe class own)))
                  (cond (right
                         (propose (cls-term class) (cls-term right)
                                  (* (1+ (cls-id class)) (1+ (cls-id right)))))
                        ;; a conserved value: the same on every row, and so a law with a
                        ;; constant for its right side
                        ((and (eq :int (cls-type class)) (integerp first)
                              (every (lambda (v) (eql v first)) column))
                         (propose (cls-term class) (const first :int)
                                  (* (1+ (cls-id class)) (expt 2 (literal-bits first)))))))
                (not (active-p p)))
              ;; a term around the wanted value that has the column of one of P's leaves
              (bank-on-collision bank)
              (lambda (class op args)
                (unless (gethash class reads)
                  (propose (app-op op (mapcar #'cls-term args)) (cls-term class)
                           (* (1+ (cls-id class)) (bank-size bank))))
                (not (active-p p))))
        ;; each class that P's own bank comes to hold may be the right side of a law
        (push (lambda (class)
                (when (active-p p)
                  (let ((left (probe class bank)))
                    (when (and left (gethash left reads))
                      (propose (cls-term left) (cls-term class)
                               (* (1+ (cls-id left)) (1+ (cls-id class)))))))
                nil)
              (shared-goals (problem-shared p)))))
    (make-route
     :name :law
     :cost (lambda () (if dead most-positive-fixnum (predicted-level-cost shared (problem-n p))))
     ;; a law found at a level has a left side of that size, and solving it makes nothing smaller
     :bound (lambda () (or (and (not dead) (next-level bank)) most-positive-fixnum))
     :step (lambda (budget)
             (let ((next (next-level bank)))
               (cond ((or dead (not (active-p p)) (null next) (> next *max-size*)
                          (> (search-classes *search*) *max-classes*))
                      :exhausted)
                     (t (enumerate bank next ledger budget)
                        :working)))))))

(defun library-solvers (names &key (max-size 4) (budget 5000000) (seed 20261203))
  "A solver for each argument of each function in NAMES that takes and gives integers or
sequences of integers, where REORIENT finds one from the function's own table. The table of a
function of one argument has 40 rows; that of a function of two has 12 values of each. Returns
the solvers and the work."
  (let* ((state (sb-ext:seed-random-state seed)) (ledger (make-ledger))
         (*library* (copy-list names)))
    (flet ((values-of (type count)
             (if (eq type :int)
                 (subseq '(0 1 -1 2 -2 3 -3 5 -5 7 -7 10 4 -4 6 -6 8 -8 9 -9 11 -11 12 -12 13 -13
                           14 -14 15 -15 16 -16 17 -17 18 -18 19 -19 20 -20)
                         0 count)
                 (append (subseq (list (vector) (vector 0) (vector 1) (vector -1) (vector 2 -2)) 0
                                 (min 5 (floor count 3)))
                         (loop repeat (- count (min 5 (floor count 3)))
                               collect (coerce (loop repeat (1+ (random 6 state))
                                                     collect (- (random 15 state) 7))
                                               'simple-vector))))))
      (values
       (loop for name in names
             for def = (first (remove-if-not #'in-scope-p (gethash name (kernel-opdefs *kernel*))))
             when (and def (<= 1 (length (opdef-args def)) 2)
                       (every (lambda (type) (member type '(:int (:seq :int)) :test #'equal))
                              (cons (opdef-res def) (opdef-args def))))
               append (loop for position below (length (opdef-args def))
                            for solver = (reorient name (opdef-args def) position
                                                   :ranges (mapcar (lambda (type)
                                                                     (values-of type
                                                                                (if (rest (opdef-args def)) 12 40)))
                                                                   (opdef-args def))
                                                   :op-names (append '(+ - * / mod) names)
                                                   :constants '((:int 0 1)) :max-size max-size
                                                   :ledger ledger :budget budget)
                            when (solver-answer solver) collect solver))
       (ledger-total ledger)))))
