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

(defun probe-generator (type like)
  "Compute the observed ranges once for a whole family of probe rows.
Each call draws one value. Keep the same ranges, order and random
state as single draws. For integers use the observed interval, otherwise
one boundary draw in three and the interval -9 to 9 for the rest. Sequence
lengths run from the shortest seen through the longest plus three, or 0
through 6 without observations. See the probe-stream.lisp comparison in
docs/v2_reflective_search/ for the cost of repeated flattening."
  (flet ((between (lo hi state) (+ lo (random (1+ (- hi lo)) state))))
    (ecase (type-kind type)
      (:int (let ((range (integer-range like)))
              (lambda (state)
                (cond (range (between (car range) (cdr range) state))
                      ((zerop (random 3 state))
                       (nth (random (length *boundary-integers*) state) *boundary-integers*))
                      (t (between -9 9 state))))))
      (:bool (lambda (state) (zerop (random 2 state))))
      (:gf (lambda (state) (random (second type) state)))
      (:seq (let* ((sizes (integer-range (mapcar #'length like)))
                   (lo (if sizes (car sizes) 0)) (hi (if sizes (+ 3 (cdr sizes)) 6))
                   (draw (probe-generator (second type) (loop for s in like append (coerce s 'list)))))
              (lambda (state)
                (let ((xs (make-array (between lo hi state))))
                  (dotimes (i (length xs) xs) (setf (svref xs i) (funcall draw state)))))))
      (:tuple (let ((draws (loop for part in (rest type) for k from 0
                                 collect (probe-generator part (mapcar (lambda (v) (nth k v)) like)))))
                (lambda (state) (loop for draw in draws collect (funcall draw state)))))
      (:fn (lambda (state)
             (if like (nth (random (length like) state) like)
                 (error "A function can be made up only from functions already seen")))))))

(defun made-up-value (type state &optional like)
  "A single draw. MADE-UP-ROWS shares the same generator over many draws."
  (funcall (probe-generator type like) state))

(defun product-generator (type like)
  "One positive extent per axis, shared by all siblings. A singleton
remains possible even when every observation was larger. Draw values
from the same element distribution as for independent sequences."
  (let* ((limits (loop while (seq-type-p type)
                       collect (if like (+ 3 (reduce #'max like :key #'length)) 6)
                       do (setf type (second type)
                                like (loop for xs in like append (coerce xs 'list)))))
         (item (probe-generator type like)))
    (lambda (state)
      (let ((sizes (loop for n in limits collect (1+ (random n state)))))
        (labels ((draw (dims)
                   (charge *verification-ledger* :shape)
                   (if (null dims) (funcall item state)
                       (let ((a (make-array (car dims))))
                         (dotimes (k (length a) a) (setf (svref a k) (draw (cdr dims))))))))
          (draw sizes))))))

(defun made-up-rows (variables count &key like (seed 20261126) accept rectangles)
  "Draw at most COUNT environments. LIKE gives observed values by name.
With ACCEPT, use bounded rejection sampling. Check the returned count."
  (when (plusp count)
    (let ((state (sb-ext:seed-random-state seed))
          (draws (loop for v in variables for key = (term-head v)
                       for generator = (if (member key rectangles) #'product-generator #'probe-generator)
                       collect (cons key (funcall generator (term-type v) (cdr (assoc key like)))))))
      (loop with n = 0 repeat (if accept (* 64 count) count) while (< n count)
            for env = (loop for (name . draw) in draws collect (cons name (funcall draw state)))
            when (or (null accept) (funcall accept env)) do (incf n) and collect env))))

(defun fuzz-equal (a b &key (count 300) like (seed 20261126) (fuel 200000))
  "Compare the terms A and B on COUNT made-up rows. Returns :TESTED when they agree on all of
them, counting two failures as agreement, and otherwise :REFUTED with the first row on which they
differ. A row on which either term ran out of fuel decides nothing, since a computation that was
cut off has no result to compare: it is not counted as agreement and it is not a refutation. When
every row was like that the answer is :UNDECIDED."
  (let ((variables (equation-variables a b)) (compared 0))
    (unless (equation-context-p a b variables) (return-from fuzz-equal :undecided))
    (dolist (env (made-up-rows variables count :like like :seed seed)
                 (if (plusp compared) :tested :undecided))
      (let ((x (run-term a env :fuel fuel)) (y (run-term b env :fuel fuel)))
        (unless (or (fuel-out-p x) (fuel-out-p y))
          (incf compared)
          (unless (cell= x y) (return (values :refuted env))))))))

(defun first-undefined (predict environments)
  (dolist (env environments nil)
    (let ((value (funcall predict env)))
      (when (status-p value) (return (values env value))))))

(defun fuzz-defined (term environments &key (fuel 200000))
  "The first of ENVIRONMENTS on which TERM has no value, with the status it has there, or nil
when it has a value on all of them."
  (first-undefined (lambda (env) (run-term term env :fuel fuel)) environments))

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
which each claim was put to the test, and :COUNTEREXAMPLE. A solver that survives is graded
:TESTED unless it is already certified. One whose guard held on no row has survived nothing, and
is not graded. An interrupted test can refute a claim on a completed row, but cannot raise the grade.

What this can show is limited, and the limit is in how the rows are made. The result of each row
is computed from a value of the unknown, so every row has a solution. The first claim is then
true by the construction of the replay guard, which holds exactly where the answer gives the
result back; what the count of rows adds is how often the guard held where a solution exists.
The second claim is the one that fuzzing can refute. A check against every solution in a range,
on results that were not computed from a solution, is CHECK-SOLVER."
  (unless (solver-context-p solver)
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
                     (when (and (solver-unique-guard solver) (eq t (value (solver-unique-guard solver) known)))
                       (incf uniquely)
                       (unless (cell= answer (cdr (assoc unknown env)))
                         (setf unique nil counterexample (or counterexample (list :not-unique env)))))))))))
      (dolist (env (made-up-rows (term-variables term) count :seed seed)) (trial env)))
    (cond (counterexample (setf (solver-grade solver) :refuted (solver-certificate solver) nil))
          ((current-solver-evidence-p solver))
          ((and (plusp guarded) (zerop cut))
           (setf (solver-grade solver) :tested
                 (solver-certificate solver) (apply #'attest :tested :fuzzed (solver-statement solver))))
          ((solver-certificate solver) (setf (solver-grade solver) nil (solver-certificate solver) nil)))
    (list :solution solution :unique unique :rows-guarded guarded :rows-unique uniquely
          :undecided (plusp cut) :counterexample counterexample)))
