(in-package #:lisploop2)

;;; Laws from collisions, certification on a finite field, and reorientation.

(defun field-bank (p variable-count op-names constants)
  "A bank on every assignment of VARIABLE-COUNT variables X0, X1, ... over the field of P elements."
  (let* ((type (gf p))
         (variables (loop for k below variable-count
                          collect (var (intern (format nil "X~d" k) '#:lisploop2) type))))
    (multiple-value-bind (space leaves) (exhaustive-space variables)
      (let ((bank (make-bank space op-names)))
        (loop for v in variables for (nil . column) in leaves do (add-leaf bank v column))
        (dolist (c constants) (add-constant bank c type))
        bank))))

(defun field-term (sexp p)
  (parse-term sexp `((x0 . ,(gf p)) (x1 . ,(gf p)) (x2 . ,(gf p))) (gf p)))

(deftest test-exhaustive-space
  (multiple-value-bind (space leaves) (exhaustive-space (list (var 'x0 (gf 3)) (var 'x1 (gf 3))))
    (check-equal 9 (space-n space))
    (check-equal (vector 0 0 0 1 1 1 2 2 2) (cdr (assoc 'x0 leaves)) "the first variable varies slowest")
    (check-equal (vector 0 1 2 0 1 2 0 1 2) (cdr (assoc 'x1 leaves))))
  (check-equal '((nil nil) (nil t) (t nil) (t t)) (type-values '(:tuple :bool :bool))))

(deftest test-certification
  (check-equal :certified (certify-equation (field-term '(* x0 (+ x1 x2)) 3)
                                            (field-term '(+ (* x0 x1) (* x0 x2)) 3)))
  (check-equal :certified (certify-equation (field-term '(* x0 (* x0 x0)) 3) (field-term 'x0 3))
               "Fermat's little theorem on GF(3)")
  (multiple-value-bind (verdict counterexample)
      (certify-equation (field-term '(* x0 (* x0 x0)) 5) (field-term 'x0 5))
    (check-equal :refuted verdict)
    (check-equal '((x0 . 2)) counterexample "a refutation comes with a counterexample"))
  ;; an equation between terms that fail on the same rows is certified; one that fails on
  ;; different rows is not
  (check-equal :certified (certify-equation (field-term '(/ (* x0 x1) x1) 3) (field-term '(/ (* x1 x0) x1) 3)))
  (check-equal :refuted (certify-equation (field-term '(/ (* x0 x1) x1) 3) (field-term 'x0 3))))

(deftest test-laws-from-collisions
  (let* ((bank (field-bank 3 3 '(+ *) '(0 1)))
         (book (collect-laws bank :grade :certified))
         (ledger (make-ledger)))
    (enumerate bank 7 ledger most-positive-fixnum)
    (check-equal (bank-collisions bank) (law-book-collisions book))
    (check-equal (law-book-collisions book) (+ (length (law-book-laws book)) (law-book-instances book)))
    ;; every kept law is true, and rewrites its later side to its earlier side
    (check (every (lambda (law) (eq :certified (certify-equation (law-lhs law) (law-rhs law))))
                  (law-book-laws book)))
    (check (every (lambda (law) (term< (law-rhs law) (law-lhs law))) (law-book-laws book)))
    ;; what the store knows: two terms are equal on the space exactly when they share a class
    (flet ((same-class (a b)
             (let ((ca (term-class bank (field-term a 3))) (cb (term-class bank (field-term b 3))))
               (and ca (eq ca cb)))))
      (check (same-class '(+ x1 x0) '(+ x0 x1)))
      (check (same-class '(* (* x0 x1) x2) '(* x0 (* x1 x2))))
      (check (same-class '(* x0 (+ x1 x2)) '(+ (* x0 x1) (* x0 x2))) "distributivity")
      (check (same-class '(+ x0 (+ x0 x0)) 0))
      (check (not (same-class '(+ x0 x1) '(* x0 x1)))))
    ;; the kept laws rewrite an instance of a law to its normal form
    (check (derivable-p (field-term '(+ (* x1 x2) 0) 3) (field-term '(* x1 x2) 3) (law-book-rules book)))
    (check (derivable-p (field-term '(* x2 x1) 3) (field-term '(* x1 x2) 3) (law-book-rules book)))))

(deftest test-certificates-lapse
  ;; a law about a library function is certified under that function's definition
  (define-function 'twice (list 'x0) (list (gf 3)) '(+ x0 x0))
  (let ((law (make-law (field-term '(twice x0) 3) (field-term '(+ x0 x0) 3))))
    (check-equal :certified (certify-law law))
    (check (certificate-current-p (law-certificate law)))
    (check (licenses-elimination-p (law-certificate law)))
    (check-equal '(twice +) (mapcar #'car (certificate-dependencies (law-certificate law))))
    ;; defining the function again makes the certificate lapse, with no flag to remember to clear
    (define-function 'twice (list 'x0) (list (gf 3)) '(* x0 x0))
    (check (not (certificate-current-p (law-certificate law))))
    (check (not (licenses-elimination-p (law-certificate law)))))
  ;; a refuted law gets no certificate, and an observed one never licenses elimination
  (let ((law (make-law (field-term '(* x0 x0) 3) (field-term 'x0 3))))
    (check-equal :refuted (certify-law law))
    (check (null (law-certificate law))))
  (check (not (licenses-elimination-p (attest :tested :sampled (field-term '(+ x0 x1) 3)))))
  ;; a solver certified on its whole domain carries a certificate too
  (let ((solver (reorient '* (list (gf 5) (gf 5)) 0 :op-names '(+ - * / = if) :constants `((,(gf 5) 0 1)))))
    (certify-solver solver)
    (check (licenses-elimination-p (solver-certificate solver)))))

;;; Defect C of docs/v2_integration_audit.md (branch weekend-astra): a collision seen on sampled
;;; rows is not a rule.

(deftest test-rewrite-scope-and-definedness
  (let* ((*kernel* (fresh-kernel))
         (bank (rows-bank '((1 1) (2 1) (3 2)) '(a b) '(+ try /) :constants '(0 1)))
         (book (collect-laws bank :grade :certified)))
    (enumerate bank 5 (make-ledger) 100000)
    (check (plusp (length (law-book-laws book))))
    ;; Closed constant expressions can be exhaustively checked even in this bank.
    (check (every (lambda (r) (null (term-variables (rewrite-rule-from r))))
                  (law-book-rules book))
           "a requested grade cannot certify sampled integer variables"))
  ;; A proof over values does not cover a fault put for a variable: (try x0 x1) = x0 holds for
  ;; every value of x0, and must not drop the recovery of a division by zero.
  (let* ((*kernel* (fresh-kernel))
         (law (make-law (field-term '(try x0 x1) 3) (field-term 'x0 3)))
         (bad (field-term '(try (/ x0 0) x1) 3)))
    (check (null (law-rules law)))
    (check-equal :certified (certify-law law))
    (check (not (law-fault-closed law)))
    (check (eq (law-rhs law) (normalize-by-rules (law-lhs law) (law-rules law))))
    (check (eq bad (normalize-by-rules bad (law-rules law))) "keep the recovery branch"))
  ;; A rule kept in a book lapses with its certificate when an operator it names is defined again.
  (let ((*kernel* (fresh-kernel)))
    (define-function 'field-id '(x0) (list (gf 3)) 'x0)
    (let* ((law (make-law (field-term '(field-id x0) 3) (field-term 'x0 3)))
           (rules (progn (certify-law law) (law-rules law))))
      (check (law-fault-closed law))
      (check (rewrite-at-root (law-lhs law) rules))
      (define-function 'field-id '(x0) (list (gf 3)) '(* x0 x0))
      (check (null (rewrite-at-root (law-lhs law) rules)) "lapsed rule in a retained book"))))

;;; Repairs to the evidence rules (weekend-second-audit.md section 9.2 on branch weekend-astra).

(deftest test-equation-context-and-recertification
  ;; Two terms of different types, or with two variables of one name, are not an equation: no
  ;; check decides them, and they yield no rule. A law that is changed and certified again gets
  ;; a new certificate; the rules read before the change are rules of the old statement.
  (let* ((*kernel* (fresh-kernel))
         (x (var 'x (gf 3))) (y (var 'y (gf 3))) (other (var 'x (gf 5)))
         (zero (const 0 (gf 3))) (field-zero (app '- x x))
         (wrong (make-law field-zero (const 0 :int)))
         (aliased (make-law (app '= x zero) (app '= other (const 0 (gf 5))))))
    (dolist (law (list wrong aliased))
      (check-equal :undecided (certify-law law))
      (check (not (law-rules law)))
      (check (not (law-certificate law)))
      (check-equal :undecided (test-law law)))
    (check (eq field-zero (normalize-by-rules field-zero (law-rules wrong))))
    (check-equal :undecided (certify-equation (var 'i :int) (var 'i :int)))
    (check-equal :undecided (certify-equation (hole 'h :bool) (hole 'h :bool)))
    (let* ((law (make-law (app 'try x y) x))
           (input (app 'try (app '/ x zero) y))
           (rules (progn (certify-law law) (law-rules law))))
      (check (not (law-fault-closed law)))
      (check (eq x (normalize-by-rules (law-lhs law) rules)))
      (setf (law-lhs law) (app '+ x zero))
      (check-equal :certified (certify-law law))
      (check (law-fault-closed law))
      (check (eq input (normalize-by-rules input rules)))
      (check (eq x (normalize-by-rules (law-lhs law) (law-rules law)))))))

(deftest test-inverse-evidence-and-interruption
  ;; A check that fails, or that is cut off by fuel, leaves no positive proof on the solver, and
  ;; a certificate is about one claim: solving for another variable, or with another answer, is
  ;; another claim. A solver without current evidence is not used (SOLVER-ENABLED-P).
  (let* ((*kernel* (fresh-kernel)) (tp (gf 3))
         (u (var 'u tp)) (k (var 'k tp)) (c (var 'c tp))
         (term (app '+ u k)) (ans (app '- c k))
         (s (make-solver :term term :unknown u :result c :answer ans :share 1
                         :guard (true) :unique-guard (true))))
    (check (getf (certify-solver s) :sound))
    (check (solver-enabled-p s))
    (setf (solver-unknown s) k)                       ; the certificate was for u
    (check (not (solver-enabled-p s)))
    (setf (solver-unknown s) u (solver-answer s) (const 0 tp))
    (check (not (solver-enabled-p s)))
    (check (not (getf (certify-solver s) :sound)))    ; a wrong answer: refuted, no certificate
    (check (not (solver-certificate s)))
    (check-equal :refuted (solver-grade s))
    (check (not (solver-enabled-p s)))
    (setf (solver-answer s) ans)
    (certify-solver s)
    (let ((r (certify-solver s :fuel 0)))             ; cut off: undecided, and the proof is gone
      (check (getf r :undecided))
      (check (not (getf r :sound)))
      (check (not (getf r :counterexamples)))
      (check (not (solver-certificate s))))
    (check (getf (test-solver s :count 20 :fuel 0) :undecided))
    (check (not (solver-enabled-p s)))
    (test-solver s :count 20)
    (check (current-solver-evidence-p s))
    (check (eq :tested (solver-grade s)))
    (setf (solver-answer s) (const 0 tp))
    (check (getf (test-solver s :count 30) :counterexample))
    (check (not (solver-certificate s)))
    (setf (solver-answer s) ans (solver-guard s) (false))
    (check-equal 0 (getf (certify-solver s) :rows-guarded))   ; a guard that never holds shows nothing
    (check (not (solver-certificate s)))
    (setf (solver-guard s) (true) (solver-answer s) (const 0 :int))
    (check (getf (certify-solver s) :undecided))              ; an answer of the wrong type
    (check (not (solver-certificate s)))))

(deftest test-fuzzing
  (let ((env '((x . :int) (y . :int) (xs . (:seq :int)))))
    (flet ((term (sexp) (parse-term sexp env)))
      ;; a true law survives and is graded tested; a certificate of that grade licenses no elimination
      (let ((law (make-law (term '(* x (+ y 1))) (term '(+ x (* x y))))))
        (check-equal :tested (test-law law))
        (check-equal :tested (law-grade law))
        (check (certificate-current-p (law-certificate law)))
        (check (not (licenses-elimination-p (law-certificate law)))))
      ;; a law that holds on a small table and not in general is refuted, with the row
      (let ((law (make-law (term '(* x x)) (term '(+ x x)))))   ; true for x = 0 and x = 2
        (multiple-value-bind (verdict row) (test-law law)
          (check-equal :refuted verdict)
          (check (let ((x (cdr (assoc 'x row)))) (/= (* x x) (+ x x))))
          (check-equal :refuted (law-grade law))))
      ;; two failures count as agreement; a failure against a value does not
      (check-equal :tested (fuzz-equal (term '(/ x (- y y))) (term '(mod x (- y y)))))
      (check-equal :refuted (fuzz-equal (term '(/ (* x y) y)) (term 'x)))
      ;; made-up rows stay inside the domain that the rows in hand show
      (let ((rows (made-up-rows (list (var 'x :int) (var 'xs '(:seq :int))) 200
                                :like `((x 2 5 3) (xs ,(vector 1 9) ,(vector 4 4 4))))))
        (check (every (lambda (row) (<= 2 (cdr (assoc 'x row)) 5)) rows))
        (check (every (lambda (row) (<= 2 (length (cdr (assoc 'xs row))) 6)) rows))
        (check (every (lambda (row) (every (lambda (e) (<= 1 e 9)) (cdr (assoc 'xs row)))) rows))
        (check (> (length (remove-duplicates rows :test #'equalp)) 100)))
      ;; and a term that is not defined everywhere is found out, with the row and the fault
      (multiple-value-bind (row status)
          (fuzz-defined (term '(at xs 3)) (made-up-rows (list (var 'xs '(:seq :int))) 50))
        (check (< (length (cdr (assoc 'xs row))) 4))
        (check (fault-p status)))
      (check (null (fuzz-defined (term '(try (at xs 3) 0)) (made-up-rows (list (var 'xs '(:seq :int))) 50)))))))

(deftest test-fuzzing-solvers
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (let ((inner (range -6 6)) (wide (range -12 12)) (scope '(+ - * / mod < = if)))
      (dolist (case '((* 0) (/ 0) (+ 1) (- 0)))
        (destructuring-bind (name position) case
          (let* ((solver (reorient name '(:int :int) position
                                   :ranges (if (= position 0) (list wide inner) (list inner wide))
                                   :inner inner :op-names scope :constants '((:int 0 1)) :max-size 7))
                 (report (test-solver solver)))
            (check (getf report :solution) (format nil "~a: the answer is a solution wherever the guard holds" name))
            (check (getf report :unique) (format nil "~a: it is the only one wherever the uniqueness guard holds" name))
            (check (> (getf report :rows-guarded) 100))
            (check-equal :tested (solver-grade solver))
            (check (not (licenses-elimination-p (solver-certificate solver)))))))
      ;; a uniqueness guard that claims too much is refuted: c = u / k does not determine u when k is 2
      (let ((solver (reorient '/ '(:int :int) 0 :ranges (list wide inner) :inner inner
                              :op-names scope :constants '((:int 0 1)) :max-size 7)))
        (setf (solver-unique-guard solver) (true))
        (let ((report (test-solver solver)))
          (check (getf report :solution))
          (check (not (getf report :unique)))
          (check (getf report :counterexample)))))))

(deftest test-term-order
  (let ((terms (mapcar (lambda (s) (field-term s 3))
                       '(x0 x1 0 (+ x0 x1) (+ x1 x0) (* x0 x1) (+ x0 (* x1 x2)) (* (+ x0 x1) x2)))))
    ;; a strict total order: exactly one of a < b, b < a, a = b
    (dolist (a terms)
      (dolist (b terms)
        (check-equal 1 (count t (list (term< a b) (term< b a) (eq a b))))))
    (check (term< (field-term 'x2 3) (field-term '(+ x0 x0) 3)) "fewer nodes first"))
  ;; ties are broken by name and by value, whichever term was made first
  (let ((later (var 'order-a :int)) (earlier (var 'order-b :int)))
    (check (term< later earlier))
    (check (term< earlier (var 'order-c :int))))
  (check (term< (const 2 :int) (const 3 :int)))
  (check (term< (var 'order-c :int) (const 1 :int)) "a variable before a constant of its size")
  (check (term< (field-term '(* x0 x1) 3) (field-term '(+ x0 x1) 3)) "operators by name"))

(defun laws-of-two-variables (first second)
  "The laws of a bank over two variables of GF(3) with + and *, to five nodes, as they print,
when the variable named FIRST is made before the one named SECOND in a kernel of its own, which
has no terms yet."
  (let* ((*kernel* (fresh-kernel))
         (type (gf 3))
         (made (list (var first type) (var second type)))
         (variables (sort (copy-list made) #'string< :key (lambda (v) (symbol-name (term-head v))))))
    (multiple-value-bind (space leaves) (exhaustive-space variables)
      (let* ((bank (make-bank space '(+ *)))
             (book (progn (loop for v in variables for (nil . column) in leaves do (add-leaf bank v column))
                          (dolist (c '(0 1)) (add-constant bank c type))
                          (collect-laws bank :grade :certified))))
        (enumerate bank 5 (make-ledger) most-positive-fixnum)
        (map 'list #'princ-to-string (law-book-laws book))))))

(deftest test-the-laws-kept-do-not-depend-on-which-term-was-made-first
  (let ((one (laws-of-two-variables 'x0 'x1)) (other (laws-of-two-variables 'x1 'x0)))
    (check (plusp (length one)))
    (check-equal one other)))

(deftest test-reorientation-on-a-field
  ;; the eight arithmetic solvers, from each operator's own table (plan section 8.2; gate X2)
  (let ((type (gf 5)) (expected '((+ 0 (- c k)) (+ 1 (- c k)) (- 0 (+ k c)) (- 1 (- k c))
                                  (* 0 (/ c k)) (* 1 (/ c k)) (/ 0 (* k c)) (/ 1 (/ k c)))))
    (loop for (name position answer) in expected
          do (let* ((solver (reorient name (list type type) position
                                      :op-names '(+ - * / = if) :constants `((,type 0 1))))
                    (report (and (solver-guard solver) (certify-solver solver))))
               (check-equal answer (and (solver-answer solver) (term->sexp (solver-answer solver)))
                            (format nil "~a, argument ~d" name position))
               (check (getf report :sound))
               (check (getf report :exact) "the two guards hold exactly where one solution exists")
               (check-equal :certified (solver-grade solver))))))

(deftest test-reorientation-on-integers
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (let ((inner (range -6 6)) (wide (range -12 12)) (scope '(+ - * / mod < = if)))
      ;; c = u * k: the answer is c / k, and the replay guard is divisibility
      (let* ((s (reorient '* '(:int :int) 0 :ranges (list wide inner) :inner inner
                          :op-names scope :constants '((:int 0 1)) :max-size 7))
             (guard (solver-guard s)))
        (check-equal '(/ c k) (term->sexp (solver-answer s)))
        (check-equal t (values (run-term guard '((k . 3) (c . 12)))))
        (check-equal nil (values (run-term guard '((k . 3) (c . 13)))) "3 does not divide 13")
        (check-equal nil (values (run-term guard '((k . 0) (c . 0)))) "a replay that fails is false")
        (check (solver-unique-guard s))
        (let ((report (check-solver s (list (range -400 400) (range -9 9)) (range -40 40))))
          (check (getf report :sound))
          (check (getf report :exact))))
      ;; c = u / k, with division that rounds down: a solution is u = k * c, unique only when k is 1 or -1
      (let ((s (reorient '/ '(:int :int) 0 :ranges (list wide inner) :inner inner
                         :op-names scope :constants '((:int 0 1)) :max-size 7)))
        (check-equal '(* k c) (term->sexp (solver-answer s)))
        (check-equal 1/6 (solver-share s))
        (let ((report (check-solver s (list (range -400 400) (range -9 9)) (range -40 40))))
          (check (getf report :sound))
          (check (getf report :complete))
          (check (getf report :exact))))
      ;; a boundary creates false dependencies: without the wider range, u looks determined by
      ;; (k, c) more often than it is
      (let ((narrow (reorient '/ '(:int :int) 0 :ranges (list inner inner)
                              :op-names scope :constants '((:int 0 1)) :max-size 3 :budget 1000)))
        (check (> (solver-share narrow) 1/6)))
      ;; mod has no inverse in its first argument
      (let ((s (reorient 'mod '(:int :int) 0 :ranges (list wide inner) :inner inner
                         :op-names scope :constants '((:int 0 1)) :max-size 5)))
        (check-equal 0 (solver-share s))
        (check (null (solver-answer s)))))))

(deftest test-reorientation-of-terms
  ;; the two composite cases of plan section 10, risk 2
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (let ((env '((a . :int) (b . :int) (x . :int))) (inner (range -4 4)) (wide (range -8 8)))
      (let ((s (reorient-term (parse-term '(+ (* a x) b) env) (var 'x :int)
                              :ranges (list inner wide inner) :inner inner
                              :op-names '(+ - * / = if) :constants '((:int 0 1)) :max-size 7
                              :budget 50000000)))
        (check-equal '(/ (- c b) a) (term->sexp (solver-answer s)))
        (check (getf (check-solver s (list (range -5 5) (range -60 60) (range -5 5)) (range -20 20))
                     :exact)))
      (let ((s (reorient-term (parse-term '(+ x x) env) (var 'x :int)
                              :ranges (list wide) :inner inner
                              :op-names '(+ - * / = if) :constants '((:int 0 1)) :max-size 7)))
        (check-equal '(/ c (+ 1 1)) (term->sexp (solver-answer s)))
        (check-equal 1 (solver-share s))
        (check-equal nil (values (run-term (solver-guard s) '((c . 7)))) "an odd number is not x + x")
        (check (getf (check-solver s (list (range -60 60)) (range -30 30)) :exact))))))

(defun t6-define-truncating-functions ()
  "Two functions that stop at the end of their shorter argument, and the one that takes a prefix."
  (define-function 't6-zip-add '(s u) (list (seq-of :int) (seq-of :int))
    '(tabulate (if (< (length u) (length s)) (length u) (length s)) (lambda (i) (+ (at s i) (at u i)))))
  (define-function 't6-zip-sub '(s u) (list (seq-of :int) (seq-of :int))
    '(tabulate (if (< (length u) (length s)) (length u) (length s)) (lambda (i) (- (at s i) (at u i)))))
  (define-function 't6-take '(n s) (list :int (seq-of :int))
    '(tabulate (if (< n (length s)) n (length s)) (lambda (i) (at s i)))))

(defun t6-solver (position prefixes &key (reading-budget 200000))
  "The solver of c = (t6-zip-add s u) for the argument at POSITION. With PREFIXES the table holds
every prefix of a few sequences; without, sequences that share none."
  (flet ((closed (&rest lists)
           (remove-duplicates
            (loop for xs in lists
                  append (loop for n from (if prefixes 0 (length xs)) to (length xs)
                               collect (coerce (subseq xs 0 n) 'simple-vector)))
            :test #'equalp)))
    (reorient 't6-zip-add (list (seq-of :int) (seq-of :int)) position
              :ranges (list (closed '(3 -1 4) '(-2 5 0 7) '(6 1)) (closed '(1 7 -3) '(4 -5 2 2) '(-6 0)))
              :op-names '(t6-zip-add t6-zip-sub t6-take length) :max-size 4 :budget 200000
              :reading-budget reading-budget)))

(deftest test-reorientation-finds-a-reading
  ;; c = s + u, element by element, as far as the shorter of the two goes. Given u and c, s is
  ;; determined only when it is the shorter; when it is the longer, its first (length c) elements
  ;; are. The solver says so: the answer, and beside it what of the unknown the answer equals.
  (t6-define-truncating-functions)
  (let ((*library* '(t6-zip-add t6-zip-sub t6-take)))
    (dotimes (position 2)
      (let ((s (t6-solver position t)))
        (check (< 0 (solver-share s) 1))
        (check-equal '(t6-zip-sub c k) (term->sexp (solver-answer s)))
        (check-equal '(t6-take (length c) u) (term->sexp (solver-reading s)))))
    ;; none is looked for unless work is allowed for it, and the rest of the solver is the same
    (let ((plain (t6-solver 0 t :reading-budget 0)) (read (t6-solver 0 t)))
      (check (null (solver-reading plain)))
      (check-equal (list (solver-share plain) (solver-answer plain) (solver-guard plain))
                   (list (solver-share read) (solver-answer read) (solver-guard read))))
    ;; sequences that share no prefix: no two rows of the table differ in the unknown alone, so
    ;; it looks determined on every row, and no term gives it. The false dependency of a range
    ;; that is not whole
    (let ((apart (t6-solver 0 nil)))
      (check-equal 1 (solver-share apart))
      (check (null (solver-answer apart)))
      (check (null (solver-reading apart)))))
  ;; an unknown that is determined on every row has no reading: it is read whole
  (let ((s (reorient '+ '(:int :int) 0 :ranges (list (list -2 -1 0 1 2) (list -2 -1 0 1 2))
                     :op-names '(+ -) :max-size 3 :reading-budget 200000)))
    (check-equal '(- c k) (term->sexp (solver-answer s)))
    (check (null (solver-reading s))))
  ;; the limit: a reading is found from the answer, and the answer on the rows where the unknown
  ;; is determined. In c = u/2 + k it is determined on no row, since u and its neighbour give the
  ;; same c. Half of it is fixed by k and c on every row, as (- c k), and that is not found
  (flet ((range (lo hi) (loop for v from lo to hi collect v)))
    (let ((s (reorient-term (parse-term '(+ (/ u 2) k) '((u . :int) (k . :int))) (var 'u :int)
                            :ranges (list (range -12 12) (range -6 6)) :inner (range -6 6)
                            :op-names '(+ - * / mod) :constants '((:int 0 1 2)) :max-size 5
                            :budget 200000 :reading-budget 200000)))
      (check-equal 0 (solver-share s))
      (check (null (solver-answer s)))
      (check (null (solver-reading s))))))
