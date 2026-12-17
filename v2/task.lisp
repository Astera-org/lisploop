(in-package #:lisploop2)

;;; Tasks: a function to be found from rows of inputs and output, and when an answer is accepted.
;;;
;;; Acceptance has three parts (plan sections 7.2 and 8.8).
;;;
;;;   1. Root verification. Every finished program is run on every row by the evaluator, which
;;;      shares only the operators' cell functions with the store that found it.
;;;   2. The size-order rule, inside the search: a conditional is never accepted ahead of a
;;;      smaller term without one.
;;;   3. Held-back rows. The search is repeated with each row left out in turn. If the program
;;;      found without a row does not predict that row, the rows do not determine the answer,
;;;      and the task is reported as underdetermined instead of answered.

;;; A library function that the selection row needs: the elements of S at the positions IDX.
;;; It is TABULATE over AT (plan section 7.1), written here once.
(define-function 'gather '(s idx) (list (seq-of :int) (seq-of :int))
  '(tabulate (length idx) (lambda (i) (at s (at idx i)))))

(defstruct task
  name
  params      ; list of variable terms
  returns     ; the result type
  rows)       ; list of (inputs . output), with inputs a list of values in the order of PARAMS

;;; STATUS is one of:
;;;   :solved           a program was found, verified on every row, and accepted
;;;   :underdetermined  the rows do not determine the answer, for one of two reasons. A
;;;                     parameter has the same value in every row, so its role cannot be seen.
;;;                     Or the search closed the task, or a part every route needs, because so
;;;                     many candidates had been compared that a fit would be expected by
;;;                     chance. A program that fits may still be reported with this status.
;;;   :partial          only when *REQUIRE-DEFINED* is set: a program fits every row and has no
;;;                     value on some made-up row. It is reported and not returned as an answer.
;;;   :unsolved         the budget ended, or every route was exhausted, without either. A term
;;;                     that fits may be reported as held: one that the size-order rule did
;;;                     not let the search accept, because smaller terms were not all ruled out.
;;;   :unverified       a program was accepted that the evaluator does not confirm: a defect
(defstruct outcome
  status
  program     ; the term found on all rows, or nil
  evidence    ; bits by which the program beat the best description without it
  work        ; ledger units spent, including any searches with a row held back
  search-work ; ledger units spent by the search on all rows
  seconds
  held        ; a conditional that fits and was not accepted under the size-order rule
  rival       ; a program of the same size that fits the rows and differs on made-up rows
  notes)      ; why a task is underdetermined, and anything else worth saying

(defun root-problem (task rows)
  (let ((space (make-space (length rows) :name (task-name task))))
    (make-problem
     :label "root" :space space :type (task-returns task)
     :leaves (loop for v in (task-params task) for k from 0
                   collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rows)))
     :target (map 'simple-vector #'cdr rows))))

(defun row-environment (task row)
  (loop for v in (task-params task) for value in (car row) collect (cons (term-head v) value)))

(defun program-value (program task row &key (fuel 1000000))
  (values (run-term program (row-environment task row) :fuel fuel)))

(defun fits-rows-p (program task rows)
  (every (lambda (row) (cell= (cdr row) (program-value program task row))) rows))

(defun confirmed-enough-at-cutoff-p (root held)
  "True when non-strict fit HELD completed at least 1/10 of its confirmation window before budget
exhaustion, preventing last-moment unconfirmed fits from bypassing rival checks (Defect M1)."
  (and (not (fit-strict held))
       (let ((done (- (fit-own held) (- (problem-confirm-limit root) (problem-spent root)))))
         (>= (* 10 done) (fit-own held)))))

(defun solve-rows (task rows budget)
  "Search for a program that gives each row's output from its inputs. Returns the program or nil,
and the root problem. When the budget ends while a partially confirmed non-strict fit is held at
the root, that term is returned: it fits, and only the search for a smaller one was cut short."
  (let* ((root (root-problem task rows))
         (program (advance root budget)))
    (when (and (null program) (problem-held root)
               (confirmed-enough-at-cutoff-p root (problem-held root)))
      (push (format nil "root: the budget ended before every smaller term than ~a was ruled out" (held-term root))
            (search-notes *search*))
      (finalize root)
      (setf program (problem-solution root)))
    (values program root)))

;;; --- rows the kernel makes up, and the rivals that size cannot choose between (section 5.5) ---

(defun task-probe-rows (task count)
  "COUNT made-up rows for TASK, as environments, drawn from the domain its rows show (probe.lisp)."
  (made-up-rows (task-params task) count
                :like (loop for v in (task-params task) for k from 0
                            collect (cons (term-head v)
                                          (mapcar (lambda (row) (nth k (car row))) (task-rows task))))))

(defun single-substitutions (program)
  "Every program got from PROGRAM by replacing one sub-term with one of its alternates."
  (let ((seen '()) (variants '()))
    (labels ((walk (term)
               (unless (member term seen)
                 (push term seen)
                 (dolist (alternate (and (search-alternates *search*) (gethash term (search-alternates *search*))))
                   (pushnew (substitute-term program (list (cons term alternate))) variants))
                 (when (member (term-kind term) '(:app :lam))
                   (mapc #'walk (term-args term))))))
      (walk program))
    (remove program variants)))

(defun find-rival (program task environments &key (rows (task-rows task)) extras)
  "A program of at most PROGRAM's size that fits ROWS of TASK and gives a different result on one
of the made-up ENVIRONMENTS (claim_c_reflection_plan.md section 5 Phase 1.2). Returns the rival and
that environment, or nil."
  (dolist (variant (union extras (single-substitutions program)))
    ;; An alternate is recorded in the bank where it was seen, and a term is one object in every
    ;; bank. So an alternate of a bound variable may be another variable that is bound only in
    ;; some other part of the search. A variant with such a variable is not a program.
    (when (and (subsetp (term-variables variant) (task-params task))
               (<= (term-size variant) (term-size program))
               (fits-rows-p variant task rows))
      (dolist (env environments)
        (unless (cell= (run-term program env :fuel 200000) (run-term variant env :fuel 200000))
          (return-from find-rival (values variant env)))))))

(defun exact-program-residual-bits (root program)
  "Kraft two-mode description length of a 0-exception exact PROGRAM in the same currency as
RECORD-RESIDUAL-CANDIDATE (4-bit header + name-bits + 1-bit exact residual flag + 0.01*size)."
  (+ 5d0
     (let ((*names-in-scope* (scope-names))) (name-bits root program))
     (* 0.01d0 (term-size program))))

(defun prefer-residual-p (root program cand baseline clean-count &key noisy)
  ;; Never overwrite an already-verified 0-error exact PROGRAM unless :NOISY T was explicitly
  ;; requested by the caller (docs/claim_c_phase3_4_audit.md section 1.2 Defect M2, Directive D1.2).
  (and (or (null program) noisy)
       (>= clean-count 5)
       (< (+ (res-cand-bits cand) 14d0) baseline)
       (or (null program)
           (and (or (conditional-term-p program)
                    (>= (term-size program) (max 7 (+ 3 (term-size (res-cand-term cand))))))
                (< (+ (res-cand-bits cand) 3d0)
                   (exact-program-residual-bits root program))))))

(defun adopt-residual-fit (rows program root &key noisy)
  "Adopt a bounded-exception Kraft MDL candidate at ROOT when PROGRAM is NIL (or NOISY is true and
CAND beats PROGRAM in unified Kraft MDL bits; claim_c_phase3_4_audit.md section 1.2 Defect M2)."
  (let* ((cand (and *residual-mdl* (or (null program) noisy) root (problem-best-residual root)))
         (target (and cand (problem-target root)))
         (baseline (and target (column-bits target (problem-type root))))
         (clean (and cand (loop for row in rows for y across target for h across (res-cand-col cand)
                                when (cell= y h) collect row))))
    (if (not (and cand (prefer-residual-p root program cand baseline (length clean) :noisy noisy)))
        (values program rows '() nil)
        (progn
          (push (format nil "root: bounded-residual MDL ~a (~d row diff, ~,1f vs ~,1f bits)"
                        (res-cand-term cand) (res-cand-row-diffs cand) (res-cand-bits cand) baseline)
                (search-notes *search*))
          (values (res-cand-term cand) clean (res-cand-rivals cand) (- baseline (res-cand-bits cand)))))))

(defvar *require-defined* nil
  "When true, a program is returned as an answer only if it has a value on every made-up row.
When false, a made-up row on which it has none is noted and the program is still returned. The
default is false because the made-up rows are drawn one parameter at a time: they can break a
relation between parameters that every row of the task keeps, such as two sequences having one
length, or an index lying inside its sequence. A program that fails only there has not failed.")

(defun collect-cell-ints (val out-ht)
  "Count all integer cells in VAL (returning total integer count) and record distinct non-{0,1}
integers into OUT-HT."
  (cond ((integerp val)
         (unless (or (= val 0) (= val 1)) (incf (gethash val out-ht 0)))
         1)
        ((simple-vector-p val)
         (loop for x across val sum (collect-cell-ints x out-ht)))
        ((consp val)
         (loop for x in val sum (collect-cell-ints x out-ht)))
        (t 0)))

(defun extract-recurring-int-constants (rows)
  "Select at most one dominant non-{0,1} integer recurring in >= 3/4 of ROWS and accounting for
>= 1/4 of all integer cells (with >= 8 occurrences and Elias CONSTANT-SIZE <= 4) so non-zero
background/canvas values enter BANK-LATE-LEAVES at their honest Elias bit cost without privileging 0
or picking uniform-draw integers by chance (second audit section 10 D7)."
  (let ((nrows (length rows)))
    (when (>= nrows 4)
      (let ((row-cnt (make-hash-table :test 'eql))
            (cell-cnt (make-hash-table :test 'eql))
            (total-cells 0)
            (best nil) (best-cells 0))
        (dolist (row rows)
          (let ((seen (make-hash-table :test 'eql)))
            (dolist (in-v (car row)) (incf total-cells (collect-cell-ints in-v seen)))
            (incf total-cells (collect-cell-ints (cdr row) seen))
            (maphash (lambda (v c)
                       (incf (gethash v row-cnt 0))
                       (incf (gethash v cell-cnt 0) c))
                     seen)))
        (maphash (lambda (v rcnt)
                   (let ((ccnt (gethash v cell-cnt 0)))
                     (when (and (>= (* 4 rcnt) (* 3 nrows))
                                (>= ccnt 8)
                                (>= (* 4 ccnt) total-cells)
                                (<= (constant-size v :int) 4d0)
                                (> ccnt best-cells))
                       (setf best v best-cells ccnt))))
                 row-cnt)
        (and best (list best))))))

(defun solve-task (task &key (budget 50000000) hold-back (check-rivals t) (probes 200) noisy)
  "Solve TASK. Returns an OUTCOME. With HOLD-BACK the search is also repeated with each row left
out in turn. When the program found without a row does not predict that row, the rows do not
determine the answer: the outcome is :UNDERDETERMINED, with a note for each such row. With NOISY,
bounded-exception Kraft MDL may also replace an overfitted exact fit when it compresses better."
  (let* ((ledger (setf (kernel-last-ledger *kernel*) (make-ledger))) (rows (task-rows task)) (t0 (get-internal-real-time))
         (*task-problem-memo* (and (eq *use-problem-memo* :task) (make-hash-table :test 'eql)))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                      :extra-constants (extract-recurring-int-constants rows)
                                      :item-spent (and *use-minton-utility* (make-hash-table :test 'equal))
                                      :item-sources (and *use-minton-utility* (make-hash-table :test 'eq))))
         (*names-in-scope* (and *price-by-names* (scope-names)))
         (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
         (constant (and (rest rows)
                        (loop for v in (task-params task) for k from 0
                              when (every (lambda (row) (cell= (nth k (car row)) (nth k (car (first rows)))))
                                          rows)
                                collect v))))
    (multiple-value-bind (program root) (solve-rows task rows budget)
      (unless program (note-terms-still-held))
      (dolist (v constant)
        (push (format nil "the parameter ~a has the same value in every row, so the rows cannot show how the output depends on it"
                      v)
              (search-notes *search*)))
      (let ((search-work (ledger-total ledger)))
        (multiple-value-bind (program fit-rows rival-extras res-evidence)
            (adopt-residual-fit rows program root :noisy noisy)
          (let* ((verified (and program (fits-rows-p program task fit-rows)))
                 ;; fuzzing: rows the kernel makes up, from the domain the task's rows show
                 (environments (and verified (task-probe-rows task probes)))
                 (rival (and verified check-rivals
                             (multiple-value-bind (rival env)
                                 (find-rival program task environments :rows fit-rows :extras rival-extras)
                               (when rival
                                 (push (format nil "the rows do not decide between the program and ~a: both fit every row, and they differ on the made-up input ~a"
                                               rival (mapcar #'cdr env))
                                       (search-notes *search*))
                                 rival)))))
            (when (and res-evidence verified)
              (setf (problem-undetermined root) (and rival t)
                    (problem-evidence root) (and (not rival) res-evidence)
                    (problem-solution root) (and (not rival) program)
                    (problem-winner root) (and (not rival) :leaf)))
            (let* ((undefined (and verified
                                   (multiple-value-bind (env status) (fuzz-defined program environments)
                                     (when env
                                       (push (format nil "the program has no value on the made-up input ~a: ~a"
                                                     (mapcar #'cdr env) status)
                                             (search-notes *search*))
                                       *require-defined*))))
                   (status (cond ((and program (not verified)) :unverified)
                                 ((or constant rival) :underdetermined)
                                 (undefined :partial)
                                 ;; Never report :SOLVED when ADOPT-RESIDUAL-FIT dropped a given row
                                 ;; (second audit section 2.2 S2, section 10 D8).
                                 ((and program (< (length fit-rows) (length rows))) :solved-with-residual)
                                 (program :solved)
                                 ;; the rows do not determine an answer when the evidence rule closed
                                 ;; the root, or closed a part and every route then came to an end.
                                 ;; A search that only ran out of sizes or of memory is unsolved.
                                 ((or (problem-undetermined root)
                                      (and (problem-exhausted root)
                                           (some #'problem-undetermined (search-problems *search*))))
                                  :underdetermined)
                                 (t :unsolved)))
                   (notes (reverse (search-notes *search*))))
              (when (and hold-back (eq status :solved) (>= (length rows) 3))
                (loop for held in rows for k from 0
                      ;; each of these searches is one of its own: it has its own count of classes
                      ;; stored, its own problems, and its own alternates. It charges the same ledger.
                      do (let* ((*search* (make-search-state :ledger ledger
                                                             :alternates (make-hash-table :test 'eq)))
                                (other (solve-rows task (remove held rows :test #'eq)
                                                   (max 1000000 (* 4 search-work)))))
                           (cond ((null other)
                                  (push (format nil "with row ~d held back, no program was found" k) notes))
                                 ((not (cell= (cdr held) (program-value other task held)))
                                  (push (format nil "with row ~d held back the search returns ~a, which does not predict that row"
                                                k other)
                                        notes)
                                  (setf status :underdetermined))))))
              (when *use-minton-utility*
                (commit-minton-utility program status (length rows) search-work))
              (when *record* (settle-record *record*))
              (make-outcome :status status :program program
                            :evidence (problem-evidence root)
                            :work (ledger-total ledger) :search-work search-work
                            :seconds (/ (- (get-internal-real-time) t0)
                                        (float internal-time-units-per-second))
                            :held (and (not program) (problem-held root) (held-term root))
                            :rival rival
                            :notes notes))))))))

;;; --- reading rows written as plain Lisp data ---
;;;
;;; A sequence is written as a list, a tuple as a list, a Boolean as T or NIL, and a function as
;;; (code (x0 x1 ...) body), with body a term over the function's own parameters.

(defun read-type (type)
  "The kernel's type for a type written in v1's notation, where a function is (:code ((0 . T0) ...) T)."
  (cond ((atom type) type)
        ((eq :code (first type))
         (fn-type (mapcar (lambda (input) (read-type (cdr input))) (second type))
                  (read-type (third type))))
        ((eq :seq (first type)) (seq-of (read-type (second type))))
        (t (cons (first type) (mapcar #'read-type (rest type))))))

(defun read-value (datum type)
  (case (type-kind type)
    (:seq (map 'simple-vector (lambda (d) (read-value d (second type))) datum))
    (:tuple (mapcar #'read-value datum (rest type)))
    (:fn (destructuring-bind (params body) (rest datum)
           (let* ((env (mapcar #'cons params (second type)))
                  (term (lam (mapcar #'var params (second type))
                             (parse-term body env (third type)))))
             (make-closure term nil))))
    (t datum)))

(defun read-task (name params returns rows)
  "A task from plain data: PARAMS is a list of (name type), ROWS a list of ((input ...) output)."
  (let* ((types (mapcar (lambda (p) (read-type (second p))) params))
         (returns (read-type returns)))
    (make-task :name name
               :params (mapcar (lambda (p type) (var (first p) type)) params types)
               :returns returns
               :rows (loop for (inputs output) in rows
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output returns))))))

(defun define-from-task (task program)
  "Enter PROGRAM in the library as the function named by TASK, so later tasks may call it."
  (let* ((params (mapcar #'term-head (task-params task)))
         (types (mapcar #'term-type (task-params task)))
         (name (task-name task)))
    (define-op name types (term-type program)
      (lambda (bindings) (declare (ignore bindings))
        (lambda (&rest values) (ev program (pairlis params values))))
      :library t)
    (pushnew name *library*)
    (setf *library* (append (remove name *library*) (list name)))
    name))
