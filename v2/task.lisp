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
;;; It is TABULATE over AT (plan section 7.1), written here once. It only copies elements, so it
;;; has the type of the selection fibre that proposes it: a sequence of anything, Booleans and
;;; nested sequences included. At SEQ(INT) alone, selecting from a sequence of sequences raised an
;;; error before the first comparison (weekend-second-audit.md section 9.2, branch weekend-astra).
(define-function 'gather '(s idx) (list (seq-of '?item) (seq-of :int))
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
  "True when non-strict fit HELD completed at least 1/10 of its confirmation window (or 1/5 when
HELD exceeds *MAX-SIZE* on a <=4-row few-shot task) before budget exhaustion (Defect M1)."
  (and (not (fit-strict held))
       (let ((done (- (fit-own held) (- (problem-confirm-limit root) (problem-spent root))))
             (denom (if (and (problem-space root) (<= (problem-n root) 4)
                             (fit-term held) (> (term-size (fit-term held)) *max-size*))
                        5 10)))
         (>= (* denom done) (fit-own held)))))

(defun run-guard-reserve-pass (task rows root start budget)
  (when (and *use-scope-guards* (null (problem-held root)) (problem-exhausted root)
             (<= (search-classes *search*) *max-classes*)
             (rassoc nil (problem-guards root)))
    (let ((*use-scope-guards* nil)
          (rem (ash (- budget (- (ledger-total (search-ledger *search*)) start)) -2)))
      (if (plusp rem)
          (let ((r2 (root-problem task rows)))
            (values (advance r2 rem) r2))))))

(defun solve-rows (task rows budget)
  "Search for a program that gives each row's output from its inputs. Returns the program or nil,
and the root problem. When the budget ends while a partially confirmed non-strict fit is held at
the root, that term is returned: it fits, and only the search for a smaller one was cut short.
When Stage 3 scope guards deferred entries and the primary pass exhausted cleanly, runs the
reserve pass with all *LIBRARY* entries enabled (§4.1, §4.4)."
  (let* ((start (ledger-total (search-ledger *search*)))
         (root (root-problem task rows))
         (program (advance root budget)))
    (unless program
      (multiple-value-bind (p2 r2) (run-guard-reserve-pass task rows root start budget)
        (if r2 (setf program p2 root r2))))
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

(defun base-term-size (tm &optional env)
  "Expanded base-grammar tree size of TM after unfolding :REFLECTED macro calls (§4.2)."
  (case (term-kind tm)
    (:var (or (cdr (assoc (term-head tm) env)) 1))
    (:lam (+ 1 (base-term-size (term-body tm) env)))
    (:app (let* ((nm (op-name (term-head tm)))
                 (e (if (reflected-name-p nm) (gethash nm (kernel-library-entries *kernel*))))
                 (as (mapcar (lambda (a) (base-term-size a env)) (term-args tm))))
            (if e
                (base-term-size (library-entry-ast nm)
                                (mapcar (lambda (p sz) (cons (first p) sz)) (entry-params e) as))
                (reduce #'+ as :initial-value (price nm)))))
    (t (term-size tm))))

(defun fitting-program-variants (program task rows extras)
  (remove-if-not (lambda (v) (and (subsetp (term-variables v) (task-params task))
                                  (fits-rows-p v task rows)))
                 (union extras (single-substitutions program))))

(defun find-rival (program task environments &key (rows (task-rows task)) extras)
  "A program of at most PROGRAM's size (and expanded base-grammar size) that fits ROWS of TASK and
gives a different result on one of the made-up ENVIRONMENTS (claim_c_reflection_plan.md §5 Phase 1.2)."
  (let ((psz (term-size program)) (pbsz (base-term-size program)))
    (dolist (variant (remove-if (lambda (v)
                                  (or (eq v program) (> (term-size v) psz) (> (base-term-size v) pbsz)))
                                (fitting-program-variants program task rows extras)))
      (let ((hit (find-if (lambda (env)
                            (not (cell= (run-term program env :fuel 200000)
                                        (run-term variant env :fuel 200000))))
                          environments)))
        (if hit (return-from find-rival (values variant hit)))))))

(defun exact-program-residual-bits (root program)
  "Kraft two-mode description length of a 0-exception exact PROGRAM in the same currency as
RECORD-RESIDUAL-CANDIDATE (4-bit header + name-bits + 1-bit exact residual flag + 0.01*size)."
  (+ 5d0
     (let ((*names-in-scope* (scope-names))) (name-bits root program))
     (* 0.01d0 (term-size program))))

(defun prefer-residual-p (root program cand baseline clean-count)
  ;; Never overwrite an already-verified 0-error exact PROGRAM unless :NOISY T was checked by caller.
  (and (>= clean-count 5)
       (< (+ (res-cand-bits cand) 14d0) baseline)
       (or (null program)
           (and (or (conditional-term-p program)
                    (>= (term-size program) (max 7 (+ 3 (term-size (res-cand-term cand))))))
                (< (+ (res-cand-bits cand) 3d0)
                   (exact-program-residual-bits root program))))))

(defun adopt-residual-fit (rows program root &key noisy)
  "Adopt a bounded-exception Kraft MDL candidate at ROOT when PROGRAM is NIL (or NOISY is true and
CAND beats PROGRAM in unified Kraft MDL bits; claim_c_phase3_4_audit.md section 1.2 Defect M2)."
  (let ((cand (if (and *residual-mdl* (or (null program) noisy) root) (problem-best-residual root))))
    (unless (and cand (problem-target root))
      (return-from adopt-residual-fit (values program rows '() nil)))
    (let* ((target (problem-target root))
           (baseline (column-bits target (problem-type root)))
           (clean (loop for row in rows for y across target for h across (res-cand-col cand)
                        when (cell= y h) collect row)))
      (if (not (prefer-residual-p root program cand baseline (length clean)))
          (values program rows '() nil)
          (progn
            (push (format nil "root: bounded-residual MDL ~a (~d row diff, ~,1f vs ~,1f bits)"
                          (res-cand-term cand) (res-cand-row-diffs cand) (res-cand-bits cand) baseline)
                  (search-notes *search*))
            (values (res-cand-term cand) clean (res-cand-rivals cand) (- baseline (res-cand-bits cand))))))))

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
         (unless (member val '(0 1)) (incf (gethash val out-ht 0)))
         1)
        ((or (simple-vector-p val) (consp val))
         (reduce #'+ val :key (lambda (x) (collect-cell-ints x out-ht))))
        (t 0)))

(defun extract-recurring-int-constants (rows)
  "Select at most one dominant non-{0,1} integer recurring in >= 3/4 of ROWS and accounting for
>= 1/4 of all integer cells (with >= 8 occurrences and Elias CONSTANT-SIZE <= 4) (second audit §10 D7)."
  (let ((nrows (length rows)))
    (when (< nrows 4) (return-from extract-recurring-int-constants nil))
    (let ((row-cnt (make-hash-table :test 'eql)) (cell-cnt (make-hash-table :test 'eql))
          (total-cells 0) (best nil) (best-cells 0))
      (dolist (row rows)
        (let ((seen (make-hash-table :test 'eql)))
          (incf total-cells (collect-cell-ints (cons (cdr row) (car row)) seen))
          (maphash (lambda (v c) (incf (gethash v row-cnt 0)) (incf (gethash v cell-cnt 0) c)) seen)))
      (maphash (lambda (v rcnt)
                 (let ((ccnt (gethash v cell-cnt 0)))
                   (when (and (>= (* 4 rcnt) (* 3 nrows)) (<= (max 8 (ceiling total-cells 4)) ccnt)
                              (<= (constant-size v :int) 4d0) (> ccnt best-cells))
                     (setf best v best-cells ccnt))))
               row-cnt)
      (if best (list best)))))

(defun check-hold-back-rows (task rows search-work ledger notes)
  (let ((status :solved))
    (loop for held in rows for k from 0 do
      (let* ((*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
             (other (solve-rows task (remove held rows :test #'eq) (max 1000000 (* 4 search-work)))))
        (cond ((null other) (push (format nil "with row ~d held back, no program was found" k) notes))
              ((not (cell= (cdr held) (program-value other task held)))
               (push (format nil "with row ~d held back the search returns ~a, which does not predict that row"
                             k other)
                     notes)
               (setf status :underdetermined)))))
    (values status notes)))

(defun classify-task-status (program verified constant rival undefined fit-rows rows root)
  (cond ((and program (not verified)) :unverified)
        ((or constant rival) :underdetermined)
        (undefined :partial)
        ((and program (< (length fit-rows) (length rows))) :solved-with-residual)
        (program :solved)
        ((or (problem-undetermined root)
             (and (problem-exhausted root) (some #'problem-undetermined (search-problems *search*))))
         :underdetermined)
        (t :unsolved)))

(defun check-fuzz-undefined (program verified environments)
  (when verified
    (multiple-value-bind (env status) (fuzz-defined program environments)
      (when env
        (push (format nil "the program has no value on the made-up input ~a: ~a" (mapcar #'cdr env) status)
              (search-notes *search*))
        *require-defined*))))

(defun solve-task (task &key (budget 50000000) hold-back (check-rivals t) (probes 200) noisy)
  "Solve TASK. Returns an OUTCOME. With HOLD-BACK the search is also repeated with each row left
out in turn. When the program found without a row does not predict that row, the rows do not
determine the answer: the outcome is :UNDERDETERMINED, with a note for each such row. With NOISY,
bounded-exception Kraft MDL may also replace an overfitted exact fit when it compresses better."
  (let* ((ledger (setf (kernel-last-ledger *kernel*) (make-ledger))) (rows (task-rows task)) (t0 (get-internal-real-time))
         (*task-problem-memo* (and (eq *use-problem-memo* :task) (make-hash-table :test 'eql)))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                      :extra-constants (extract-recurring-int-constants rows)))
         (*names-in-scope* (and *price-by-names* (scope-names)))
         (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
         ;; no construct of this search binds a variable named like an input (BOUND-VAR)
         (*reserved-inputs* (mapcar #'term-head (task-params task)))
         ;; extensions of the vocabulary's bundle are made, and paid for, by this task (wake.lisp)
         (*wake-extensions* (and *use-wake* *vocabulary* (make-hash-table :test 'equal)))
         (*active-sym-catalog* (maybe-active-sym-catalog))
         ;; a solver whose evidence has lapsed, or whose operator is out of scope, is not used
         (*solvers* (remove-if-not #'solver-enabled-p *solvers*))
         (*law-solvers* (remove-if-not #'solver-enabled-p *law-solvers*))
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
          (if (and program (some #'reflected-name-p (term-operators program)))
              (setf program (first (stable-sort (cons program (fitting-program-variants program task fit-rows rival-extras))
                                                #'< :key #'base-term-size))))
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
            (if (and res-evidence verified)
                (if rival
                    (setf (problem-undetermined root) t (problem-evidence root) nil
                          (problem-solution root) nil (problem-winner root) nil)
                    (setf (problem-evidence root) res-evidence
                          (problem-solution root) program (problem-winner root) :leaf)))
            (let* ((undefined (check-fuzz-undefined program verified environments))
                   (status (classify-task-status program verified constant rival undefined fit-rows rows root))
                   (notes (reverse (search-notes *search*))))
              (when (and hold-back (eq status :solved) (>= (length rows) 3))
                (multiple-value-setq (status notes)
                  (check-hold-back-rows task rows search-work ledger notes)))
              (when *record* (settle-record *record*))
              (make-outcome :status status :program program
                            :evidence (problem-evidence root)
                            :work (ledger-total ledger) :search-work search-work
                            :seconds (/ (- (get-internal-real-time) t0)
                                        (float internal-time-units-per-second))
                            :held (if program nil (held-term root))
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

(defun solver-enabled-p (solver)
  "May SOLVER be used in the search now? It is as REORIENT-TERM left it (:OBSERVED) or holds
current evidence for its grade (CURRENT-SOLVER-EVIDENCE-P), so a refuted solver or one with a
lapsed certificate is not; and every term it would put in a program is in scope, so taking a
function out of *LIBRARY* also takes out the solver that inverts it."
  (and (or (eq (solver-grade solver) :observed) (current-solver-evidence-p solver))
       (loop for tm in (cons (solver-reading solver) (solver-statement solver))
             always (or (not tm) (term-in-scope-p tm)))))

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
      :library t :requires (term-definitions program))
    (pushnew name *library*)
    (setf *library* (append (remove name *library*) (list name)))
    name))
