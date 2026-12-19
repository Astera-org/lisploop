(in-package #:lisploop2)

;;; Tasks: a function to be found from rows of inputs and output, and when an answer is accepted.
;;;
;;; Acceptance has three parts (plan sections 7.2 and 8.8).
;;;   1. Root verification by the independent reference evaluator.
;;;   2. The size-order rule inside the search.
;;;   3. Held-back rows to detect underdetermined tasks.
;;; (Polymorphic GATHER is cold-synthesized and installed by gates/prelude.lisp; §6.1, §6.3 #1.)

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

(declaim (ftype function wake-guarded-reserve))

(defun solve-rows (task rows budget)
  "Search for a program that gives each row's output from its inputs. Returns the program or nil,
and the root problem. When the budget ends while a partially confirmed non-strict fit is held at
the root, that term is returned: it fits, and only the search for a smaller one was cut short.
When Stage 4 scope guards put *LIBRARY* entries to sleep and the primary pass exhausted cleanly,
wakes sleeping operators in-place on existing banks (§5.3 #3)."
  (let* ((start (ledger-total (search-ledger *search*)))
         (root (root-problem task rows))
         (program (or (advance root budget) (wake-guarded-reserve root start budget))))
    (when (and (null program) (problem-held root)
               (confirmed-enough-at-cutoff-p root (problem-held root)))
      (push (format nil "root: the budget ended before every smaller term than ~a was ruled out" (held-term root))
            (search-notes *search*))
      (finalize root)
      (setf program (problem-solution root)))
    (values program root)))

;;; --- rows the kernel makes up, and the rivals that size cannot choose between (section 5.5) ---

(defun task-probe-rows (task count)
  "Construct COUNT interventional probe environments for TASK via DESIGN-EXPERIMENT-SPACE, combining
:DOMAIN boundary probes with :VARY-ONE single-parameter interventions anchored at TASK's rows (§5.7 #3, §7.2 #8)."
  (let* ((params (task-params task)) (trows (task-rows task))
         (like (loop for v in params for k from 0
                     collect (cons (term-head v) (mapcar (lambda (row) (nth k (car row))) trows))))
         (np (length params))
         (per-p (if (and (> np 1) trows (> count (* 2 np))) (min 4 (floor count (* 4 np))) 0))
         (n-dom (- count (* np per-p)))
         (dom-rows (if (plusp n-dom)
                       (nth-value 2 (design-experiment-space params n-dom :mode :domain :like like :seed 20261126))
                       '()))
         (vary-rows (when (plusp per-p)
                      (loop for k below np
                            for anchor = (row-environment task (nth (mod k (length trows)) trows))
                            append (rest (nth-value 2 (design-experiment-space params (1+ per-p)
                                                                               :mode :vary-one :like like
                                                                               :vary-index k :fixed-env anchor
                                                                               :seed (+ 20261300 (* 17 k)))))))))
    (append dom-rows vary-rows)))

(defun collect-single-substitutions (program term seen-box variants-box)
  (unless (member term (car seen-box))
    (push term (car seen-box))
    (dolist (alt (and (search-alternates *search*) (gethash term (search-alternates *search*))))
      (pushnew (substitute-term program (list (cons term alt))) (car variants-box)))
    (when (member (term-kind term) '(:app :lam))
      (dolist (a (term-args term)) (collect-single-substitutions program a seen-box variants-box)))))

(defun single-substitutions (program)
  "Every program got from PROGRAM by replacing one sub-term with one of its alternates."
  (let ((seen-box (list '())) (variants-box (list '())))
    (collect-single-substitutions program program seen-box variants-box)
    (remove program (car variants-box))))

(defun base-term-size (tm &optional env)
  "Expanded base-grammar tree size of TM after unfolding :REFLECTED macro calls (§4.2)."
  (case (term-kind tm)
    (:var (or (cdr (assoc (term-head tm) env)) 1))
    (:lam (+ 1 (base-term-size (term-body tm) env)))
    (:app (let* ((nm (op-name (term-head tm)))
                 (e (and (op-reflected-p nm) (gethash nm (kernel-library-entries *kernel*))))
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

(defun best-rival-disambiguator (program rivals environments)
  "Select the probe environment X* in ENVIRONMENTS maximizing distinct outcome predictions across
(PROGRAM . RIVALS), returning (VALUES RIVAL X*) (§5.7 #3 iii, §7.2 #8)."
  (let ((best-r nil) (best-env nil) (best-spread 0))
    (dolist (env environments (values best-r best-env))
      (let* ((p0 (run-term program env :fuel 200000))
             (diffs (loop for rv in rivals for pv = (run-term rv env :fuel 200000)
                          unless (cell= p0 pv) collect (cons rv pv)))
             (spread (1+ (length (remove-duplicates diffs :key #'cdr :test #'cell=)))))
        (when (and diffs (> spread best-spread))
          (setf best-r (caar diffs) best-env env best-spread spread)
          (when (> best-spread (length rivals)) (return (values best-r best-env))))))))

(defun find-rival (program task environments &key (rows (task-rows task)) extras)
  "A program of at most PROGRAM's size (and expanded base-grammar size) that fits ROWS of TASK and
gives a different result on an interventional probe environment X* (claim_c_reflection_plan.md §5 Phase 1.2)."
  (let* ((psz (term-size program)) (pbsz (base-term-size program))
         (rivals (remove-if (lambda (v)
                              (or (eq v program) (> (term-size v) psz) (> (base-term-size v) pbsz)))
                            (fitting-program-variants program task rows extras))))
    (when rivals
      (best-rival-disambiguator program rivals environments))))

(defun prefer-residual-p (root program cand baseline clean-count)
  ;; Never overwrite an already-verified 0-error exact PROGRAM unless :NOISY T was checked by caller,
  ;; and never adopt a bare input leaf (:VAR) identity copy.
  (and (>= clean-count 5)
       (not (eq :var (term-kind (res-cand-term cand))))
       (< (+ (res-cand-bits cand) 14d0) baseline)
       (or (null program)
           (and (or (conditional-term-p program)
                    (>= (term-size program) (max 7 (+ 3 (term-size (res-cand-term cand))))))
                (< (+ (res-cand-bits cand) 3d0)
                   (+ 5d0 (let ((*names-in-scope* (scope-names))) (name-bits root program))
                      (* 0.01d0 (term-size program))))))))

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

(defun verify-and-check-rivals (task rows root program probes check-rivals noisy)
  (multiple-value-bind (program fit-rows rival-extras res-evidence)
      (adopt-residual-fit rows program root :noisy noisy)
    (if (and program (some #'op-reflected-p (term-operators program)))
        (setf program (first (stable-sort (cons program (fitting-program-variants program task fit-rows rival-extras))
                                          #'< :key #'base-term-size))))
    (let* ((verified (and program (fits-rows-p program task fit-rows)))
           (environments (and verified (task-probe-rows task probes)))
           (rival (and verified check-rivals
                       (multiple-value-bind (r env)
                           (find-rival program task environments :rows fit-rows :extras rival-extras)
                         (when r
                           (push (format nil "the rows do not decide between the program and ~a: both fit every row, and they differ on the made-up input ~a"
                                         r (mapcar #'cdr env))
                                 (search-notes *search*))
                           r)))))
      (when (and res-evidence verified)
        (if rival
            (setf (problem-undetermined root) t (problem-evidence root) nil
                  (problem-solution root) nil (problem-winner root) nil)
            (setf (problem-evidence root) res-evidence
                  (problem-solution root) program (problem-winner root) :leaf)))
      (values program verified fit-rows environments rival))))

(defun eval-oracle-via-dsl-experiment (oracle task inputs ledger)
  "Execute external ORACLE through the object-DSL EXPERIMENT operator (ops.lisp §4.1, §6.2 P2)
when arity <= 2, logging trials to :TRIALS and isolating sub-fuel faults."
  (let* ((params (task-params task))
         (oleaves (mapcar (lambda (v val) (cons (term-head v) (vector val))) params inputs))
         (sp (make-space 1 :name :oracle)))
    (if (and (or (fnval-p oracle) (functionp oracle)) (<= 1 (length params) 2))
        (let* ((fnv (if (fnval-p oracle) oracle (make-fnval :oracle (length params) oracle)))
               (fvar (var '%orc (fn-type (mapcar #'term-type params) (task-returns task))))
               (etm (app 'left (apply #'app 'experiment fvar (append params (list (const 50000 :int)))))))
          (svref (run-experiment etm sp (cons (cons '%orc (vector fnv)) oleaves) :ledger ledger) 0))
        (svref (run-experiment oracle sp oleaves :ledger ledger) 0))))

(defun design-oracle-stepping-envs (params rows cvars)
  (let* ((vidx (if cvars (position (first cvars) params :test #'eq) 0))
         (base-env (and rows (mapcar (lambda (v val) (cons (term-head v) val)) params (caar rows)))))
    (nth-value 2 (design-experiment-space params 8
                                          :mode (if (and cvars base-env) :vary-one :domain)
                                          :vary-index (or vidx 0) :fixed-env base-env
                                          :seed 20261225))))

(defun query-oracle-stepping-rows (task rows oracle max-queries ledger)
  "Actively design boundary and :VARY-ONE stepping-stone experiments when initial ROWS are too
sparse (< 4 rows) or leave a parameter constant (IRAE.md §12.2 #1, §12.3 #1)."
  (let* ((params (task-params task)) (cvars (constant-task-params params rows)) (used 0))
    (when (and oracle (plusp max-queries) (or (< (length rows) 4) cvars))
      (let ((cap (min max-queries (max 2 (- 5 (length rows))))))
        (dolist (env (design-oracle-stepping-envs params rows cvars))
          (when (>= used cap) (return))
          (let ((inputs (mapcar (lambda (v) (cdr (assoc (term-head v) env))) params)))
            (unless (find inputs rows :key #'car :test #'cell=)
              (let ((y (eval-oracle-via-dsl-experiment oracle task inputs ledger)))
                (unless (status-p y)
                  (incf used)
                  (setf rows (append rows (list (cons inputs y))))
                  (push (format nil "oracle: active stepping probe ~a -> ~a" inputs y)
                        (search-notes *search*)))))))))
    (values rows used)))

(defun step-oracle-rival-query (task rows raw-program root probes oracle budget ledger)
  (multiple-value-bind (rival env) (find-rival raw-program task (task-probe-rows task probes) :rows rows)
    (unless (and rival env) (return-from step-oracle-rival-query (values raw-program root rows t)))
    (let* ((inputs (mapcar (lambda (v) (cdr (assoc (term-head v) env))) (task-params task)))
           (y (eval-oracle-via-dsl-experiment oracle task inputs ledger)))
      (when (status-p y) (return-from step-oracle-rival-query (values raw-program root rows t)))
      (setf rows (append rows (list (cons inputs y))))
      (push (format nil "oracle: queried ~a -> ~a to separate ~a from ~a" inputs y raw-program rival)
            (search-notes *search*))
      (unless (cell= y (program-value raw-program task (cons inputs y)))
        (let ((rem (- budget (ledger-total ledger))) (saved (search-notes *search*)))
          (when (<= rem 0) (return-from step-oracle-rival-query (values nil root rows t)))
          (setf *search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq))
                (search-notes *search*) saved)
          (multiple-value-setq (raw-program root) (solve-rows task rows rem))))
      (values raw-program root rows nil))))

(defun query-oracle-on-rivals (task rows raw-program root probes check-rivals oracle max-queries budget ledger)
  "Actively disambiguate tying rivals by querying metered external ORACLE via RUN-EXPERIMENT on the
maximally separating probe witness X*, logging every query to :TRIALS (§7.2 #8)."
  (when (and oracle check-rivals)
    (loop repeat (max 0 max-queries) while (and raw-program (fits-rows-p raw-program task rows)) do
      (multiple-value-bind (np nr nrows done)
          (step-oracle-rival-query task rows raw-program root probes oracle budget ledger)
        (setf raw-program np root nr rows nrows)
        (if done (return)))))
  (values raw-program root rows))

(defun constant-task-params (params rows)
  (when (rest rows)
    (loop for v in params for k from 0
          when (every (lambda (row) (cell= (nth k (car row)) (nth k (car (first rows))))) rows)
            collect v)))

(defun solve-task (task &key (budget 50000000) hold-back (check-rivals t) (probes 200) noisy
                             oracle (max-oracle-queries 4))
  "Solve TASK. Returns an OUTCOME. With HOLD-BACK the search is also repeated with each row left
out in turn. When the program found without a row does not predict that row, the rows do not
determine the answer: the outcome is :UNDERDETERMINED, with a note for each such row. With NOISY,
bounded-exception Kraft MDL may also replace an overfitted exact fit when it compresses better.
With ORACLE, sparse/constant-param tables and tying rivals trigger up to MAX-ORACLE-QUERIES metered
object-DSL (EXPERIMENT ...) queries (§7.2 #8, §12.2 #1)."
  (let* ((ledger (setf (kernel-last-ledger *kernel*) (make-ledger))) (rows (task-rows task)) (t0 (get-internal-real-time))
         (*task-problem-memo* (and (member *use-problem-memo* '(:task :frozen)) (make-hash-table :test 'eql)))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)))
         (*names-in-scope* (and *price-by-names* (scope-names)))
         (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
         (*reserved-inputs* (mapcar #'term-head (task-params task)))
         (*wake-extensions* (and *use-wake* *vocabulary* (make-hash-table :test 'equal)))
         (*active-sym-catalog* (maybe-active-sym-catalog))
         (*solvers* (remove-if-not #'solver-enabled-p *solvers*))
         (*law-solvers* (remove-if-not #'solver-enabled-p *law-solvers*)))
    (multiple-value-bind (srows pre-used)
        (query-oracle-stepping-rows task rows oracle max-oracle-queries ledger)
      (setf rows srows)
      (multiple-value-bind (raw-program root) (solve-rows task rows (max 1 (- budget (ledger-total ledger))))
        (multiple-value-setq (raw-program root rows)
          (query-oracle-on-rivals task rows raw-program root probes check-rivals
                                  oracle (- max-oracle-queries pre-used) budget ledger))
      (let ((constant (constant-task-params (task-params task) rows))
            (search-work (ledger-total ledger)))
        (unless raw-program (note-terms-still-held))
        (dolist (v constant)
          (push (format nil "the parameter ~a has the same value in every row, so the rows cannot show how the output depends on it" v)
                (search-notes *search*)))
        (multiple-value-bind (program verified fit-rows environments rival)
            (verify-and-check-rivals task rows root raw-program probes check-rivals noisy)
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
  (when (atom type) (return-from read-type type))
  (case (first type)
    (:code (fn-type (mapcar (lambda (input) (read-type (cdr input))) (second type))
                    (read-type (third type))))
    (:seq (seq-of (read-type (second type))))
    (t (cons (first type) (mapcar #'read-type (rest type))))))

(defun read-value (datum type)
  (case (type-kind type)
    (:seq (map 'simple-vector (lambda (d) (read-value d (second type))) datum))
    (:tuple (mapcar #'read-value datum (rest type)))
    (:fn (destructuring-bind (params body) (rest datum)
           (let* ((env (mapcar #'cons params (second type)))
                  (term (lam (mapcar #'var params (second type))
                             (parse-term body env (third type)))))
             (ev term nil))))
    (t datum)))

(defun solver-enabled-p (solver)
  "May SOLVER be used in the search now? It is as REORIENT-TERM left it (:OBSERVED) or holds
current evidence for its grade (CURRENT-SOLVER-EVIDENCE-P), so a refuted solver or one with a
lapsed certificate is not; and every term it would put in a program is in scope, so taking a
function out of *LIBRARY* also takes out the solver that inverts it."
  (and (or (eq (solver-grade solver) :observed) (current-solver-evidence-p solver))
       (loop for tm in (cons (solver-reading solver) (solver-statement solver))
             always (or (not (term-p tm)) (term-in-scope-p tm)))))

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

(declaim (ftype function define-entry entry-from-task))

(defun define-from-task (task program)
  "Enter PROGRAM in the library as the function named by TASK, so later tasks may call it."
  (define-entry (entry-from-task task program)))
