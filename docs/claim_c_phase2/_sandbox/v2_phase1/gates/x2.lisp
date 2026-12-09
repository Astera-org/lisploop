;;; Gate X2 (plan_v2c.md section 11.2): reorientation.
;;;
;;;   sbcl --script gates/x2.lisp
;;;
;;; Find the eight arithmetic solvers and their guards from operator tables alone: no spec rows,
;;; and no language for the answer terms beyond the operators in scope. The gate is the same
;;; answer terms and guards that the present kernel's milestone code finds, as recorded in
;;; ../baselines/x2/x2-solvers.sexp: eight solvers on each of GF(5), GF(7) and the integers.
;;;
;;; How "the same" is judged. An answer term is compared as text, with the baseline's x0 and x1
;;; written k and c; where the text differs only in the order of the arguments of a commutative
;;; operator, the two are also compared by value. A guard is compared by its truth table over
;;; every pair of grid values, which the baseline records, because the two kernels write
;;; Boolean terms differently: the baseline has IF only, and this kernel has TRY as well.
;;;
;;; Integer division. The baseline's kernel truncates, and its guard tables depend on that
;;; (../baselines/x2/REPORT.md, section 7). This kernel rounds down, since the owner's ruling of
;;; 2 December 2026. So the two baseline records for integer division are solved for an operator
;;; with the baseline's meaning, QUOT, which is defined here and is not part of the kernel. What
;;; reorientation finds for this kernel's own division is printed after the table. It is not
;;; gated, because the baseline has nothing to compare it with.

(load (merge-pathnames "common.lisp" (make-pathname :name nil :type nil :defaults *load-truename*)))
(in-package #:lisploop2)

(defun baseline-records () (read-forms (baseline-path "x2/x2-solvers.sexp")))

(defop quot (:int :int) :int (a b)
  (if (zerop b) (make-fault 'quot (list a b)) (values (truncate a b))))

(defun baseline-division-p (record)
  "True for a baseline record that is about the baseline's own integer division."
  (and (string= "INT" (getf record :domain)) (eq :/ (getf record :operator))))

(defun integer-solver (name position grid op-names)
  "Reorientation of the integer operator NAME at POSITION. The rows solved on have the unknown
in GRID; uniqueness is judged on a range twice as wide, because a finite table creates false
dependencies at its edge."
  (let* ((reach (reduce #'max grid))
         (wide (loop for v from (* -2 reach) to (* 2 reach) collect v)))
    (reorient name '(:int :int) position
              :ranges (if (= position 0) (list wide grid) (list grid wide))
              :inner grid :op-names op-names :constants '((:int 0 1))
              :max-size 7 :budget 20000000)))

(defun rename (sexp)
  "The baseline's variables x0 (the known argument) and x1 (the result), as this kernel's k and c."
  (cond ((eq sexp 'x0) 'k) ((eq sexp 'x1) 'c)
        ((consp sexp) (mapcar #'rename sexp))
        (t sexp)))

(defun domain-type (name)
  (cond ((string= name "INT") :int)
        (t (gf (parse-integer name :start 3 :end (1- (length name)))))))

(defun solve-record (record)
  "Run reorientation for the operator, position and domain of a baseline RECORD."
  (let* ((type (domain-type (getf record :domain)))
         (name (intern (symbol-name (getf record :operator)) '#:lisploop2))
         (position (getf record :unknown))
         (grid (getf record :grid)))
    (cond ((baseline-division-p record)
           (integer-solver 'quot position grid '(+ - * quot mod < = if)))
          ((eq type :int) (integer-solver name position grid '(+ - * / mod < = if)))
          (t (reorient name (list type type) position
                       :op-names '(+ - * / = if) :constants `((,type 0 1)))))))

(defun guard-table (solver grid)
  "The solver's guard over every pair of grid values, in the baseline's layout: one string for
each value of the known argument, one character for each value of the result."
  (loop for k in grid
        collect (map 'string (lambda (c) (if (eq t (run-term (solver-guard solver) `((k . ,k) (c . ,c)))) #\1 #\0))
                     grid)))

(defun answers-agree-p (solver record)
  "True when, wherever the baseline's guard holds, this kernel's answer has the baseline's value."
  (let ((grid (getf record :grid)))
    (loop for k in grid for guard-row in (getf record :guard-on-grid)
          for answer-row in (getf record :answer-on-grid)
          always (loop for c in grid for flag across guard-row for theirs in answer-row
                       always (or (char= flag #\0)
                                  (eql theirs (run-term (solver-answer solver) `((k . ,k) (c . ,c)))))))))

(format t "Gate X2: reorientation~%")
(let ((records (baseline-records)) (t0 (get-internal-real-time))
      (answers-same 0) (guards-same 0) (total-work 0) (total-candidates 0) (failures '())
      (certified 0) (fuzzed 0) (searched 0))
  (format t "~%~7a ~3a ~3a  ~12a ~6a ~7a  ~26a ~9a ~9a ~10a~%" "domain" "op" "arg" "answer" "text" "values"
          "uniqueness guard (extra)" "guard" "work" "baseline")
  (dolist (record records)
    (let* ((solver (solve-record record))
           (grid (getf record :grid))
           (theirs (let ((sexp (rename (let ((*package* (find-package '#:lisploop2)))
                                         (read-from-string (getf record :answer))))))
                     (if (baseline-division-p record) (subst 'quot '/ sexp) sexp)))
           (mine (and (solver-answer solver) (term->sexp (solver-answer solver))))
           (text (equal mine theirs))
           (by-value (and mine (answers-agree-p solver record)))
           (guard (and mine (equal (guard-table solver grid) (getf record :guard-on-grid)))))
      (when (or text by-value) (incf answers-same))
      (when guard (incf guards-same))
      (unless (and (or text by-value) guard)
        (push (list (getf record :domain) (getf record :operator) (getf record :unknown)) failures))
      (incf total-work (solver-work solver))
      (incf total-candidates (solver-candidates solver))
      (format t "~7a ~3a ~3d  ~12a ~6a ~7a  ~26a ~9a ~9:d ~10:d~%"
              (getf record :domain) (symbol-name (getf record :operator)) (getf record :unknown)
              mine (if text "same" "differs") (if by-value "same" "DIFFER")
              (cond ((null (solver-unique-guard solver)) (format nil "none found (share ~,2f)" (solver-share solver)))
                    ((eq (solver-unique-guard solver) (true)) "always")
                    (t (solver-unique-guard solver)))
              (if guard "same" "DIFFERS") (solver-work solver)
              (+ (getf record :work-relation) (getf record :work-discover) (getf record :work-validate)))))
  (format t "~%answer terms the same as the baseline's: ~d of ~d~%" answers-same (length records))
  (format t "guards with the baseline's truth table over the grid: ~d of ~d~%" guards-same (length records))
  (format t "work: ~:d cells and ~:d candidates for all ~d, in ~,2f s. The baseline spent ~:d ledger units by the same count (relation, discovery and validation), in units that are not cells.~%"
          total-work total-candidates (length records) (seconds-since t0)
          (reduce #'+ records :key (lambda (r) (+ (getf r :work-relation) (getf r :work-discover)
                                                  (getf r :work-validate)))))

  ;; this kernel's own integer division, which rounds down
  (format t "~%Integer division as this kernel has it, rounding down, which the baseline does not have (reported, not gated). In the table above the two rows for integer division are solved for the baseline's truncating division, written quot.~%")
  (let ((grid (getf (find-if #'baseline-division-p records) :grid)))
    (dotimes (position 2)
      (let ((solver (integer-solver '/ position grid '(+ - * / mod < = if))))
        (format t "  / arg ~d: answer ~a; guard ~a; uniqueness guard ~a; the unknown is determined on ~,2f of the rows; ~:d cells~%"
                position (or (solver-answer solver) "none found") (or (solver-guard solver) "none")
                (or (solver-unique-guard solver) "none found") (solver-share solver) (solver-work solver)))))

  ;; certification on the fields: the whole domain, not the table
  (format t "~%Certification on the two fields, over every pair (k, c) and every value of the unknown:~%")
  (dolist (p '(5 7))
    (let ((type (gf p)) (sound 0) (exact 0))
      (dolist (name '(+ - * /))
        (dotimes (position 2)
          (let* ((solver (reorient name (list type type) position :op-names '(+ - * / = if)
                                                                   :constants `((,type 0 1))))
                 (report (certify-solver solver)))
            (when (getf report :sound) (incf sound))
            (when (getf report :exact) (incf exact))
            (when (eq :certified (solver-grade solver)) (incf certified)))))
      (format t "  GF(~d): ~d of 8 solvers sound (where the guard holds, the answer is a solution); ~d of 8 exact (the guard and the uniqueness guard hold together exactly where one solution exists)~%"
              p sound exact)))

  ;; on the integers nothing can be exhausted: the solvers are fuzzed on values wider than their tables
  (format t "~%The eight integer solvers, fuzzed on 2,000 made-up rows each (boundary values and -9 to 9):~%")
  (dolist (record (remove-if-not (lambda (r) (string= "INT" (getf r :domain))) records))
    (let* ((solver (solve-record record)) (report (test-solver solver)))
      (when (and (getf report :solution) (getf report :unique) (plusp (getf report :rows-guarded)))
        (incf fuzzed))
      (format t "  ~a arg ~d: the guard held on ~d rows, and the answer was a solution on ~:[NOT all~;all~] of them; ~a; grade ~a~%"
              (symbol-name (getf record :operator)) (getf record :unknown)
              (getf report :rows-guarded) (getf report :solution)
              (cond ((null (solver-unique-guard solver)) "no uniqueness guard was found, so uniqueness is not claimed")
                    ((getf report :unique)
                     (format nil "the uniqueness guard held on ~d rows, and the answer was the value started from on all of them"
                             (getf report :rows-unique)))
                    (t "the uniqueness guard is REFUTED"))
              (solver-grade solver))))

  ;; The fuzzing above makes each result from a value of the unknown, so every row it tries has
  ;; a solution, and its first claim is true by the way the guard is built. This check does not
  ;; share that: for every known value and every result in a range, whether or not any value of
  ;; the unknown gives that result, it searches for every solution and compares.
  (format t "~%The eight integer solvers against a search for every solution: the known argument in -6..6, the result in -12..12, the unknown searched in -80..80:~%")
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (dolist (record (remove-if-not (lambda (r) (string= "INT" (getf r :domain))) records))
      (let* ((solver (solve-record record))
             (ranges (loop for v in (term-variables (solver-term solver))
                           collect (if (eq v (solver-unknown solver)) (range -80 80) (range -6 6))))
             (report (check-solver solver ranges (range -12 12))))
        (when (and (getf report :sound) (getf report :unique)) (incf searched))
        (format t "  ~a arg ~d: sound ~:[NO~;yes~] (where the guard holds, the answer is a solution); unique ~:[NO~;yes~] (where both guards hold, it is the only one); complete ~:[no~;yes~] (the guard holds wherever a solution exists); exact ~:[no~;yes~]~@[~%     first failures: ~a~]~%"
                (symbol-name (getf record :operator)) (getf record :unknown)
                (getf report :sound) (getf report :unique) (getf report :complete) (getf report :exact)
                (and (not (and (getf report :sound) (getf report :unique)))
                     (getf report :counterexamples))))))

  ;; the two composite cases of section 10, risk 2: reported, not gated
  (format t "~%The two composite cases (reported, not gated). Each is solved from its own table.~%")
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (let* ((env '((a . :int) (b . :int) (x . :int)))
           (inner (range -4 4)) (wide (range -8 8)))
      (dolist (case (list (list "a*x + b = c, for x" '(+ (* a x) b) (list inner wide inner)
                                (list (range -5 5) (range -60 60) (range -5 5)) (range -20 20) '((:int 0 1)))
                          (list "x + x = c, for x" '(+ x x) (list wide)
                                (list (range -60 60)) (range -30 30) '((:int 0 1)))))
        (destructuring-bind (label sexp ranges check-ranges check-results constants) case
          (let* ((start (get-internal-real-time))
                 (solver (reorient-term (parse-term sexp env) (var 'x :int)
                                        :ranges ranges :inner inner
                                        :op-names '(+ - * / mod < = if) :constants constants
                                        :max-size 7 :budget 50000000))
                 (report (and (solver-guard solver) (check-solver solver check-ranges check-results))))
            (format t "  ~a~%     answer ~a~%     guard ~a~%     uniqueness guard ~a~%     on a wider grid: sound ~a, exact ~a; work ~:d cells, ~,2f s~%"
                    label (solver-answer solver) (solver-guard solver) (solver-unique-guard solver)
                    (getf report :sound) (getf report :exact) (solver-work solver) (seconds-since start)))))))

  (format t "~%GATE X2~%")
  (format t "  the same answer terms: ~d of ~d~%  the same guards: ~d of ~d~%" answers-same (length records)
          guards-same (length records))
  (format t "  including the unknown-divisor solver and the integer divisibility guard: ~a~%"
          (if (notany (lambda (f) (or (equal f '("INT" :* 0)) (equal f '("INT" :* 1)) (equal (cdr f) '(:/ 1))))
                      failures)
              "yes" "NO"))
  (format t "  certified on GF(5) and GF(7), sound with the uniqueness claim: ~d of 16~%" certified)
  (format t "  on the integers, the claims held on made-up rows where the guard held: ~d of 8; against a search for every solution, sound and unique: ~d of 8~%"
          fuzzed searched)
  (let ((passed (and (null failures) (= certified 16) (= fuzzed 8) (= searched 8))))
    (format t "  ~:[FAILED~@[: differs from the baseline on ~a~]~;passed~]~%" passed (reverse failures))
    (finish-output)
    (sb-ext:exit :code (if passed 0 1))))
