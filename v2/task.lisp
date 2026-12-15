(in-package #:lisploop2)

;;; Tasks: a function to be found from rows of inputs and output, and when an answer is accepted.
;;;
;;; Acceptance has three parts (plan sections 7.2 and 8.8).
;;;
;;;   1. Root verification. Every finished program is run on every row by the evaluator, which
;;;      shares only the operators' cell functions with the store that found it.
;;;   2. The search checks rivals and reports uncertainty. A cutoff, an early
;;;      offer or a new route can return a fit before proving minimal size.
;;;   3. Optional held-back rows. The search is repeated with each row left out in turn. If the program
;;;      found without a row does not predict that row, the rows do not determine the answer,
;;;      and the task is reported as underdetermined instead of answered.

;;; A library function that the selection row needs: the elements of S at the positions IDX.
;;; It is TABULATE over AT (plan section 7.1), written here once. These
;;; operations only copy elements. Give GATHER the same parametric type
;;; as the selection fibre, including booleans and nested sequences.
(define-function 'gather '(s idx) (list (seq-of '?item) (seq-of :int))
  '(tabulate (length idx) (lambda (i) (at s (at idx i)))))

(defstruct task
  name
  params      ; list of variable terms
  returns     ; the result type
  rectangles  ; optional input names with shared positive lengths per axis
  domain      ; optional Boolean term on inputs, used only at validation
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
  row         ; exact root id if a derivation record was requested
  winner      ; name of the accepting route, without its closures
  witnesses   ; evidence of refinement, including failed tentative passes
  wake-banks  ; banks that actually used the multi-step vocabulary
  context     ; :trial or :defer when a provisional input model was read
  screen-cost ; cells actually spent on the input model
  held        ; a conditional that fits and was not accepted under the size-order rule
  rival       ; a program of the same size that fits the rows and differs on made-up rows
  disagreement ; the concrete probe at which rival and program differ
  notes)      ; why a task is underdetermined, and anything else worth saying

(defun task-leaves (task rows)
  (loop for v in (task-params task) for k from 0
        collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rows))))

(defun root-problem (task rows &optional (constructor #'make-problem))
  (funcall constructor
           :label "root" :space (make-space (length rows) :name (task-name task))
           :type (task-returns task) :leaves (task-leaves task rows)
           :target (map 'simple-vector #'cdr rows)))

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

(defun tentative-search-p (root)
  "Reserve work for the unassisted search when a learned model can defer
alternatives. Charge guard evaluation once and reuse the root's answers."
  (or (and *use-wake* *library* *vocabulary*
           (kw-nondegenerate-vbundle-p (vocabulary-vbundle *vocabulary*)))
      *function-laws* *call-contexts*
      (and *use-clique-cuts* (listp *quotient-solvers*) (scope-qsolvers))
      (and *use-dual-charts* (listp *dual-charts*) (scope-dual-charts))
      (and *use-inverses* (find :tested *solvers* :key #'solver-grade))
      (and *use-laws* (find :tested *law-solvers* :key #'solver-grade))
      (and *use-scope-guards*
           (flet ((blocked (name) (not (entry-admitted-on-root-p root name))))
             (or (some #'blocked *library*)
                 (let ((*library* *witness-ops*)) (some #'blocked *library*)))))))

(defun finish-at-cutoff (root)
  (when (and (problem-held root) (confirmed-enough-at-cutoff-p root (problem-held root)))
    (push (format nil "root: the budget ended before every smaller term than ~a was ruled out" (held-term root))
          (search-notes *search*))
    (finalize root)
    (problem-solution root)))

(defun bounded-root-pass (root budget &optional unassisted-tail)
  ;; An interrupted bank is discarded, never resumed with unpaid work. The
  ;; limit includes synchronous setup, which may otherwise consume the reserve.
  (let ((ledger (search-ledger *search*)))
    (or (with-work-limit (ledger budget nil)
          ;; Advice changes priority only. Filters get the separate
          ;; hard reserve and fresh search in SOLVE-ROWS below.
          (advance root budget (and (plusp (hash-table-count (kernel-route-policy *kernel*)))
                                    unassisted-tail)))
        (finish-at-cutoff root))))

(declaim (ftype function solver-enabled-p direct-equations eligible-call-contexts production-allowance))

;; The guarded search and the unassisted retry can use different
;; names. They share one allowance for learned productions.
(defvar *production-reserve* nil)

(defun reserve-witnesses (root)
  ;; Try a missing bank or reopen it if a guard blocked a witness
  ;; name. A guard on an unrelated operator need not restart it.
  (when (or (null *witness-events*)
            (some (lambda (d) (and (not (guard-decision-admitted d))
                                   (member (guard-decision-name d) *witness-ops*)))
                  (problem-guards root)))
    *witness-ops*))

(defun solve-rows (task rows budget &optional (screen-cost 0))
  "Search for a program that gives each row's output from its inputs. Returns the program or nil,
and the root problem. When the budget ends while a partially confirmed non-strict fit is held at
the root, that term is returned: it fits, and only the search for a smaller one was cut short.
The tentative pass gets at most three quarters of the budget. If it misses, a
fresh search without the empirical filters gets all remaining cells (§7.2)."
  (let* ((ledger (search-ledger *search*)) (start (- (ledger-total ledger) screen-cost))
         (*production-reserve*
           (and *scope-policy* (scope-policy-productions *scope-policy*)
                (production-allowance (scope-policy-productions *scope-policy*) budget)))
         (root (root-problem task rows))
         (new (and *scope-policy* (scope-policy-provisional *scope-policy*)))
         (trial (and new (intersection new *library*) (scope-policy-share *scope-policy*)))
         (primary (max screen-cost (floor (* budget (min 3/4 (or trial 1))))))
         ;; Resolve open contexts before restricting equations to
         ;; their directly usable subset. The two can differ.
         (*call-contexts* *call-contexts*) (*function-laws* *function-laws*)
         (tentative (with-work-limit (ledger (- primary screen-cost) t)
                      (when *call-contexts* (setf *call-contexts* (eligible-call-contexts root ledger)))
                      (when *function-laws* (setf *function-laws* (direct-equations root)))
                      (or trial (tentative-search-p root))))
         (preparation (- (ledger-total ledger) start)))
    (when (and *record* (plusp preparation)) (record-step root nil nil preparation 0 nil))
    (let ((program (bounded-root-pass root (- (if tentative primary budget) preparation)
                                      (unless tentative (- budget primary)))))
      (if (or program (not tentative))
          (values program root)
          (let* ((left (- budget (- (ledger-total ledger) start)))
                 (*use-wake* nil) (*vocabulary* nil) (*use-scope-guards* nil)
                 ;; An unvalidated cohort only competes in the first
                 ;; pass. Restore the original grammar for the balance.
                 (*library* (if trial
                                (let ((*library* (remove-if (lambda (n) (member n new)) *library*)))
                                  (active-library))
                                *library*))
                 (*names-in-scope* (and *price-by-names* (let ((*names-in-scope* nil)) (scope-names))))
                 (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
                 (*function-laws* nil) (*call-contexts* nil)
                 (*witness-ops* (unless trial (reserve-witnesses root)))
                 (*witness-basis* (and (or *witness-ops* (null *witness-events*))
                                       (not trial) *witness-basis*))
                 (*use-clique-cuts* nil) (*use-dual-charts* nil)
                 (*solvers* (remove-if-not #'solver-enabled-p (remove :tested *solvers* :key #'solver-grade)))
                 (*law-solvers* (remove-if-not #'solver-enabled-p (remove :tested *law-solvers* :key #'solver-grade)))
                 (*use-laws* (and *use-laws* *law-solvers*))
                 (*use-route-policy* nil) (*use-scope-order* nil) (*use-problem-memo* nil))
            ;; No banks, class caps, tentative rivals or goals cross the pass boundary.
            (setf *search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                              :extra-constants (search-extra-constants *search*)))
            (push (format nil "plain reserve: ~d cells available" left) (search-notes *search*))
            (let ((plain (root-problem task rows)))
              (values (bounded-root-pass plain left) plain)))))))

;;; --- rows the kernel makes up, and the rivals that size cannot choose between (section 5.5) ---

(defun check-input-domain (task rows account)
  "A declared input precondition may constrain unlabelled probes. Never
discard an inconvenient observation or consult its output to do so."
  (dolist (name (task-rectangles task))
    (let* ((index (position name (task-params task) :key #'term-head))
           (type (and index (term-type (nth index (task-params task))))))
      (unless (and index (seq-type-p type)
                   (rectangular-axes (map 'simple-vector (lambda (r) (nth index (car r))) rows) type account))
        (error "Expected nonempty rectangular inputs for ~a" name))))
  (let ((domain (task-domain task)) (*verification-ledger* account))
    (when domain
      (unless (and (term-p domain) (eq :bool (term-type domain)) (not (term-holes domain))
                   (subsetp (term-variables domain) (task-params task))
                   (term-in-scope-p domain))
        (error "Invalid or unavailable input precondition"))
      (loop for row in rows for i from 0 do
        (unless (eq t (run-term domain (row-environment task row) :fuel 200000))
          (error "Input ~d fails the declared precondition" i))))))

(defun task-probe-rows (task count)
  "An undefined predicate or too few valid draws makes review incomplete."
  (made-up-rows (task-params task) count
                :rectangles (task-rectangles task)
                :accept (when (task-domain task)
                          (lambda (env)
                            (let ((v (run-term (task-domain task) env :fuel 200000)))
                              (when (status-p v) (return-from task-probe-rows nil))
                              v)))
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



(defun fitting-program-variants (program task rows extras)
  (let ((size (term-size program)))
    (remove-if-not (lambda (v) (and (not (eq v program)) (<= (term-size v) size)
                                    (subsetp (term-variables v) (task-params task))
                                    (fits-rows-p v task rows)))
                   (union extras (single-substitutions program)))))

(defun program-contractions (program)
  "Shrink an application to a same-typed argument or one of its free
variables. Such a change can be invisible in the enclosing expression
even when the two terms are in distinct local bank classes."
  (let ((seen nil) (out nil))
    (labels ((visit (tm)
               (unless (member tm seen)
                 (push tm seen)
                 (when (eq :app (term-kind tm))
                   (dolist (v (union (term-args tm) (term-variables tm)))
                     (when (equal (term-type v) (term-type tm))
                       (pushnew (substitute-term program (list (cons tm v))) out))))
                 (mapc #'visit (term-args tm)))))
      (visit program))
    out))

(defvar *observe-variants* nil
  "An optional observer of equal or cheaper fits at review. No access to test labels.")

(defun review-reader (program)
  "Each review owns its environments. Store even NIL and fault statuses
on demand, at the same fuel for comparison and definedness."
  (let ((cache (make-hash-table :test 'eq)))
    (lambda (env)
      (multiple-value-bind (value hit) (gethash env cache)
        (when *verification-ledger* (charge *verification-ledger* :verify))
        (if hit value (setf (gethash env cache) (run-term program env :fuel 200000)))))))

(defvar *require-defined* nil
  "NIL reports undefined probes without requiring a total function. T
requires the candidate to return a value on every probe. :TOTAL also
asserts that every legal input has a target value. A rival must then
supply a DIFFERENT VALUE on at least one probe. Use this only with
a sufficient input contract. Independent draws can break a relation
between parameters such as equal lengths or a valid index.")

(defun find-rival (program task environments &key (rows (task-rows task)) extras
                                               (predict (review-reader program)))
  "Any alternative of at most the chosen cost that fits ROWS but differs
on a probe is a rival. Compare calls at their price in this search. The
cost of storing a dictionary definition belongs to admission, not to the
ambiguity test on every use."
  (let ((fits (fitting-program-variants program task rows extras)) (interrupted nil))
    (when *observe-variants* (funcall *observe-variants* fits))
    (flet ((compare-fit (variant require-values)
             (dolist (env environments)
               (let ((a (funcall predict env)) (b (run-term variant env :fuel 200000)))
                 (cond ((or (fuel-out-p a) (fuel-out-p b)) (setf interrupted t))
                       ((and require-values (or (status-p a) (status-p b))))
                       ((not (cell= a b)) (return-from find-rival (values variant env))))))))
      (dolist (variant fits) (compare-fit variant (eq *require-defined* :total)))
      ;; A contraction must still supply another answer. Simply removing
      ;; a fault recovery is insufficient evidence of a different value.
      (dolist (v (program-contractions program))
        (when (fits-rows-p v task rows) (compare-fit v t))))
    ;; Withhold an answer after an interrupted comparison without
    ;; claiming that the input separates any two hypotheses.
    (values nil nil interrupted)))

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
  (cond ((and program (not verified))
         (report-search-defect "~a: verification rejected ~a" (problem-label root) program)
         :unverified)
        ((or constant rival (eq undefined :fuel)) :underdetermined)
        (undefined :partial)
        ((and program (< (length fit-rows) (length rows))) :solved-with-residual)
        (program :solved)
        ((or (problem-undetermined root)
             (and (problem-exhausted root) (some #'problem-undetermined (search-problems *search*))))
         :underdetermined)
        (t :unsolved)))

(defun check-fuzz-undefined (predict environments)
  (when predict
    (multiple-value-bind (env status) (first-undefined predict environments)
      (when env
        (if (fuel-out-p status)
            (progn (push "a definedness check ran out of fuel" (search-notes *search*))
                   (and *require-defined* :fuel))
            (progn
              (push (format nil "the program has no value on the made-up input ~a: ~a"
                            (mapcar #'cdr env) status) (search-notes *search*))
              *require-defined*))))))

(defun solver-enabled-p (solver)
  ;; Reorientation closes over both the operation and the terms learned to
  ;; invert it. An ablation must not resurrect either through this side door.
  (and (or (eq (solver-grade solver) :observed) (current-solver-evidence-p solver))
       (loop for tm in (cons (solver-reading solver) (solver-statement solver))
             always (or (not tm) (term-in-scope-p tm)))))

(defun policy-scope (requested)
  (let ((*library* (remove-if-not (lambda (name) (member name *library*)) requested)))
    (active-library)))

(defun policy-basis (policy)
  (when policy
    (remove-duplicates (remove-if-not (lambda (name) (member name *grammar*))
                                      (scope-policy-basis policy)) :from-end t)))

(defun constant-parameters (task rows)
  (when (rest rows)
    (loop for v in (task-params task) for k from 0
          when (every (lambda (row) (cell= (nth k (car row)) (nth k (caar rows)))) rows)
            collect v)))

(defun note-rival (program task environments fit-rows extras predict)
  (multiple-value-bind (rival env interrupted)
      (find-rival program task environments :rows fit-rows :extras extras :predict predict)
    (when rival
      (push (format nil "the rows do not decide between the program and ~a: both fit every row, and they differ on the made-up input ~a"
                    rival (mapcar #'cdr env))
            (search-notes *search*)))
    (when interrupted (push "a rival comparison ran out of fuel" (search-notes *search*)))
    (values rival env interrupted)))

(defun settle-root (root &optional accepted task)
  (when *record*
    (settle-record *record*)
    (when (and accepted (or (task-domain task) (task-rectangles task)))
      (setf (gethash (problem-row root) (record-contracts *record*))
            (cons (task-domain task) (copy-list (task-rectangles task)))))
    (setf (gethash (problem-row root) (record-accepted *record*)) accepted
          (gethash (problem-row root) (record-root-work *record*)) (ledger-total (search-ledger *search*)))))

(declaim (ftype function tested-templates))

(defun defer-provisional-scope (task ledger budget)
  "Require a positive score to try an unvalidated cohort if an input
model is available. An interrupted reading leaves the trial available."
  (when (and *use-scope-guards* *scope-policy* (scope-policy-language *scope-policy*)
             (intersection *library* (scope-policy-provisional *scope-policy*)))
    (with-work-limit (ledger (floor budget 4) nil)
      ;; The screen must not open a problem, read the target, or leave
      ;; a phantom root in the caller's derivation record.
      (let ((bits (input-language-score (%make-problem :leaves (task-leaves task (task-rows task)))
                                        (scope-policy-language *scope-policy*) ledger)))
        (when (and bits (not (plusp bits))) (scope-policy-provisional *scope-policy*))))))

(defun review-candidate (task raw root constant probes check-rivals noisy)
  ;; Run every potential answer through the independent evaluator before
  ;; looking for disagreement on probes admitted by the task.
  (let ((rows (task-rows task)))
    (multiple-value-bind (program fit-rows extras residual)
        (adopt-residual-fit rows raw root :noisy noisy)
      (let* ((verified (and program (fits-rows-p program task fit-rows)))
             (environments (and verified (task-probe-rows task probes)))
             (incomplete (and verified (task-domain task) (< (length environments) probes)))
             (predict (and verified (review-reader program)))
             (review (and verified check-rivals
                          (multiple-value-list (note-rival program task environments fit-rows extras predict))))
             (rival (first review)) (withheld (or rival incomplete (third review)))
             (undefined (check-fuzz-undefined predict environments)))
        (when incomplete
          (push "too few valid probes under the input precondition" (search-notes *search*)))
        (when (and residual verified)
          (if withheld
              (setf (problem-undetermined root) t (problem-evidence root) nil
                    (problem-solution root) nil (problem-winner root) nil)
              (setf (problem-evidence root) residual
                    (problem-solution root) program (problem-winner root) :leaf)))
        (values program rival
                (classify-task-status program verified constant withheld undefined fit-rows rows root)
                (when rival (second review)))))))

(defun solve-once (task budget account &optional hold-back (check-rivals t) (probes 200) noisy)
  (let* ((ledger (setf (kernel-last-ledger *kernel*) (make-ledger))) (rows (task-rows task)) (t0 (get-internal-real-time))
         (deferred (defer-provisional-scope task ledger budget))
         (screen-cost (ledger-total ledger))
         (*library* (if deferred (remove-if (lambda (nm) (member nm deferred)) *library*) *library*))
         (*library* (active-library))
         (*use-scope-order* (and (not deferred) *use-scope-order*))
         (*use-route-policy* (and (not deferred) *use-route-policy*))
         (*vocabulary* (live-vocabulary *vocabulary*))
         (*names-in-scope* (and *price-by-names* (scope-names)))
         (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
         (*witness-ops* (and *scope-policy* (policy-scope (scope-policy-witnesses *scope-policy*))))
         (*witness-basis* (policy-basis *scope-policy*))
         (*witness-events* nil)
         (*wake-banks* 0)
         (*wake-extensions* (and *use-wake* *vocabulary* (make-hash-table :test 'equal)))
         (*library* (if *scope-policy* (policy-scope (scope-policy-general *scope-policy*)) *library*))
         (*reserved-inputs* (mapcar #'term-head (task-params task)))
         (*solvers* (remove-if-not #'solver-enabled-p *solvers*))
         (*law-solvers* (remove-if-not #'solver-enabled-p *law-solvers*))
         ;; A removed proposal must not trigger a speculative pass merely
         ;; by remaining in the checkpoint's historical list.
         (*function-laws* (remove-if-not #'tested-templates *function-laws*))
         (*task-problem-memo* (and (eq *use-problem-memo* :task) (make-hash-table :test 'eql)))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                      :extra-constants (extract-recurring-int-constants rows)))
         (constant (constant-parameters task rows)))
    (when deferred (push "provisional scope deferred by input model" (search-notes *search*)))
    (multiple-value-bind (program root) (solve-rows task rows budget screen-cost)
      (unless program (note-terms-still-held))
      (dolist (v constant)
        (push (format nil "the parameter ~a has the same value in every row, so the rows cannot show how the output depends on it"
                      v)
              (search-notes *search*)))
      ;; An interruption in the evaluator leaves a settled derivation but
      ;; no accepted program for this root.
      (settle-root root)
      (let ((search-work (ledger-total ledger)) (*verification-ledger* account))
        ;; The optional aggregate account is distinct from the historical
        ;; outcome ledger. It includes evaluation, fuzzing and rival checks.
        (when account (charge account :solve search-work))
        (multiple-value-bind (program rival status disagreement)
            (review-candidate task program root constant probes check-rivals noisy)
          (let ((notes (reverse (search-notes *search*))))
            (when (and hold-back (eq status :solved) (>= (length rows) 3))
              (let ((*verification-ledger* nil))
                (multiple-value-setq (status notes)
                  (check-hold-back-rows task rows search-work ledger notes)))
              (when account (charge account :hold-back (- (ledger-total ledger) search-work))))
            (settle-root root (and (eq status :solved) program) task)
            (make-outcome :status status :program program
                          :row (when *record* (problem-row root))
                          :winner (when (problem-winner root)
                                    (nth (route-number (problem-winner root)) *route-names*))
                          :witnesses (nreverse *witness-events*)
                          :wake-banks *wake-banks*
                          :context (when (plusp screen-cost) (if deferred :defer :trial))
                          :screen-cost screen-cost
                          :evidence (problem-evidence root)
                          :work (ledger-total ledger) :search-work search-work
                          :seconds (/ (- (get-internal-real-time) t0)
                                      (float internal-time-units-per-second))
                          :held (unless program (held-term root))
                          :rival rival :disagreement disagreement :notes notes)))))))

(defun staged-search-p ()
  (and *stage-witnesses* *scope-policy* (member *witness-sites* '(:root :both))
       (not (or (scope-policy-witness-only *scope-policy*) (scope-policy-provisional *scope-policy*)))))

(defun indirect-witnesses-p ()
  "Whether ordinary search can use the composition names after the
independent first attempt. A price for this pass needs both dictionaries."
  (or (eq *witness-sites* :both) (compose-inputs-p) *use-linear-pullbacks*))

(defun search-plan (budget account attempt)
  "ATTEMPT takes a budget and a role, returning a result, a stop flag
and its search work. Return the chosen result and any failed prefix.
Both actual solving and passive validation use this exact composition."
  (unless (staged-search-p) (return-from search-plan (values (funcall attempt budget nil))))
  (let* ((policy *scope-policy*)
         (names (policy-scope (scope-policy-witnesses policy))) (basis (policy-basis policy))
         (general (policy-scope (scope-policy-general policy))))
    (multiple-value-bind (prefix stop spent)
        (when (and (or names basis) (>= budget 4))
          ;; The first root has its own grammar, classes, ledger and
          ;; evidence. Ordinary guesses must never enter this stage.
          ;; SOLVE-ONCE checks word indices against the entire licensed
          ;; dictionary before restricting actual calls to the chosen view.
          (let ((*solvers* nil) (*law-solvers* nil) (*function-laws* nil) (*call-contexts* nil)
                (*use-dual-charts* nil) (*use-clique-cuts* nil)
                (*scope-policy* (make-scope-policy :witnesses names :basis basis :witness-only t
                                                   :productions (scope-policy-productions policy))))
            (funcall attempt (floor budget 4) :witness)))
      (if stop prefix
          ;; In :BOTH mode the first attempt paid only for the root.
          ;; Preserve the independent subproblem grammar in the second.
          (let* ((nested (eq *witness-sites* :both)) (compose (compose-inputs-p))
                 ;; Input transformations and relations may both use
                 ;; these names. Neither reopens the direct root bank.
                 (indirect (indirect-witnesses-p))
                 (*witness-sites* (cond (nested :projected) (indirect nil) (t :root)))
                 (*scope-policy* (make-scope-policy :general general :factored (scope-policy-factored policy)
                                                   :compose-inputs compose
                                                   :witnesses (and indirect names)
                                                   :basis (and nested basis))))
            (values (funcall attempt (remaining-work account (- budget (or spent 0))) :general)
                    prefix))))))

(defun solve-task (task &key (budget 50000000) hold-back (check-rivals t) (probes 200) noisy account
                             (require-defined *require-defined*))
  "Solve TASK. Returns an OUTCOME. With HOLD-BACK the search is also repeated with each row left
out in turn. When the program found without a row does not predict that row, the rows do not
determine the answer. With NOISY, bounded-exception Kraft MDL may also replace an overfitted
exact fit when it compresses better. These two protocols use the original joint schedule.
REQUIRE-DEFINED takes the same settings as *REQUIRE-DEFINED*."
  (check-input-domain task (task-rows task) account)
  ;; Domain checking has already drawn on the caller's hard limit.
  ;; Search runs on a local ledger and posts its bill afterwards, so
  ;; the caller cannot interrupt it directly during this first pass.
  (let ((*require-defined* require-defined)
        (budget (if account (remaining-work account budget) budget))
        (*stage-witnesses* (and *stage-witnesses* (not hold-back) (not noisy))) (bill nil))
    (flet ((attempt (limit role)
             (let ((out (solve-once task limit account hold-back check-rivals probes noisy)))
               (when (eq role :witness) (setf bill (kernel-last-ledger *kernel*)))
               (values out (member (outcome-status out) '(:solved :unverified)) (outcome-work out)))))
      (multiple-value-bind (answer prefix) (search-plan budget account #'attempt)
        (when prefix
          ;; Verification and both attempts are already paid on ACCOUNT.
          ;; Preserve the two separately settled roots for reflection.
          (dolist (pair (ledger-counts bill))
            (charge (kernel-last-ledger *kernel*) (car pair) (cdr pair)))
          (incf (outcome-work answer) (outcome-work prefix))
          (incf (outcome-search-work answer) (outcome-search-work prefix))
          (incf (outcome-seconds answer) (outcome-seconds prefix))
          (setf (outcome-witnesses answer) (append (outcome-witnesses prefix) (outcome-witnesses answer))
                (outcome-notes answer) (append (outcome-notes prefix) (outcome-notes answer))))
        answer))))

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

(defun read-task (name params returns rows &key domain rectangles)
  "PARAMS lists (name type) pairs. ROWS lists ((input ...) output) pairs.
An explicit DOMAIN is Boolean code over PARAMS. RECTANGLES is a list of
input names ranging over nonempty rectangular arrays. Both constrain review."
  (let* ((types (mapcar (lambda (p) (read-type (second p))) params))
         (returns (read-type returns)))
    (make-task :name name
               :params (mapcar (lambda (p type) (var (first p) type)) params types)
               :returns returns
               :rectangles rectangles
               :domain (and domain (parse-term domain (pairlis (mapcar #'first params) types) :bool))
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
