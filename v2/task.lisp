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
  rows        ; list of (inputs . output), with inputs a list of values in the order of PARAMS
  (dataset nil)) ; optional categorical dataset symbol for conservation & guard extraction (IRAE.md §14.6)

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
     :dataset (task-dataset task)
     :leaves (loop for v in (task-params task) for k from 0
                   collect (cons v (map 'simple-vector (lambda (row) (nth k (car row))) rows)))
     :target (map 'simple-vector #'cdr rows))))

(defun row-environment (task row)
  (loop for v in (task-params task) for value in (car row) collect (cons (term-head v) value)))

(defun program-value (program task row &key (fuel 1000000))
  (let ((params (task-params task)) (inputs (car row)))
    (if (and *use-jit-pid* (null (term-holes program)) (not (term-small-binder-free-p program 6))
             (= (length params) (length inputs)))
        (values (run-compiled-term (ensure-adaptive-term-fn program (mapcar #'term-head params))
                                   inputs :fuel fuel))
        (values (run-term program (row-environment task row) :fuel fuel)))))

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

(defvar *use-live-hora-repair* t
  "When true and a >=2M-cell search holds an open root with a verified B_leaf-compressing Hora stone
near cutoff, spend up to a 6.7% budget reserve on live SUBSPACE + DIP-guard Hora repair within the
same metered task ledger, resuming standard enumeration if no repair is found (IRAE.md §14.5-§14.6).")

(declaim (ftype function wake-guarded-reserve wake-reserve-in-place has-sleeping-library-reserve-p
                total-search-progress-cells harvest-root-hora-stone attempt-live-hora-root-repair))

(defun open-root-lifting-fit-p (root)
  (or (and (or *use-size-order* (not (closed-p root))) (problem-held root))
      (some (lambda (q)
              (and (not (closed-p q)) (problem-held q)
                   (multiple-value-bind (r lifted) (lift-approx-to-root q (held-term q))
                     (and (eq r root) lifted (null (term-holes lifted))))))
            (search-problems *search*))))

(defun try-live-hora-repair-reserve (root ledger ceil &optional pre-stone)
  (let* ((stone (or pre-stone
                    (and (null (problem-solution root))
                         (not (problem-undetermined root))
                         (not (open-root-lifting-fit-p root))
                         (harvest-root-hora-stone root (search-problems *search*) nil))))
         (rem (- ceil (ledger-total ledger)))
         (rep (when (and stone (plusp rem))
                (bb-mark-frame-tried! (ensure-blackboard root) (getf stone :term))
                (attempt-live-hora-root-repair root (getf stone :term) rem ledger))))
    (when (and rep (satisfies-p root rep))
      (let ((gain (- (root-leaf-hora-baseline root)
                     (let ((*names-in-scope* (scope-names))) (name-bits root rep)))))
        (push (format nil "root: live Hora SUBSPACE + DIP-guard repair ~a (+~,1f bits over leaf baseline)"
                      rep gain)
              (search-notes *search*))
        (setf (problem-solution root) rep
              (problem-winner root) :tabulate
              (problem-evidence root) gain)
        rep))))

(defun advance-erlangen-or-plain (root start budget ceil res esort ledger)
  (when esort
    (let ((p1 (- (- ceil res (floor budget 3)) (ledger-total ledger))))
      (when (plusp p1)
        (let ((hit (advance root p1)))
          (when hit (return-from advance-erlangen-or-plain hit))))
      (let ((w (wake-guarded-reserve root start (- budget res) t)))
        (when w (return-from advance-erlangen-or-plain w)))))
  (let ((rem1 (- (- ceil res) (ledger-total ledger))))
    (and (plusp rem1)
         (or (advance root rem1) (wake-guarded-reserve root start (- budget res))))))

(defun advance-anytime-pid (root start budget ledger)
  "Closed-loop multi-controller PID supervisor over ROOT's resumable banks (replacing hardcoded
60/40 Erlangen splits, static 1/4 & 14/15 Hora milestones, and exhaustion-only library wakeups):
   1. ERL-PID relaxes S_{Sigma\\{b_0}}-equivariant sort deferral once stiff-sort novelty decays;
   2. LIB-PID wakes Minton :L2 probationary and false-negative scope-guarded *LIBRARY* reserves
      only after primary/Erlangen semantic progress saturates (zero Minton tax while productive);
   3. WHY-PID poses cached diagnostic :SELF / :EXPERIMENT questions on stall (abducing clean
      quotient laws over residual-corrupted near-charts and dynamic target-observable invariants);
   4. HORA-PID triggers live SUBSPACE + DIP-guard residual repair when a high-compression Hora
      stone plateaus (derivative-damped while forward enumeration is still sharpening the stone)."
  (let* ((ceil (+ start budget))
         (hora-on (and (not *use-size-order*) *use-live-hora-repair* *use-hora-residuals*
                       (>= budget 2000000)))
         (hora-cap (if hora-on (min 12000000 (floor budget 15)) 0))
         (hora-spent 0)
         (why-cap (if (and (not *use-size-order*)
                           (or (and *use-live-hora-repair* *use-hora-residuals*)
                               (kernel-why-mechanism-enabled-p :why-obs)
                               (kernel-why-mechanism-enabled-p :why-fiber-sep))
                           (>= budget 300000))
                      (min 4000000 (floor budget 20))
                      0))
         (why-spent 0)
         (tail-checked nil)
         (prev-hg 0d0)
         (slice (max (min budget 90000) (min 3500000 (floor budget 8))))
         (erl-pid (make-pid :kp 0.70d0 :ki 0.25d0 :kd 0.20d0 :cap 2.5d0))
         (lib-pid (make-pid :kp 0.55d0 :ki 0.20d0 :kd 0.18d0 :cap 2.5d0))
         (why-pid (make-pid :kp 0.60d0 :ki 0.25d0 :kd 0.15d0 :cap 2.5d0))
         (hora-pid (make-pid :kp 0.65d0 :ki 0.20d0 :kd 0.30d0 :cap 2.5d0)))
    (loop
      (when (or (problem-solution root) (problem-undetermined root))
        (return (problem-solution root)))
      (let ((rem (- ceil (ledger-total ledger))))
        (when (<= rem 0) (return (problem-solution root)))
        (when (problem-exhausted root)
          (unless (wake-reserve-in-place root ceil :wake-cat t :wake-guards t)
            (let ((bb (ensure-blackboard root)))
              (when (and (not *use-size-order*) *use-live-hora-repair* *use-hora-residuals*
                         (not (member :why-chart-scan (bb-why-stages bb) :test #'eq))
                         (>= rem 30000))
                (bb-ask-why-stalled! bb root :budget (min 45000 (floor rem 3)) :ledger ledger))
              (let* ((nc-p (and (not *use-size-order*) *use-live-hora-repair* *use-hora-residuals*
                                (member :near-chart-hora (bb-why-stages bb) :test #'eq)))
                     (ecap (if hora-on hora-cap (if nc-p (min 2000000 (floor budget 4)) 0)))
                     (erem (- ceil (ledger-total ledger))))
                (when (and (or hora-on nc-p) (plusp erem) (< hora-spent ecap))
                  (try-live-hora-repair-reserve root ledger
                                                (+ (ledger-total ledger) (min erem (- ecap hora-spent)))))))
            (return (problem-solution root))))
        (let* ((tail-res (if (and hora-on (not tail-checked) (< hora-spent (floor hora-cap 2)))
                             (min (- hora-cap hora-spent) (floor budget 30))
                             0))
               (step-bud (min slice (max 1 (- rem tail-res))))
               (s0 (ledger-total ledger))
               (p0 (total-search-progress-cells))
               (c0 (search-classes *search*))
               (t0 (total-search-tries))
               (put0 (search-cat-put-off *search*))
               (h0 (held-term root)))
          (when (advance root step-bud) (return (problem-solution root)))
          (update-jit-pid! *kernel*)
          (let* ((ds (max 1 (- (ledger-total ledger) s0)))
                 (dp (max 0 (- (total-search-progress-cells) p0)))
                 (dact (+ (max 0 (- (search-classes *search*) c0))
                          (max 0 (- (total-search-tries) t0))))
                 (dput (max 0 (- (search-cat-put-off *search*) put0)))
                 (frac (/ (float (- (ledger-total ledger) start) 1d0) (float (max 1 budget) 1d0)))
                 (novelty (if (or (not (eq h0 (held-term root))) (open-root-lifting-fit-p root))
                              1d0
                              (min 1d0 (/ (float dp 1d0) (float (* 2 ds) 1d0))))))
            ;; 1. Elastic Erlangen cross-sort relaxation PID (driven by real-time sort-deferral friction)
            (when (and (not (bb-stage-woken-p (ensure-blackboard root) :cat-sort))
                       (plusp (search-cat-put-off *search*))
                       (not (open-root-lifting-fit-p root)))
              (let* ((friction (/ (float dput 1d0) (float (max 1 (+ dput dact)) 1d0)))
                     (u (pid-update erl-pid (- friction 0.42d0) -0.4d0 1.5d0)))
                (when (or (>= u 0.22d0) (>= frac 0.56d0))
                  (wake-reserve-in-place root ceil :wake-cat t))))
            ;; 2. Online Minton :L2 & guarded-library reserve relaxation PID (incremental top-K slice)
            (let ((bb (ensure-blackboard root)))
              (when (and (has-sleeping-library-reserve-p root)
                         (not (bb-stage-woken-p bb :guarded-lib-top))
                         (not (open-root-lifting-fit-p root))
                         (or (bb-stage-woken-p bb :cat-sort)
                             (zerop (search-cat-put-off *search*))))
                (let ((u (pid-update lib-pid (- 0.35d0 novelty) -0.4d0 1.5d0)))
                  (when (or (and (>= frac 0.25d0) (>= u 0.30d0))
                            (>= frac 0.65d0))
                    (wake-reserve-in-place root ceil :wake-guards t :max-wake 6)))))
            ;; 3. Deliberate stall-triggered & Minton-accounted "Why?" diagnostic PID
            (let ((bb (ensure-blackboard root)))
              (when (and (< why-spent why-cap)
                         (not (closed-p root)) (not (open-root-lifting-fit-p root))
                         (or (bb-stage-woken-p bb :cat-sort) (zerop (search-cat-put-off *search*)))
                         (bb-has-pending-why-diagnostic-p bb root frac budget))
                (let ((u (pid-update why-pid (- 0.32d0 novelty) -0.4d0 1.5d0)))
                  (when (or (>= u 0.28d0)
                            (and (>= frac 0.32d0)
                                 (or (bb-has-untried-near-chart-p bb root)
                                     (bb-has-untried-parked-fiber-p bb root)))
                            (>= frac 0.50d0))
                    (let ((w-bud (min (- why-cap why-spent) (- ceil (ledger-total ledger)) 50000))
                          (ws0 (ledger-total ledger)))
                      (when (>= w-bud 15000)
                        (setf (pid-int why-pid) 0d0 (pid-out why-pid) 0d0)
                        (bb-ask-why-stalled! bb root :budget w-bud :ledger ledger)
                        (incf why-spent (- (ledger-total ledger) ws0))))))))
            ;; 4. Live Hora SUBSPACE residual repair PID (derivative-damped on active sharpening)
            (let* ((bb (ensure-blackboard root))
                   (nc-p (and (not *use-size-order*) *use-live-hora-repair* *use-hora-residuals*
                              (member :near-chart-hora (bb-why-stages bb) :test #'eq)))
                   (eff-cap (if hora-on hora-cap (if nc-p (min 2000000 (floor budget 4)) 0))))
              (when (and (or hora-on nc-p) (< hora-spent eff-cap)
                         (not (closed-p root)) (not (open-root-lifting-fit-p root)))
                (let* ((stone (harvest-root-hora-stone root (search-problems *search*) nil))
                       (gain (if stone (float (or (getf stone :gain) 0d0) 1d0) 0d0))
                       (g (min 1.5d0 (/ gain 24d0)))
                       (dg (max 0d0 (- g prev-hg)))
                       (err (if stone
                                (+ (- g 0.35d0) (* 0.25d0 (- 0.30d0 novelty)) (- (* 1.2d0 dg)))
                                -0.35d0))
                       (u (pid-update hora-pid err -0.5d0 1.5d0)))
                  (setf prev-hg g)
                  (when (and stone (or nc-p (>= u 0.40d0) (and (>= frac 0.88d0) (>= gain 10d0))))
                    (let* ((h-rem (min (- eff-cap hora-spent) (- ceil (ledger-total ledger))))
                           (h-bud (min h-rem
                                       (max (if nc-p 120000 250000)
                                            (round (* (max 0.45d0 (min 1.25d0 (+ 0.5d0 u)))
                                                      (floor budget (if nc-p 6 14)))))))
                           (hs0 (ledger-total ledger)))
                      (when (plusp h-bud)
                        (setf (pid-int hora-pid) 0d0 (pid-out hora-pid) 0d0)
                        (when (try-live-hora-repair-reserve root ledger (+ hs0 h-bud) stone)
                          (return (problem-solution root)))
                        (incf hora-spent (- (ledger-total ledger) hs0))))))))
            (when (and (plusp tail-res) (<= (- ceil (ledger-total ledger)) tail-res))
              (setf tail-checked t))))))))

(defun advance-with-live-hora (root start budget ledger)
  "Anytime staged search + elastic Erlangen primary/reserve pass + live Hora SUBSPACE repair on the
same resumable ROOT and banks: delegates to closed-loop ADVANCE-ANYTIME-PID when *USE-ANYTIME-PID*
is active (budget >= 100k), retaining the open-loop schedule as an ablation baseline (IRAE.md §14.7)."
  (when (and *use-anytime-pid* (>= budget 100000))
    (return-from advance-with-live-hora (advance-anytime-pid root start budget ledger)))
  (let ((esort (root-erlangen-sort root)))
    (if (not (and *use-live-hora-repair* *use-hora-residuals* (>= budget 2000000)))
        (or (and esort (>= budget 100000)
                 (or (advance root (floor (* 3 budget) 5))
                     (wake-guarded-reserve root start budget t)))
            (let ((rem (- (+ start budget) (ledger-total ledger))))
              (and (plusp rem) (advance root rem)))
            (wake-guarded-reserve root start budget))
        (let* ((ceil (+ start budget))
               (res (min 12000000 (floor budget 15)))
               (m1-bud (and (>= budget 4000000) (floor budget 4))))
          (or (and m1-bud (advance root m1-bud))
              (and m1-bud (not (open-root-lifting-fit-p root))
                   (try-live-hora-repair-reserve root ledger (+ (ledger-total ledger) (floor res 2))))
              (advance-erlangen-or-plain root start budget ceil res esort ledger)
              (try-live-hora-repair-reserve root ledger ceil)
              (let ((rem2 (- ceil (ledger-total ledger))))
                (and (plusp rem2)
                     (or (advance root rem2) (wake-guarded-reserve root start budget)))))))))

(defun lifted-child-cutoff-cand (ep root cur-best)
  (when (and (not *use-size-order*)
             (>= (problem-depth ep) 2) (eq root (problem-root ep))
             (problem-held ep) (not (problem-undetermined ep))
             (> (term-size (held-term ep)) *max-size*)
             (confirmed-enough-at-cutoff-p ep (problem-held ep)))
    (multiple-value-bind (r lifted) (lift-approx-to-root ep (held-term ep))
      (when (and (eq r root) lifted (null (term-holes lifted))
                 (or (null cur-best) (< (term-size lifted) (term-size cur-best)))
                 (satisfies-p root lifted))
        (let ((ev (- (problem-baseline root)
                     (let ((*names-in-scope* (scope-names))) (name-bits root lifted)))))
          (when (and (>= ev *min-macro-conditional-evidence*)
                     (not (and (conditional-term-p lifted)
                               (needs-strict-conditional-p root lifted ev))))
            (cons lifted ev)))))))

(defun lift-confirmed-child-fit (root)
  "When ROOT reaches budget cutoff with no root-level held fit, lift the smallest confirmed non-strict
held fit along a single-hole construct spine (e.g. nested TABULATE) to ROOT (IRAE.md §14.7)."
  (when (and (null (problem-solution root)) (null (problem-held root))
             (not (problem-undetermined root)) (problem-baseline root))
    (let ((best nil) (best-ev 0d0))
      (dolist (ep (search-problems *search*))
        (let ((hit (lifted-child-cutoff-cand ep root best)))
          (when hit (setf best (car hit) best-ev (cdr hit)))))
      (when best
        (push (format nil "root: lifted confirmed child fit ~a at budget cutoff" best)
              (search-notes *search*))
        (setf (problem-solution root) best
              (problem-winner root) :tabulate
              (problem-evidence root) best-ev)
        best))))

(defun solve-rows (task rows budget)
  "Search for a program that gives each row's output from its inputs. Returns the program or nil,
and the root problem. When the budget ends while a partially confirmed non-strict fit is held at
the root (or along a confirmed single-hole TABULATE spine), that term is returned. When Stage 4
scope guards put *LIBRARY* entries to sleep and the primary pass exhausted cleanly, wakes sleeping
operators in-place on existing banks (§5.3 #3, §14.7)."
  (let* ((ledger (search-ledger *search*))
         (start (ledger-total ledger))
         (root (root-problem task rows))
         (program (advance-with-live-hora root start budget ledger)))
    (when (and (null program) (problem-held root)
               (confirmed-enough-at-cutoff-p root (problem-held root)))
      (push (format nil "root: the budget ended before every smaller term than ~a was ruled out" (held-term root))
            (search-notes *search*))
      (finalize root)
      (setf program (problem-solution root)))
    (when (null program)
      (setf program (lift-confirmed-child-fit root)))
    (values program root)))

;;; --- rows the kernel makes up, and the rivals that size cannot choose between (section 5.5) ---

(defun collect-typed-atoms (val tp pools)
  (case (type-kind tp)
    (:seq (when (simple-vector-p val)
            (loop for e across val do (collect-typed-atoms e (second tp) pools))))
    (:tuple (when (consp val)
              (mapc (lambda (e sub) (collect-typed-atoms e sub pools)) val (rest tp))))
    ((:int :bool :gf) (pushnew val (gethash tp pools) :test #'cell=))))

(defun perturb-value-atoms (val tp pools state)
  "Domain-agnostic leaf-atom perturbation preserving container shape (IRAE.md §14.6)."
  (case (type-kind tp)
    (:seq (map 'simple-vector (lambda (e) (perturb-value-atoms e (second tp) pools state)) val))
    (:tuple (mapcar (lambda (e sub) (perturb-value-atoms e sub pools state)) val (rest tp)))
    ((:int :bool :gf)
     (let ((pool (gethash tp pools)))
       (if (and pool (zerop (random 2 state))) (nth (random (length pool) state) pool) val)))
    (t val)))

(defun dataset-env-obeys-laws-p (ds-name params io-laws env)
  (and (every (lambda (v)
                (let* ((tp (term-type v))
                       (laws (dataset-input-laws ds-name tp))
                       (val (cdr (assoc (term-head v) env :test #'eq))))
                  (or (null laws) (dataset-laws-hold-on-col-p laws tp (vector val)))))
              params)
       (or (null io-laws)
           (let ((lvs (loop for v in params
                            collect (cons v (vector (cdr (assoc (term-head v) env :test #'eq)))))))
             (dataset-io-laws-hold-on-leaves-p io-laws params lvs nil)))))

(defun dataset-manifold-probes (ds-name params io-laws count seed)
  "Sample up to COUNT fresh probe environments from DS-NAME's :DATASET-LAWS witness samples via
generic leaf-atom perturbation, keeping only environments certified by DS-NAME's conservation laws."
  (let ((state (sb-ext:seed-random-state seed)) (pools (make-hash-table :test 'equal)) (out '()))
    (dolist (v params)
      (let ((samps (dataset-input-samples ds-name (term-type v))))
        (when samps
          (loop for s across samps do (collect-typed-atoms s (term-type v) pools)))))
    (loop repeat (* 2 count) while (< (length out) count)
          for env = (loop for v in params for tp = (term-type v)
                          for samps = (dataset-input-samples ds-name tp)
                          for raw = (if (and samps (plusp (length samps)))
                                        (perturb-value-atoms (svref samps (random (length samps) state)) tp pools state)
                                        (made-up-value tp state nil 6))
                          collect (cons (term-head v) raw))
          when (dataset-env-obeys-laws-p ds-name params io-laws env) do (push env out))
    (nreverse out)))

(defun infer-compatible-dataset-from-instances (params rtype task-rows)
  "When an unlabeled task's given TASK-ROWS satisfy a unique learned :DATASET-LAWS manifold in
KERNEL-INSTANCES, return that dataset symbol so probe synthesis stays on the certified manifold."
  (when (and task-rows params)
    (let* ((ptypes (mapcar #'term-type params))
           (cands '()))
      (maphash (lambda (key row)
                 (declare (ignore row))
                 (when (and (consp key) (eq :dataset-laws (first key))
                            (member (third key) ptypes :test #'equal))
                   (pushnew (second key) cands :test #'eq)))
               (kernel-instances *kernel*))
      (let ((matches
              (remove-if-not
               (lambda (ds)
                 (let ((io-laws (dataset-io-laws ds ptypes rtype))
                       (in-io (remove-if-not #'dataset-io-law-input-only-p
                                             (dataset-io-laws ds ptypes rtype)))
                       (has-in (some (lambda (tp) (dataset-input-laws ds tp)) ptypes)))
                   (and (or has-in in-io)
                        (every (lambda (v)
                                 (let* ((tp (term-type v))
                                        (k (position v params :test #'eq))
                                        (col (map 'simple-vector (lambda (r) (nth k (car r))) task-rows))
                                        (laws (dataset-input-laws ds tp)))
                                   (or (null laws) (dataset-laws-hold-on-col-p laws tp col))))
                               params)
                        (or (null io-laws)
                            (let ((lvs (loop for v in params for k from 0
                                             collect (cons v (map 'simple-vector
                                                                  (lambda (r) (nth k (car r)))
                                                                  task-rows))))
                                  (ycol (map 'simple-vector #'cdr task-rows)))
                              (dataset-io-laws-hold-on-leaves-p io-laws params lvs ycol))))))
               cands)))
        (and (= 1 (length matches)) (first matches))))))

(defun filter-probes-by-dataset-laws (ds-name params rtype raw-envs count &optional task-rows)
  "Restrict synthetic probes to the manifold certified by DS-NAME's :DATASET-LAWS & input-only
:DATASET-IO-LAWS in KERNEL-INSTANCES (inferring a unique compatible dataset when DS-NAME is NIL),
replenishing from law-certified manifold perturbations when needed (IRAE.md §14.6-§14.7)."
  (let ((eff-ds (or ds-name (infer-compatible-dataset-from-instances params rtype task-rows))))
    (unless eff-ds (return-from filter-probes-by-dataset-laws raw-envs))
    (let* ((ptypes (mapcar #'term-type params))
           (io-laws (remove-if-not #'dataset-io-law-input-only-p (dataset-io-laws eff-ds ptypes rtype)))
           (has-laws (or io-laws (some (lambda (tp) (dataset-input-laws eff-ds tp)) ptypes))))
      (unless has-laws (return-from filter-probes-by-dataset-laws raw-envs))
      (let* ((kept (remove-if-not (lambda (env) (dataset-env-obeys-laws-p eff-ds params io-laws env)) raw-envs))
             (need (max 0 (- count (length kept))))
             (extra (if (plusp need) (dataset-manifold-probes eff-ds params io-laws need 20261501) '())))
        (or (append kept extra) raw-envs)))))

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
    (filter-probes-by-dataset-laws (task-dataset task) params (task-returns task)
                                   (append dom-rows vary-rows) count trows)))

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
  "Expanded base-grammar size of TM after unfolding :REFLECTED macro calls, aligned with
codec.lisp so CALL and LAMBDA nodes pay honest cost without a 1-arg CBV-LET free-lunch discount."
  (case (term-kind tm)
    (:var (or (cdr (assoc (term-head tm) env)) 1d0))
    (:lam (let* ((bnames (mapcar #'term-head (term-head tm)))
                 (sub-env (if env
                              (remove-if (lambda (kv) (member (car kv) bnames :test #'eq)) env)
                              nil)))
            (+ 1d0 (base-term-size (term-body tm) sub-env))))
    (:app (let* ((nm (op-name (term-head tm)))
                 (args (term-args tm))
                 (e (and (op-reflected-p nm) (gethash nm (kernel-library-entries *kernel*)))))
            (if e
                (let ((as (mapcar (lambda (a) (base-term-size a env)) args)))
                  (base-term-size (library-entry-ast nm)
                                  (mapcar (lambda (p sz) (cons (first p) sz)) (entry-params e) as)))
                (reduce #'+ (mapcar (lambda (a) (base-term-size a env)) args)
                        :initial-value (price nm)))))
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
      (let* ((p0 (run-term-adaptive program env :fuel 200000))
             (diffs (loop for rv in rivals for pv = (run-term-adaptive rv env :fuel 200000)
                          unless (cell= p0 pv) collect (cons rv pv)))
             (spread (1+ (length (remove-duplicates diffs :key #'cdr :test #'cell=)))))
        (when (and diffs (> spread best-spread))
          (setf best-r (caar diffs) best-env env best-spread spread)
          (when (> best-spread (length rivals)) (return (values best-r best-env))))))))

(defvar *use-inductive-rival-equiv* t
  "When true, FIND-RIVAL filters out variants provably equal to PROGRAM via structural induction
before spending probe evaluations or external :ORACLE disambiguation queries.")

(defun inductively-equivalent-p (a b)
  "True when A and B are provably equal for all well-typed inputs via structural induction."
  (and *use-inductive-rival-equiv*
       (not (eq a b))
       (equal (term-type a) (term-type b))
       (eq :certified (prove-equation-by-induction a b :max-steps 200))))

(defun find-rival (program task environments &key (rows (task-rows task)) extras)
  "A program of at most PROGRAM's size (and expanded base-grammar size) that fits ROWS of TASK and
gives a different result on an interventional probe environment X* (claim_c_reflection_plan.md §5 Phase 1.2)."
  (let* ((psz (term-size program)) (pbsz (base-term-size program))
         (rivals (remove-if (lambda (v)
                              (or (eq v program) (> (term-size v) psz) (> (base-term-size v) pbsz)
                                  (inductively-equivalent-p program v)))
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
      (bb-reset-episode-stages! *blackboard*)
      (let* ((*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                          :blackboard *blackboard*))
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

(defun try-one-oracle-env-query (task rows oracle env tag ledger)
  "Query metered external ORACLE on ENV when its input tuple is unseen in ROWS and does not fault."
  (let ((inputs (mapcar (lambda (v) (cdr (assoc (term-head v) env))) (task-params task))))
    (unless (find inputs rows :key #'car :test #'cell=)
      (let* ((oleaves (mapcar (lambda (v val) (cons (term-head v) (vector val))) (task-params task) inputs))
             (y (svref (bb-ask-experiment *blackboard* oracle (make-space 1 :name :oracle) oleaves
                                          :subkind :oracle :ledger ledger :persist t
                                          :tags (list tag))
                       0)))
        (unless (status-p y)
          (push (format nil "oracle: ~(~a~) intervention ~a -> ~a" tag inputs y)
                (search-notes *search*))
          (cons inputs y))))))

(defun unconfound-constant-params-via-oracle (task rows oracle max-queries ledger)
  "When ORACLE is available and an input parameter is constant across initial ROWS, run a metered
:VARY-ONE counterfactual intervention on that parameter so its causal influence is observed."
  (let ((rem (max 0 max-queries))
        (params (task-params task)))
    (when (and oracle (plusp rem) (rest rows))
      (dolist (v (constant-task-params params rows))
        (when (<= rem 0) (return))
        (let* ((k (position v params :test #'eq))
               (best-row (reduce (lambda (r1 r2)
                                   (if (> (count-if-not (lambda (x) (member x '(0 1 nil) :test #'equal)) (car r2))
                                          (count-if-not (lambda (x) (member x '(0 1 nil) :test #'equal)) (car r1)))
                                       r2 r1))
                                 rows))
               (anchor (row-environment task best-row))
               (cval (cdr (assoc (term-head v) anchor)))
               (like (loop for p in params for i from 0
                           unless (= i k)
                             collect (cons (term-head p) (mapcar (lambda (row) (nth i (car row))) rows))))
               (raw (rest (nth-value 2 (design-experiment-space
                                        params 7 :mode :vary-one :like like :vary-index k
                                        :fixed-env anchor :seed (+ 20261700 (* 19 k))))))
               (envs (filter-probes-by-dataset-laws (task-dataset task) params (task-returns task) raw 6)))
          (dolist (env envs)
            (unless (cell= (cdr (assoc (term-head v) env)) cval)
              (let ((nr (try-one-oracle-env-query task rows oracle env :vary-one ledger)))
                (when nr
                  (setf rows (append rows (list nr)))
                  (decf rem)
                  (return))))))))
    (values rows rem)))

(defun query-oracle-on-stall (task rows raw-program root probes oracle rem-queries budget ledger)
  "When few-shot search (<= 6 rows) stalls with no program and ORACLE queries remain, pose up to 2
law-certified counterfactual (:VARY-ONE / :DOMAIN) interventions and resume on the enriched rows."
  (when (and oracle (null raw-program) (plusp rem-queries) (<= (length rows) 6)
             (< (ledger-total ledger) budget))
    (let ((envs (reverse (task-probe-rows task (max 24 (min 64 (max 8 probes))))))
          (added 0)
          (cap (min 2 rem-queries)))
      (dolist (env envs)
        (when (>= added cap) (return))
        (let ((nr (try-one-oracle-env-query task rows oracle env :why-stalled ledger)))
          (when nr
            (setf rows (append rows (list nr)))
            (incf added)
            (decf rem-queries))))
      (when (and (plusp added) (< (ledger-total ledger) budget))
        (let ((saved (search-notes *search*)))
          (bb-reset-episode-stages! *blackboard*)
          (setf *search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                            :blackboard *blackboard*)
                (search-notes *search*) saved)
          (multiple-value-setq (raw-program root)
            (solve-rows task rows (- budget (ledger-total ledger))))))))
  (values raw-program root rows rem-queries))

(defun step-oracle-rival-query (task rows raw-program root probes oracle budget ledger)
  (multiple-value-bind (rival env) (find-rival raw-program task (task-probe-rows task probes) :rows rows)
    (unless (and rival env) (return-from step-oracle-rival-query (values raw-program root rows t)))
    (let* ((inputs (mapcar (lambda (v) (cdr (assoc (term-head v) env))) (task-params task)))
           (oleaves (mapcar (lambda (v val) (cons (term-head v) (vector val))) (task-params task) inputs))
           (y (svref (bb-ask-experiment *blackboard* oracle (make-space 1 :name :oracle) oleaves
                                        :subkind :oracle :ledger ledger :persist t
                                        :tags (list :rival rival))
                     0)))
      (when (status-p y) (return-from step-oracle-rival-query (values raw-program root rows t)))
      (setf rows (append rows (list (cons inputs y))))
      (push (format nil "oracle: queried ~a -> ~a to separate ~a from ~a" inputs y raw-program rival)
            (search-notes *search*))
      (unless (cell= y (program-value raw-program task (cons inputs y)))
        (let ((rem (- budget (ledger-total ledger))) (saved (search-notes *search*)))
          (when (<= rem 0) (return-from step-oracle-rival-query (values nil root rows t)))
          (bb-reset-episode-stages! *blackboard*)
          (setf *search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                            :blackboard *blackboard*)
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

(defun task-erlangen-const-binding (task rows &optional (ledger (ledger-in-hand)))
  "When TASK belongs to an attested S_{Sigma\\{b_0}}-categorical dataset in KERNEL-INSTANCES, or
passes Cold Pass-0 discrete-alphabet Erlangen inference (when DS has not yet been tested/rejected by
DISCOVER-DATASET-LAWS), return (PALETTE-VEC CAT-COST ACTIVE-LATE-VEC ESORT) pricing palette symbols
by log2(|Sigma|) and selecting up to 2 cross-row output-supported symbols for BANK-LATE-LEAVES
(IRAE.md §14.7; docs/v2_kernel_assessment_and_experiments.md §7.3), charging scanned cells to LEDGER."
  (when (and *use-erlangen-sorts* rows)
    (let* ((ds (task-dataset task))
           (rtype (task-returns task))
           (ptypes (mapcar #'term-type (task-params task)))
           (attested (and ds (or (dataset-categorical-sort ds rtype)
                                 (loop for tp in ptypes for s = (dataset-categorical-sort ds tp)
                                       when s return s))))
           (checked-p (and ds
                           (flet ((cat-tested-inst-p (tp)
                                    (let ((row (lookup-instance :dataset-laws ds tp)))
                                      (and row
                                           (let ((data (instance-row-data row)))
                                             (if (member :cat-tested data :test #'eq)
                                                 (getf data :cat-tested)
                                                 t))))))
                             (or (cat-tested-inst-p rtype)
                                 (some #'cat-tested-inst-p ptypes)))))
           (esort (or attested
                      (and (not checked-p)
                           (infer-cold-task-erlangen-sort ptypes rtype rows ledger)))))
      (when esort
        (let ((pal (getf esort :palette))
              (bg (getf esort :bg 0))
              (cost (getf esort :cat-cost))
              (min-r (min 2 (length rows)))
              (diff-cnt (make-hash-table :test 'eql))
              (out-cnt (make-hash-table :test 'eql))
              (scanned 0))
          (let ((scan-rows (if (> (length rows) 32)
                               (loop with step = (max 1 (floor (length rows) 32))
                                     for tail on rows by (lambda (l) (nthcdr step l))
                                     repeat 32 collect (car tail))
                               rows)))
            (when (or (seq-int-carrier-p rtype) (eq :int rtype))
              (dolist (row scan-rows)
                (let ((ro (make-hash-table :test 'eql)) (ri (make-hash-table :test 'eql)))
                  (incf scanned (collect-seq-int-atoms (cdr row) rtype ro))
                  (loop for x in (car row) for tp in ptypes
                        when (seq-int-carrier-p tp) do (incf scanned (collect-seq-int-atoms x tp ri)))
                  (maphash (lambda (c v)
                             (declare (ignore v))
                             (incf (gethash c out-cnt 0))
                             (unless (gethash c ri) (incf (gethash c diff-cnt 0))))
                           ro)))))
          (when (and ledger (plusp scanned))
            (charge ledger :erlangen scanned))
          (let* ((cands (loop for c across pal
                              when (and (not (<= -1 c 1)) (>= (gethash c out-cnt 0) min-r))
                                collect c))
                 (ranked (sort cands
                               (lambda (a b)
                                 (let ((da (gethash a diff-cnt 0)) (db (gethash b diff-cnt 0))
                                       (fa (if (/= a bg) 1 0)) (fb (if (/= b bg) 1 0))
                                       (oa (gethash a out-cnt 0)) (ob (gethash b out-cnt 0)))
                                   (cond ((/= da db) (> da db))
                                         ((/= fa fb) (> fa fb))
                                         ((/= oa ob) (> oa ob))
                                         (t (< a b)))))))
                 (kept (subseq ranked 0 (min 2 (length ranked))))
                 (active-vec (coerce kept 'simple-vector)))
            (when *blackboard*
              (setf (bb-esort *blackboard*) esort)
              (bb-publish-observable *blackboard* :cat-sort :subkind :stage :bits 4d0)
              (loop for c across active-vec
                    do (bb-publish-noun *blackboard* (const c :int)
                                        :subkind :cat :bits cost :tags '(:cat))))
            (list pal cost active-vec esort)))))))

(defun solve-task (task &key (budget 50000000) hold-back (check-rivals t) (probes 200) noisy
                             oracle (max-oracle-queries 4))
  "Solve TASK. Returns an OUTCOME. With HOLD-BACK the search is also repeated with each row left
out in turn. When the program found without a row does not predict that row, the rows do not
determine the answer: the outcome is :UNDERDETERMINED, with a note for each such row. With NOISY,
bounded-exception Kraft MDL may also replace an overfitted exact fit when it compresses better.
With ORACLE, tying rivals trigger up to MAX-ORACLE-QUERIES metered RUN-EXPERIMENT queries (§7.2 #8).
SOLVE-TASK reads already-consolidated :DATASET-LAWS / :DATASET-IO-LAWS from KERNEL-INSTANCES when
present, and never mutates cross-task dataset state so cold and sharded searches remain 100%
task-order invariant (§14.7)."
  (let* ((ledger (setf (kernel-last-ledger *kernel*) (make-ledger))) (rows (task-rows task)) (t0 (get-internal-real-time))
         (incoming-bb *blackboard*)
         (parent-bb (and incoming-bb (plusp (bb-depth incoming-bb)) (bb-parent incoming-bb)))
         (*blackboard* (if parent-bb
                           incoming-bb
                           (make-blackboard :depth (if incoming-bb (bb-depth incoming-bb) 0))))
         (*active-question* *none*)
         (init-start (ledger-total ledger))
         (*categorical-const-cost*
          (if (and parent-bb (bb-inherit-parent incoming-bb) *use-erlangen-sorts*
                   *categorical-const-cost*)
              *categorical-const-cost*
              (task-erlangen-const-binding task rows ledger)))
         (*search* (make-search-state :ledger ledger :alternates (make-hash-table :test 'eq)
                                      :init-work (- (ledger-total ledger) init-start)
                                      :blackboard *blackboard*))
         (*names-in-scope* (and *price-by-names* (scope-names)))
         (*name-prices* (and (eq *price-by-names* :use) (use-prices)))
         (*reserved-inputs* (mapcar #'term-head (task-params task)))
         (*active-sym-catalog* (maybe-active-sym-catalog))
         (*solvers* (remove-if-not #'solver-enabled-p *solvers*))
         (*law-solvers* (remove-if-not #'solver-enabled-p *law-solvers*)))
    (multiple-value-bind (rows rem-oracle)
        (unconfound-constant-params-via-oracle task rows oracle max-oracle-queries ledger)
      (let ((init-bud (if (and oracle (plusp rem-oracle) (<= (length rows) 6))
                          (floor (* 3 budget) 5)
                          budget)))
        (multiple-value-bind (raw-program root) (solve-rows task rows init-bud)
          (multiple-value-setq (raw-program root rows rem-oracle)
            (query-oracle-on-stall task rows raw-program root probes oracle rem-oracle budget ledger))
          (multiple-value-setq (raw-program root rows)
            (query-oracle-on-rivals task rows raw-program root probes check-rivals
                                    oracle rem-oracle budget ledger))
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
                              :notes notes)))))))))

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

(defun read-task (name params returns rows &key dataset)
  "A task from plain data: PARAMS is a list of (name type), ROWS a list of ((input ...) output)."
  (let* ((types (mapcar (lambda (p) (read-type (second p))) params))
         (returns (read-type returns)))
    (make-task :name name
               :params (mapcar (lambda (p type) (var (first p) type)) params types)
               :returns returns
               :dataset dataset
               :rows (loop for (inputs output) in rows
                           collect (cons (mapcar #'read-value inputs types)
                                         (read-value output returns))))))

(declaim (ftype function define-entry entry-from-task))

(defun define-from-task (task program)
  "Enter PROGRAM in the library as the function named by TASK, so later tasks may call it."
  (define-entry (entry-from-task task program)))
