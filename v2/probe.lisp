(in-package #:lisploop2)

;;; Made-up rows, and fuzzing as a general validator.
;;;
;;; A probe row is a row the kernel makes up for itself to test a term on; it does not come from
;;; a task (plan section 5.5). Three things are validated on probe rows, and each is a claim
;;; that the rows in hand cannot settle on their own.
;;;
;;;   equality     two terms that agree on the rows in hand also agree on probe rows. This is
;;;                what raises a law or a class from observed to tested, and what tells two
;;;                programs of one size apart.
;;;   definedness  a program that is accepted has a value on every probe row drawn from the
;;;                domain its rows show. A program that fits its rows and fails on an input like
;;;                them is not an answer.
;;;   solvers      on values wider than its table, a solver's answer is a solution wherever its
;;;                guard holds, and is the solution we started from wherever its uniqueness guard
;;;                holds as well.
;;;
;;; Fuzzing never certifies. What passes is tested: it may order a search or propose a step, and
;;; it may never rule an alternative out for all inputs. What fails comes with the row it failed
;;; on, which is evidence of the strongest kind.

(defparameter *boundary-integers* '(0 1 -1 2 -2 3 10 -10 100 -100)
  "Integers that a probe space always includes when it is free to: where arithmetic changes
character. A finite table creates false laws at its edges, so the edges are probed on purpose.")

(defun integer-range (values)
  "The least and greatest of the integers in VALUES, or nil when there is none."
  (let ((integers (remove-if-not #'integerp values)))
    (and integers (cons (reduce #'min integers) (reduce #'max integers)))))

(defun made-up-value (type state &optional like)
  "A value of TYPE. LIKE, when given, is a list of values of that type seen in the rows in hand,
and the value is drawn from the domain they show: an integer from the range they span, a sequence
from the shortest of them up to three elements longer than the longest, with elements from the
range of theirs, and a function from among them. Without LIKE an integer is a boundary value one
time in three and otherwise from -9 to 9, and a sequence has up to six elements."
  (flet ((between (lo hi) (+ lo (random (1+ (- hi lo)) state))))
    (ecase (type-kind type)
      (:int (let ((range (integer-range like)))
              (cond (range (between (car range) (cdr range)))
                    ((zerop (random 3 state)) (nth (random (length *boundary-integers*) state) *boundary-integers*))
                    (t (between -9 9)))))
      (:bool (zerop (random 2 state)))
      (:gf (random (second type) state))
      (:seq (let* ((lengths (mapcar #'length like))
                   (length (if lengths
                               (between (reduce #'min lengths) (+ 3 (reduce #'max lengths)))
                               (between 0 6)))
                   (elements (loop for s in like append (coerce s 'list))))
              (coerce (loop repeat length collect (made-up-value (second type) state elements))
                      'simple-vector)))
      (:tuple (loop for part in (rest type) for k from 0
                    collect (made-up-value part state (mapcar (lambda (v) (nth k v)) like))))
      (:fn (if like
               (nth (random (length like) state) like)
               (error "A function can be made up only from functions already seen"))))))

(defun made-up-rows (variables count &key like (seed 20261126))
  "COUNT environments for VARIABLES, each an alist from variable name to a made-up value. LIKE
is an alist from variable name to the values that variable takes in the rows in hand."
  (let ((state (sb-ext:seed-random-state seed)))
    (loop repeat count
          collect (loop for v in variables
                        collect (cons (term-head v)
                                      (made-up-value (term-type v) state
                                                     (cdr (assoc (term-head v) like))))))))

(defun fuzz-equal (a b &key (count 300) like (seed 20261126) (fuel 200000))
  "Compare the terms A and B on COUNT made-up rows. Returns :TESTED when they agree on all of
them, counting two failures as agreement, and otherwise :REFUTED with the first row on which they
differ. A row on which either term ran out of fuel decides nothing, since a computation that was
cut off has no result to compare: it is not counted as agreement and it is not a refutation. When
every row was like that the answer is :UNDECIDED."
  (let ((variables (equation-variables a b)) (compared 0))
    ;; two terms of different types, or with two variables of one name, are not an equation
    (unless (equation-context-p a b variables) (return-from fuzz-equal :undecided))
    (dolist (env (made-up-rows variables count :like like :seed seed)
                 (if (plusp compared) :tested :undecided))
      (let ((x (run-term a env :fuel fuel)) (y (run-term b env :fuel fuel)))
        (unless (or (fuel-out-p x) (fuel-out-p y))
          (incf compared)
          (unless (cell= x y) (return (values :refuted env))))))))

(defun fuzz-defined (term environments &key (fuel 200000))
  "The first of ENVIRONMENTS on which TERM has no value, with the status it has there, or nil
when it has a value on all of them."
  (dolist (env environments nil)
    (let ((value (run-term term env :fuel fuel)))
      (when (status-p value) (return (values env value))))))

(defun test-law (law &key (count 1000) (seed 20261126))
  "Fuzz LAW on COUNT made-up rows. A law that survives is graded :TESTED and given a certificate
of that grade; one that does not is graded :REFUTED. Returns the verdict, and the refuting row."
  (multiple-value-bind (verdict env) (fuzz-equal (law-lhs law) (law-rhs law) :count count :seed seed)
    (cond ((eq verdict :tested)
           (setf (law-grade law) :tested
                 (law-certificate law) (attest :tested :fuzzed (law-lhs law) (law-rhs law))))
          ;; nothing was compared: the law keeps the grade it had
          ((eq verdict :undecided))
          (t (setf (law-grade law) :refuted (law-certificate law) nil)))
    (values verdict env)))

(defun test-solver (solver &key (count 2000) (seed 20261126) (fuel 1000000))
  "Fuzz SOLVER on made-up values wider than its table. For each row a value of the unknown and of
the known variables is made up and the result computed from them. Two claims are tested. Where
the guard holds, the answer is a solution. Where the uniqueness guard holds as well, the answer
is the very value the result was computed from. Returns a property list: :SOLUTION and :UNIQUE,
each true when its claim held on every row, :ROWS-GUARDED and :ROWS-UNIQUE, the number of rows on
which each claim was put to the test, :UNDECIDED and :COUNTEREXAMPLE. A solver that survives is
graded :TESTED unless it holds current evidence already. One whose guard held on no row has
survived nothing, and is not graded. A row on which an evaluation ran out of FUEL is left out:
it can refute nothing, and a run with such a row cannot raise the grade (:UNDECIDED is then
true). A counterexample on a completed row grades the solver :REFUTED and drops its certificate.

What this can show is limited, and the limit is in how the rows are made. The result of each row
is computed from a value of the unknown, so every row has a solution. The first claim is then
true by the construction of the replay guard, which holds exactly where the answer gives the
result back; what the count of rows adds is how often the guard held where a solution exists.
The second claim is the one that fuzzing can refute. A check against every solution in a range,
on results that were not computed from a solution, is CHECK-SOLVER."
  (unless (solver-context-p solver)     ; not a well-formed claim: nothing to test (reorient.lisp)
    (setf (solver-certificate solver) nil (solver-grade solver) nil)
    (return-from test-solver (list :undecided t :rows-guarded 0 :rows-unique 0)))
  (let* ((term (solver-term solver)) (unknown (term-head (solver-unknown solver)))
         (result (term-head (solver-result solver)))
         (solution t) (unique t) (guarded 0) (uniquely 0) (cut 0) (counterexample nil))
    (flet ((trial (env)
             (flet ((value (tm row)
                      (let ((v (run-term tm row :fuel fuel)))
                        (when (fuel-out-p v) (incf cut) (return-from trial))
                        v)))
               (let* ((c (value term env))
                      (known (unless (status-p c) (acons result c (remove unknown env :key #'car)))))
                 (when (and known (eq t (value (solver-guard solver) known)))
                   (let* ((answer (value (solver-answer solver) known))
                          (replay (value term (acons unknown answer known))))
                     (incf guarded)
                     (when (or (status-p answer) (not (cell= c replay)))
                       (setf solution nil counterexample (or counterexample (list :not-a-solution env))))
                     (when (and (solver-unique-guard solver)
                                (eq t (value (solver-unique-guard solver) known)))
                       (incf uniquely)
                       (unless (cell= answer (cdr (assoc unknown env)))
                         (setf unique nil counterexample (or counterexample (list :not-unique env)))))))))))
      (dolist (env (made-up-rows (term-variables term) count :seed seed)) (trial env)))
    (cond (counterexample (setf (solver-grade solver) :refuted (solver-certificate solver) nil))
          ((current-solver-evidence-p solver))      ; tested or certified already, and still so
          ((and (plusp guarded) (zerop cut))
           (setf (solver-grade solver) :tested
                 (solver-certificate solver) (apply #'attest :tested :fuzzed (solver-statement solver))))
          ;; a certificate that has lapsed, or is about another claim, is not kept
          ((solver-certificate solver) (setf (solver-grade solver) nil (solver-certificate solver) nil)))
    (list :solution solution :unique unique :rows-guarded guarded :rows-unique uniquely
          :undecided (plusp cut) :counterexample counterexample)))
