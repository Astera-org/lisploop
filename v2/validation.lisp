(in-package #:lisploop2)

;;; Counterfactual validation (plan_v2c §7.5, coarsening §4.4). A case owns
;;; two *different* samples. Only TASK enters search. A raw task is still
;;; accepted by the older curriculum API, where it can measure fit only.
(defstruct validation task checks)

(defun check-admitted-sample (program task rows ledger category)
  "Charge through the first separating example. NIL means agreement on
these rows only. An interrupted call never reports agreement.
The second value flags a failed check due to VM exhaustion."
  (dolist (row rows)
    (multiple-value-bind (value work) (run-term program (row-environment task row))
      (charge ledger category (1+ work))
      (unless (cell= value (cdr row)) (return (values row (fuel-out-p value)))))))

(defun check-sample (program task rows ledger &optional (category :validation))
  ;; A check outside the declared space cannot qualify a definition.
  ;; The CEGIS driver validates its entire finite oracle up front.
  ;; It validates each new membership input before requesting a label.
  (check-input-domain task rows ledger)
  (check-admitted-sample program task rows ledger category))

(defun sample-task (case)
  (if (validation-p case) (validation-task case) case))

(defvar *validation-uses* nil
  "Collect operators in independently checked answers. A table records
their union. A function receives one set per answer, in panel order.")

(defun validation-operations (program ledger)
  (let ((nodes (collect-subterms program)) (ops nil))
    (charge ledger :nominate (hash-table-count nodes))
    (loop for sub being the hash-keys of nodes when (eq :app (term-kind sub))
          do (pushnew (op-name (term-head sub)) ops))
    ops))

(defun record-validation-uses (ops)
  (if (functionp *validation-uses*)
      (funcall *validation-uses* ops)
      (dolist (op ops) (setf (gethash op *validation-uses*) t))))

(defun validation-result (case budget ledger)
  ;; Verification is charged to learning. Only comparable solving work
  ;; counts toward the savings of a reusable operator.
  (let* ((tk (sample-task case))
         (out (solve-once tk budget ledger)))
    (let ((status (cond ((eq (outcome-status out) :unverified) (error "Evaluator rejected a fit."))
                        ((not (eq (outcome-status out) :solved)) :miss)
                        ((not (validation-p case)) :fit)
                        ((null (validation-checks case)) (error "Empty validation sample."))
                        ((check-sample (outcome-program out) tk (validation-checks case) ledger) :wrong)
                        (t :checked))))
      (values (cons status (outcome-work out))
              (when (and *validation-uses* (eq status :checked))
                (validation-operations (outcome-program out) ledger))))))

(defvar *validation-prices* nil
  "A vector per independent view, in immutable panel order. Reuse
only when that stage's search environment is fixed. Never store terms.")

;; A price and the evidence for a name are different observations.
;; In particular, a checked leaf has an observed, empty operator set.
;; See "Reusing the checked calls of an admission trial" in the protocol.
(defstruct validation-receipt trial ops)

(defun publish-uses (ops ledger)
  ;; A consumer can destructively filter its own list. Keep the
  ;; checkpoint independent of every subsequent comparison.
  (charge ledger :nominate (1+ (length ops)))
  (record-validation-uses (copy-list ops)))

(defun validation-attempt (case limit role ledger index)
  (let* (;; A nominally identical witness dictionary can have different
         ;; learned productions. Its receipt is then specific to this plan.
         (column (unless (and (eq role :witness) *scope-policy* (scope-policy-productions *scope-policy*))
                   (unless (compiled-imports) (cdr (assoc role *validation-prices*)))))
         (entry (and column (assoc limit (svref column index))))
         (old (cdr entry))
         (receipt (validation-receipt-p old))
         (hit (and old (or receipt (not *validation-uses*) (not (eq :checked (car old)))))))
    (when column (charge ledger (if hit :price-hit :price-miss)))
    (when hit
      (when (and receipt *validation-uses*)
        (charge ledger :price-calls)
        (publish-uses (validation-receipt-ops old) ledger))
      (return-from validation-attempt (if receipt (validation-receipt-trial old) old)))
    (multiple-value-bind (trial ops) (validation-result case limit ledger)
      (let ((observe (and *validation-uses* (eq :checked (car trial)))))
        (when column
          ;; Shadow an incomplete price. Never mutate an older column
          ;; that might still be referenced by a rotated checkpoint.
          (when old (assert (equal old trial)))
          (push (cons limit (if observe (make-validation-receipt :trial trial :ops ops) trial))
                (svref column index)))
        (when observe (if column (publish-uses ops ledger) (record-validation-uses ops)))
        trial))))

(defun validation-trial (case budget ledger &optional index)
  ;; This path enters SOLVE-ONCE directly so it must enforce the same
  ;; input contract as SOLVE-TASK before setting the search allowance.
  (let ((tk (sample-task case))) (check-input-domain tk (task-rows tk) ledger))
  (flet ((attempt (limit role)
           (let ((result (validation-attempt case limit role ledger index)))
             ;; A wrong answer is terminal. A judging row can never
             ;; activate the ordinary search or reduce its allowance.
             (values result (not (eq :miss (car result))) (cdr result)))))
    (multiple-value-bind (trial prefix)
        (search-plan (remaining-work ledger budget) ledger #'attempt)
      (if prefix (cons (car trial) (+ (cdr trial) (cdr prefix))) trial))))

(defun trial-rank (trial)
  (ecase (car trial) ((:checked :fit) 1) (:miss 0) (:wrong -1)))

(defvar *use-validation-witnesses* t
  "Early refutation for changes which must strictly dominate an incumbent.")

(defun complete-trials-p (trials)
  (not (find :skipped trials :key #'car)))

(defun validation-panel (cases budget ledger &optional incumbent)
  "Return results in the original order. A single loss refutes dominance
regardless of cost. Untried rows can never license a positive decision."
  (if (and *use-validation-witnesses* incumbent)
      (let* ((data (coerce cases 'simple-vector)) (prior (coerce incumbent 'simple-vector))
             (n (length data)) (out (make-array n :initial-element '(:skipped . 0))))
        (assert (and (= n (length prior)) (complete-trials-p prior)))
        (charge ledger :comparison n)
        (loop for i across (stable-sort (iota-vector n) #'>
                                         :key (lambda (i) (trial-rank (svref prior i))))
              for verdict = (validation-trial (svref data i) budget ledger i) do
                (setf (svref out i) verdict)
                (when (< (trial-rank verdict) (trial-rank (svref prior i))) (return)))
        (coerce out 'list))
      (loop for c in cases for i from 0 collect (validation-trial c budget ledger i))))

(defun validation-trials (cases names budget ledger &optional incumbent)
  ;; Fixed order, no cross-arm program memo, no words from a removed entry.
  ;; This measures the marginal value of the definitions. Policy and wake
  ;; are measured by separate arms over a frozen scope.
  ;; A service can memoize sequence positions across solves. Its warm
  ;; state belongs to neither arm and cannot be restored from an agenda.
  (let ((*library* names) (*vocabulary* nil) (*record* nil) (*position-table* nil)
        (*use-problem-memo* (and (eq *use-problem-memo* :task) :task))
        (*use-route-policy* nil) (*use-scope-order* nil))
    (validation-panel cases budget ledger incumbent)))

(defun trial-gain (with without stake)
  (+ (* stake (- (trial-rank with) (trial-rank without)))
     ;; A fast miss by itself does not amortize anything.
     (if (and (plusp (trial-rank with)) (plusp (trial-rank without)))
         (- (cdr without) (cdr with)) 0)))

(defun utility-improves-p (with without)
  "A strict Pareto improvement on validation outcomes, or cheaper on
common successes without losses. Never trade one known success for another."
  (and (plusp (length with)) (= (length with) (length without))
       (complete-trials-p with) (complete-trials-p without)
       (every (lambda (a b) (>= (trial-rank a) (trial-rank b))) with without)
       (or (some (lambda (a b) (> (trial-rank a) (trial-rank b))) with without)
           (and (< (reduce #'+ with :key #'cdr) (reduce #'+ without :key #'cdr))
                (plusp (loop for a in with for b in without sum (trial-gain a b 0)))))))

(defun vet-entries-counterfactually (entries tasks &key (budget 1000000) (ledger (make-ledger)))
  "Evaluate every candidate, including stored solutions and replay. Removing
one candidate also removes callers. Re-test the resulting set so a dependent
admitted on one pass cannot keep a dead helper alive by a stale comparison."
  (let* ((base (set-difference *library* (mapcar #'entry-name entries)))
         (scope (copy-list *library*))
         (cur (validation-trials tasks scope budget ledger)))
    (loop with changed = t while changed do
      (setf changed nil)
      (dolist (e (reverse entries))
        (when (member (entry-name e) scope)
          (let* ((*library* (remove (entry-name e) scope))
                 (without (active-library))
                 (alt (validation-trials tasks without budget ledger)))
            (unless (utility-improves-p cur alt)
              (setf scope without cur alt changed t))))))
    ;; All new entries were compared as a group too. Interactions with the
    ;; initial scope can invalidate even a set of individually useful entries.
    (let* ((initial (remove-if-not (lambda (nm) (member nm base)) *library*))
           (unchanged (or (equal initial scope)
                          (not (utility-improves-p cur (validation-trials tasks initial budget ledger))))))
      (setf *library* (if unchanged initial scope))
      (values (remove-if-not (lambda (e) (member (entry-name e) *library*)) entries) ledger))))


;;; Finite counterexample-guided refinement (plan §7.5, rules 1 and 2).
;;; The caller chooses an oracle. Nothing here constructs it from test data.
;;; All rounds and all candidate and rival queries share one hard limit.
;;; Negative evidence is private to a single finite-teacher run. A
;;; consumer may only take an observation from the preceding round.
;;; It never consults observations from a sibling search in this round.
(defstruct refutation-book mode (old (make-hash-table :test 'equal))
  fresh)
(defvar *refutation-book* nil)
(defvar *refutation-meter* nil)
(declaim (ftype function advance-refutations))

(defstruct refinement
  task outcome (status :budget) (rounds 0) (examples nil) (work 0))

(defun refinement-witness (out task oracle ledger)
  ;; Use a row as a counterexample only after an actual comparison.
  (loop for term in (list (outcome-program out) (outcome-rival out))
        for other in '(nil t) when term do
    (multiple-value-bind (row interrupted) (check-admitted-sample term task oracle ledger :oracle)
      (when interrupted (return-from refinement-witness (values nil nil :fuel)))
      (when row (return-from refinement-witness (values row other)))))
  (when (eq :underdetermined (outcome-status out))
    (loop with rows = (task-rows task)
          for k below (length (task-params task))
          for base = (nth k (caar rows))
          thereis (and (every (lambda (r) (cell= base (nth k (car r)))) rows)
                       (find-if (lambda (r) (charge ledger :oracle)
                                  (not (cell= base (nth k (car r))))) oracle)))))

;;; The batch variant uses the other cheap fits found during ordinary
;;; rival review. Each extra observation eliminates a remaining fit.
;;; The next search still has to start from the original language.
;;; See docs/v2_reflective_search.md, "Two uses of counterexamples".
(defun additional-examples (fits first task oracle ledger limit)
  "Only called after the chosen program agrees with the complete oracle.
Test other recorded fits on the new witnesses before asking for another."
  (let ((new (list first)))
    (dolist (fit fits)
      (when (>= (length new) limit) (return))
      (unless (check-admitted-sample fit task new ledger :oracle)
        (multiple-value-bind (row interrupted) (check-admitted-sample fit task oracle ledger :oracle)
          (when (and row (not interrupted)) (push row new)))))
    (nreverse new)))

(defun refinement-rows (mode miss rival fits task oracle ledger limit)
  (when (plusp limit)
    (ecase mode
      (:counterexample (list miss))
      (:sequential
       (let ((row (find-if-not (lambda (r) (member r (task-rows task) :test #'cell=)) oracle)))
         (when row (list row))))
      (:batch (if rival (additional-examples fits miss task oracle ledger limit) (list miss))))))

;;; A competitor only on the immediately refined root. Agreement with
;;; the finite oracle gives a reason to look again, never a proof.
(defun current-hypothesis-p (term p names ledger)
  (charge ledger :reconsider (max 1 (ceiling (term-size term))))
  (and (equal (term-type term) (problem-type p))
       (subsetp (term-variables term) (mapcar #'car (problem-leaves p)))
       (reusable-call-p p term)
       (loop for def in (term-definitions term)
             always (and (member (opdef-name def) names) (in-scope-p def)
                         (not (omit-from-bank-p p p (opdef-name def)))))))

(defun reconsider-route (p)
  (let ((program (first *refinement-fits*)) (ledger (search-ledger *search*)))
    (make-route
     :name :reconsider :bound (constantly (term-size program))
     :cost (lambda () (+ (problem-n p) (length *refinement-fits*)))
     :step
     (lambda (budget)
       (with-work-limit (ledger (floor budget 4) nil)
         (let* ((*library* (remove-duplicates (append *witness-ops* *library*) :from-end t))
                (*names-in-scope* (scope-names)))
           (when (current-hypothesis-p program p *names-in-scope* ledger)
             ;; Preserve prior alternatives before an offer can survive
             ;; a cutoff. The review replays them on the enlarged task.
             (let* ((alts (search-alternates *search*))
                    (previous (loop for alt in (rest *refinement-fits*)
                                    when (current-hypothesis-p alt p *names-in-scope* ledger) collect alt)))
               (when alts (setf (gethash program alts) (union previous (gethash program alts))))
               (when (satisfies-p p program)
                 (offer p program :strict t :place (ash 1 (ceiling (name-bits p program)))))))))
       :exhausted))))

(defun extend-refinement (result rows)
  "Update the private task in oracle order. A repeated answer adds no
evidence. Only different answers at the same input imply inconsistency."
  (let ((task (refinement-task result)) (changed nil))
    (dolist (row rows changed)
      (let ((old (find (car row) (task-rows task) :key #'car :test #'cell=)))
        (cond ((not old)
               (push row (refinement-examples result))
               (setf (task-rows task) (append (task-rows task) (list row)) changed t))
              ((not (cell= (cdr old) (cdr row)))
               (setf (refinement-status result) :inconsistent)
               (return nil)))))))

;;; A membership teacher owns its target and its evaluation budget.
;;; It receives just the inputs, never a program or a proposed result.
;;; No response can itself serve as acceptance evidence.
(defun request-label (ask inputs task ledger a b)
  (charge ledger :membership)
  (let ((room (remaining-work ledger most-positive-fixnum)))
    (when (plusp room)
      (multiple-value-bind (label work answered) (funcall ask inputs room)
        (unless (and (integerp work) (<= 0 work room)) (error "Invalid teacher work"))
        (charge ledger :membership work)
        (when answered
          (unless (value-of-type-p label (task-returns task))
            (error "Invalid teacher result"))
          (values (cons inputs label) (and (cell= a label) (not (cell= b label)))))))))

(defun membership-witness (out task oracle ask ledger)
  (let ((params (task-params task)) (env (outcome-disagreement out)))
    (when env
      (charge ledger :membership (1+ (length params)))
      (let ((inputs
              (loop for p in params for pair = (assoc (term-head p) env)
                    unless (and pair (value-of-type-p (cdr pair) (term-type p)))
                      do (error "Invalid probe input for ~a" (term-head p))
                    collect (cdr pair))))
        (flet ((seen (row)
                 (charge ledger :membership)
                 (cell= inputs (car row)))
               (evaluate (program)
                 (multiple-value-bind (value work) (run-term program env :fuel 200000)
                   (charge ledger :membership (1+ work))
                   value)))
          (unless (or (some #'seen (task-rows task)) (some #'seen oracle))
            (check-input-domain task (list (cons inputs nil)) ledger)
            (let* ((a (evaluate (outcome-program out))) (b (evaluate (outcome-rival out))))
              (unless (or (fuel-out-p a) (fuel-out-p b) (cell= a b))
                (request-label ask inputs task ledger a b)))))))))

(defun review-refinement (result oracle membership mode rounds fits ledger)
  ;; An incomplete review cannot return :consistent. Ask for a label
  ;; only when a rival survives the finite oracle and the learner still
  ;; has both an example slot and a subsequent round to spend on it.
  (let* ((out (refinement-outcome result)) (task (refinement-task result))
         (limit (- rounds 1 (length (refinement-examples result))))
         (last (= rounds (refinement-rounds result))))
    (unless (outcome-program out)
      (setf (refinement-status result) (outcome-status out))
      (return-from review-refinement))
    (multiple-value-bind (miss rival stopped) (refinement-witness out task oracle ledger)
      (when stopped
        (setf (refinement-status result) stopped)
        (return-from review-refinement))
      (when (and membership (null miss) (eq (outcome-status out) :underdetermined)
                 (outcome-rival out) (not last) (plusp limit))
        (multiple-value-setq (miss rival) (membership-witness out task oracle membership ledger)))
      (if miss
          (progn
            (setf (refinement-status result) :refuted)
            (unless (or (eq mode :single) last)
              (values (refinement-rows mode miss rival fits task oracle ledger limit) rival)))
          (progn
            (setf (refinement-status result)
                  (if (eq :solved (outcome-status out)) :consistent (outcome-status out)))
            nil)))))

(defun solve-with-counterexamples (task oracle &key (budget 5000000) (rounds 8) reuse retain membership
                                                (mode :counterexample) (ledger (make-ledger))
                                                (require-defined *require-defined*))
  "Run one bounded experiment. MODE is :SINGLE, :SEQUENTIAL, :COUNTEREXAMPLE or :BATCH.
Only :CONSISTENT means SOLVE-TASK accepted and the entire finite oracle agreed.
In :BATCH several rival counterexamples can be added in a round.
In :COUNTEREXAMPLE a caller with a membership oracle may also pass a
function MEMBERSHIP of a read-only list of input values and remaining
cells. Return three values, the label, work used and whether answered.
Only used for a verified disagreement that the finite oracle leaves open.
All modes buy at most ROUNDS - 1 examples, with at most ROUNDS searches.
REUSE lets a program that passed the oracle compete on the enlarged root
when a rival was refuted. RETAIN can be :TRACES to reuse failed
observations, :LEVELS to reuse exhausted price levels too, or :GRAPH
to keep compatible derivation graphs within their link limit. Neither
acceptance nor a successful program memo transfers.
Returns a REFINEMENT including the final TASK, outcome and added examples."
  (check-type retain (member nil :traces :levels :graph))
  (when membership
    (check-type membership function)
    (unless (eq mode :counterexample) (error "Membership requires counterexample mode.")))
  (unless oracle (error "Refinement needs an independent nonempty oracle."))
  (unless (member mode '(:single :sequential :counterexample :batch))
    (error "Unknown refinement mode ~s" mode))
  ;; All observations are constraints, including the most recent
  ;; refutation. A noisy fit may omit precisely the new example.
  (let* ((*residual-mdl* nil) (*require-defined* require-defined) (start (ledger-total ledger))
         (*refutation-book* (when retain (make-refutation-book :mode retain)))
         (result (make-refinement :task (copy-task task)))
         (now (refinement-task result)) (survivors nil))
    (with-work-limit (ledger budget nil)
      (check-input-domain task oracle ledger)
      (loop repeat rounds for left = (remaining-work ledger budget) while (plusp left) do
        (incf (refinement-rounds result))
        (setf (refinement-outcome result) nil (refinement-status result) :budget)
        (let* ((fits nil) (*refinement-fits* survivors)
               (*observe-variants* (and (or reuse (eq mode :batch)) (lambda (items) (setf fits items))))
               (out (solve-task now :budget left :account ledger)))
          (setf (refinement-outcome result) out)
          (multiple-value-bind (new rival) (review-refinement result oracle membership mode rounds fits ledger)
            (unless new (return))
            (setf survivors
                  (when (and reuse rival)
                    (charge ledger :reconsider (+ 2 (length fits)))
                    (list* (outcome-program out) (outcome-rival out) fits)))
            (unless (extend-refinement result new) (return))
            (when *refutation-book*
              (setf (refinement-status result) :budget)
              (advance-refutations *refutation-book* ledger))))))
    (setf (refinement-work result) (- (ledger-total ledger) start)
          (refinement-examples result) (nreverse (refinement-examples result)))
    result))
