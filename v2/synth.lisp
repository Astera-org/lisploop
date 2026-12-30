(in-package #:lisploop2)

;;; The synthesizer: one move, "refine a hole with a construct" (plan section 7.2).
;;;
;;; A PROBLEM is a space, a requirement on one hole, and a context (the leaves available on that
;;; space). The requirement is either an exact target, a column the hole's term must denote, or
;;; a check, a function that says whether a class will do.
;;;
;;; A problem is attacked by several ROUTES, one for each row of the refinement table that
;;; applies to the type of its hole:
;;;
;;;   leaf        a term from the context: enumeration by class, with the target found by one
;;;               hash probe. Each new class is also tried in the rows that need no new space:
;;;               an operator with a known inverse (F k ?z), and a near miss corrected by a
;;;               residual (DECODE m ?r). After each completed size a conditional (IF ?g ?a ?b)
;;;               is sought among the classes present.
;;;   index       (AT xs ?j): the index must be a place where xs has the wanted value. Under a
;;;               tabulate this is the plan's gather row.
;;;   tabulate    (TABULATE ?n (lambda (i) ?e)): ?n on the same space, ?e on the space of the
;;;               output's positions.
;;;   select      (GATHER xs (WHERE (LENGTH xs) (lambda (j) ?keep))): ?keep on the space of the
;;;               input's positions.
;;;   where       (WHERE n (lambda (j) ?keep)), for an output that is a list of positions.
;;;   scan        (SCAN ?init (lambda (acc x) ?step) xs): from the second position on, the
;;;               accumulator is observed as the previous output, so ?step has an exact target.
;;;   fold        (FOLD ?init (lambda (acc x) ?step) xs): the accumulator is not observed, so
;;;               each step class is run through the fold and compared.
;;;   aggregate   (g (TABULATE n (lambda (i) ?e))) for a library function g from a sequence to
;;;               a scalar: each element class is collected under g and compared.
;;;   tuple       (TUPLE ?a ?b): one requirement for each slot.
;;;
;;; A requirement can also be projected onto determining columns when the rows support it
;;; (PROJECTION-ROUTE): if a few cheap columns determine the target, and every group of rows that
;;; agree on them has more than one row, the problem can be solved on the space of those groups,
;;; with those columns as its only leaves. A term found there cannot read anything that the
;;; rows show to be irrelevant. (Earlier notes called this "reorienting a requirement"; it is
;;; functional-dependency projection, distinct from table/operator inversion in reorient.lisp.)
;;;
;;; There is one bank of classes for each space and set of leaves (section 7.2, "Control").
;;; Every problem on that space with those leaves enumerates the same bank and is told of each
;;; new class, so a requirement that differs from another only in what it asks of a class costs
;;; no second enumeration.
;;;
;;; Control. Every route deepens in steps, and the next step always goes to the route whose
;;; next step is predicted to be cheapest, anywhere under the root. So cheap possibilities are
;;; exhausted before dear ones, with no fixed order of routes and no shares set by hand.
;;;
;;; Acceptance inside a problem has three rules.
;;;
;;; Smallest first. The first term that fits is only HELD. Each route knows a lower bound on the
;;; size of anything it may still find, and the routes that could still find a smaller term go
;;; on. The held term is accepted when none is left, or when confirming it has cost as much
;;; again as finding it did (*CONFIRM-RATIO*).
;;;
;;; The size-order rule. For a conditional the first of those two conditions is the only one:
;;; it is accepted once every term without a conditional that is smaller than it has been ruled
;;; out, however long that takes. While a term is held its size bounds the enumeration, and
;;; operators whose result type cannot reach the hole's type within that bound are not
;;; enumerated. That is the look-ahead of section 7.2, step 4, in its types-only form.
;;;
;;; The evidence rule. A term that fits is held only if naming it is a shorter description of
;;; the target than the best description found without it (section 6.3, rule 4). The term's
;;; description is its place in the order of search: the count of candidates that were compared
;;; with the target before it. The rival description is the target written out cell by cell, or
;;; a small class together with the corrections that turn its column into the target. When the
;;; search has compared so many candidates that a fit would no longer be shorter, the problem is
;;; closed as not determined by its rows: a fit found after that would be expected by chance.

(defvar *grammar* '(+ - * / mod < = try at length tabulate fold scan where call left right)
  "The operators a search may use. IF is not enumerated: conditionals come from the split.")
(defvar *solvers* '()
  "Algebraic solvers for the inverse row (empty by default for cold unit search; bind to
(ENSURE-NUMERIC-SOLVERS :INT) / (INTEGER-SOLVERS) to enable Stage-0 arithmetic inverse jumps).")
(defvar *max-size* 12 "The largest term a bank enumerates.")
(defvar *confirm-ratio* 1
  "A held term that is not a conditional is accepted once the work spent since it was found
reaches this multiple of the work spent to find it.")
(defvar *max-classes* 6000000
  "The most classes that the banks of one task may store. Memory, not time, is what a deep search
runs out of first (plan section 8.4), so a task's banks are bounded like its work.")
(defvar *use-inverses* t)
(defvar *use-laws* :auto
  "Conservation route control: T runs LAW-ROUTE across subproblems; :AUTO runs invariant-gated root
conservation while *USE-SYMMETRY* is true; NIL disables LAW-ROUTE.")
(defvar *use-object-spaces* t
  "When true, pose 1-WL & partial-join determinized polymorphic quotient-lens subproblems
across eligible rank-1 (:SEQ ?E) and rank-2 (:SEQ (:SEQ ?E)) root problems (lenses.lisp; IRAE.md §15.4).")
(declaim (ftype function law-route effective-law-solvers install-law-projection-watcher
                object-space-eligible-p object-space-route
                scatter-point-eligible-leaf-p scatter-point-route))
(defvar *use-decode* t)
(defvar *use-index* t)
(defvar *use-scan* t)
(defvar *use-lookahead* t)
(defvar *use-evidence* t)
(defvar *size-measure* :tree
  "How the size-order rule sizes a conditional that was found ahead of its size, when it asks
whether every smaller term has been ruled out. :TREE counts every node, so a sub-term that occurs twice
counts twice. :DAG counts each distinct sub-term once. :PATH counts the distinct sub-terms that
one evaluation computes, so of the two branches of a conditional only the larger. The
enumeration that rules terms out goes by tree size whichever is chosen, so with :DAG or :PATH
the rule is no longer exact: a term with much sharing may be smaller by this measure than the
held term and larger as a tree than anything enumerated. A switch for measurement.")
(defvar *use-alignment* t
  "When true, the selection row first aligns the output to the input, which gives the predicate
that says which positions survive a wanted column (ALIGNED-ROUTE).")
(defvar *use-order-by* t
  "When true, synthesize 1D induced linear-order walks (ORDER_BY xs key) from :ORD fibers.")
(defvar *use-learned-hof-witnesses* t
  "When true, invert 1-hole HOFs via Generalized X2 traced-execution :HOF-WITNESS propagators.")
(defvar *use-determined* t
  "When true, the index row and the aligned selection give their hole a wanted column on the rows
where the requirement determines the hole, and on those rows alone (DETERMINED-PROBLEM). When nil,
as it was until 7 December 2026: the index is checked forward and has no wanted column, and the
selection takes the leftmost alignment for the only one.")
(defvar *use-early-comparison* t
  "When true, before a level of a bank is enumerated, each candidate of that level whose type is
the wanted one is compared with the target one row at a time, stopping at the first row that
differs, and nothing is stored. A candidate that matches every row is the answer. If none does,
the level is then enumerated as usual. This is the plain early comparison of plan section 8.7
(arm 2 of experiment X4).

A candidate can be compared as soon as its arguments exist. So when the value is T, the
candidates of the level after next that take no argument from the next level are compared
before the next level is enumerated: a term of two parts, such as (min (last xs) (head ys)), is
then found without the level below it being stored at all. Every smaller term has been compared
by then, so the answer is still a smallest one. With the value :LEVEL a level is compared only
once the level below it is complete, which is how the early comparison was first built.")
(defvar *defer-mode* nil
  "When set, and the early comparison is on, the leaf route enumerates each level in passes, in
the order of a rank that it gives each candidate before the candidate is evaluated (plan section
7.2, step 2). Rank 0 is for a candidate that one more operator could take on to the target, and
the first pass evaluates and stores those only. With :TYPES the rank goes by type: 0 when some
operator takes the candidate's type to the target's type in one step, and 1 otherwise. With
:LABELS it goes by the verb tables of *VOCABULARY* as well: 0 when some such operator was seen to
take the labels that the tables foretell for the candidate to the target's labels, 1 when the
type allows it and the tables say that none was, and 2 when the type does not allow it. After
each pass the level above is compared with the target on the classes that the pass added. Only
if that finds no answer is the next pass made. Nothing is skipped for good, so no answer is lost
and an answer found is still a smallest one: every smaller term has been compared with the
target. The number of passes is the number of ranks given, and the store sets no bound on it.")
(defvar *trace-steps* nil
  "When true, each step of a search is printed: the problem, the route, what the route said the
step would cost, what it did cost, and the ledger's total after it. For diagnosis.")
(defvar *use-size-order* nil
  "When nil, the default, a term that was found ahead of its size is held and accepted like any
other fit: confirmed for as long again as it took to find, without every smaller term being ruled
out first. When true the size-order rule is strict for such a term. The owner ruled the default
on 7 December 2026, to be revisited: with the rule strict, a row that finds a term ahead of its
size changes almost no verdict.")
(defvar *strict-conditionals-only* t
  "When true and *USE-SIZE-ORDER* is nil, hold top-level (if g a b) splits on <16-row problems
under the strict size-order rule while confirming non-conditional ahead-of-size fits by *CONFIRM-RATIO*.")
(defvar *min-determined-rows* 3
  "Least determined rows required before posing a proper determined subspace.")
(defvar *min-determined-share* 1/4
  "Least share of determined rows required before posing a proper determined subspace.")
(defvar *residual-mdl* t
  "When true, root problems with at least *MIN-RESIDUAL-ROWS* rows track bounded-exception fits by Kraft MDL.")
(defvar *min-residual-rows* 16
  "Least rows required before bounded-exception noisy-channel MDL activates.")
(defvar *use-hora-residuals* t
  "When true, track sharpest non-trivial in-bank Hora near-misses across any row count (N >= 3) at
root and single-hole children, lifting and pricing against ROOT-LEAF-HORA-BASELINE at SETTLE-RECORD
(docs/information_routing_and_experimentation.md §14.3 Defect 2, §14.6; docs/plan_v2c.md §§2.7-2.8).")
(defvar *min-hora-gain-bits* 10d0
  "Least ambient Kraft gain in bits over ROOT-LEAF-HORA-BASELINE required to persist a Hora near-miss.")
;; Per second audit section 10 D9, keep endomaps on by default (confirmed on symmetry panel) and
;; leave chart levels 3-4, clique cuts, and dual charts off by default outside Phase 2 tests/suites.
(defvar *max-chart-size* 2
  "Largest single-column scalar bottleneck size tested passively by CHART-ROUTE (2 when nil).")
(defvar *use-endomaps* t
  "When true, TABULATE-ROUTE tests cross-space AT pullbacks and well-founded (:row positions) endomaps.")
(defvar *use-clique-cuts* :auto
  "Quotient clique-cut route control: T or :AUTO (under *USE-SYMMETRY*) joins 1-parameter clique banks.")
(defvar *targetless-route-prior* 4
  "Unreflected prior cost multiplier for target-less routes (:FOLD without prefix rows, :AGGREGATE,
:SELECT), dividing by their 1/4 prior win probability (Simon & Kadane 1975; second audit §8.1, §10 D4).")
;;; --- Reflection & Memoization Ablation Switches (docs/coarsening_physics_and_biology.md §4.1-§4.4) ---
(defvar *use-problem-memo* nil
  "Controls canonical sub-problem memoization across branches and tasks (docs/plan_v2c.md §7.4 #1,
§11.2 X7): NIL off, :TASK within one SOLVE-TASK (across sibling routes and HOLD-BACK runs), :FROZEN
reads KERNEL-PROBLEM-MEMO while writing only to per-task *TASK-PROBLEM-MEMO* (preventing test-to-test
leakage during warm evaluation), and T reads/writes KERNEL-PROBLEM-MEMO across tasks.")
(defvar *use-scope-order* t
  "When true, orders *LIBRARY* operators by descending reflected usage counts via
ORDER-LIBRARY-BY-COUNTS (docs/plan_v2c.md §11.2 X7).")
(defvar *use-hof-routes* t
  "When true, root problems pull target fibers backward through higher-order (:FN ...) *LIBRARY*
entries via PULLBACK-AST-FIBER / HOF-LIBRARY-ROUTE (docs/coarsening_physics_and_biology.md §4.3).")
(defvar *use-scope-guards* t
  "When true, compiled Boolean scope guards synthesized on :PROBLEMS via self-referential SOLVE-TASK
defer non-matching *LIBRARY* entries to the reserve pass (docs/coarsening_physics_and_biology.md §4.4).")
(defvar *use-erlangen-sorts* t
  "When true, defer non-S_{Sigma\\{0}}-equivariant ring/index cross-sort candidates on attested
categorical container payloads to the elastic reserve wakeup, and admit cross-row supported
task-palette constants at log2(|Sigma|) cost (IRAE.md §14.7).")
(defvar *use-anytime-pid* t
  "When true, drive anytime active-row CEGIS resolution (:SAMPLE) and competing-route stall pacing
via closed-loop PID feedback controllers (docs/arc_agi_2_deep_8pass_report.md §4.1).")
(defvar *min-sample-rows* 128
  "Least problem row count N required before attaching the anytime PID active-sample CEGIS route (:SAMPLE).")
(defvar *max-problem-memo-entries* 32768
  "Maximum canonical sub-problem entries retained in a problem memo table.")
(declaim (ftype function record-problem record-step route-number))
(defvar *use-projection* t
  "Whether a problem has the route that solves it on a few cheap columns which determine its
target (PROJECTION-ROUTE). T: it is one route among the others, and the smallest fit of any route
is the answer; the owner ruled this on 2 December 2026. :ALONE: once the route's test succeeds,
the other routes of the problem end, the problem lets go of any term it holds and looks at no
more classes of its own bank, so the answer reads those columns only. That is the route as it
was before the ruling, except that its test now waits for the leaf route and everything is
within the budget. It is kept because it was measured beside the ruling (README). NIL: there is
no such route.")
(defstruct (search-state (:conc-name search-))
  "The state of one search: everything that the search of one task keeps while it runs, apart
from the tables of the kernel (kernel.lisp). *SEARCH* is the search in hand. SOLVE-TASK makes
one for its task, and one for each search that it repeats with a row held back. Code that calls
the scheduler itself (ADVANCE, STEP-PROBLEM), or makes a problem by hand, binds one first. Two
searches that each have a state of their own do not disturb each other. (Until the owner's
ruling of 2 December 2026 each slot was a variable of the process.)"
  (ledger (make-ledger))   ; the ledger that the routes charge
  (banks '())              ; the banks of the search, each with the problems that share it
  (problems '())           ; every problem made, most recent first
  (notes '())              ; what the search has to report, most recent first
  (classes 0)              ; the classes that its banks have stored so far
  ;; what each operator has cost in this search: the table that its banks share (BANK-COSTS)
  (costs (make-hash-table :test 'eq))
  ;; A table from the smallest term of a class to other terms of the same size that denote the
  ;; same column: the rivals that size cannot choose between. Nil: none are kept.
  (alternates nil)
  ;; Thread-local per-search multi-step wake-sleep bank states and Knuth DP memo (wake.lisp; D11).
  (wakes nil)
  (wake-dp nil)
  (step-end nil)
  (last-cursor nil)
  ;; Elastic Erlangen deferral counter, pre-step root init work, & active episode propagator blackboard.
  (cat-put-off 0 :type fixnum)
  (init-work 0 :type fixnum)
  (blackboard nil))

(defvar *search* nil "The state of the search in hand: a SEARCH-STATE.")

(defun ensure-blackboard (&optional p)
  "Return active *BLACKBOARD*, or lazily attach one to *SEARCH* for standalone callers."
  (declare (ignore p))
  (or *blackboard*
      (and *search*
           (or (search-blackboard *search*)
               (setf (search-blackboard *search*) (make-blackboard))))))

(defun ledger-in-hand ()
  "The ledger of the search in hand, or nil when there is none. A term can be checked against a
requirement outside any search, and that work is then charged to no one."
  (and *search* (search-ledger *search*)))
(defvar *alternates-kept* 2 "How many alternates are kept for each class.")
(defvar *finish-the-level* t
  "When true, the early comparison does not stop at the first candidate of a level that fits. It
compares the rest of that pass too, and keeps everything else that fits as an alternate of the
first: they are terms of its size that the rows cannot tell from it. The owner ruled this on
2 December 2026. Without it a fit found by the early comparison has no rival of its own level on
record, because nothing stores that level. The pass reaches the candidates whose arguments are
stored. A fit found before the level below was complete has rivals that it does not reach.")
(defvar *compare-own-level* :with-laws
  "Says when a term held under the size-order rule has the level of its own size compared for
rivals before it is accepted: :WITH-LAWS, the default, while the law route is on (*USE-LAWS*);
T always; NIL never. The owner ruled the default on 4 December 2026. The leaf route makes the
comparison when that level is the one it would compare next, which is as a rule once every
smaller term is ruled out. The comparison is allowed as much work as the term took to find, times
*CONFIRM-RATIO*, which is the rule that confirms a held term. It reads only the classes that are
stored already, and nothing is enumerated for it. When the work allowed is spent, or the task's
budget is, the term is accepted as it would have been. The terms of that level that fit are kept
as alternates of the held term. Where the level is not compared, a rival of the term's own size
is never met.")
(defvar *record* nil
  "When a RECORD (record.lisp), the searches made are written to it: each problem as it is posed,
and each step as it ends (plan section 7.4). When nil nothing is written. A search does the same
work either way.")
(defvar *stepping* nil "The problem whose step is in progress.")

(defstruct (problem (:constructor %make-problem))
  label space leaves        ; LEAVES: list of (term . column), the context
  parent                    ; the problem in whose step this one was posed, or nil for a root
  construct                 ; how it was posed: the requirement of PARENT with the construct
                            ; chosen there in its hole. HOLE is one of the holes of that term.
  row                       ; its row in the record of the search, once the record has it
  type                      ; the type of the hole that this problem fills
  requirement               ; a Boolean term with holes, which must come out true on every one
                            ; of ROWS once its holes are filled (plan section 5.6)
  hole                      ; the hole of REQUIREMENT that this problem fills
  rows                      ; one environment for each row on which REQUIREMENT is stated
  target                    ; the wanted column, when REQUIREMENT is (= hole wanted)
  fiber                     ; closed relational FIBER (store.lisp: exact, candidates, intervals, masks, conflicts, readings; §6.2 P3)
  reader                    ; how a class fills the hole on a row: a function of (class row)
  variants                  ; for a requirement with a second hole: a list of (term .
                            ; requirement with that term in the second hole), one for each
                            ; term that is tried there
  witness                   ; the term of the variant that held
  (depth 0)                 ; how many variables are bound around the hole
  owner                     ; for a problem whose requirement is pulled back from another
                            ; problem's: that problem. This one has no description of its own
                            ; to beat, so the evidence rule measures its candidates against
                            ; that problem's, and it stops when that problem closes
  (ways 1)                  ; how many routes of this one's kind OWNER has: which of them it
                            ; is, is part of naming a fit found here (see PLACE)
  bound                     ; the variables in scope that are not leaves, with their columns,
                            ; held as LEAVES are. A problem on a projection has some: its
                            ; leaves are terms over the inputs, it does not search over the
                            ; inputs, and the evaluator still needs their values. So has
                            ; every problem under it that has a wanted column of its own
  projected                 ; true for a problem that is already a projection
  proj-map                  ; (GROUPS . FIRST-ROW) quotient morphism for PROJECTED-PROBLEM
  lifter                    ; optional closure (LAMBDA (TM) -> PARENT-SPACE-TERM) for quotient/fiber subproblems
  alone                     ; true once the problem is solved on its projection alone (*USE-PROJECTION*)
  shared                    ; the bank of this problem's space and leaves, with those who share it
  routes
  solution                  ; the accepted term
  held                      ; a FIT that awaits acceptance
  exhausted                 ; no route has anything left to try
  baseline                  ; bits of the best description of the target found without a fit
  (tries 0)                 ; candidates compared with this problem's requirement so far
  evidence                  ; bits by which the accepted term beat the baseline
  undetermined              ; true once a fit could no longer beat the baseline
  reason                    ; explicit close reason (:empty-fiber or :word-refuted), when known
  winner                    ; ROUTE (or :LEAF) that supplied the held/accepted term (Step 0)
  best-residual             ; best bounded-exception RES-CAND under *RESIDUAL-MDL*
  target-bits               ; cached raw COLUMN-BITS of TARGET at TYPE
  (leaf-hora :unset)        ; cached ((TERM COL CBITS DIFFS TOT) ...) across root leaves
  home                      ; (:row parent-space) map when exploded from parent, or nil
  (dataset nil)             ; optional categorical :DATASET tag of root task (IRAE.md §14.6)
  (coords :unset)           ; lazy root-evaluated unary scalar *LIBRARY* coordinates moved by REINDEX (§4.2 Stage 1)
  (guards '())              ; per-root cache of (ENTRY-NAME . ADMITTED-P) under Stage 3 scope guards (§4.4)
  memo-probe                ; cached MEMO-KEY computed on first step under *USE-PROBLEM-MEMO*
  (pid nil)                 ; optional PID stall-pacing controller for multi-pick child fibers (:HOF / :OBJECT)
  (spent 0)                 ; work spent under this problem
  confirm-limit)            ; the value of SPENT at which a held term is accepted

(defstruct res-cand
  bits corr-bits term col row-diffs cell-diffs (rivals '()))

(defun library-op-p (op)
  (or (opdef-library (op-def op)) (member (op-name op) *library*)))

(defun problem-step-tag (p)
  "One link (construct-kind . hole-name) of P's parent chain (claim_c_reflection_plan.md §5 Phase 1.1)."
  (let* ((construct (or (problem-construct p) (problem-requirement p)))
         (inner (first (term-args construct)))
         (how (case (term-kind inner)
                (:hole :same-hole)
                (:app (if (library-op-p (term-head inner)) :aggregate (op-name (term-head inner))))
                (t (term-kind inner)))))
    (cons how (term-head (problem-hole p)))))

(defun problem-path-chain (p)
  (if (null (problem-parent p))
      '()
      (append (problem-path-chain (problem-parent p)) (list (problem-step-tag p)))))

(defun semantic-path-chain (chain)
  "Strip subspace/projection (:SAME-HOLE . _) wrappers so readings and route policies transfer
across projected or support-restricted subproblems solving the same semantic hole."
  (remove :same-hole chain :key #'car))

(defun problem-tree-depth (p)
  "Number of ancestor problems above P along PROBLEM-PARENT (bounds non-binding construct chains
such as nested INDEX-ROUTE under narrow grammars; claim_c_audit.md §3.5, §7 Decision 5)."
  (loop for cur = (problem-parent p) then (problem-parent cur) while cur count 1))

(defun problem-root (p)
  "Root ancestor problem of P."
  (loop for cur = p then (problem-parent cur)
        while (problem-parent cur)
        finally (return cur)))

(defstruct shared
  "The one bank of classes for a space and a set of leaves, and the problems that enumerate it."
  bank space terms
  (goals '())               ; functions of a new class, one for each problem here
  (problems '())            ; those problems
  (costs '())               ; (level count . cells) for the next level: its candidates, and
                            ; what evaluating them on one row is expected to cost
  (sleeping-ops '())        ; guard-deferred *LIBRARY* operator names sleeping until reserve wakeup (§5.3 #3)
  (cat-defer nil :type boolean) ; Erlangen S_{Sigma\{0}}-equivariance deferral active until reserve wakeup (§14.7)
  (wake-cut nil)            ; (D0 N0 OLD-OPS WAS-CAT) skip cut for post-wake bank & early-compare replay
  pruned)                   ; true once the look-ahead has skipped an operator here

(defun problem-bank (p) (and (problem-shared p) (shared-bank (problem-shared p))))

(defstruct fit
  term evidence
  strict                    ; found ahead of its size, so under the size-order rule
  size
  (find-spent 0)            ; P's SPENT when this fit was recorded, for Levin confirmation shares
  (own 0))                  ; the work still allowed for comparing the level of its own size

(defstruct route
  name step
  cost                      ; function: the predicted cost of this route's next step
  bound                     ; function: a lower bound on the size of anything it may still find
  (own (constantly nil))    ; function: is a part of the held term's own level still to be
                            ; compared by this route? (*COMPARE-OWN-LEVEL*)
  (targetless (constantly nil)) ; function: true while this route searches without a wanted column
  (pid nil)                 ; optional anytime closed-loop PID stall/pacing controller
  (status :open))

(defun log2 (x) (/ (log (max 1 x)) (log 2)))

(defun elias-delta-bits (positive-int)
  (let ((w (integer-length positive-int)))
    (+ (* 2 (integer-length w)) w -2)))

(defun raw-value-bits (value type)
  (case (type-kind type)
    (:int (elias-delta-bits (signed-code value)))
    (:bool 1)
    (:gf (index-width (second type)))
    (:seq (let ((elem (second type)) (n (length value)))
            (+ (elias-delta-bits (1+ n))
               (if (eq :gf (type-kind elem))
                   (* n (index-width (second elem)))
                   (loop for item across value sum (raw-value-bits item elem))))))
    (:tuple (loop for item in value for part in (rest type) sum (raw-value-bits item part)))
    (t (let ((bits 0))
         (emit-value value type (lambda (w v) (declare (ignore v)) (incf bits w)))
         bits))))

(defun column-bits (column type)
  "The bits to write COLUMN out cell by cell: what an underived column costs."
  (reduce #'+ column :key (lambda (v) (raw-value-bits v type))))

(defun problem-raw-target-bits (p)
  (or (problem-target-bits p)
      (setf (problem-target-bits p) (column-bits (problem-target p) (problem-type p)))))

(declaim (ftype function value-delta-bits two-mode-correction-bits name-bits
                vocabulary-vbundle vocabulary-words column-signature))
(defvar *price-by-names*)

(defun seq-two-mode-bits (want have elem-type sparse-p)
  (if (/= (length want) (length have))
      (+ 1 (raw-value-bits want (seq-of elem-type)))
      (+ 1 (two-mode-correction-bits want have elem-type sparse-p))))

(defun tuple-slot-delta-bits (want have type sparse-p)
  (cond ((not sparse-p) (value-delta-bits want have type nil))
        ((cell= want have) 1)
        (t (+ 1 (value-delta-bits want have type t)))))

(defun value-delta-bits (want have type sparse-p)
  "Prefix-free code length for WANT of TYPE given prediction HAVE (SPARSE-P: WANT != HAVE)."
  (cond ((status-p want) 16)
        ((status-p have) (raw-value-bits want type))
        (t (case (type-kind type)
             (:int (elias-delta-bits (signed-code (- want have))))
             (:bool 1)
             (:gf (index-width (second type)))
             (:seq (seq-two-mode-bits want have (second type) sparse-p))
             (:tuple (loop for w in want for h in have for part in (rest type)
                           sum (tuple-slot-delta-bits w h part sparse-p)))
             (t (raw-value-bits want type))))))

(defun two-mode-correction-bits (target column type &optional known-diff)
  "Kraft-valid two-mode (sparse vs. dense) quasi-metric residual code ('0'=exact, '10'=sparse, '11'=dense;
claim_c_reflection_plan.md section 5 Phase 1.3)."
  (when (and (not known-diff) (col= target column)) (return-from two-mode-correction-bits 1))
  (let ((n (length target)) (exceptions 0) (sparse-payload 0) (dense 0))
    (dotimes (r n (+ (if known-diff 1 2)
                     (min (+ (elias-delta-bits (max 1 exceptions)) sparse-payload) dense)))
      (let ((want (svref target r)) (have (svref column r)))
        (incf dense (value-delta-bits want have type nil))
        (unless (cell= want have)
          (incf exceptions)
          (incf sparse-payload (+ (index-width n) (value-delta-bits want have type t))))))))

(defun correction-bits (target column type)
  "The prefix-free bits to turn COLUMN into TARGET under the Kraft two-mode quasi-metric."
  (two-mode-correction-bits target column type))

;;; --- Aligned Hora sequence quasi-metric covering off-by-1/2 boundary shifts (plan_v2c.md §8.5; IRAE.md §14.3, §14.6) ---
;;;
;;; HORA-SEQ-TWO-MODE-BITS splits unequal-length sequences into prefix '10' (raw replacement,
;;; weight 1/4) and prefix '11' (3-bit {d in {1,2}, shrink/grow, prefix/suffix} header + aligned
;;; HORA-TWO-MODE-BITS + raw extra boundary cells, weight 1/4), preserving exact Kraft completeness
;;; (1/2 + 1/4 + 1/4 = 1) while recognizing off-by-1/2 padded, cropped, or trimmed near-misses.

(declaim (ftype function hora-diff-delta-pair hora-two-mode-diff-core
                hora-value-delta-bits hora-two-mode-bits))

(defun raw-seq-slice-bits (vec start end elem-type)
  (loop for i from start below end sum (raw-value-bits (svref vec i) elem-type)))

(defun hora-seq-aligned-bits (want have elem-type)
  (let* ((lw (length want)) (lh (length have)) (d (abs (- lw lh))))
    (when (and (plusp lh) (<= 1 d 2))
      (if (< lw lh)
          (+ 6 (min (hora-two-mode-bits want (subseq have d (+ d lw)) elem-type nil)
                    (hora-two-mode-bits want (subseq have 0 lw) elem-type nil)))
          (+ 6 (min (+ (raw-seq-slice-bits want 0 d elem-type)
                       (hora-two-mode-bits (subseq want d) have elem-type nil))
                    (+ (hora-two-mode-bits (subseq want 0 lh) have elem-type nil)
                       (raw-seq-slice-bits want lh lw elem-type))))))))

(defvar *in-hora-shift* nil)

(defun seq-shift-match-count (want have w-start h-start count)
  (loop for k below count
        count (cell= (svref want (+ w-start k)) (svref have (+ h-start k)))))

(defun hora-seq-same-len-shift-bits (want have elem-type)
  "Prefix '111' + 2-bit shift header ({+1, -1, +2, -2}, total weight 4 * 2^-5 = 1/8) scoring
1..2-cell spatial translations on equal-length 1D sequences and 2D grids with O(N) zero-alloc filtering."
  (let* ((n (length want))
         (m0 (seq-shift-match-count want have 0 0 n))
         (best nil))
    (when (< m0 (1- n))
      (let ((*in-hora-shift* t))
        (dolist (d '(1 2))
          (when (> n d)
            (let* ((len (- n d))
                   (min-m (max (1+ m0) (- len (floor len 3)))))
              (when (>= (seq-shift-match-count want have d 0 len) min-m)
                (let ((pos-shift (+ 5 (raw-seq-slice-bits want 0 d elem-type)
                                    (hora-two-mode-bits (subseq want d n) (subseq have 0 len) elem-type nil))))
                  (setf best (if best (min best pos-shift) pos-shift))))
              (when (>= (seq-shift-match-count want have 0 d len) min-m)
                (let ((neg-shift (+ 5 (hora-two-mode-bits (subseq want 0 len) (subseq have d n) elem-type nil)
                                    (raw-seq-slice-bits want len n elem-type))))
                  (setf best (if best (min best neg-shift) neg-shift)))))))))
    best))

(defun hora-equal-dense-bits (val type)
  (if (status-p val)
      16
      (case (type-kind type)
        ((:int :bool) 1)
        (:gf (index-width (second type)))
        (:seq 2)
        (:tuple (loop for w in val for part in (rest type) sum (hora-equal-dense-bits w part)))
        (t (raw-value-bits val type)))))

(defun log2-factorial (k)
  (loop for i from 2 to k sum (log2 i)))

(defun hora-seq-perm-bits (want have)
  "Kraft-valid prefix '110' (3 bits, weight 1/8) + 1-bit mode ('0' uniform multiset-permutation
code vs '1' sparse Lehmer inversion code) when WANT is a non-trivial permutation of HAVE."
  (let ((n (length want)))
    (when (<= 2 n 64)
      (multiple-value-bind (sigma mults) (multiset-stable-perm want have)
        (when sigma
          (let* ((log-m (- (log2-factorial n)
                           (loop for m in mults sum (log2-factorial m))))
                 (unif (+ 4 (max 1 (ceiling log-m))))
                 (iw (index-width n))
                 (nz 0)
                 (lpay 0))
            (dotimes (q n)
              (let ((sq (aref sigma q)) (d 0))
                (loop for p from (1+ q) below n when (< (aref sigma p) sq) do (incf d))
                (when (plusp d)
                  (incf nz)
                  (incf lpay (+ iw (elias-delta-bits d))))))
            (if (zerop nz)
                unif
                (min unif (+ 4 (elias-delta-bits nz) lpay)))))))))

(defun hora-diff-seq-pair (want have elem-type)
  (if (= (length want) (length have))
      (let* ((core (hora-two-mode-diff-core want have elem-type))
             (b-nil (+ 3 core))
             (b-t (+ 2 core))
             (shifted (and (not *in-hora-shift*) (<= 3 (length want) 64)
                           (hora-seq-same-len-shift-bits want have elem-type)))
             (permed (and (not *in-hora-shift*) (hora-seq-perm-bits want have))))
        (when shifted (setf b-nil (min b-nil shifted) b-t (min b-t shifted)))
        (when permed (setf b-nil (min b-nil permed) b-t (min b-t permed)))
        (values b-nil b-t))
      (let* ((raw (+ 2 (raw-value-bits want (seq-of elem-type))))
             (aligned (hora-seq-aligned-bits want have elem-type))
             (b (if aligned (min raw aligned) raw)))
        (values b b))))

(defun hora-diff-delta-pair (want have type)
  (cond ((status-p want) (values 16 16))
        ((status-p have) (let ((b (raw-value-bits want type))) (values b b)))
        (t (case (type-kind type)
             (:int (let ((b (elias-delta-bits (signed-code (- want have))))) (values b b)))
             (:bool (values 1 1))
             (:gf (let ((b (index-width (second type)))) (values b b)))
             (:seq (hora-diff-seq-pair want have (second type)))
             (:tuple (let ((dn 0) (dt 0))
                       (loop for w in want for h in have for part in (rest type) do
                         (if (cell= w h)
                             (progn (incf dn (hora-equal-dense-bits w part)) (incf dt 1))
                             (multiple-value-bind (sn st) (hora-diff-delta-pair w h part)
                               (incf dn sn) (incf dt (1+ st)))))
                       (values dn dt)))
             (t (let ((b (raw-value-bits want type))) (values b b)))))))

(defun hora-value-delta-bits (want have type sparse-p)
  (if (and (not sparse-p) (cell= want have))
      (hora-equal-dense-bits want type)
      (multiple-value-bind (dn dt) (hora-diff-delta-pair want have type)
        (if sparse-p dt dn))))

(defun hora-two-mode-diff-core (target column type &optional cutoff)
  (let ((n (length target)) (iw (index-width (length target)))
        (exceptions 0) (sparse-payload 0) (dense 0))
    (dotimes (r n (min (+ (elias-delta-bits (max 1 exceptions)) sparse-payload) dense))
      (let ((want (svref target r)) (have (svref column r)))
        (if (cell= want have)
            (incf dense (hora-equal-dense-bits want type))
            (multiple-value-bind (dn dt) (hora-diff-delta-pair want have type)
              (incf dense dn)
              (incf exceptions)
              (incf sparse-payload (+ iw dt)))))
      (when (and cutoff
                 (> (+ (elias-delta-bits (max 1 exceptions)) sparse-payload) cutoff)
                 (> dense cutoff))
        (return (1+ (ceiling cutoff)))))))

(defun hora-two-mode-bits (target column type &optional known-diff cutoff)
  "Kraft-valid two-mode residual code with off-by-1/2 sequence alignment for Hora near-miss pricing."
  (if (and (not known-diff) (col= target column))
      1
      (let ((hdr (if known-diff 1 2)))
        (+ hdr (hora-two-mode-diff-core target column type (and cutoff (- cutoff hdr)))))))

(defun hora-correction-bits (target column type &optional known-diff cutoff)
  (hora-two-mode-bits target column type known-diff cutoff))

(defun count-hora-cell-diffs (want have)
  (cond ((and (simple-vector-p want) (simple-vector-p have) (= (length want) (length have)))
         (let ((d 0) (tot 0))
           (loop for w across want for h across have do
             (multiple-value-bind (sd st) (count-hora-cell-diffs w h)
               (incf d sd) (incf tot st)))
           (values d tot)))
        ((and (consp want) (consp have) (= (length want) (length have)))
         (let ((d 0) (tot 0))
           (loop for w in want for h in have do
             (multiple-value-bind (sd st) (count-hora-cell-diffs w h)
               (incf d sd) (incf tot st)))
           (values d tot)))
        (t (values (if (cell= want have) 0 1) 1))))

(defun ensure-root-leaf-hora (root)
  "Memoize ((TERM COL CBITS DIFFS TOT) ...) across matching-type non-identical value leaves of ROOT."
  (unless (eq :unset (problem-leaf-hora root))
    (return-from ensure-root-leaf-hora (problem-leaf-hora root)))
  (let ((target (problem-target root)) (type (problem-type root)))
    (setf (problem-leaf-hora root)
          (loop for (tm . col) in (problem-leaves root)
                when (and (equal type (term-type tm)) (values-only-p col) (not (col= target col)))
                  collect (multiple-value-bind (diffs tot) (count-hora-cell-diffs target col)
                            (list tm col (hora-correction-bits target col type t) diffs tot))))))

(defun root-leaf-hora-baseline (root)
  "Ambient Kraft leaf baseline at ROOT under HORA-CORRECTION-BITS: min of raw COLUMN-BITS(target)
and NAME-BITS(leaf) + HORA-CORRECTION-BITS(target, leaf) across non-identical matching-type leaves.
Prevents sparse-edit or prefix-aligned tasks from harvesting bare input copies as Hora near-misses
(docs/plan_v2c.md §§2.7, 6.3, 8.5; IRAE.md §14.3 Defect 2 & Defect 4)."
  (let ((raw (problem-raw-target-bits root))
        (nleaves (max 1 (length (problem-leaves root)))))
    (reduce #'min
            (loop for (tm nil cbits) in (ensure-root-leaf-hora root)
                  collect (+ (if *price-by-names* (name-bits root tm) (+ 1 (log2 nleaves))) cbits))
            :initial-value raw)))

;;; --- requirements are terms with holes (section 5.6) ---
;;;
;;; The requirement of a problem is a Boolean term over the variables in scope, the wanted
;;; value, and holes. It must come out true on every row. There are two forms.
;;;
;;; The solved form is (= ?h wanted): the hole is to equal a known column. A problem made with
;;; a TARGET column has this requirement, and it is checked by comparing columns.
;;;
;;; Any other requirement is the requirement of another problem with a construct put in its
;;; hole, the construct having a hole of its own. (= (at xs ?j) wanted) is (= ?h wanted) with
;;; (at xs ?j) in the hole. This is the pullback of section 5.6, and it is one substitution.
;;; Such a requirement is checked by MEETS-REQUIREMENT-P, which runs the evaluator, and nowhere
;;; else: there is no host function that stands for a requirement.
;;;
;;; Where a construct splits a requirement into requirements of the solved form (a tabulate
;;; into a length and an element, a tuple into its slots), the route computes the wanted
;;; columns of the parts. Those splitting laws are written by hand, as the plan allows. Each
;;; is checked whenever it is used: OFFER evaluates the term put together from the parts
;;; against the requirement it was split from.

(defun wanted (type &optional p)
  "The variable that names the wanted value in a requirement. A task may name an input WANTED:
when P has a leaf or a bound variable of that name, the requirement's variable is a symbol of its
own, so that the two have separate places in a row (REQUIREMENT-ROWS reads the name back from
the requirement)."
  (flet ((clash (lf) (eq 'wanted (term-head (car lf)))))
    (var (if (and p (or (some #'clash (problem-leaves p)) (some #'clash (problem-bound p))))
             (make-symbol "WANTED") 'wanted)
         type)))

(defun init-problem-fiber (p target-mask fiber)
  (let* ((base (make-relational-fiber (problem-space p) (problem-type p)
                                      :exact (problem-target p) :masks target-mask))
         (fib (setf (problem-fiber p) (if fiber (fiber-intersect base fiber) base))))
    (if (and (null (problem-target p)) (null (problem-requirement p)) (fiber-singleton-p fib))
        (setf (problem-target p) (fiber-exact fib)))))

(defun root-leaf-baseline (p target type)
  "Tighten ROOT's initial baseline against non-identical matching-type input leaves B_leaf(Y) (§2.5 #2, §5.3)."
  (let ((raw (problem-raw-target-bits p)) (nleaves (max 1 (length (problem-leaves p)))))
    (if (or (problem-parent p) (not *use-evidence*))
        raw
        (reduce #'min
                (loop for (tm . col) in (problem-leaves p)
                      when (and (equal type (term-type tm)) (values-only-p col) (not (col= target col)))
                        collect (+ (if *price-by-names* (name-bits p tm) (+ 1 (log2 nleaves)))
                                   (two-mode-correction-bits target col type t)))
                :initial-value raw))))

(defun make-problem (&rest keys &key target-mask fiber &allow-other-keys)
  (let ((p (apply #'%make-problem :parent *stepping* :allow-other-keys t keys))
        (bb (ensure-blackboard)))
    (init-problem-fiber p target-mask fiber)
    (when bb (bb-sync-problem-conflicts! bb p))
    (cond ((problem-target p)
           (unless (problem-hole p) (setf (problem-hole p) (hole '?h (problem-type p))))
           (setf (problem-requirement p) (app '= (problem-hole p) (wanted (problem-type p) p))
                 (problem-baseline p) (root-leaf-baseline p (problem-target p) (problem-type p))))
          (t (assert (and (problem-requirement p) (problem-hole p) (problem-rows p)))
             (unless (problem-construct p) (setf (problem-construct p) (problem-requirement p)))))
    (unless (problem-reader p) (setf (problem-reader p) (lambda (class r) (svref (cls-col class) r))))
    (when bb (bb-note-expand-question bb p :map (problem-home p)))
    (when (and (not (fiber-empty-p (problem-fiber p))) (fiber-conflicts (problem-fiber p))
               (fiber-refuted-by-conflict-motif-p (problem-fiber p) (search-ledger *search*)))
      (setf (fiber-empty-p (problem-fiber p)) t))
    (when (fiber-empty-p (problem-fiber p))
      (mark-problem-reason p :empty-fiber)
      (setf (problem-exhausted p) t))
    (push p (search-problems *search*))
    (when *record* (record-problem p))
    p))

(defun note-terms-still-held ()
  "For each problem of the task that ends with a term held under the size-order rule, note how
far the search for a smaller term without a conditional had got."
  (dolist (p (reverse (search-problems *search*)))
    (when (and (problem-held p) (fit-strict (problem-held p)) (not (problem-solution p)) (problem-bank p))
      (push (format nil "~a: ~a was still held when the search ended: terms without a conditional had been ruled out up to ~d nodes of the ~d required"
                    (problem-label p) (held-term p) (nodes (bank-done (problem-bank p)))
                    (nodes (1- (term-size (held-term p)))))
            (search-notes *search*)))))

(defun problem-n (p) (space-n (problem-space p)))
(defun evidence-owner (p) (or (problem-owner p) p))
(defun closed-p (p) (or (problem-solution p) (problem-exhausted p) (problem-undetermined p)))

(defun context-variables (p)
  "The variables in scope at P, each with its column: the leaves of P that are variables, and
the variables that P has in scope without having them as leaves."
  (append (remove :var (problem-leaves p) :test-not #'eq
                                           :key (lambda (leaf) (term-kind (car leaf))))
          (problem-bound p)))

(defun row-environments (p)
  "For each row of P's space, the alist from the name of each variable in scope to its value
there: what a term over P's context is evaluated in on that row."
  (let ((variables (context-variables p)))
    (loop for r below (problem-n p)
          collect (loop for (term . column) in variables
                        collect (cons (term-head term) (svref column r))))))

(defun pulled-leaves (map leaves)
  "LEAVES, which are columns of the space that MAP leads to, moved along MAP."
  (loop for (term . column) in leaves collect (cons term (reindex map column))))

(declaim (ftype function non-constant-col-p order-library-by-counts has-exploded-ancestor-p))

(defun iota-vector (n)
  (let ((v (make-array n))) (dotimes (i n v) (setf (svref v i) i))))

(defun eval-one-root-coord (root fname v col n ledger)
  (let* ((e (gethash fname (kernel-library-entries *kernel*)))
         (bb (ensure-blackboard root))
         (ref-p (and e (eq :reflected (entry-note e)) (not (eq :replay (entry-origin e)))))
         (op (and e (not (eq :l1 (entry-tier e)))
                  (or ref-p (not (eq :found (entry-origin e))))
                  (some #'in-scope-p (gethash fname (kernel-opdefs *kernel*)))
                  (find-op fname (list (term-type v)) nil))))
    (unless (and op (member (type-kind (op-res op)) (if ref-p '(:int :bool :gf :seq :tuple) '(:int :bool :gf)))
                 (or (not *use-scope-guards*)
                     (bb-stage-woken-p bb :guarded-lib)
                     (and bb (member fname (bb-woken-lib-ops bb) :test #'eq))
                     (and (not (eq :l2 (entry-tier e))) (entry-admitted-on-root-p root fname))))
      (return-from eval-one-root-coord nil))
    (let ((buf (make-array n)))
      (multiple-value-bind (hash any extra) (apply-op-column op (list col) buf n)
        (declare (ignore hash any))
        (if ledger (charge ledger :enumerate (+ n extra)))
        (when (and (values-only-p buf) (non-constant-col-p buf))
          (list (cons (app-op op (list v)) buf)))))))

(defun eval-root-coords (root)
  "Evaluate admitted unary *LIBRARY* landmarks once on ROOT's N rows, keeping non-constant columns (§4.2 Stage 1)."
  (unless (and *library* (not (problem-projected root))) (return-from eval-root-coords nil))
  (let ((n (problem-n root)) (ledger (if *search* (search-ledger *search*)))
        (lib (if *use-scope-order* (order-library-by-counts *library*) *library*)))
    (mapcan (lambda (lf)
              (when (and (eq :var (term-kind (car lf))) (values-only-p (cdr lf)))
                (mapcan (lambda (fn) (eval-one-root-coord root fn (car lf) (cdr lf) n ledger)) lib)))
            (problem-leaves root))))

(defun valid-home-map-p (home len)
  (and home (not (position len home :test #'<=))))

(defun ensure-problem-coords (p)
  "Return (TERM . COLUMN) root-evaluated unary coordinates on P's space, evaluating once on ROOT and
moving along PROBLEM-HOME via REINDEX with zero inner-loop re-evaluation (§4.2 Stage 1)."
  (unless (eq :unset (problem-coords p)) (return-from ensure-problem-coords (problem-coords p)))
  (let ((par (problem-parent p)) (home (problem-home p)))
    (setf (problem-coords p)
          (cond ((problem-projected p) '())
                ((null par) (eval-root-coords p))
                ((eq (problem-space p) (problem-space par)) (ensure-problem-coords par))
                ((and (eql (length home) (problem-n p)) (valid-home-map-p home (problem-n par)))
                 (pulled-leaves home (ensure-problem-coords par)))
                (t '())))))

(defun ensure-bank (p)
  "The bank of P: the one bank for P's space and leaves. A bank that the look-ahead has pruned
toward the targets of its present problems is not given to a new one."
  (unless (problem-shared p)
    (let* ((terms (mapcar #'car (problem-leaves p)))
           (found (find-if (lambda (shared)
                             (and (eq (shared-space shared) (problem-space p))
                                  (not (shared-pruned shared))
                                  (equal terms (shared-terms shared))))
                           (search-banks *search*))))
      (setf (problem-shared p) (or found (new-shared-bank p terms)))))
  (shared-bank (problem-shared p)))

(defun clique-cuts-active-p ()
  (or (eq *use-clique-cuts* t) (and (eq *use-clique-cuts* :auto) *use-symmetry*)))

(defun bank-has-const-col-p (bank res-type val)
  (let ((n (and bank (space-n (bank-space bank)))))
    (and n (plusp n)
         (lookup bank (make-array n :initial-element val) res-type))))

(defun container-length-redex-p (op c1 alts)
  (let ((tm (cls-term c1)))
    (and (eq 'length (op-name op))
         (eq :app (term-kind tm))
         (values-only-p (cls-col c1))
         (null (and alts (gethash tm alts)))
         (case (op-name (term-head tm))
           (scan t)
           (tabulate (let ((n (first (term-args tm))))
                       (and (eq :app (term-kind n))
                            (eq 'length (op-name (term-head n)))
                            (total-term-p (first (term-args n))))))))))

(defun unary-inverse-redundant-p (cat op c1 alts)
  (let ((tm (cls-term c1)))
    (and (eq :app (term-kind tm))
         (member (op-name (term-head tm)) (gethash (op-name op) (sym-catalog-inv-ops cat)) :test #'eq)
         (values-only-p (cls-col c1))
         (null (and alts (gethash tm alts)))
         t)))

(defvar *use-certified-law-pruning* t
  "When true, SYMMETRIC-REDUNDANT-CANDIDATE-P skips candidates matching a current :CERTIFIED
reducing rule in KERNEL-SIMP-RULES whose reduced form is already present in BANK.")

(defun bank-guard-holds-p (ginst bank)
  "Cheap O(N) guard check against BANK classes without running new term evaluations."
  (cond ((null ginst) t)
        ((eq ginst (true)) t)
        ((syntactically-true-guard-p ginst) t)
        ((prim-app-p ginst 'both)
         (and (bank-guard-holds-p (first (term-args ginst)) bank)
              (bank-guard-holds-p (second (term-args ginst)) bank)))
        ((and (prim-app-p ginst '<) (equal (first (term-args ginst)) (const -1 :int)))
         (let ((arg (second (term-args ginst))))
           (or (and (eq :const (term-kind arg)) (integerp (term-head arg)) (>= (term-head arg) 0))
               (let ((cls (and bank (gethash arg (bank-terms bank)))))
                 (and cls (every (lambda (v) (and (integerp v) (>= v 0))) (cls-col cls)))))))
        (t nil)))

(defun certified-simp-binding-safe-p (law bindings bank rto)
  "True when LAW's certified proof safely covers BINDINGS on BANK's non-faulting argument rows."
  (or (law-fault-closed law)
      (and (member (certificate-method (law-certificate law))
                   '(:functor-axiom :structural-induction :equational-proof)
                   :test #'eq)
           (let ((rvars (term-variables rto)))
             (every (lambda (kv)
                      (let ((tm (cdr kv)))
                        (or (total-term-p tm)
                            (let ((c (and bank (gethash tm (bank-terms bank)))))
                              (and c (values-only-p (cls-col c))))
                            (and (not (member (car kv) rvars :test #'eq))
                                 (type-contains-fn-p (term-type tm))))))
                    bindings)))))

(defun certified-simp-redundant-p (bank op args alts)
  "O(1)-head-indexed pre-evaluation pruning via current :CERTIFIED reducing rules in KERNEL-SIMP-RULES:
skips (OP . ARGS) when it matches a certified L -> R with R strictly earlier and already in BANK."
  (when *use-certified-law-pruning*
    (let* ((tbl (kernel-simp-rules *kernel*))
           (rules (and (plusp (hash-table-count tbl)) (gethash (op-name op) tbl))))
      (when (and rules
                 (every (lambda (a)
                          (and (values-only-p (cls-col a))
                               (null (and alts (gethash (cls-term a) alts)))))
                        args))
        (let ((cand (app-op op (mapcar #'cls-term args))))
          (loop for rule in rules
                for law = (rewrite-rule-law rule)
                for rfrom = (rewrite-rule-from rule)
                for rto = (rewrite-rule-to rule)
                when (and (term< rto rfrom) (current-law-p law) (rule-statement-p rule)) do
                  (let ((b (match-pattern rfrom cand nil t)))
                    (when (and (not (eq b :fail))
                               (certified-simp-binding-safe-p law b bank rto)
                               (let ((g (rewrite-rule-guard rule)))
                                 (or (null g)
                                     (bank-guard-holds-p (substitute-rule-term g b) bank))))
                      (let ((new (substitute-rule-term rto b)))
                        (when (and (term< new cand)
                                   (or (and bank (gethash new (bank-terms bank)))
                                       (and bank (eq :const (term-kind new))
                                            (bank-has-const-col-p bank (term-type new) (term-head new)))))
                          (return t)))))))))))

(defun symmetric-redundant-candidate-p (bank cat op args alts)
  "Pre-evaluation algebraic orbit pruning from CAT, P5 container-length redexes, and certified
structural-induction rules in KERNEL-SIMP-RULES."
  (when (= 1 (op-arity op))
    (return-from symmetric-redundant-candidate-p
      (or (container-length-redex-p op (first args) alts)
          (and cat (unary-inverse-redundant-p cat op (first args) alts))
          (certified-simp-redundant-p bank op args alts))))
  (when (and cat (= 2 (op-arity op)))
    (let ((c1 (first args)) (c2 (second args)))
      (when (cond ((not (eq c1 c2))
                   (and (> (cls-id c1) (cls-id c2)) (gethash op (sym-catalog-comm-ops cat))))
                  ((gethash op (sym-catalog-idem-ops cat)) t)
                  (t (let ((diag (gethash op (sym-catalog-diag-ops cat))))
                       (and diag
                            (null (and alts (gethash (cls-term c1) alts)))
                            (values-only-p (cls-col c1))
                            (bank-has-const-col-p bank (car diag) (cdr diag))))))
        (return-from symmetric-redundant-candidate-p t))))
  (certified-simp-redundant-p bank op args alts))

(defun root-erlangen-sort (root)
  "Return the attested cohort or Cold Pass-0 S_{Sigma\\{b_0}}-categorical sort plist for ROOT, or NIL."
  (when *use-erlangen-sorts*
    (let* ((bb (ensure-blackboard root))
           (s (or (bb-effective-esort bb)
                  (and *categorical-const-cost* (fourth *categorical-const-cost*))
                  (let ((ds (and root (problem-dataset root))))
                    (when ds
                      (or (dataset-categorical-sort ds (problem-type root))
                          (loop for (tm) in (problem-leaves root)
                                for hit = (dataset-categorical-sort ds (term-type tm))
                                when hit return hit)))))))
      (when (and s bb (null (bb-esort bb)))
        (setf (bb-esort bb) s)
        (bb-publish-observable bb :cat-sort :subkind :stage
                               :space (and root (problem-space root)) :bits 4d0))
      s)))

(defun mark-problem-cardinal-hole (p)
  "Tag P's hole with explicit :CARDINAL sort provenance so Erlangen sort isolation does not rely on magic hole names."
  (when p
    (pushnew (cons :hole-sort :cardinal) (problem-guards p) :test #'equal))
  p)

(defun mark-problem-length-hole (p)
  (when p
    (mark-problem-cardinal-hole p)
    (pushnew (cons :hole-role :length) (problem-guards p) :test #'equal))
  p)

(defun cardinal-hole-problem-p (p)
  "True when P fills a ground cardinal length, spatial index, or displacement hole."
  (and (eq :int (problem-type p))
       (or (eq :cardinal (cdr (assoc :hole-sort (problem-guards p) :test #'eq)))
           (and (problem-hole p)
                (member (term-head (problem-hole p)) '(?n ?j) :test #'eq)))))

(defun tensor-rect-shape (val depth)
  "Return the shape list (S_0 ... S_{DEPTH-1}) when VAL is a non-empty rectangular rank-DEPTH
tensor of nested simple-vectors, or NIL if ragged or empty."
  (when (and (simple-vector-p val) (plusp (length val)))
    (if (= depth 1)
        (list (length val))
        (let ((sub0 (tensor-rect-shape (svref val 0) (1- depth))))
          (when (and sub0 (every (lambda (e) (equal sub0 (tensor-rect-shape e (1- depth)))) val))
            (cons (length val) sub0))))))

(defun shapes->canonical-axis-map (shapes d)
  "Map each axis k in 0..D-1 to the smallest j <= k with equal extent across all SHAPES; NIL if square."
  (let ((canon (make-array d :initial-element 0)) (distinct nil))
    (dotimes (k d (and distinct canon))
      (let ((rep (position-if (lambda (j) (every (lambda (sh) (= (nth j sh) (nth k sh))) shapes))
                              (iota-vector (1+ k)))))
        (setf (svref canon k) rep)
        (when (plusp rep) (setf distinct t))))))

(defun root-nonsquare-axis-map (root)
  "Cached canonical axis partition #(c_0 ... c_{d-1}) for ROOT when all rank>=2 tensor leaves
share one rectangular rank d >= 2 with at least two unequal axes; NIL on 1D or square grids."
  (when (and *use-erlangen-sorts* root)
    (let ((cached (assoc :axis-map (problem-guards root) :test #'eq)))
      (when cached (return-from root-nonsquare-axis-map (unless (eq :none (cdr cached)) (cdr cached)))))
    (let* ((tls (loop for lf in (problem-leaves root)
                      for d = (seq-nesting-depth (term-type (car lf)))
                      when (>= d 2) collect (cons d (cdr lf))))
           (d (and tls (caar tls)))
           (shapes (when (and d (every (lambda (x) (= (car x) d)) tls))
                     (loop for tl in tls
                           append (loop for g across (cdr tl) collect (tensor-rect-shape g d)))))
           (map (and shapes (notany #'null shapes) (shapes->canonical-axis-map shapes d))))
      ;; Store :NONE (never NIL) so (RASSOC NIL (PROBLEM-GUARDS ROOT)) never mistakes this for a guard!
      (push (cons :axis-map (or map :none)) (problem-guards root))
      map)))

(defun axis-cross-sort-cand-p (op args)
  "True when OP indexes an axis-tagged rank-d container with a mismatched axis or mixes distinct
rectangular axes in (+ - * / mod < =)."
  (when (member (op-name op) '(at + - * / mod < =) :test #'eq)
    (let ((a0 (cls-axis (first args))) (a1 (cls-axis (second args))))
      (and a0 a1 (/= a0 a1)))))

(defun erlangen-cross-sort-cand-p (op args)
  "True when OP forces a categorical payload :INT class into a ground :INT or ring ?N slot
(+, -, *, /, MOD, <, or AT/TABULATE index/length), equates a categorical payload with a
non-constant spatial coordinate index, or mixes distinct non-square tensor axes (IRAE.md §14.7)."
  (or (axis-cross-sort-cand-p op args)
      (let ((def (op-def op)))
        (and def (not (opdef-library def))
             (or (some (lambda (pat a)
                         (and (eq :int (cls-type a)) (cls-cat a)
                              (or (eq pat :int)
                                  (numeric-type-variable-p pat)
                                  (eq :ord (type-variable-sort pat)))))
                       (opdef-args def) args)
                 (and (eq '= (op-name op))
                      (eq :int (cls-type (first args)))
                      (not (eq (cls-cat (first args)) (cls-cat (second args))))
                      (some (lambda (a) (and (not (cls-cat a)) (non-constant-col-p (cls-col a))))
                            args)))))))

(defun already-explored-before-wake-p (shared op args)
  (let ((wc (and shared (shared-wake-cut shared))))
    (and wc
         (destructuring-bind (d0 n0 old-ops was-cat) wc
           (and (<= (+ (price (op-name op)) (reduce #'+ args :key #'cls-size)) d0)
                (member op old-ops :test #'eq)
                (every (lambda (c) (< (cls-id c) n0)) args)
                (not (and was-cat (erlangen-cross-sort-cand-p op args))))))))

(declaim (inline comparison-permitted-p))
(defun comparison-permitted-p (p op args)
  "May OP on the classes ARGS be compared with P's target? Look-ahead, catch-up and the search
for rivals do not pass through the bank's filter, so they ask here."
  (let ((sh (problem-shared p)))
    (not (or (and sh (shared-cat-defer sh) (erlangen-cross-sort-cand-p op args))
             (already-explored-before-wake-p sh op args)
             (symmetric-redundant-candidate-p
              (problem-bank p) (and *use-symmetry* (scope-sym-catalog))
              op args (search-alternates *search*))))))

(defun exploded-omit-entry-p (p name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (problem-parent p) (has-exploded-ancestor-p p)
         (not (seq-type-p (problem-type p))) (eq :reflected (entry-note e))
         (or (seq-type-p (entry-returns e)) (eq :found (entry-origin e))))))

(defun forward-bank-omit-entry-p (p name)
  "4-Tier Role Routing bank gate (IRAE.md §12.2 #4, §13.2):
   - Tier :L1 cold helper entries stay defined for dependent callers with zero search branching.
   - Tier C (:ORIGIN :HOF or higher-order parameters) lives strictly in top-down HOF-LIBRARY-ROUTE
     with zero forward leaf-bank branching (delta-b_fwd = 0).
   - Exploded :POSITIONS scalar banks omit container/found macros via EXPLODED-OMIT-ENTRY-P."
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e
         (or (eq :l1 (entry-tier e))
             (eq :hof (entry-origin e))
             (some (lambda (sp) (fn-type-p (second sp))) (entry-params e))
             (exploded-omit-entry-p p name)))))

(defun guard-sleeping-entry-p (root name)
  "Defer *LIBRARY* entry NAME to the reserve wakeup when *USE-SCOPE-GUARDS* is active (prior to
reserve wakeup) and either NAME sits in L2 Probation (:TIER :L2, delta-b_fwd = 0) or its Stage 3
scope guard sleeps on ROOT (docs/multilevel_library_audit.md §3.2; docs/v2_kernel_assessment_and_experiments.md §7.2)."
  (let* ((bb (ensure-blackboard root))
         (e (and *use-scope-guards*
                 (not (bb-stage-woken-p bb :guarded-lib))
                 (not (and bb (member name (bb-woken-lib-ops bb) :test #'eq)))
                 (gethash name (kernel-library-entries *kernel*)))))
    (when (and e (or (eq :l2 (entry-tier e))
                     (not (entry-admitted-on-root-p root name))))
      (bb-publish-observable bb :guarded-lib :subkind :stage
                             :space (and root (problem-space root)))
      t)))

(defun problem-root-map (p)
  "Composed space map (:ROW ROOT-SPACE) from P's space back to (PROBLEM-ROOT P), or NIL."
  (let ((par (problem-parent p)) (home (problem-home p)))
    (cond ((problem-projected p) nil)
          ((null par) (iota-vector (problem-n p)))
          ((eq (problem-space p) (problem-space par)) (problem-root-map par))
          ((eql (length home) (problem-n p))
           (let ((pm (problem-root-map par)))
             (when (valid-home-map-p home (length pm)) (reindex home pm)))))))

(defun seed-exploded-coord-leaves (bank p rcoords pre-terms &optional esort)
  (let ((allow-seq (and (problem-home p) (problem-target p) (null (problem-owner p))))
        (seq-cnt 0))
    (loop for (tm . col) in (and (problem-home p) (ensure-problem-coords p))
          for seq-c = (seq-type-p (term-type tm))
          when (or (not seq-c) (seq-type-p (problem-type p))
                   (and allow-seq (< seq-cnt 4))) do
            (if seq-c (incf seq-cnt))
            (push (list (term-size tm) tm col (cdr (assoc tm rcoords :test #'eq))
                        (and esort seq-c (seq-int-carrier-p (term-type tm)) t))
                  (bank-late-leaves bank))
            (push tm pre-terms)))
  pre-terms)

(defun problem-base-fibration (p root)
  "Return (VALUES BASE-PROBLEM BASE-MAP) factoring P's exploded space through its immediate parent
fibration HOME (or ROOT) whenever P expands rows > 4x (or at depth >= 2 / warm library scope),
eliminating quadratic 2D pixel-row inflation in Cold Pass 0 and warm passes alike (IRAE.md §14.7)."
  (let* ((par (problem-parent p)) (home (problem-home p))
         (warm (or (>= (problem-depth p) 2) *vocabulary*
                   (plusp (hash-table-count (kernel-library-entries *kernel*))))))
    (cond ((and par home (> (problem-n p) (* (if warm 2 4) (problem-n par)))
                (= (length home) (problem-n p)) (valid-home-map-p home (problem-n par)))
           (values par home))
          ((and par (> (problem-n p) (* (if warm 2 4) (problem-n root))))
           (let ((rm (problem-root-map p)))
             (if rm (values root rm) (values nil nil))))
          (t (values nil nil)))))

;;; --- Layer 2: Episode Coordinate & Constant :NOUN Publishers onto the Propagator Blackboard ---

(defun conserved-int-in-range (vec lo hi)
  "When simple-vector VEC is non-empty and constant with integer value K in [LO..HI], return K."
  (when (and (plusp (length vec)) (every #'integerp vec))
    (let ((c (svref vec 0)))
      (when (and (<= lo c hi) (not (position c vec :test-not #'=)))
        c))))

(defun homomorphic-ratio-const (in-lens out-lens)
  "Conserved exact multiplicative container ratio L_out/L_in or L_in/L_out in [2..32], or NIL."
  (let ((n (length out-lens)))
    (when (and (>= n 2) (= n (length in-lens))
               (every (lambda (x) (and (integerp x) (plusp x))) in-lens)
               (every (lambda (x) (and (integerp x) (plusp x))) out-lens))
      (or (when (every (lambda (li lo) (and (> lo li) (zerop (mod lo li)))) in-lens out-lens)
            (conserved-int-in-range (map 'simple-vector #'/ out-lens in-lens) 2 32))
          (when (every (lambda (li lo) (and (> li lo) (zerop (mod li lo)))) in-lens out-lens)
            (conserved-int-in-range (map 'simple-vector #'/ in-lens out-lens) 2 32))))))

(defun homomorphic-diff-const (in-lens out-lens)
  "Conserved nonzero additive container difference |L_in - L_out| in [2..32], or NIL."
  (let ((n (length out-lens)))
    (when (and (>= n 2) (= n (length in-lens)))
      (conserved-int-in-range
       (map 'simple-vector (lambda (li lo) (abs (- li lo))) in-lens out-lens)
       2 32))))

(defun grid-rect-widths (col)
  "When every cell in COL is a non-empty rectangular 2D grid, return vector of inner widths."
  (let ((n (length col)))
    (when (plusp n)
      (let ((ws (make-array n)))
        (dotimes (r n ws)
          (let ((g (svref col r)))
            (unless (and (simple-vector-p g) (plusp (length g))
                         (simple-vector-p (svref g 0)))
              (return nil))
            (let ((w0 (length (svref g 0))))
              (unless (every (lambda (row) (and (simple-vector-p row) (= (length row) w0))) g)
                (return nil))
              (setf (svref ws r) w0))))))))

(defun grid-modal-atom (g)
  "Modal integer cell symbol of 2D grid G (inferred background vacuum b_0, breaking exact frequency
ties deterministically toward smaller integer symbol)."
  (let ((ht (make-hash-table :test 'eql)) (best 0) (bc -1))
    (loop for row across g do
      (loop for x across row when (integerp x) do
        (let ((c (incf (gethash x ht 0))))
          (when (or (> c bc) (and (= c bc) (< x best)))
            (setf bc c best x)))))
    best))

(defun uniform-interior-divider-indices (gcol)
  "Detect conserved interior monochrome non-modal row or column divider index D across 2D grids in GCOL,
returning panel offset pair (D+1 D) in [2..32]."
  (let ((n (length gcol)) (out '()))
    (when (>= n 2)
      (let ((rdivs (make-array n :initial-element nil)))
        (dotimes (r n)
          (let ((g (svref gcol r)))
            (when (and (simple-vector-p g) (>= (length g) 3) (simple-vector-p (svref g 0)))
              (let ((bg (grid-modal-atom g)) (found '()))
                (loop for i from 1 below (1- (length g))
                      for row = (svref g i)
                      for c0 = (and (plusp (length row)) (svref row 0))
                      when (and (integerp c0) (/= c0 bg) (>= (length row) 2)
                                (every (lambda (x) (eql x c0)) row))
                        do (push i found))
                (when (= 1 (length found)) (setf (svref rdivs r) (first found)))))))
        (when (every #'integerp rdivs)
          (let ((d (conserved-int-in-range rdivs 1 30)))
            (when d
              (if (<= 2 (1+ d) 32) (pushnew (1+ d) out :test #'=))
              (if (<= 2 d 32) (pushnew d out :test #'=))))))
      (let ((cdivs (make-array n :initial-element nil)))
        (dotimes (r n)
          (let* ((g (svref gcol r))
                 (w (and (simple-vector-p g) (plusp (length g))
                         (simple-vector-p (svref g 0)) (length (svref g 0)))))
            (when (and w (>= w 3) (>= (length g) 2)
                       (every (lambda (row) (= (length row) w)) g))
              (let ((bg (grid-modal-atom g)) (found '()))
                (loop for j from 1 below (1- w)
                      for c0 = (svref (svref g 0) j)
                      when (and (integerp c0) (/= c0 bg)
                                (every (lambda (row) (eql c0 (svref row j))) g))
                        do (push j found))
                (when (= 1 (length found)) (setf (svref cdivs r) (first found)))))))
        (when (every #'integerp cdivs)
          (let ((d (conserved-int-in-range cdivs 1 30)))
            (when d
              (if (<= 2 (1+ d) 32) (pushnew (1+ d) out :test #'=))
              (if (<= 2 d 32) (pushnew d out :test #'=)))))))
    (nreverse out)))

(defun collect-l1-term-int-consts (tm acc)
  (when tm
    (cond ((and (eq :const (term-kind tm)) (eq :int (term-type tm))
                (integerp (term-head tm)) (<= 2 (term-head tm) 32))
           (pushnew (term-head tm) acc :test #'=))
          ((eq :app (term-kind tm))
           (dolist (a (term-args tm)) (setf acc (collect-l1-term-int-consts a acc))))
          ((eq :lam (term-kind tm))
           (setf acc (collect-l1-term-int-consts (term-body tm) acc)))))
  acc)

(defun record-axis-scale-constants (ilens olens ratios-box diffs-box)
  "Record conserved multiplicative ratio and additive stride constants between ILENS and OLENS."
  (when (and ilens olens)
    (let ((rq (homomorphic-ratio-const ilens olens)))
      (if rq (pushnew rq (car ratios-box) :test #'=)))
    (let ((dq (homomorphic-diff-const ilens olens)))
      (if dq (pushnew dq (car diffs-box) :test #'=)))))

(defun indexed-grid-slice-lengths (scol idx-col)
  "Row lengths of G[I] when SCOL holds 2D vectors and IDX-COL holds valid integer indices I."
  (when (and idx-col (= (length idx-col) (length scol)))
    (let ((n (length scol)) (out (make-array (length scol))))
      (dotimes (r n out)
        (let ((g (svref scol r)) (i (svref idx-col r)))
          (unless (and (integerp i) (simple-vector-p g) (< -1 i (length g))
                       (simple-vector-p (svref g i)))
            (return nil))
          (setf (svref out r) (length (svref g i))))))))

(defun eligible-l1-root-sol-p (sol rnames)
  (and sol (<= 2 (term-size sol) 10) (binder-free-p sol)
       (member (type-kind (term-type sol)) '(:int :bool :gf))
       (subsetp (mapcar #'term-head (term-variables sol)) rnames)))

(defun bb-publish-child-coord-frame! (bb p term ev)
  "Publish a verified child coordinate solution or non-strict fit TERM on P onto ROOT's (:FRAME :COORD)
queue so reflection preserves partial coordinate progress even on :CUTOFF, and seed L1 cache :NOUNs
for sibling/exploded banks."
  (when (and bb p term (problem-parent p) (> (or ev 0) 4)
             (<= 4 (term-size term) 24) (null (term-holes term)))
    (let* ((root (problem-root p))
           (rvars (loop for (tm) in (problem-leaves root) when (eq :var (term-kind tm)) collect tm))
           (fvs (term-variables term)))
      (when (and fvs (subsetp fvs rvars :test #'eq))
        (when (bb-publish-frame bb root (problem-space root) term (- (float ev 1d0))
                                :subkind :coord :max-per-owner 4)
          (dolist (k (nreverse (collect-l1-term-int-consts term '())))
            (bb-publish-noun bb (const k :int) :subkind :l1-const :bits (constant-size k :int)
                             :tags '(:coord-frame)))
          (when (eligible-l1-root-sol-p term (mapcar #'term-head rvars))
            (bb-publish-noun bb term :subkind :l1-term :space (problem-space root)
                             :tags '(:coord-frame))))))))

(defun bb-publish-solved-nouns! (bb q)
  "Publish constants, closed root-level scalar coordinates, and (:FRAME :COORD) stones from solved
subproblem Q onto BB, and settle Q's :EXPAND question node."
  (when (and bb q (problem-solution q))
    (let* ((sol (problem-solution q))
           (root (problem-root q))
           (*active-question* (or (gethash q (bb-problem-qids bb)) *active-question*)))
      (bb-settle-expand-question! bb q)
      (dolist (k (nreverse (collect-l1-term-int-consts sol '())))
        (bb-publish-noun bb (const k :int) :subkind :l1-const :bits (constant-size k :int)))
      (when (and (eq (problem-space q) (problem-space root))
                 (eq :int (problem-type q)) (problem-target q))
        (let ((k (conserved-int-in-range (problem-target q) 2 32)))
          (when k
            (bb-publish-noun bb (const k :int) :subkind :l1-const :bits (constant-size k :int)))))
      (when (eq (problem-space q) (problem-space root))
        (let ((rnames (loop for (tm) in (context-variables root) collect (term-head tm))))
          (when (eligible-l1-root-sol-p sol rnames)
            (bb-publish-noun bb sol :subkind :l1-term :space (problem-space root)))))
      (bb-publish-child-coord-frame! bb q sol (or (problem-evidence q) 0)))))

(defun scan-ancestor-scale-nouns (anc ratios-box seps-box diffs-box)
  (let ((tgt (problem-target anc)) (tp (problem-type anc)))
    (unless (and tgt (seq-type-p tp) (values-only-p tgt) (>= (length tgt) 2))
      (return-from scan-ancestor-scale-nouns nil))
    (let* ((olens (map 'simple-vector #'length tgt))
           (owidths (and (seq-type-p (second tp)) (grid-rect-widths tgt)))
           (lf0 (first (problem-leaves anc)))
           (idx-col (and (problem-home anc) lf0 (eq :int (term-type (car lf0))) (cdr lf0))))
      (dolist (slf (remove-if-not #'values-only-p (sequence-leaves anc) :key #'cdr))
        (let ((stp (term-type (car slf))) (scol (cdr slf)))
          (cond ((equal stp tp)
                 (record-axis-scale-constants (map 'simple-vector #'length scol) olens ratios-box diffs-box)
                 (if (null (problem-parent anc))
                     (dolist (d (uniform-interior-divider-indices scol))
                       (pushnew d (car seps-box) :test #'=)))
                 (record-axis-scale-constants (and owidths (grid-rect-widths scol)) owidths ratios-box diffs-box))
                ((and (equal stp (seq-of tp)) idx-col)
                 (record-axis-scale-constants (indexed-grid-slice-lengths scol idx-col) olens ratios-box diffs-box))))))))

(defun bb-publish-problem-scale-nouns! (bb p)
  "Scan ancestor I/O containers of P and publish conserved scale ratios, interior dividers, and
additive strides as :L1-CONST :NOUN messages onto BB."
  (unless bb (return-from bb-publish-problem-scale-nouns! nil))
  (let ((ratios-box (list '())) (seps-box (list '())) (diffs-box (list '())))
    (loop for anc = p then (problem-parent anc) while anc
          unless (gethash anc (bb-seeded-roots bb))
            do (setf (gethash anc (bb-seeded-roots bb)) t)
               (scan-ancestor-scale-nouns anc ratios-box seps-box diffs-box))
    (dolist (k (nconc (nreverse (car ratios-box)) (nreverse (car seps-box)) (nreverse (car diffs-box))))
      (bb-publish-noun bb (const k :int) :subkind :l1-const :bits (constant-size k :int)))
    (when *search*
      (dolist (q (search-problems *search*))
        (if (and (not (eq q p)) (problem-solution q))
            (bb-publish-solved-nouns! bb q))))
    (when (and *categorical-const-cost* (null (bb-esort bb)))
      (setf (bb-esort bb) (or (fourth *categorical-const-cost*) t))
      (bb-publish-observable bb :cat-sort :subkind :stage
                             :space (problem-space (problem-root p)) :bits 4d0)
      (when (third *categorical-const-cost*)
        (loop for c across (third *categorical-const-cost*)
              do (bb-publish-noun bb (const c :int) :subkind :cat
                                  :bits (second *categorical-const-cost*) :tags '(:cat)))))
    (when (and *use-self-observables* (null (problem-parent p)) (problem-target p))
      (cond ((and (seq-type-p (problem-type p)) (gethash 'length (kernel-opdefs *kernel*)))
             (bb-abduce-target-observable! bb p (app 'length (var 'w (problem-type p)))))
            ((and (eq :int (problem-type p)) (gethash 'mod (kernel-opdefs *kernel*)))
             (bb-abduce-target-observable! bb p (app 'mod (var 'w :int) (const 2 :int))))))))

(defun pure-term-cat-tuple-slot-p (tm slot)
  (and (eq :app (term-kind tm))
       (let ((nm (op-name (term-head tm))) (args (term-args tm)))
         (cond ((eq nm 'tuple) (let ((sub (nth slot args))) (and sub (pure-term-cat-p sub))))
               ((member nm '(at gather slice) :test #'eq) (pure-term-cat-p (first args)))
               ((eq nm 'if) (or (pure-term-cat-tuple-slot-p (second args) slot)
                                (pure-term-cat-tuple-slot-p (third args) slot)))
               ((eq nm 'try) (or (pure-term-cat-tuple-slot-p (first args) slot)
                                 (pure-term-cat-tuple-slot-p (second args) slot)))
               ((member nm '(arg_min_or min_by) :test #'eq)
                (or (pure-term-cat-tuple-slot-p (second args) slot)
                    (pure-term-cat-tuple-slot-p (third args) slot)))))))

(defun pure-term-cat-p (tm)
  "True when TM is a (:SEQ ... :INT) container or an element-preserving extraction/combinator over one."
  (or (seq-int-carrier-p (term-type tm))
      (and (eq :app (term-kind tm))
           (let ((nm (op-name (term-head tm))) (args (term-args tm)))
             (cond ((member nm '(at gather slice set_at update_at scatter fold scan order_by) :test #'eq)
                    (pure-term-cat-p (first args)))
                   ((eq nm 'filter) (pure-term-cat-p (second args)))
                   ((member nm '(if min_by arg_min_or) :test #'eq)
                    (or (pure-term-cat-p (second args)) (pure-term-cat-p (third args))))
                   ((eq nm 'try)
                    (or (pure-term-cat-p (first args)) (pure-term-cat-p (second args))))
                   ((eq nm 'left) (pure-term-cat-tuple-slot-p (first args) 0))
                   ((eq nm 'right) (pure-term-cat-tuple-slot-p (first args) 1)))))))

(defun mark-problem-cat-ports (sub vars)
  "Tag categorical payload port variables VARS on SUB's port-sort alist (replacing string-matched
problem-label heuristics; docs/v2_kernel_assessment_and_experiments.md §2.1 #3, §7.3)."
  (when sub
    (dolist (v vars)
      (when (and v (eq :int (term-type v)) (eq :var (term-kind v)))
        (pushnew (cons v :cat) (problem-guards sub) :test #'equal))))
  sub)

(defun problem-leaf-erlangen-cat-p (p term esort)
  "True when leaf TERM on P carries categorical container or payload port provenance (:CAT)
(IRAE.md §14.7; docs/v2_kernel_assessment_and_experiments.md §7.3)."
  (when esort
    (or (pure-term-cat-p term)
        (eq :cat (cdr (assoc term (problem-guards p) :test #'eq))))))

(defun seed-shared-bank-leaves (bank p root bbase bmap esort)
  (let ((rcvars (if bmap (context-variables bbase)))
        (rcoords (if bmap (ensure-problem-coords bbase)))
        (amap (bank-axis-map bank))
        (alts (search-alternates *search*)))
    (loop for (term . column) in (problem-leaves p)
          for rcol = (cdr (assoc term rcvars :test #'eq))
          for cat-p = (problem-leaf-erlangen-cat-p p term esort)
          for ax = (and amap (term-inferred-axis term (problem-guards p) amap))
          for sz = (term-size term)
          for bcol = (and rcol (= (length rcol) (problem-n bbase))
                          (col= column (reindex bmap rcol)) rcol) do
            (if (and (= sz 1d0) (member (term-kind term) '(:var :const) :test #'eq))
                (let ((class (add-leaf bank term column)))
                  (if cat-p (setf (cls-cat class) t))
                  (if ax (setf (cls-axis class) ax))
                  (if (and bcol (null (cls-base class))) (setf (cls-base class) bcol))
                  (if (and alts (not (eq term (cls-term class))))
                      (pushnew term (gethash (cls-term class) alts))))
                (stage-or-enter-bank-leaf bank sz term column bcol cat-p)))
    (let ((bb (ensure-blackboard p)))
      (bb-publish-problem-scale-nouns! bb p)
      (bb-pull-nouns-into-bank bb bank p :root root :bbase bbase :bmap bmap))
    (seed-exploded-coord-leaves bank p rcoords '() esort)))

(defun late-const-ground-fold-p (args)
  (and args
       (every (lambda (a) (eq :const (term-kind (cls-term a)))) args)
       (some (lambda (a) (> (cls-size a) 1)) args)))

(defun skip-shared-bank-cand-p (shared pre-terms bank cat op args alts)
  (or (when (and (shared-cat-defer shared) (erlangen-cross-sort-cand-p op args))
        (incf (search-cat-put-off *search*))
        t)
      (late-const-ground-fold-p args)
      (and pre-terms (= 1 (op-arity op))
           (member (app-op op (list (cls-term (first args)))) pre-terms :test #'eq))
      (symmetric-redundant-candidate-p bank cat op args alts)))

(defun new-shared-bank (p terms)
  (let* ((root (problem-root p))
         (bb (ensure-blackboard root))
         (woken-p (bb-stage-woken-p bb :cat-sort))
         (esort (and (not woken-p) (root-erlangen-sort root)))
         (amap (root-nonsquare-axis-map root))
         (uniq-lib (remove-duplicates *library* :test #'eq :from-end t))
         (ord (if *use-scope-order* (order-library-by-counts uniq-lib) uniq-lib))
         (kept (remove-if (lambda (nm) (forward-bank-omit-entry-p p nm)) ord))
         (asleep (remove-if-not (lambda (nm) (guard-sleeping-entry-p root nm)) kept))
         (lib (remove-if (lambda (nm) (member nm asleep :test #'eq)) kept))
         (bank (make-bank (problem-space p) (append *grammar* lib)
                          :types (list (problem-type p) :int :bool)))
         (shared (make-shared :bank bank :space (problem-space p) :terms terms
                              :sleeping-ops asleep
                              :cat-defer (and (not woken-p) (not (null (or esort amap))))))
         (alts (search-alternates *search*)))
    (when amap (setf (bank-axis-map bank) amap))
    (multiple-value-bind (bbase bmap) (problem-base-fibration p root)
      (setf (bank-costs bank) (search-costs *search*))
      (if bmap (setf (bank-base-map bank) bmap (bank-base-n bank) (problem-n bbase)))
      (let ((pre-terms (seed-shared-bank-leaves bank p root bbase bmap esort))
            (cat (and *use-symmetry* (scope-sym-catalog))))
        (setf (bank-skip-candidate bank)
              (lambda (op args) (skip-shared-bank-cand-p shared pre-terms bank cat op args alts))
            (bank-on-new bank)
            (lambda (class)
              (incf (search-classes *search*))
              (some (lambda (goal) (funcall goal class)) (shared-goals shared)))
              (bank-on-collision bank)
              (lambda (class op args)
                (if (and alts (bank-cursor bank) (= (cls-size class) (cursor-size (bank-cursor bank)))
                         (< (length (gethash (cls-term class) alts)) *alternates-kept*))
                    (push (app-op op (mapcar #'cls-term args)) (gethash (cls-term class) alts)))
                nil))))
    (dolist (pair *constants*)
      (dolist (entry (cdr pair)) (add-constant bank (constant-entry-value entry) (car pair))))
    (push shared (search-banks *search*))
    (if (and (or (problem-target p)
                 (fiber-constrains-p (problem-fiber p))
                 (bb-word-observables (ensure-blackboard p)))
             (fboundp 'kw-attach-bank))
        (let ((*blackboard* (ensure-blackboard p)))
          (funcall 'kw-attach-bank shared p)))
    shared))

(defun active-p (p)
  "True while P still wants classes: neither it nor the problem it serves is closed, and it is
not being solved on its projection alone."
  (not (or (closed-p p) (closed-p (evidence-owner p)) (problem-alone p))))

;;; --- checking a requirement ---

(defun requirement-rows (p)
  "The environments on which P's requirement is evaluated: for each row, the variables in scope
and the wanted value."
  (or (problem-rows p)
      (setf (problem-rows p)
            (loop with rhs = (second (term-args (problem-requirement p)))
                  for env in (row-environments p) for y across (problem-target p)
                  collect (acons (term-head rhs) y env)))))

(defun pull-back (p construct)
  "The requirement of P with CONSTRUCT in its hole. CONSTRUCT has a hole of its own, and the
result is the requirement on that hole."
  (substitute-term (problem-requirement p) (list (cons (problem-hole p) construct))))

(defun position-starts (counts)
  "For a space with COUNTS[r] rows for each row r of its parent: where the rows of r begin."
  (let ((starts (make-array (1+ (length counts)))) (total 0))
    (dotimes (r (length counts))
      (setf (svref starts r) total)
      (incf total (svref counts r)))
    (setf (svref starts (length counts)) total)
    starts))

(defun reader-under (index starts)
  "The reader for a hole that stands under the binder of the variable INDEX, filled from a class
on the space with one row for each row of the requirement and each value of INDEX. On row r the
hole reads the class's cell at the value INDEX has where the hole stands."
  (let ((name (term-head index)))
    (lambda (class r)
      (let ((column (cls-col class)) (start (svref starts r)) (end (svref starts (1+ r))))
        (lambda (env)
          (let ((i (cdr (assoc name env))))
            (if (and (integerp i) (< -1 i (- end start)))
                (svref column (+ start i))
                (make-fault 'hole (list i)))))))))

(defun reader-by-term (class r)
  "The reader for a hole filled by the class's term, which is evaluated where the hole stands.
It is for a hole whose variables take values that the class's own space does not hold."
  (declare (ignore r))
  (let ((term (cls-term class)))
    (if (and *use-jit-pid* (null (term-holes term)) (not (term-small-binder-free-p term 6)))
        (let* ((vars (mapcar #'term-head (term-variables term)))
               (fn (ensure-adaptive-term-fn term vars)))
          (lambda (env)
            (apply fn (mapcar (lambda (s) (cdr (or (assoc s env) (error "Unbound variable ~a" s)))) vars))))
        (lambda (env) (ev term env)))))

(declaim (ftype function count-try closed-p evidence-owner))

(defun meets-requirement-p (p class)
  "True when the requirement of P comes out true on every row with CLASS in P's hole."
  (let ((name (term-head (problem-hole p))) (reader (problem-reader p)))
    (dolist (variant (or (problem-variants p) (list (cons nil (problem-requirement p)))) nil)
      (count-try p)
      (unless (active-p p) (return nil))
      (let ((r -1))
        (when (every (lambda (env)
                       (multiple-value-bind (value work)
                           (run-term (cdr variant) (acons name (funcall reader class (incf r)) env) :fuel 100000)
                         (charge (ledger-in-hand) :check (max 1 work))
                         (eq value t)))
                     (requirement-rows p))
          (setf (problem-witness p) (car variant))
          (return t))))))

(defun satisfies-p (p term)
  "The reference check of a term offered to P: P's requirement, with TERM in its hole, is true
on every row. Every term that is held has passed it, whichever route put the term together."
  (let ((filled (pull-back p term)))
    (every (lambda (env)
             (multiple-value-bind (value work) (run-term-adaptive filled env :fuel 1000000)
               (charge (ledger-in-hand) :verify (max 1 work))
               (eq value t)))
           (requirement-rows p))))

(defun solved-requirement (p)
  "The requirement of the solved problem P with its solution in its hole, and with the witness
in the second hole where there is one: a term without holes that is true on every row."
  (substitute-term (if (problem-witness p)
                       (cdr (assoc (problem-witness p) (problem-variants p)))
                       (problem-requirement p))
                   (list (cons (problem-hole p) (problem-solution p)))))

;;; --- the evidence rule ---

(defvar *price-by-names* nil
  "How the description of a fit is measured. When nil: by its place in the order of search, one
bit and the logarithm of the count of candidates compared before it. When true: by the code of
its term (codec.lisp), in which each operator costs the bits to name one of the operators in
scope. When :USE: by the same code with each name priced from counts of use (*NAME-COUNTS*),
which is the plan's price of a name (section 7.1, change 5). The first does not look at the
term; the other two do not look at the search. This is a switch for measurement.")

(defvar *name-counts* '()
  "For the measure :USE: an alist from an operator's name to the number of times that accepted
programs applied it. The counts are read once, when a task starts (SOLVE-TASK), and they enter
nothing but the bits of a fit at acceptance. No size of a term, no level of a bank and no order
of enumeration depends on them, so changing them between tasks cannot disturb an enumeration.")

(defvar *name-prices* nil
  "For the measure :USE, while a task is solved: a hash table from each name in scope to its
price in bits. Under the key T it holds the price of the cheapest name, and under :UNUSED the
price of a name with no use.")

(defun scope-names ()
  "The operator names a search may produce, in the order of their codes."
  (sort (remove-duplicates
         (append *grammar* *library*
                 '(if tuple gather scatter quotient group_by local_quotient order_by slice set_at
                   map filter min_by count_where arg_min_or update_at)))
        #'string< :key #'symbol-name))

(defun use-prices (&optional (names (scope-names)))
  "The price in bits of each name in NAMES under a Laplace-smoothed prefix code built from counts of
use: -log2((count + 1) / total). Also records (:U . NAME) smoothed weights and :MIN-TYPED universal
lower-bound bits so TYPED-USE-PRICE and LEAST-BITS form complete per-type conditional prefix codes
(docs/information_routing_and_experimentation.md §10.2; plan §7.1 change 5, §11.2 X7)."
  (let* ((counts (or *name-counts* (kernel-name-counts *kernel*)))
         (table (make-hash-table :test 'equal))
         (uses (mapcar (lambda (name) (1+ (or (cdr (assoc name counts)) 0))) names))
         (total (float (max 1 (reduce #'+ uses)) 1d0))
         (umax (float (reduce #'max uses :initial-value 1) 1d0))
         (nuniv (length (let ((*names-in-scope* names)) (universal-return-names)))))
    (loop for name in names for use in uses
          do (setf (gethash name table) (log (/ total use) 2)
                   (gethash (cons :u name) table) use))
    (setf (gethash t table) (if names (loop for name in names minimize (gethash name table)) 0d0)
          (gethash :min-typed table) (log (/ (+ umax (max 0 (1- nuniv))) umax) 2)
          (gethash :unused table) (log total 2))
    table))

(defun typed-use-price (name type &optional (prices *name-prices*))
  "Conditional empirical Kraft price L_use(NAME | TYPE) normalized over (TYPED-NAMES-IN-SCOPE TYPE),
so sum_{g in N(TYPE)} 2^{-L_use(g | TYPE)} = 1 without cross-type dilution (IRAE.md §10.2)."
  (let* ((tnames (typed-names-in-scope type))
         (total (float (max 1 (loop for nm in tnames sum (gethash (cons :u nm) prices 1))) 1d0))
         (use (gethash (cons :u name) prices 1)))
    (log (/ total use) 2)))

(defun order-library-by-counts (names &optional (counts (or *name-counts*
                                                            (kernel-name-counts *kernel*))))
  "Stable-sort library NAMES by descending operator counts from COUNTS (plan §11.2 X4 arm 4 / X7)."
  (if (null counts)
      names
      (stable-sort (copy-list names) #'> :key (lambda (nm) (or (cdr (assoc nm counts)) 0)))))

(defun use-adjustment (term)
  "What conditional :USE pricing adds to the type-conditioned flat code of TERM: at each :APP node
of return type TP, L_use(op | TP) less the flat index-width of (TYPED-NAMES-IN-SCOPE TP) (IRAE.md §10.2)."
  (let ((sum 0d0))
    (labels ((walk (term)
               (case (term-kind term)
                 (:app (let ((tp (term-type term)))
                         (incf sum (- (typed-use-price (op-name (term-head term)) tp)
                                      (index-width (length (typed-names-in-scope tp)))))
                         (mapc #'walk (term-args term))))
                 (:lam (walk (term-body term))))))
      (walk term))
    sum))

(defun name-bits (p term)
  "The bits of TERM's code, given the variables in scope at P. Under the measure :USE each
name costs its type-conditioned price by use, in place of the type-conditioned flat name bits."
  (let ((bits (term-bits term (union (term-variables term)
                                     (loop for (leaf) in (problem-leaves p)
                                           when (eq :var (term-kind leaf)) collect leaf)))))
    (if *name-prices* (+ bits (use-adjustment term)) bits)))

(defun least-bits (size)
  "A sound universal lower bound on the code of any term of SIZE nodes across all internal subterm
types: 2 tag bits per node plus at least ceil((SIZE - 1)/3) applications priced at the smallest
unconstrained-return codebook (UNIVERSAL-RETURN-NAMES, or :MIN-TYPED under :USE; IRAE.md §10.2)."
  (+ (* 2 size) (* (if *name-prices*
                       (gethash :min-typed *name-prices* 0d0)
                       (index-width (length (universal-return-names))))
                   (ceiling (1- size) 3))))

(defun place (p)
  "The place of P's latest candidate in the order of search, which is what naming a fit found
there costs: the count of candidates compared with P's requirement, times the number of routes of
P's kind that the problem it serves has. There is one aggregate route for each library function
and each sequence, so a fit found through one of them is one of that many times its place among
the elements tried."
  (* (problem-ways p) (max 1 (problem-tries p))))

(defun check-determined (p)
  "Close P as not determined by its rows once naming even an exact fit would be no shorter than
the best description found without one."
  (let ((owner (evidence-owner p)))
    (when (and *use-evidence* (not *price-by-names*) (problem-baseline owner)
               (not (or (problem-held owner) (closed-p owner) (problem-undetermined p)))
               (>= (+ 1 (log2 (place p))) (problem-baseline owner)))
      (push (format nil "~a: after ~:d candidates a fit would not be evidence; the best description without one takes ~,1f bits"
                    (problem-label p) (place p) (problem-baseline owner))
            (search-notes *search*))
      (setf (problem-undetermined p) t))))

(defun count-try (p)
  "Record that one more candidate was compared with the requirement of P."
  (incf (problem-tries p))
  (check-determined p))

(defun mark-problem-reason (p reason)
  (unless (problem-reason p) (setf (problem-reason p) reason)))

(defun refute-problem-by-words (p)
  "Close P as refuted by universal word invariants."
  (setf (problem-reason p) :word-refuted (problem-exhausted p) t))

(defun top-conditional-p (term)
  (and (eq :app (term-kind term)) (eq 'if (op-name (term-head term)))))

(defun conditional-term-p (term)
  (case (term-kind term)
    (:app (or (eq 'if (op-name (term-head term))) (some #'conditional-term-p (term-args term))))
    (:lam (conditional-term-p (term-body term)))
    (t nil)))

(defun max-row-exceptions (p)
  (let ((n (problem-n p)))
    (if (and *residual-mdl* (null (problem-parent p)) (>= n *min-residual-rows*))
        (max 1 (floor n 16))
        0)))

(defun row-cell-diffs (want have)
  (cond ((not (and (simple-vector-p want) (simple-vector-p have))) 1)
        ((/= (length want) (length have)) (+ 2 (abs (- (length want) (length have)))))
        (t (loop for w across want for h across have count (not (cell= w h))))))

(defun record-residual-candidate (p term col)
  (let ((max-ex (max-row-exceptions p)) (target (problem-target p)))
    (unless (and (plusp max-ex) target (values-only-p col))
      (return-from record-residual-candidate nil))
    (let ((rdiffs 0) (cdiffs 0))
      (loop for y across target for h across col
            unless (cell= y h) do (incf rdiffs) (incf cdiffs (row-cell-diffs y h)))
      (unless (and (<= 1 rdiffs max-ex) (<= cdiffs max-ex))
        (return-from record-residual-candidate nil))
      (let* ((cbits (two-mode-correction-bits target col (problem-type p)))
             (total (+ 4d0 (let ((*names-in-scope* (scope-names))) (name-bits p term))
                       cbits (* 0.01d0 (term-size term))))
             (cur (problem-best-residual p)))
        (cond ((or (null cur) (< (+ total 0.5d0) (res-cand-bits cur)))
               (setf (problem-best-residual p)
                     (make-res-cand :bits total :corr-bits cbits :term term
                                    :col (copy-seq col) :row-diffs rdiffs :cell-diffs cdiffs)))
              ((and (= (term-size term) (term-size (res-cand-term cur)))
                    (<= (abs (- total (res-cand-bits cur))) 1d0)
                    (every (lambda (y a b) (eq (cell= y a) (cell= y b))) target (res-cand-col cur) col))
               (pushnew term (res-cand-rivals cur))))))))

(defun compare-fiber-candidate (p op args fib n)
  "Early-compare candidate (OP . ARGS) directly against relational FIBER on P without storing a
bank class, returning (VALUES TERM-OR-NIL ROWS-CHECKED EXTRA-WORK)."
  (let ((cols (mapcar #'cls-col args)) (buf (make-array n))
        (ex (fiber-exact fib)) (cs (fiber-candidates fib)) (ivs (fiber-intervals fib))
        (*spent* 0) (*fuel* 0))
    (dotimes (r n)
      (setf *fuel* (+ *spent* *cell-fuel*))
      (let* ((cells (mapcar (lambda (c) (svref c r)) cols))
             (v (or (and (op-strict op) (find-if #'status-p cells)) (apply (op-fn op) cells))))
        (when (or (status-p v)
                  (and ex (not (none-p (svref ex r))) (not (cell= v (svref ex r))))
                  (and cs (svref cs r) (not (find v (svref cs r) :test #'cell=)))
                  (and ivs (svref ivs r) (not (row-interval-admits-p (svref ivs r) v))))
          (return-from compare-fiber-candidate (values nil (1+ r) *spent*)))
        (setf (svref buf r) v)))
    (unless (and (notany (lambda (c) (conflict-violated-p (canon-fiber-conflict c) buf)) (fiber-conflicts fib))
                 (notany (lambda (e) (order-edge-violated-p e buf)) (fiber-orders fib)))
      (return-from compare-fiber-candidate (values nil n *spent*)))
    (let ((term (app-op op (mapcar #'cls-term args))))
      (values (and (meets-requirement-p p (%make-cls :col buf :type (problem-type p) :term term))
                   term)
              n *spent*))))

(defun compare-problem-candidate (p op args target n)
  (let ((max-ex (max-row-exceptions p)))
    (when (zerop max-ex) (return-from compare-problem-candidate (candidate-matches-p op args target n)))
    (let ((cols (mapcar #'cls-col args)) (buf (make-array n)) (diffs 0) (*spent* 0) (*fuel* 0))
      (dotimes (r n (progn (record-residual-candidate p (app-op op (mapcar #'cls-term args)) buf)
                           (values (zerop diffs) n *spent*)))
        (setf *fuel* (+ *spent* *cell-fuel*))
        (let* ((cells (mapcar (lambda (c) (svref c r)) cols))
               (v (or (and (op-strict op) (find-if #'status-p cells)) (apply (op-fn op) cells))))
          (setf (svref buf r) v)
          (when (and (not (cell= v (svref target r))) (or (status-p v) (> (incf diffs) max-ex)))
            (return (values nil (1+ r) *spent*))))))))

(defun problem-link-liftable-p (cur)
  (let ((par (problem-parent cur)))
    (or (not (null (problem-lifter cur)))
        (and (problem-projected cur) (not (null par)))
        (let* ((c (problem-construct cur))
               (holes (and c (term-holes c)))
               (inner (and c (eq :app (term-kind c)) (first (term-args c)))))
          (and inner (= 1 (length holes)) (eq (first holes) (problem-hole cur))
               (or (not (eq inner (problem-hole cur)))
                   (eq (problem-space cur) (problem-space par))))))))

(defun lift-approx-to-root (p term)
  "Lift an interior near-miss TERM upward through single-hole parent constructs, quotient
projections, or explicit fiber lifters to ROOT (docs/plan_v2c.md §§2.7, 6.3; IRAE.md §14.3)."
  (loop with cur = p and tm = term
        while (problem-parent cur) do
          (cond ((problem-lifter cur)
                 (let ((lifted (funcall (problem-lifter cur) tm)))
                   (unless (term-p lifted) (return nil))
                   (setf tm lifted cur (problem-parent cur))))
                ((problem-projected cur)
                 (setf cur (problem-parent cur)))
                (t
                 (let* ((c (problem-construct cur))
                        (holes (and c (term-holes c)))
                        (inner (and c (eq :app (term-kind c)) (first (term-args c)))))
                   (unless (and inner (= 1 (length holes)) (eq (first holes) (problem-hole cur))
                                (or (not (eq inner (problem-hole cur)))
                                    (eq (problem-space cur) (problem-space (problem-parent cur)))))
                     (return nil))
                   (setf tm (substitute-term inner (list (cons (problem-hole cur) tm)))
                         cur (problem-parent cur)))))
        finally (return (values cur tm))))

(defun identity-at-projection-p (p tm)
  "True when TM is an exploded identity projection (AT ... (AT XS V0) ... VK) matching P's
own ancestor explosion binders in outer-to-inner order, rejecting identity copies at any container
rank while keeping transposes like (AT (AT XS V1) V0) (IRAE.md §14.3 Defect 2, §14.6, Appendix A.3)."
  (cond ((null (problem-home p))
         (eq :var (term-kind tm)))
        ((and (problem-parent p) (problem-construct p)
              (eq :app (term-kind (problem-construct p)))
              (eq (first (term-args (problem-construct p))) (problem-hole p)))
         (identity-at-projection-p (problem-parent p) tm))
        (t (let ((idx (car (first (problem-leaves p)))))
             (and idx (eq :var (term-kind idx))
                  (eq :app (term-kind tm)) (eq 'at (op-name (term-head tm)))
                  (eq idx (second (term-args tm)))
                  (identity-at-projection-p (problem-parent p) (first (term-args tm))))))))

(defun trivial-hora-candidate-p (p class)
  "True when CLASS is a bare leaf copy or an exploded (AT ... XS V0 ... VK) identity projection
that lifts to an input leaf, preventing identity copies from poisoning PROBLEM-BEST-HORA
(IRAE.md §14.3 Defect 2, §14.6)."
  (let ((tm (cls-term class)) (col (cls-col class)) (tp (problem-type p)))
    (or (not (eq :app (term-kind tm)))
        (and (problem-home p) (identity-at-projection-p p tm))
        (some (lambda (lf) (and (equal tp (term-type (car lf))) (col= col (cdr lf))))
              (problem-leaves p)))))

(defun hora-liftable-problem-p (p)
  (loop for cur = p then (problem-parent cur)
        while (problem-parent cur)
        always (problem-link-liftable-p cur)))

(defun record-hora-candidate (p class)
  "Track the lowest-MDL non-trivial in-bank Hora near-miss on P (up to tree-depth 2 for nested
containers) against a stationary COLUMN-BITS reference (never the mutating PROBLEM-BASELINE ratchet!);
SETTLE-RECORD lifts and checks ambient ROOT-LEAF-HORA-BASELINE once per unsolved root
(IRAE.md §14.3 Defect 2, §14.6, Appendix A.3)."
  (when (and *use-hora-residuals* (problem-target p) (<= (problem-tree-depth p) 2)
             (>= (problem-n p) 3)
             (or (<= 3 (cls-size class) 18)
                 (and (<= 2 (cls-size class) 18)
                      (or (problem-lifter p)
                          (some (lambda (nm) (or (op-reflected-p nm) (member nm *library* :test #'eq)))
                                (term-operators (cls-term class))))))
             (hora-liftable-problem-p p)
             (values-only-p (cls-col class)) (non-constant-col-p (cls-col class))
             (not (trivial-hora-candidate-p p class)))
    (let* ((bb (ensure-blackboard p))
           (ybits (problem-raw-target-bits p))
           (margin (max 8d0 (* 0.20d0 ybits)))
           (tcost (* 2.5d0 (cls-size class)))
           (worst (bb-worst-frame-bits bb p :subkind :hora :max-per-owner 4))
           (ceil (- (if worst (min worst (- ybits margin)) (- ybits margin)) tcost)))
      (when (> ceil 0d0)
        (let* ((cbits (hora-correction-bits (problem-target p) (cls-col class) (problem-type p) t ceil))
               (total-bits (+ cbits tcost)))
          (when (>= (- ybits total-bits) margin)
            (when (bb-publish-frame bb p (problem-space p) (cls-term class) total-bits :subkind :hora)
              (when (and (null (problem-parent p))
                         (eligible-l1-root-sol-p (cls-term class)
                                                 (loop for (tm) in (context-variables p)
                                                       collect (term-head tm))))
                (bb-publish-noun bb (cls-term class) :subkind :l1-term :space (problem-space p)
                                 :col (cls-col class) :bits (cls-size class)
                                 :tags '(:hora-frame))))))))))

(defun note-near-miss (p class)
  "A small class that does not denote the target of P may still be the best description of it
so far: its place in the search, and the corrections that turn its column into the target."
  (record-residual-candidate p (cls-term class) (cls-col class))
  (record-hora-candidate p class)
  (when (and *use-evidence* (<= (cls-size class) 3)
             (not (equal "sample" (problem-label p)))
             (not (and (eq :app (term-kind (cls-term class)))
                       (op-reflected-p (op-name (term-head (cls-term class)))))))
    (setf (problem-baseline p)
          (min (problem-baseline p)
               (+ (if *price-by-names* (name-bits p (cls-term class)) (log2 (problem-tries p)))
                  (correction-bits (problem-target p) (cls-col class) (problem-type p)))))
    (check-determined p)))

(defun held-term (p) (and (problem-held p) (fit-term (problem-held p))))

(defun rule-size (fit)
  "The size of the held term FIT for the size-order rule: FIT-SIZE when supplied, by *SIZE-MEASURE*
when the term is a top-level conditional found ahead of its size, and its tree size otherwise."
  (let ((term (fit-term fit)))
    (when (fit-size fit) (return-from rule-size (fit-size fit)))
    (if (and (fit-strict fit) (top-conditional-p term))
        (ecase *size-measure*
          (:tree (term-size term)) (:dag (term-dag-size term)) (:path (term-path-size term)))
        (term-size term))))

(defun set-confirm-limit (p)
  "A held term is confirmed for as long again as it took to find: until P's SPENT has grown by
*CONFIRM-RATIO* times what it is now. The comparison of the term's own level is allowed the same
work again (*COMPARE-OWN-LEVEL*), so that work is kept with the term."
  (let ((again (* *confirm-ratio* (max (problem-spent p) (problem-n p)))))
    (setf (fit-find-spent (problem-held p)) (problem-spent p)
          (fit-own (problem-held p)) again
          (problem-confirm-limit p) (+ (problem-spent p) again))))

(defvar *min-macro-conditional-evidence* 16
  "Minimum evidence margin in bits (Bayes factor >= 2^16 under a 1-bit 2-mode Kraft code,
docs/plan_v2c.md section 6.3 rule 4) required for an ahead-of-size top-level conditional that
either exceeds *MAX-SIZE* or sits on a <16-group projection of an exploded position space to
confirm by *CONFIRM-RATIO* without size-order enumeration.")

(defun has-exploded-ancestor-p (p)
  "True when P's space (or an ancestor of P) was produced by EXPLODE over sequence positions,
so P's rows are correlated intra-sequence positions rather than independent task examples."
  (loop for cur = p then (problem-parent cur)
        while cur thereis (problem-home cur)))

(defun macro-conditional-supported-p (p term local-evidence)
  "True when a conditional clears *MIN-MACRO-CONDITIONAL-EVIDENCE* bits against independent task
examples: either via P's local search-order evidence when P is not under an exploded position space,
or via TERM's full expanded codec.lisp AST code plus P's enclosing construct spine against the root
problem's baseline (docs/plan_v2c.md section 6.3 rule 4; second audit section 2.2 S5)."
  (and (or (null local-evidence) (> (problem-n (problem-root p)) 4) (>= local-evidence 2))
       (or (and local-evidence
                (or (problem-projected p) (not (has-exploded-ancestor-p p)))
                (>= (- local-evidence 1) *min-macro-conditional-evidence*))
           (let* ((root (problem-root p))
                  (base (problem-baseline root))
                  (depth (length (semantic-path-chain (problem-path-chain p))))
                  (*names-in-scope*
                    (or *names-in-scope*
                        (if (some #'op-reflected-p (term-operators term))
                            (scope-names)
                            (remove-if #'op-reflected-p (scope-names))))))
             (and base
                  (>= (- base (+ 1 (name-bits p term)
                                 (if (zerop depth) 0 (least-bits (* 4 depth)))))
                      *min-macro-conditional-evidence*))))))

(defun needs-strict-conditional-p (p term evidence)
  (and *strict-conditionals-only* (top-conditional-p term)
       (or (and (< (problem-n p) *min-residual-rows*) (not (problem-projected p)))
           (and (or (> (term-size term) *max-size*)
                    (and (< (problem-n p) *min-residual-rows*) (has-exploded-ancestor-p p)))
                (not (macro-conditional-supported-p p term evidence))))))

(defun blocking-held-p (held term strict)
  (and held (>= (term-size term) (term-size (fit-term held)))
       (or strict (not (fit-strict held)) (<= (rule-size held) (1+ *max-size*)))))

(defun price-offered-fit (p term size alternatives strict evidence place)
  (let* ((csize (if size (as-cost size) (term-size term)))
         (place-n (or place (if (> alternatives 1) alternatives (max 1 (problem-tries p)))))
         (bits (if *price-by-names* (name-bits p term) (+ 1 (log2 place-n))))
         (base (problem-baseline p))
         (ev (or (and (not *price-by-names*) evidence) (and base (- base bits))))
         (strict-p (and strict (or *use-size-order* (needs-strict-conditional-p p term ev)))))
    (values csize bits base ev strict-p)))

(defun offer (p term &key (alternatives 1) strict evidence place size)
  "Offer TERM, which fits P's requirement, as P's solution. It is held if naming it beats the
baseline and it is smaller than what is held already. Returns true when TERM is now held."
  (when (blocking-held-p (problem-held p) term strict)
    (return-from offer nil))
  (unless (satisfies-p p term)
    (incf (kernel-offers-refused *kernel*))
    (push (format nil "~a: DEFECT: ~a was offered and does not meet the requirement ~a"
                  (problem-label p) term (problem-requirement p))
          (search-notes *search*))
    (return-from offer nil))
  (multiple-value-bind (candidate-size bits base ev strict-p)
      (price-offered-fit p term size alternatives strict evidence place)
    (when (and *use-evidence* ev (<= ev 0))
      (unless (or (problem-held p) strict-p (> alternatives 1) place *price-by-names*)
        (push (format nil "~a: ~a fits, but it is one of ~:d candidates (~,1f bits) and the best description without it takes ~,1f bits"
                      (problem-label p) term (max 1 (problem-tries p)) bits base)
              (search-notes *search*))
        (setf (problem-undetermined p) t))
      (return-from offer nil))
    (setf (problem-held p) (make-fit :term term :evidence ev :strict strict-p
                                     :size (and size candidate-size))
          (problem-winner p) :leaf)
    (unless strict-p
      (bb-publish-child-coord-frame! (ensure-blackboard p) p term (or ev 0)))
    (set-confirm-limit p)
    (when strict-p
      (push (format nil "~a: at ~:d cells, ~a (~d nodes) fits and is held under the size-order rule"
                    (problem-label p) (ledger-total (search-ledger *search*)) term (nodes candidate-size))
            (search-notes *search*)))
    (install-lookahead p)
    t))

(defun finalize (p)
  (let ((fit (problem-held p)))
    (when (fit-strict fit)
      (push (format nil "~a: at ~:d cells, every smaller term without a conditional is ruled out, and ~a is accepted"
                    (problem-label p) (ledger-total (search-ledger *search*)) (fit-term fit))
            (search-notes *search*)))
    (setf (problem-evidence p) (fit-evidence fit)
          (problem-solution p) (fit-term fit))
    (bb-publish-solved-nouns! (ensure-blackboard p) p)))

;;; --- the look-ahead, types only ---

(defun relax-op-type-reach (op smallest onward improve-fn)
  (unless onward (return-from relax-op-type-reach nil))
  (loop for type in (op-args op) for k from 0
        for others = (loop for other in (op-args op) for j from 0
                           unless (= j k) collect (cdr (assoc other smallest :test #'equal)))
        unless (member nil others)
          do (funcall improve-fn type (+ (price (op-name op)) onward (reduce #'+ others)))))

(defun type-reach (bank goal &optional floor)
  "For each type, the least further cost that turns a term of that type into a term of type
GOAL, using the bank's operators and a conditional, each at its price."
  (let ((smallest '()) (reach (list (cons goal 0))) (changed t))
    (loop for c across (bank-all bank)
          for entry = (assoc (cls-type c) smallest :test #'equal)
          do (if entry
                 (setf (cdr entry) (min (cdr entry) (cls-size c)))
                 (push (cons (cls-type c) (cls-size c)) smallest)))
    (dolist (late (bank-late-leaves bank))
      (let* ((tp (term-type (second late)))
             (sz (first late))
             (entry (assoc tp smallest :test #'equal)))
        (if entry
            (setf (cdr entry) (min (cdr entry) sz))
            (push (cons tp sz) smallest))))
    (loop for op in (and floor (fix-operators bank))
          unless (assoc (op-res op) smallest :test #'equal)
            do (push (cons (op-res op) (float floor 1d0)) smallest))
    (flet ((improve (type cost)
             (let ((entry (assoc type reach :test #'equal)))
               (cond ((null entry) (push (cons type cost) reach) (setf changed t))
                     ((< cost (cdr entry)) (setf (cdr entry) cost changed t))))))
      (loop while changed do
        (setf changed nil)
        (let ((sg (cdr (assoc goal smallest :test #'equal))))
          (if sg (improve :bool (+ (price 'if) (* 2 sg)))))
        (dolist (op (fix-operators bank))
          (relax-op-type-reach op smallest (cdr (assoc (op-res op) reach :test #'equal)) #'improve))))
    reach))

(defun producible-p (bank type)
  "True when some term of BANK can have TYPE: a class of the bank has it, a constant that is
still to enter has it, or an operator of the bank gives it from argument types that can each be
had. When this is false the enumeration of BANK holds nothing for a problem of TYPE, at any size."
  (let ((have (remove-duplicates
               (append (map 'list #'cls-type (bank-all bank))
                       (mapcar (lambda (late) (term-type (second late))) (bank-late-leaves bank)))
               :test #'equal))
        (changed t))
    (loop while changed do
      (setf changed nil)
      (dolist (op (fix-operators bank))
        (when (and (not (member (op-res op) have :test #'equal))
                   (subsetp (op-args op) have :test #'equal))
          (push (op-res op) have)
          (setf changed t))))
    (and (member type have :test #'equal) t)))

(defun install-lookahead (p)
  "Bound the rest of the enumeration of P's bank by the sizes of the terms held."
  (let ((shared (problem-shared p)))
    (unless (and *use-lookahead* shared) (return-from install-lookahead nil))
    (let ((bank (shared-bank shared)) (old-skip (bank-skip-op (shared-bank shared)))
          (reaches '()) (level nil))
      (flet ((reach (q size)
               (unless (eql level size) (setf reaches '() level size))
               (cdr (or (assoc q reaches)
                        (first (push (cons q (type-reach bank (problem-type q) size)) reaches))))))
        (setf (bank-skip-op bank)
              (lambda (op size)
                (or (and old-skip (funcall old-skip op size))
                    (let ((active (remove-if-not #'active-p (shared-problems shared))))
                      (and active
                           (every (lambda (q)
                                    (and (problem-target q) (problem-held q)
                                         (> (+ size (or (cdr (assoc (op-res op) (reach q size) :test #'equal))
                                                        most-positive-fixnum))
                                            (1- (term-size (held-term q))))))
                                  active)
                           (setf (shared-pruned shared) t))))))))))

;;; --- the conditional row: (if ?g ?a ?b), from classes already in the bank ---

(defun small-bool-masks (bank n)
  "Bitmasks (GM . CLS) for size-<=4 Boolean classes on row-sufficient (>=16-row) problems."
  (when (< n 16) (return-from small-bool-masks nil))
  (loop for c across (bank-all bank)
        when (eq :bool (cls-type c)) when (<= (cls-size c) 4)
        when (every (lambda (v) (typep v 'boolean)) (cls-col c))
          collect (let ((gm 0) (col (cls-col c)))
                    (dotimes (r n (cons gm c))
                      (if (svref col r) (setf gm (logior gm (ash 1 r))))))))

(defun find-overlap-guard (small-bools not-a not-b)
  "Return (VALUES GUARD-CLS SWAP-P CHECKED) when some small Boolean guard separates NOT-B from NOT-A
across overlapping boundary rows (e.g. (if (< 0 a) b (- 0 b)) when b = 0 occurs on both signs)."
  (let ((checked 0))
    (dolist (entry small-bools (values nil nil checked))
      (incf checked)
      (let ((gm (car entry)) (gc (cdr entry)))
        (cond ((and (zerop (logand gm not-a)) (= not-b (logand gm not-b)))
               (return (values gc nil checked)))
              ((and (zerop (logand gm not-b)) (= not-a (logand gm not-a)))
               (return (values gc t checked))))))))

(defun try-overlap-splits (mask a not-a masks by-mask full small-bools best-size on-hit)
  "Check overlapping branch pairs (MASK, OTHER) against SMALL-BOOLS; returns work spent."
  (let ((work 0))
    (loop for other in masks
          for b = (gethash other by-mask)
          do (incf work)
          when (< mask other) when (= full (logior mask other)) when (plusp (logand mask other))
          when (<= (cls-size b) 4)
          when (or (null best-size) (< (+ (price 'if) 1 (cls-size a) (cls-size b)) best-size)) do
            (multiple-value-bind (gc swap-p k) (find-overlap-guard small-bools not-a (logxor full other))
              (incf work k)
              (when gc
                (if swap-p (funcall on-hit gc b a) (funcall on-hit gc a b))
                (setf best-size (min (or best-size most-positive-fixnum)
                                     (+ (price 'if) (cls-size gc) (cls-size a) (cls-size b)))))))
    work))

(defun collect-partial-fit-masks (bank target type n full)
  (let ((by-mask (make-hash-table)) (masks '()) (work 0))
    (loop for c across (bank-all bank) when (equal type (cls-type c)) do
      (let ((mask 0) (col (cls-col c)))
        (dotimes (r n) (if (cell= (svref col r) (svref target r)) (setf mask (logior mask (ash 1 r)))))
        (incf work n)
        (unless (or (zerop mask) (= mask full) (gethash mask by-mask))
          (setf (gethash mask by-mask) c) (push mask masks))))
    (values by-mask (nreverse masks) work)))

(defun lookup-mask-guard (bank mask n)
  (let ((col (make-array n)))
    (dotimes (r n (lookup bank col :bool)) (setf (svref col r) (logbitp r mask)))))

(defun bool-col-mask (col)
  (let ((m 0)) (dotimes (r (length col) m) (if (svref col r) (setf m (logior m (ash 1 r)))))))

(defun masked-col-values (col mask)
  (let ((out '()))
    (dotimes (r (length col) (nreverse out))
      (if (logbitp r mask) (push (svref col r) out)))))

(defun constant-on-mask (col mask type &optional (min-rows 2))
  (let* ((vals (and (member (type-kind type) '(:int :bool :gf)) (masked-col-values col mask)))
         (v0 (first vals)))
    (when (and (>= (length vals) min-rows) (not (status-p v0))
               (not (position v0 (rest vals) :test-not #'cell=)))
      (values v0 t))))

(defun const-alt-bits (cval tp)
  "Bit-cost for constant-completion alternative counts: log2(|Sigma|) when CVAL belongs to an
attested categorical palette, else RAW-VALUE-BITS (IRAE.md §14.7)."
  (if (and *categorical-const-cost* (eq tp :int) (integerp cval)
           (find cval (first *categorical-const-cost*) :test #'=))
      (max 2 (round (* 4 (- (second *categorical-const-cost*) 0.5d0))))
      (raw-value-bits cval tp)))

(defun separating-eq-const (col stp bank eq-mask neq-mask min-eq)
  (multiple-value-bind (cval ok) (constant-on-mask col eq-mask stp min-eq)
    (when (and ok (>= (logcount neq-mask) 2)
               (not (and (<= (constant-size cval stp) 1) (bank-has-const-col-p bank stp cval)))
               (not (find cval (masked-col-values col neq-mask) :test #'cell=)))
      (values cval t))))

(defun record-split-pair (best-box gp thp elp)
  (when (and gp thp elp)
    (let ((form (app 'if (car gp) (car thp) (car elp))))
      (when (or (null (car best-box)) (< (term-size form) (term-size (car best-box))))
        (setf (car best-box) form (cdr best-box) (* (cdr gp) (cdr thp) (cdr elp)))))))

(defun cls-split-pair (c) (and c (cons (cls-term c) (1+ (cls-id c)))))

(defun find-eq-const-guard-pair (bank a mask not-a)
  (unless (and *use-decode* (member '= *grammar*) (>= (logcount mask) 2)
               (or (<= (cls-size a) 3)
                   (and (<= (cls-size a) 7) (>= (logcount mask) (logcount not-a)))))
    (return-from find-eq-const-guard-pair nil))
  (loop for src in (cons a (remove (if (<= (cls-size a) 3) 1 5)
                                   (coerce (bank-all bank) 'list) :key #'cls-size :test #'<))
        for stp = (cls-type src)
        when (and (member (type-kind stp) '(:int :gf)) (binder-free-p (cls-term src))) do
          (multiple-value-bind (c1 ok) (separating-eq-const (cls-col src) stp bank not-a mask 2)
            (when ok
              (return (cons (app '= (cls-term src) (const c1 stp))
                            (* (1+ (cls-id src)) (expt 2 (const-alt-bits c1 stp)))))))))

(defun const-branch-pair (bank target not-a type)
  (when *use-decode*
    (multiple-value-bind (c2 ok2) (constant-on-mask target not-a type 2)
      (when (and ok2 (not (and (<= (constant-size c2 type) 1) (bank-has-const-col-p bank type c2))))
        (cons (const c2 type) (expt 2 (const-alt-bits c2 type)))))))

(defun step-split-mask (bank target type n full masks by-mask small-bools mask a best-box)
  (let* ((not-a (logxor full mask)) (work (* 2 n))
         (dec-ok (and *use-decode*
                      (or (<= (cls-size a) 3)
                          (and (<= (cls-size a) 7) (>= (logcount mask) (logcount not-a))))))
         (gp (cls-split-pair (lookup-mask-guard bank mask n)))
         (ngp (cls-split-pair (lookup-mask-guard bank not-a n)))
         (b (and (or gp ngp dec-ok)
                 (loop for other in masks do (incf work)
                       when (= full (logior mask other)) return (gethash other by-mask))))
         (ap (cls-split-pair a)) (bp (cls-split-pair b))
         (cp (and dec-ok (const-branch-pair bank target not-a type)))
         (eqg (and (null gp) (null ngp) (or bp cp) (find-eq-const-guard-pair bank a mask not-a))))
    (dolist (other (list bp cp))
      (record-split-pair best-box gp ap other)
      (record-split-pair best-box (or ngp eqg) other ap))
    (when (and (null gp) (null ngp) small-bools (<= (cls-size a) 4))
      (incf work (try-overlap-splits mask a not-a masks by-mask full small-bools
                                     (and (car best-box) (term-size (car best-box)))
                                     (lambda (gc th el)
                                       (record-split-pair best-box (cls-split-pair gc)
                                                          (cls-split-pair th) (cls-split-pair el))))))
    work))

(defun find-split (p ledger)
  "The smallest conditional (if g a b) that denotes the target of P, with g, a and b classes of
P's bank (or constant-fiber branch/guard completions under *USE-DECODE*; §6.2 P3)."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (type (problem-type p))
         (n (problem-n p)) (full (1- (ash 1 n))) (best-box (cons nil 1))
         (small-bools (small-bool-masks bank n))
         (least-rest (+ (price 'if)
                        (loop for c across (bank-all bank)
                              when (eq :bool (cls-type c)) minimize (cls-size c) into guard
                              when (equal type (cls-type c)) minimize (cls-size c) into branch
                              finally (return (+ (or guard 0) (or branch 0)))))))
    (multiple-value-bind (by-mask masks mwork) (collect-partial-fit-masks bank target type n full)
      (let ((work (+ (* n (length small-bools)) mwork)))
        (loop for mask in masks for a = (gethash mask by-mask)
              when (or (null (car best-box)) (< (+ least-rest (cls-size a)) (term-size (car best-box))))
                do (incf work (step-split-mask bank target type n full masks by-mask small-bools mask a best-box)))
        (charge ledger :split work)
        (values (car best-box) (cdr best-box))))))

(defun exact-neq-off-mask-p (col1 col2 mask n)
  (dotimes (r n t)
    (when (and (not (logbitp r mask)) (cell= (svref col1 r) (svref col2 r)))
      (return nil))))

(defun masked-subvec (col mask mlen n)
  (let ((sub (make-array mlen)) (k 0))
    (dotimes (r n sub)
      (when (logbitp r mask)
        (setf (svref sub k) (svref col r))
        (incf k)))))

(defun find-eq-guard-for-mask (bank mask n)
  "O(|B|) hash-join over clean non-:BOOL classes in BANK detecting (= A B) == MASK at depth max(|A|, |B|)
instead of forward depth |A| + |B| + 1 (IRAE.md §14.7)."
  (let ((mlen (logcount mask)) (buckets (make-hash-table :test 'equalp)) (work 0))
    (when (<= 4 mlen (- n 4))
      (loop for c across (bank-all bank)
            for tp = (cls-type c) and col = (cls-col c)
            when (and (not (eq :bool tp)) (eq-type-p tp) (values-only-p col)) do
              (incf work n)
              (let* ((key (cons tp (masked-subvec col mask mlen n)))
                     (prevs (gethash key buckets)))
                (dolist (prev prevs)
                  (incf work (- n mlen))
                  (when (exact-neq-off-mask-p (cls-col prev) col mask n)
                    (return-from find-eq-guard-for-mask
                      (values (cons (app '= (cls-term prev) (cls-term c))
                                    (* (1+ (cls-id prev)) (1+ (cls-id c))))
                              work))))
                (when (< (length prevs) 6)
                  (setf (gethash key buckets) (append prevs (list c)))))))
    (values nil work)))

(defun const-or-bank-branch-pair (bank val type)
  (let ((hit (bank-has-const-col-p bank type val))
        (ctm (const val type)))
    (if (and hit (binder-free-p (cls-term hit)) (<= (cls-size hit) (term-size ctm)))
        (cls-split-pair hit)
        (cons ctm (expt 2 (ceiling (raw-value-bits val type)))))))

(defun two-value-target-split-spec (bank target type n)
  (when (and (not (eq :bool type)) (member (type-kind type) '(:int :gf :seq)))
    (let ((v0 (svref target 0)) (v1 nil) (has-v1 nil) (m0 0) (c0 0) (c1 0))
      (dotimes (r n (and has-v1 (>= c0 2) (>= c1 2)
                         (list m0 (const-or-bank-branch-pair bank v0 type)
                               (const-or-bank-branch-pair bank v1 type))))
        (let ((y (svref target r)))
          (cond ((status-p y) (return nil))
                ((cell= y v0) (incf c0) (setf m0 (logior m0 (ash 1 r))))
                ((not has-v1) (setf v1 y has-v1 t) (incf c1))
                ((cell= y v1) (incf c1))
                (t (return nil))))))))

(defun record-eq-mitm-mask (bank mask n thp elp best-box)
  (multiple-value-bind (gp w) (find-eq-guard-for-mask bank mask n)
    (when gp (record-split-pair best-box gp thp elp))
    w))

(defun find-bool-eq-mitm (bank target n full best-box)
  (let ((tm (bool-col-mask target)) (work 0))
    (multiple-value-bind (gp w1) (find-eq-guard-for-mask bank tm n)
      (incf work w1)
      (when gp (setf (car best-box) (car gp) (cdr best-box) (cdr gp))))
    (when (and (null (car best-box)) (member 'not *grammar*))
      (multiple-value-bind (ngp w2) (find-eq-guard-for-mask bank (logxor full tm) n)
        (incf work w2)
        (when ngp (setf (car best-box) (app 'not (car ngp)) (cdr best-box) (* 2 (cdr ngp))))))
    work))

(defun find-branch-eq-mitm (bank target type n full best-box)
  (let ((tv (two-value-target-split-spec bank target type n)) (work 0))
    (when tv
      (incf work (record-eq-mitm-mask bank (first tv) n (second tv) (third tv) best-box))
      (incf work (record-eq-mitm-mask bank (logxor full (first tv)) n (third tv) (second tv) best-box)))
    (multiple-value-bind (by-mask masks mw) (collect-partial-fit-masks bank target type n full)
      (incf work mw)
      (let ((checked 0))
        (dolist (m masks work)
          (when (>= checked 4) (return work))
          (let* ((a (gethash m by-mask)) (not-m (logxor full m))
                 (cp (and (<= (cls-size a) 6) (const-branch-pair bank target not-m type))))
            (when cp
              (incf checked)
              (incf work (record-eq-mitm-mask bank m n (cls-split-pair a) cp best-box))
              (incf work (record-eq-mitm-mask bank not-m n cp (cls-split-pair a) best-box)))))))))

;;; Bespoke FIND-LIFTED-SEQ-EQ-MITM retired: subsumed by Stage-0 Prelude ZIP_WITH, transitive
;;; HOF beta-unfolding in UNFOLD-HOF-APP, and L2 -> L3 Cross-Table Constant AU HOFs
;;; (docs/v2_kernel_assessment_and_experiments.md §4, §6.2, §7.1).

(defun find-eq-mitm-split (p ledger)
  "Deductive O(|B|) equality-guard meet-in-the-middle for :BOOL targets, 2-value targets {C0, C1},
and small partial-fit classes paired with constant complements (IRAE.md §14.7)."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (type (problem-type p))
         (n (problem-n p)) (full (1- (ash 1 n))) (best-box (cons nil 1))
         (work (if (<= *min-residual-rows* n 4096)
                   (if (eq :bool type)
                       (find-bool-eq-mitm bank target n full best-box)
                       (find-branch-eq-mitm bank target type n full best-box))
                   0)))
    (charge ledger :split work)
    (values (car best-box) (cdr best-box))))

;;; --- the inverse row: (f ?z k), through a solver found by reorientation ---

(defun index-solver-readings (p solver rcol ledger &optional skip-zeros-p)
  (let* ((bank (problem-bank p)) (space (problem-space p)) (unknown (solver-unknown solver))
         (fib (problem-fiber p)) (reading (solver-reading solver))
         (rpair (cons (term-head (solver-result solver)) rcol))
         (entry (or (assoc reading (fiber-readings fib))
                    (first (push (list* reading 0 (make-hash-table)) (fiber-readings fib))))))
    (loop for i from (second entry) below (bank-size bank)
          for c = (aref (bank-all bank) i)
          when (and (equal (term-type unknown) (cls-type c))
                    (not (and skip-zeros-p (zero-int-vec-col-p (cls-col c))))) do
            (multiple-value-bind (col w)
                (term-column reading space (list (cons (term-head unknown) (cls-col c)) rpair))
              (charge ledger :inverse w)
              (if (or (not skip-zeros-p) (values-only-p col))
                  (push c (gethash (col-hash col) (cddr entry))))))
    (setf (second entry) (bank-size bank))
    (cddr entry)))

(defun read-class (p solver wanted leaves ledger &optional admit-fn)
  "The oldest class of P's bank whose SOLVER-READING hash-joins with WANTED and verifies forward."
  (let* ((space (problem-space p)) (unknown (solver-unknown solver))
         (rcol (cdr (assoc (term-head (solver-result solver)) leaves)))
         (rtable (index-solver-readings p solver rcol ledger (and admit-fn t))))
    (find-if (lambda (c)
               (and (or (null admit-fn) (funcall admit-fn c))
                    (multiple-value-bind (col work)
                        (term-column (solver-term solver) space (acons (term-head unknown) (cls-col c) leaves))
                      (charge ledger :inverse work)
                      (col= (problem-target p) col))))
             (reverse (gethash (col-hash wanted) rtable)))))

(defun literal-bits (value) (raw-value-bits value :int))

(defun constant-solver-residual (ans ksym kcol rsym target utype)
  (unless (member (type-kind utype) '(:int :bool :gf)) (return-from constant-solver-residual nil))
  (let ((v0 nil) (*spent* 0) (*fuel* 100000))
    (dotimes (r (length target) (car v0))
      (let ((v (ev ans (list (cons ksym (svref kcol r)) (cons rsym (svref target r))))))
        (cond ((status-p v))
              ((null v0) (setf v0 (list v)))
              ((not (cell= v (car v0))) (return nil)))))))

(defun extract-verified-solver-constant (solver space kvar kcol uvar target ledger)
  (let ((cval (and (non-constant-col-p target)
                   (constant-solver-residual (solver-answer solver) (term-head kvar) kcol
                                             (term-head (solver-result solver)) target (term-type uvar)))))
    (when cval
      (multiple-value-bind (out work)
          (term-column (solver-term solver) space
                       (list (cons (term-head kvar) kcol)
                             (cons (term-head uvar) (make-array (space-n space) :initial-element cval))))
        (charge ledger :inverse work)
        (and (col= out target) cval)))))

;;; Bespoke TRY-LIFTED-SEQ-INVERSE (+ helpers) retired: subsumed by TABULATE/SCAN + scalar
;;; TRY-ONE-INVERSE, Stage-0 Prelude ZIP_WITH, and reflected HOF pullback composition
;;; (docs/v2_kernel_assessment_and_experiments.md §4, §6.2, §7.1).

(defun solver-guard-holds-p (solver space leaves ledger memo)
  (let ((gtm (solver-guard solver)))
    (or (and (eq :const (term-kind gtm)) (eq t (term-head gtm)))
        (multiple-value-bind (guard gw) (term-column gtm space leaves memo)
          (charge ledger :inverse gw)
          (not (position t guard :test-not #'eq))))))

(defun lookup-guarded-partner (bank solver space leaves utype ledger memo)
  "Evaluate SOLVER-ANSWER once into MEMO, probe BANK in O(1), and evaluate SOLVER-GUARD only when
WANTED actually hits an existing class in BANK (saving ~4x :INVERSE cells; IRAE.md §14.7)."
  (multiple-value-bind (wanted work) (term-column (solver-answer solver) space leaves memo)
    (charge ledger :inverse work)
    (let ((exact (and (values-only-p wanted) (lookup bank wanted utype))))
      (and exact (solver-guard-holds-p solver space leaves ledger memo) exact))))

(defun zero-int-vec-col-p (col)
  (every (lambda (v) (and (simple-vector-p v) (not (position 0 v :test-not #'eql)))) col))

(defun try-partner-inverse (p class solver bank target space kvar unknown nsolvers ledger
                            &optional admit-fn (memo (make-hash-table :test 'eq)))
  (when (and (solver-reading solver) (zero-int-vec-col-p (cls-col class)))
    (return-from try-partner-inverse nil))
  (let* ((leaves (list (cons (term-head kvar) (cls-col class))
                       (cons (term-head (solver-result solver)) target)))
         (other (if (solver-reading solver)
                    (multiple-value-bind (wanted work) (term-column (solver-answer solver) space leaves memo)
                      (charge ledger :inverse work)
                      (and (values-only-p wanted) (not (zero-int-vec-col-p wanted))
                           (read-class p solver wanted leaves ledger admit-fn)))
                    (let ((exact (lookup-guarded-partner bank solver space leaves (term-type unknown) ledger memo)))
                      (and exact (or (null admit-fn) (funcall admit-fn exact)) exact)))))
    (when other
      (cons (substitute-term (solver-term solver)
                             (list (cons unknown (cls-term other)) (cons kvar (cls-term class))))
            (* (1+ (cls-id other)) (1+ (cls-id class)) (max 1 nsolvers))))))

(defun match-solver-for-inverse (solver ptype ctype)
  "Ground or specialize schematic SOLVER to target PTYPE and partner CTYPE (IRAE.md §10.3 #2)."
  (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
         (knowns (remove unknown (term-variables term))))
    (if (ground-type-p (cons (term-type term) (mapcar #'term-type (term-variables term))))
        solver
        (let* ((b0 (match-type (term-type term) ptype nil))
               (b1 (if (= 1 (length knowns))
                       (match-type (term-type (first knowns)) ctype b0)
                       b0)))
          (and (not (eq b1 :fail))
               (subsetp (type-variables (cons (term-type term) (mapcar #'term-type (term-variables term))))
                        (mapcar #'car b1))
               (specialize-solver-types solver b1))))))

(defun ensure-solver-pair-memo (memos-box kvar rvar)
  (let* ((key (cons (term-head kvar) (term-head rvar)))
         (hit (assoc key (car memos-box) :test #'equal)))
    (if hit
        (cdr hit)
        (let ((ht (make-hash-table :test 'eq)))
          (push (cons key ht) (car memos-box))
          ht))))

(defun try-one-inverse (p class solver bank target space ledger
                        &optional (nsolvers (length *solvers*)) (allow-partner t) (allow-residual *use-decode*)
                        memos-box)
  (unless (subsetp (term-operators (solver-term solver)) (append *grammar* *library*))
    (return-from try-one-inverse nil))
  (let ((spec (match-solver-for-inverse solver (problem-type p) (cls-type class))))
    (unless spec (return-from try-one-inverse nil))
    (let* ((term (solver-term spec)) (unknown (solver-unknown spec))
           (knowns (remove unknown (term-variables term))) (kvar (first knowns)))
      (when (and (= 1 (length knowns))
                 (equal (term-type term) (problem-type p))
                 (equal (term-type kvar) (cls-type class)))
        (let* ((memo (if memos-box
                         (ensure-solver-pair-memo memos-box kvar (solver-result spec))
                         (make-hash-table :test 'eq)))
               (hit (and allow-partner
                         (try-partner-inverse p class spec bank target space kvar unknown nsolvers ledger nil memo))))
          (when hit (return-from try-one-inverse hit)))
        (let ((cval (and allow-residual (null (solver-reading spec))
                         (extract-verified-solver-constant spec space kvar (cls-col class)
                                                           unknown target ledger))))
          (when cval
            (cons (substitute-term term (list (cons unknown (const cval (term-type unknown)))
                                              (cons kvar (cls-term class))))
                  (* (1+ (cls-id class)) (expt 2 (raw-value-bits cval (term-type unknown)))
                     (max 1 nsolvers)))))))))

(defun active-inverse-solvers ()
  (if (and *use-symmetry* *library*)
      (let* ((cat (scope-sym-catalog))
             (qsols (and (clique-cuts-active-p) (remove nil (mapcar #'qsolver-solver (sym-catalog-qsolvers cat)))))
             (lib-s (remove-if-not (lambda (s)
                                     (let* ((def (op-def (term-head (solver-term s))))
                                            (e (and (opdef-library def)
                                                    (gethash (opdef-name def) (kernel-library-entries *kernel*)))))
                                       (and (opdef-library def) (in-scope-p def)
                                            (not (and e (eq :l1 (entry-tier e)))))))
                                   (append (sym-catalog-law-solvers cat) qsols))))
        (append *solvers*
                (remove-duplicates lib-s :key (lambda (s) (cons (solver-term s) (solver-unknown s)))
                                         :test #'equal :from-end t)))
      *solvers*))

(defun eq-const-offer-cand (class bank eq-m neq-m pol)
  (let ((ctp (cls-type class)))
    (multiple-value-bind (cval ok) (separating-eq-const (cls-col class) ctp bank eq-m neq-m 1)
      (when ok
        (let ((eq-tm (app '= (cls-term class) (const cval ctp))))
          (cons (cond (pol eq-tm)
                      ((member 'not *grammar*) (app 'not eq-tm))
                      (t (app 'if eq-tm (const nil :bool) (const t :bool))))
                (* (1+ (cls-id class)) (if pol 1 2) (expt 2 (const-alt-bits cval ctp)))))))))

(defun try-eq-constant-inverse (p class bank target ledger)
  "Invert (= CLASS CVAL) or its negation on :BOOL problems when CLASS takes a single out-of-bank
constant CVAL on one polarity of TARGET and never on the other (§6.2 P3)."
  (let ((ctp (cls-type class)) (col (cls-col class)) (n (length target)))
    (when (and *use-decode* target (<= (cls-size class) 5) (eq :bool (problem-type p)) (>= n 3)
               (member '= *grammar*) (member (type-kind ctp) '(:int :gf)) (values-only-p col))
      (charge ledger :decode n)
      (let* ((tm (bool-col-mask target)) (fm (logxor (1- (ash 1 n)) tm))
             (hit (or (eq-const-offer-cand class bank tm fm t)
                      (eq-const-offer-cand class bank fm tm nil))))
        (if hit (offer p (car hit) :alternatives (cdr hit) :strict t))))))

(defun try-inverses (p class ledger)
  "Probe algebraic solver inverses and substrate-general constant/lifted residuals on CLASS
(retiring monomorphic RESIDUAL-PROPOSALS; docs/information_routing_and_experimentation.md §2.5, §6.2 P3)."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (space (problem-space p))
         (partners (and *use-inverses* *solvers* (active-inverse-solvers)))
         (decodes (and *use-decode*
                       (remove-if (lambda (ds) (member (solver-term ds) partners :key #'solver-term :test #'eq))
                                  (ensure-decode-solvers (problem-type p)))))
         (n-part (max 1 (length partners)))
         (n-dec (max 1 (+ (length decodes) (length partners))))
         (memos-box (list '())))
    (when decodes (charge ledger :decode (problem-n p)))
    (dolist (spec (list (list decodes n-dec nil t) (list partners n-part t *use-decode*)))
      (loop for s in (first spec) while (active-p p)
            for hit = (try-one-inverse p class s bank target space ledger
                                       (second spec) (third spec) (fourth spec) memos-box)
            when hit do (offer p (car hit) :alternatives (cdr hit) :strict t)))))

;;; --- routes ---

(defun predicted-level-cost (shared n &optional waiting)
  "What enumerating the next level of the bank will cost: its candidates, counted from the classes
already there, each evaluated on N rows at the mean cost that a cell of its operator has had in
this search (CELL-COST). A candidate that calls a library function costs the work of the
function's body on each row, and until this was counted an enumeration cost about 14 times what
was predicted for it on the battery of X4. The count is made once for each level. It does not
depend on how the levels are spaced, so a thin level between two full ones is predicted thin.
With WAITING, the cost of that many of the level's candidates, at the mean of the level."
  (let* ((bank (shared-bank shared)) (next (next-level bank)))
    (unless next (return-from predicted-level-cost most-positive-fixnum))
    (unless (and (shared-costs shared) (= next (car (shared-costs shared))))
      (setf (shared-costs shared) (cons next (multiple-value-call #'cons (level-candidates bank next)))))
    (destructuring-bind (count . cells) (cdr (shared-costs shared))
      (* n (max 1 (if waiting (ceiling (* waiting cells) (max 1 count)) cells))))))

(declaim (ftype function entry-admitted-on-root-p))

(defun examine-targetless-leaf (p c)
  (let ((fib (problem-fiber p)))
    (cond ((and fib (fiber-constrains-p fib)
                (not (fiber-admits-col-p fib (cls-col c))))
           (count-try p)
           (not (active-p p)))
          ((meets-requirement-p p c)
           (setf (problem-solution p) (cls-term c) (problem-winner p) :leaf)
           (bb-publish-solved-nouns! (ensure-blackboard p) p)
           t)
          (t (not (active-p p))))))

(defun examine-leaf-class (p c type target compared step-limit ledger)
  "Compare CLASS C with P's requirement; true to pause the enumeration."
  (when (not (active-p p)) (return-from examine-leaf-class nil))
  (when (and step-limit (>= (ledger-total ledger) step-limit)) (return-from examine-leaf-class t))
  (when (and (cls-cat c) (cardinal-hole-problem-p p)
             (not (bb-stage-woken-p (ensure-blackboard p) :cat-sort)))
    (incf (search-cat-put-off *search*))
    (return-from examine-leaf-class nil))
  (unless (equal type (cls-type c))
    (try-eq-constant-inverse p c (problem-bank p) target ledger)
    (return-from examine-leaf-class (not (active-p p))))
  (when (null target) (return-from examine-leaf-class (examine-targetless-leaf p c)))
  (unless (and compared (= compared (cls-size c))) (count-try p))
  (when (col= (cls-col c) target)
    (if (and compared (= compared (cls-size c)) *vocabulary* (eq *label-mode* :filter)
             (not (eq (held-term p) (cls-term c))))
        (incf (third (kernel-label-counts *kernel*))))
    (offer p (cls-term c))
    (return-from examine-leaf-class t))
  (note-near-miss p c)
  (when (and (or *use-decode* *use-inverses*) (active-p p)
             (not (and (eq :int (cls-type c)) (cls-cat c)
                       (problem-shared p) (shared-cat-defer (problem-shared p)))))
    (try-inverses p c ledger))
  (not (active-p p)))

(defun make-leaf-compare-cursor (p bank type level part below own split window)
  (let ((ops (remove type (fix-operators bank) :key #'op-res :test-not #'equal)))
    (make-cursor :size level :every own
                 :need (and (member part '(:with :passes :rest)) below)
                 :without (and (eq part :without) below)
                 :window (and (member part '(:passes :rest))
                              (list (car split) (car window) (cdr window)))
                 :ops ops)))

(defun compare-rival-cand (op args first target n ledger)
  (multiple-value-bind (fits rows extra) (candidate-matches-p op args target n)
    (charge ledger :compare (+ rows extra))
    (if fits
        (push (app-op op (mapcar #'cls-term args))
              (gethash first (search-alternates *search*))))))

(defun compare-fresh-cand (p op args part target ledger)
  (count-try p)
  (incf (second (kernel-label-counts *kernel*)))
  (multiple-value-bind (fits rows extra)
      (if target
          (compare-problem-candidate p op args target (problem-n p))
          (compare-fiber-candidate p op args (problem-fiber p) (problem-n p)))
    (charge ledger :compare (+ rows extra))
    (when fits
      (case part
        (:passes (incf (second (kernel-defer-counts *kernel*))))
        (:without (incf (third (kernel-defer-counts *kernel*)))))
      (if target (app-op op (mapcar #'cls-term args)) fits))))

(defun try-after-leaf-eq-mitm (p ledger)
  (let ((b (problem-bank p)) (n (problem-n p)))
    (when (and *use-decode* (member '= *grammar*)
               (or (<= *min-residual-rows* n 4096) (seq-type-p (problem-type p)))
               b (>= (bank-done b) 5d0))
      (multiple-value-bind (esp ealts) (find-eq-mitm-split p ledger)
        (if esp (offer p esp :alternatives ealts :strict t))))))

(defun after-leaf-level (p target next-cost ledger)
  (when (and *price-by-names* *use-evidence* target (active-p p) (not (problem-held p))
             (>= (least-bits (funcall next-cost)) (problem-baseline p)))
    (push (format nil "~a: a term of ~d nodes costs at least ~,1f bits to name, and the best description without one takes ~,1f bits"
                  (problem-label p) (nodes (funcall next-cost))
                  (least-bits (funcall next-cost)) (problem-baseline p))
          (search-notes *search*))
    (setf (problem-undetermined p) t))
  (when (and target (active-p p))
    (let ((cp (and (problem-bank p) (>= (bank-done (problem-bank p)) 2) (not (problem-held p))
                   (const-branch-pair (problem-bank p) target (1- (ash 1 (length target))) (problem-type p)))))
      (if cp (offer p (car cp) :alternatives (cdr cp) :strict t)))
    (when (active-p p)
      (multiple-value-bind (sp alternatives) (find-split p ledger)
        (if sp (offer p sp :alternatives alternatives :strict t))))
    (if (active-p p) (try-after-leaf-eq-mitm p ledger))))

(defvar *leaf-label-hooks* nil
  "Plist of 1-step label/aim hooks (:MAKE :CHARGE :ADMIT :TARGET :DEFER) installed by external harnesses.")

(defun leaf-hook-skip-p (p mode lc pass op args first ledger)
  (when (and mode lc
             (not (eq (= pass 1)
                      (and (funcall (getf *leaf-label-hooks* :admit) lc op args (problem-n p) ledger) t))))
    (if (and (= pass 1) (null first)) (incf (first (kernel-label-counts *kernel*))))
    t))

(defun leaf-step-exhausted-p (p producible next own bound)
  (cond ((not (active-p p)) t)
        ((not producible) (mark-problem-reason p :empty-fiber) t)
        ((or (> next *max-size*)
             (and (problem-held p) (not own) (>= bound (rule-size (problem-held p)))))
         t)
        ((> (search-classes *search*) *max-classes*)
         (pushnew (format nil "the task's banks reached ~:d classes, the most a task may store" *max-classes*)
                  (search-notes *search*) :test #'string=)
         t)))

(defstruct (leaf-ctx (:predicate nil))
  p bank shared target type ledger my-done step-limit next-cost compared cleared
  comparing in-hand own (pass 1) lc zeroed tentative split window (window-passes 0)
  ahead hook (producible :unknown))

(defun leaf-deferring-p (ctx)
  (and *use-early-comparison* (leaf-ctx-target ctx) *defer-mode* t))

(defun leaf-defer-fn (ctx level)
  (let ((hook (leaf-ctx-hook ctx)) (p (leaf-ctx-p ctx)) (bank (leaf-ctx-bank ctx))
        (lc (leaf-ctx-lc ctx)) (type (leaf-ctx-type ctx)))
    (unless (and hook (= level (car hook)))
      (setf hook
            (setf (leaf-ctx-hook ctx)
                  (cons level
                        (if (and *defer-mode* lc)
                            (funcall (getf *leaf-label-hooks* :defer) p bank lc level
                                     (leaf-ctx-target ctx) type (leaf-ctx-ledger ctx))
                            (let ((types (and *defer-mode*
                                              (remove-duplicates
                                               (mapcar (lambda (ck) (nth (cdr ck) (op-args (car ck))))
                                                       (consumers bank level type))
                                               :test #'equal))))
                              (lambda (op args)
                                (declare (ignore args))
                                (let ((rank (if (and *defer-mode* (not (member (op-res op) types :test #'equal))) 1 0)))
                                  (if (plusp rank) (incf (first (kernel-defer-counts *kernel*))))
                                  rank))))))))
    (cdr hook)))

(defun leaf-finish-compare (ctx level part below mode start first fitted)
  (when (leaf-ctx-own ctx)
    (let ((p (leaf-ctx-p ctx)) (ledger (leaf-ctx-ledger ctx)))
      (decf (fit-own (problem-held p)) (- (ledger-total ledger) start))
      (setf (gethash first (search-alternates *search*))
            (remove first (gethash first (search-alternates *search*))))
      (push (format nil "~a: at ~:d cells, the level of the held term's own size (~d nodes) was compared~:[~; without the candidates that take a term of the level below~]~:[~;, until the work allowed ran out~]: ~[no rival is~;a rival is~:;~:*~d rivals are~] on record"
                    (problem-label p) (ledger-total ledger) (nodes level)
                    (eq part :without) (eq fitted :cut)
                    (length (gethash first (search-alternates *search*))))
            (search-notes *search*))))
  (setf (leaf-ctx-comparing ctx) nil (leaf-ctx-pass ctx) 1 (leaf-ctx-in-hand ctx) nil)
  (case part
    (:without (setf (leaf-ctx-zeroed ctx) (cons level below)))
    (:passes (setf (leaf-ctx-tentative ctx) (cons level (leaf-ctx-window-passes ctx))))
    (t (setf (leaf-ctx-compared ctx) level)
       (unless (or fitted (eq mode :filter)) (setf (leaf-ctx-cleared ctx) level)))))

(defun leaf-step-compare-cand (ctx op args level part below mode start first)
  (let ((p (leaf-ctx-p ctx)) (target (leaf-ctx-target ctx)) (ledger (leaf-ctx-ledger ctx))
        (pass (leaf-ctx-pass ctx)) (lc (leaf-ctx-lc ctx)))
    (cond ((null op)
           (if (and (eq mode :order) (= pass 1))
               (progn (setf (leaf-ctx-comparing ctx) nil (leaf-ctx-pass ctx) 2) first)
               (progn (leaf-finish-compare ctx level part below mode start first first) :done)))
          ((or (not (comparison-permitted-p p op args))
               (leaf-hook-skip-p p mode lc pass op args first ledger))
           first)
          (first (compare-rival-cand op args first target (problem-n p) ledger) first)
          (t (let ((term (compare-fresh-cand p op args part target ledger)))
               (cond ((null term) nil)
                     ((null target)
                      (setf (problem-solution p) term (problem-winner p) :leaf)
                      (bb-publish-solved-nouns! (ensure-blackboard p) p)
                      (leaf-finish-compare ctx level part below mode start nil t)
                      :done)
                     ((and (offer p term) *finish-the-level* (search-alternates *search*))
                      (setf (cursor-every (leaf-ctx-comparing ctx)) t) term)
                     (t (leaf-finish-compare ctx level part below mode start nil t) :done)))))))

(defun leaf-compare-level (ctx level start budget part &optional below)
  (let* ((p (leaf-ctx-p ctx)) (bank (leaf-ctx-bank ctx)) (ledger (leaf-ctx-ledger ctx))
         (mode (and (leaf-ctx-target ctx) (eq part :all) *vocabulary* *label-mode*))
         (lc (leaf-ctx-lc ctx))
         (first (and (leaf-ctx-own ctx) (held-term p))))
    (if (and mode lc) (funcall (getf *leaf-label-hooks* :target) lc (leaf-ctx-target ctx)))
    (if (leaf-ctx-own ctx)
        (setf budget (min budget (fit-own (problem-held p)))))
    (setf (leaf-ctx-in-hand ctx) (list level part below))
    (loop while (or first (active-p p)) do
      (when (>= (- (ledger-total ledger) start) budget)
        (when first
          (let ((spent (- (ledger-total ledger) start)))
            (if (<= (- (fit-own (problem-held p)) spent) 0)
                (leaf-finish-compare ctx level part below mode start first :cut)
                (decf (fit-own (problem-held p)) spent))))
        (return :working))
      (unless (leaf-ctx-comparing ctx)
        (setf (leaf-ctx-comparing ctx)
              (make-leaf-compare-cursor p bank (leaf-ctx-type ctx) level part below
                                        (leaf-ctx-own ctx) (leaf-ctx-split ctx) (leaf-ctx-window ctx))))
      (multiple-value-bind (op args) (next-candidate bank (leaf-ctx-comparing ctx))
        (let ((next-f (leaf-step-compare-cand ctx op args level part below mode start first)))
          (when (eq next-f :done) (return :working))
          (setf first next-f)))
      finally (return :working))))

(defun leaf-ahead-p (ctx next)
  (let ((compared (leaf-ctx-compared ctx)) (zeroed (leaf-ctx-zeroed ctx))
        (above (level-above (leaf-ctx-bank ctx) next)))
    (and (eq *use-early-comparison* t) (leaf-ctx-target ctx) (null *label-mode*)
         compared (= compared next) above (<= above *max-size*)
         (not (and zeroed (= (car zeroed) above))))))

(defun leaf-fiber-compare-p (ctx)
  "True when CTX has no pointwise target but carries a constraining relational FIBER."
  (let ((fib (and (null (leaf-ctx-target ctx)) (problem-fiber (leaf-ctx-p ctx)))))
    (and fib (fiber-constrains-p fib) t)))

(defun leaf-comparison-level (ctx next)
  (cond ((leaf-ctx-in-hand ctx) (first (leaf-ctx-in-hand ctx)))
        ((and *use-early-comparison*
              (or (leaf-ctx-target ctx) (leaf-fiber-compare-p ctx))
              (not (eql (leaf-ctx-compared ctx) next)))
         next)
        ((leaf-ahead-p ctx next) (level-above (leaf-ctx-bank ctx) next))
        (t 0)))

(defun leaf-own-level-p (ctx &optional (next (funcall (leaf-ctx-next-cost ctx))))
  (let* ((p (leaf-ctx-p ctx)) (held (problem-held p)))
    (and (if (eq *compare-own-level* :with-laws)
             (find :law (problem-routes p) :key #'route-name)
             *compare-own-level*)
         held (fit-strict held) (plusp (fit-own held))
         (search-alternates *search*)
         (= (rule-size held) (leaf-comparison-level ctx next)))))

(defun leaf-passes-compared (ctx level)
  (let ((tent (leaf-ctx-tentative ctx)))
    (if (and tent (= (car tent) level)) (cdr tent) 0)))

(defun leaf-compare-cost (ctx level)
  (if (>= level most-positive-fixnum)
      most-positive-fixnum
      (let ((ahead (leaf-ctx-ahead ctx)) (bank (leaf-ctx-bank ctx)))
        (unless (and ahead (= level (car ahead)) (= (bank-size bank) (cadr ahead)))
          (setf ahead
                (setf (leaf-ctx-ahead ctx)
                      (list* level (bank-size bank)
                             (nth-value 1 (level-candidates bank level (leaf-ctx-type ctx)))))))
        (max 1 (cddr ahead)))))

(defun leaf-bound (ctx)
  (let ((next (funcall (leaf-ctx-next-cost ctx))) (cleared (leaf-ctx-cleared ctx)))
    (if (and cleared (>= cleared next))
        (or (level-above (leaf-ctx-bank ctx) cleared) most-positive-fixnum)
        next)))

(defun leaf-start-early-compare (ctx next start budget)
  (let* ((zeroed (leaf-ctx-zeroed ctx))
         (below (and zeroed (= (car zeroed) next) (cdr zeroed)))
         (passes (leaf-passes-compared ctx next)))
    (if (plusp passes)
        (setf (leaf-ctx-window ctx) (cons (nth (1- passes) (cdr (leaf-ctx-split ctx))) nil)))
    (leaf-compare-level ctx next start budget
                        (cond ((plusp passes) :rest) ((null below) :all) (t :with))
                        below)))

(defun leaf-try-between-passes (ctx next start budget)
  (let ((bank (leaf-ctx-bank ctx)))
    (unless (and (leaf-deferring-p ctx) (between-passes-p bank next))
      (return-from leaf-try-between-passes nil))
    (let ((above (level-above bank next)) (over (passes-over bank next)))
      (unless (and above (<= above *max-size*) (< (leaf-passes-compared ctx above) over))
        (return-from leaf-try-between-passes nil))
      (let ((done (leaf-passes-compared ctx above))
            (starts (cdr (bank-pass-starts bank)))
            (zeroed (leaf-ctx-zeroed ctx)))
        (setf (leaf-ctx-split ctx) (cons next (copy-list starts))
              (leaf-ctx-window ctx) (cons (and (plusp done) (nth (1- done) starts)) (nth (1- over) starts))
              (leaf-ctx-window-passes ctx) over)
        (leaf-compare-level ctx above start budget :passes
                            (and zeroed (= (car zeroed) above) next))))))

(defun leaf-route-cost (ctx)
  (let* ((p (leaf-ctx-p ctx)) (bank (leaf-ctx-bank ctx)) (shared (leaf-ctx-shared ctx))
         (next (funcall (leaf-ctx-next-cost ctx))) (level (leaf-comparison-level ctx next)))
    (cond ((< (leaf-ctx-my-done ctx) (bank-done bank)) (problem-n p))
          ((plusp level) (leaf-compare-cost ctx level))
          ((between-passes-p bank next)
           (let ((above (level-above bank next)))
             (if (and (leaf-deferring-p ctx) above (<= above *max-size*)
                      (< (leaf-passes-compared ctx above) (passes-over bank next)))
                 (leaf-compare-cost ctx above)
                 (predicted-level-cost shared (problem-n p) (bank-waiting bank)))))
          (t (predicted-level-cost shared (problem-n p))))))

(defun step-leaf-route (ctx budget)
  (let* ((p (leaf-ctx-p ctx)) (bank (leaf-ctx-bank ctx)) (ledger (leaf-ctx-ledger ctx))
         (target (leaf-ctx-target ctx)) (lc (leaf-ctx-lc ctx))
         (start (ledger-total ledger)) (next (funcall (leaf-ctx-next-cost ctx))))
    (if (eq (leaf-ctx-producible ctx) :unknown)
        (setf (leaf-ctx-producible ctx) (producible-p bank (leaf-ctx-type ctx))))
    (setf (leaf-ctx-own ctx) (leaf-own-level-p ctx next))
    (cond ((leaf-step-exhausted-p p (leaf-ctx-producible ctx) next (leaf-ctx-own ctx) (leaf-bound ctx))
           :exhausted)
          ((and (not (leaf-ctx-own ctx)) (< (leaf-ctx-my-done ctx) (bank-done bank)))
           (setf (leaf-ctx-my-done ctx) (min next (bank-done bank)))
           (after-leaf-level p target (leaf-ctx-next-cost ctx) ledger)
           :working)
          ((leaf-ctx-in-hand ctx)
           (destructuring-bind (lv pt bl) (leaf-ctx-in-hand ctx)
             (leaf-compare-level ctx lv start budget pt bl)))
          ((and *use-early-comparison* (or target (leaf-fiber-compare-p ctx))
                (not (eql (leaf-ctx-compared ctx) next)))
           (leaf-start-early-compare ctx next start budget))
          ((leaf-ahead-p ctx next)
           (leaf-compare-level ctx (level-above bank next) start budget :without next))
          ((leaf-try-between-passes ctx next start budget))
          (t (setf (leaf-ctx-step-limit ctx) (+ start budget)
                   (bank-defer bank) (and (leaf-deferring-p ctx) (leaf-defer-fn ctx next)))
             (let ((result (unwind-protect (enumerate bank next ledger budget)
                             (setf (leaf-ctx-step-limit ctx) nil (bank-defer bank) nil))))
               (if lc (funcall (getf *leaf-label-hooks* :charge) lc ledger 1))
               (when (eq result :done)
                 (setf (leaf-ctx-my-done ctx) (bank-done bank))
                 (after-leaf-level p target (leaf-ctx-next-cost ctx) ledger))
               :working)))))

(defun leaf-route (p ledger &optional reopen-p reopen-limit)
  "The route that looks for P's term among the classes of P's bank."
  (let* ((bank (ensure-bank p)) (shared (problem-shared p))
         (ctx (make-leaf-ctx :p p :bank bank :shared shared :target (problem-target p)
                             :type (problem-type p) :ledger ledger
                             :my-done (or (level-before bank (bank-done bank)) (bank-done bank))
                             :lc (and *leaf-label-hooks* (funcall (getf *leaf-label-hooks* :make)))))
         (examine (lambda (c)
                    (examine-leaf-class p c (leaf-ctx-type ctx) (leaf-ctx-target ctx)
                                        (leaf-ctx-compared ctx) (leaf-ctx-step-limit ctx) ledger))))
    (setf (leaf-ctx-next-cost ctx)
          (lambda ()
            (if (< (leaf-ctx-my-done ctx) (bank-done bank))
                (or (level-after bank (leaf-ctx-my-done ctx)) (bank-done bank))
                (or (next-level bank) most-positive-fixnum))))
    (push examine (shared-goals shared))
    (push p (shared-problems shared))
    (if reopen-p
        (when (or (cardinal-hole-problem-p p) (and (leaf-ctx-target ctx) (eq :int (leaf-ctx-type ctx))))
          (loop for c across (bank-all bank)
                when (and (cls-cat c) (<= (cls-size c) 6))
                  do (when (examine-leaf-class p c (leaf-ctx-type ctx) (leaf-ctx-target ctx)
                                               (leaf-ctx-compared ctx) reopen-limit ledger)
                       (return))))
        (loop for c across (bank-all bank) do (funcall examine c)))
    (make-route :name :leaf
                :cost (lambda () (leaf-route-cost ctx))
                :bound (lambda () (leaf-bound ctx))
                :own (lambda () (leaf-own-level-p ctx))
                :step (lambda (budget) (step-leaf-route ctx budget)))))

(defun problem-lower-bound (p)
  "A lower bound on the size of P's solution: its size when P is solved, and otherwise the least
that any open route may still find."
  (cond ((problem-solution p) (term-size (problem-solution p)))
        ((null (problem-routes p)) 1)
        (t (let ((open (open-routes p)))
             (if open
                 (reduce #'min (mapcar (lambda (r) (funcall (route-bound r))) open))
                 most-positive-fixnum)))))

(defun sub-route (name p overhead make-sub finish &optional max-spent (targetless (constantly nil)))
  "A route of P that works through one sub-problem. OVERHEAD is the size of the construct around
the sub-problem's solution. MAKE-SUB builds the sub-problem, or returns nil when the route does
not apply. FINISH offers P the term built from the sub-problem's solution. Where it returns a
problem instead, the route goes on with that one. When MAX-SPENT is given, the route stops once
SUB has spent that many cells."
  (let ((sub :unmade))
    (make-route
     :name name
     :cost (lambda () (if (problem-p sub) (problem-next-cost sub) (problem-n p)))
     :bound (lambda () (+ overhead (if (problem-p sub) (problem-lower-bound sub) 1)))
     :targetless targetless
     :step
     (lambda (budget)
       (block step
         (if (eq sub :unmade) (setf sub (funcall make-sub)))
         (unless (and sub (or (null max-spent) (< (problem-spent sub) max-spent)))
           (return-from step :exhausted))
         (step-problem sub (if max-spent (min budget (- max-spent (problem-spent sub))) budget))
         (when (problem-solution sub)
           (let ((next (funcall finish sub)))
             (return-from step (if (problem-p next) (progn (setf sub next) :working) :exhausted))))
         (if (or (closed-p sub) (and max-spent (>= (problem-spent sub) max-spent)))
             :exhausted :working))))))

(defvar *reserved-inputs* nil
  "The names of the inputs of the task being solved (SOLVE-TASK). A binder takes none of them.")

(defun bound-var (depth type)
  "The variable a construct binds at DEPTH: V0, V1, ... by depth, skipping the names of the task's
inputs. A task may name its inputs V0 and V1, and a binder of that name captured the input
(weekend-second-audit.md section 9.2 on branch weekend-astra). DEPTH counts binders, not the
names skipped, so two binders at different depths still get different names after a skip."
  (var (loop for i from 0 for name = (bound-name i)
             unless (member name *reserved-inputs*)
               do (if (minusp (decf depth)) (return name)))
       type))
(defun values-only-p (column) (notany #'status-p column))

(defun min-group-size>=2-p (groups count)
  (let ((sizes (make-array count :initial-element 0)))
    (loop for g across groups do (incf (svref sizes g)))
    (not (position 2 sizes :test #'>))))

;;; --- Tabulate, cross-space pullbacks & (:row positions) endomaps (claim_c_reflection_plan.md §5 Phase 2.2) ---

(defun pullback-offer-evidence (p term cbank &optional (extra-tries 0))
  "Honest Kraft/MDL evidence of a pullback-synthesized TERM against P's baseline, pricing both
TERM's real codec.lisp NAME-BITS under SCOPE-NAMES and search candidates tried in CBANK + subproblem."
  (let ((base (or (problem-baseline p) (and (problem-target p) (problem-raw-target-bits p)))))
    (when base
      (let* ((nbits (let ((*names-in-scope* (or *names-in-scope* (scope-names))))
                      (name-bits p term)))
             (tries (+ (max 1 (problem-tries p))
                       (if cbank (bank-candidates cbank) 0)
                       (max 0 extra-tries)))
             (pbits (+ 1d0 (log2 (max 1 tries)))))
        (- base (max nbits pbits))))))

(defun solve-map-subproblem (parent slots space leaves bound type target budget &optional home cat-vars)
  "Solve for TARGET on SPACE, inside the frame of PARENT. SLOTS is how many variables the
construct binds around the answer; CAT-VARS tags any categorical payload variables on SUB."
  (when (> budget 0)
    (let* ((leaf-sum (loop for (tm) in leaves sum (ceiling (term-size tm))))
           (*max-size* (max *max-size* (+ leaf-sum 4)))
           (sub (make-problem :label "map-sub" :parent parent :home home
                              :space space :leaves leaves :bound bound
                              :type type :target target :depth (+ slots (problem-depth parent)))))
      (mark-problem-cat-ports sub cat-vars)
      (advance sub budget)
      (when (and (null (problem-solution sub)) (problem-held sub) (not (fit-strict (problem-held sub))))
        (finalize sub))
      (values (problem-solution sub) (or (problem-evidence sub) 0) (problem-tries sub)))))

(defun modal-cell-stats (vals)
  (let ((counts (make-hash-table :test 'equalp)) (best 0) (best-cnt 0) (total 0))
    (dolist (y vals (values best best-cnt total))
      (unless (status-p y)
        (incf total)
        (if (> (incf (gethash y counts 0)) best-cnt)
            (setf best y best-cnt (gethash y counts)))))))

(defun oob-mode-value (ccol xs-pos target-elem)
  (multiple-value-bind (best cnt tot)
      (modal-cell-stats (loop for j across ccol for s across xs-pos for y across target-elem
                              unless (< -1 j (length s)) collect y))
    (values best (= cnt tot) (plusp tot))))

(defun pullback-column-for (ccol xs-pos allow-oob-p target-elem element-type)
  "Pull XS-POS along index column CCOL: returns (VALUES PULLED-COL EXACT-P OOB-FILL OOB-CONST-P),
using exact (AT xs c) when every index is in-bounds, or (TRY (AT xs c) ?pad) when ALLOW-OOB-P holds.
The padding is read off TARGET-ELEM at the out-of-bounds positions, and it must be a value of
ELEMENT-TYPE, the type of the sequence's elements: a problem can ask for a Boolean mask over an
integer sequence, and its answers are no padding for the integers."
  (unless (every #'integerp ccol) (return-from pullback-column-for nil))
  (let ((in-b (loop for j across ccol for s across xs-pos count (< -1 j (length s))))
        (npos (length ccol)))
    (cond ((= in-b npos) (values (map 'simple-vector #'svref xs-pos ccol) t 0 t))
          ((and allow-oob-p target-elem (>= in-b (max 3 (floor npos 3))))
           (multiple-value-bind (fill all-eq observed) (oob-mode-value ccol xs-pos target-elem)
             (when (and observed (value-of-type-p fill element-type))
               (values (map 'simple-vector (lambda (s j) (if (< -1 j (length s)) (svref s j) fill)) xs-pos ccol)
                       nil fill all-eq)))))))

(defun try-one-pullback (p len-prob positions home idx idx-col target-elem pulled-bound xs-term xs-pos cls cbank left-fn)
  (unless (and (eq :int (cls-type cls)) (> (cls-size cls) 1))
    (return-from try-one-pullback nil))
  (let* ((npos (space-n positions)) (ccol (cls-col cls)) (ledger (search-ledger *search*))
         (elem-type (second (problem-type p)))
         (allow-oob (and (member 'try *grammar*) (eq :int elem-type) (>= npos 24))))
    (charge ledger :dependency npos)
    (multiple-value-bind (pulled-x exact-p fill-c oob-const-p)
        (pullback-column-for ccol xs-pos allow-oob target-elem elem-type)
      (unless (and pulled-x (or exact-p (and oob-const-p (non-constant-col-p pulled-x))))
        (return-from try-one-pullback nil))
      (let ((pull-tm (if exact-p
                         (app 'at xs-term (cls-term cls))
                         (app 'try (app 'at xs-term (cls-term cls)) (const fill-c elem-type)))))
        (when (col= pulled-x target-elem)
          (let ((cand (app 'tabulate (problem-solution len-prob) (lam (list idx) pull-tm))))
            (return-from try-one-pullback
              (offer p cand :evidence (pullback-offer-evidence p cand cbank (problem-tries len-prob))))))
        (multiple-value-bind (groups ngroups) (group-rows (list pulled-x) npos)
          (charge ledger :dependency (* 2 npos))
          (unless (and (< ngroups npos)
                       (or (min-group-size>=2-p groups ngroups) (<= ngroups (floor (* 2 npos) 3)))
                       (= 1 (nth-value 1 (dependency target-elem (list pulled-x) npos))))
            (return-from try-one-pullback nil))
          (multiple-value-bind (msol mev mtries)
              (solve-map-subproblem p 1 positions (list (cons pull-tm pulled-x))
                                    (cons (cons idx idx-col) pulled-bound)
                                    elem-type target-elem (min (funcall left-fn) 250000) home)
            (declare (ignore mev))
            (when msol
              (let ((cand (app 'tabulate (problem-solution len-prob) (lam (list idx) msol))))
                (offer p cand
                       :evidence (pullback-offer-evidence p cand cbank
                                                          (+ (problem-tries len-prob) mtries)))))))))))

(defun pullback-2d-slice-col (g-pos rcol ccol npos)
  "Extract G-POS[k][RCOL[k]][CCOL[k]] across NPOS exploded positions when every index is in-bounds."
  (when (and (every #'integerp rcol) (every #'integerp ccol))
    (let ((out (make-array npos)))
      (dotimes (k npos out)
        (let ((g (svref g-pos k)) (r (svref rcol k)) (c (svref ccol k)))
          (unless (and (simple-vector-p g) (< -1 r (length g))
                       (simple-vector-p (svref g r)) (< -1 c (length (svref g r))))
            (return nil))
          (setf (svref out k) (svref (svref g r) c)))))))

(defun slice-coord-locality-cost (ctm ccol base-var base-col npos)
  "Soft area-law distance-decay rank for 2D slice coordinate CTM against current axis BASE-VAR:
variable-tracking slices come ahead of global constant-index reads, ordered by AST complexity tier
first and L1 displacement distance within each tier so rigid panel strides are never evicted
(IRAE.md §15.4 Step 6; coarsening_physics_and_biology.md §5.2 #1)."
  (if (not (and base-var (member base-var (term-variables ctm) :test #'eq)))
      (+ 10000000 (round (* 100 (term-size ctm))))
      (+ (* 100000 (floor (term-size ctm)))
         (min 99999 (loop for i below npos sum (abs (- (svref ccol i) (svref base-col i))))))))

(defun collect-2d-pullback-slices (p home idx idx-col pulled-p coord-bank elem-type npos &optional (max-coord 6d0))
  "Collect exact 2D (AT (AT GRID R-EXPR) C-EXPR) slices across both horizontal row offsets and
vertical column offsets, soft-ordered by ambient L1 displacement distance (§15.4 Step 6)."
  (let ((scored '())
        (outer-lf (find-if (lambda (lf)
                             (and (eq :int (term-type (car lf)))
                                  (eq :var (term-kind (car lf)))
                                  (not (eq (car lf) idx))))
                           pulled-p)))
    (when (member 'at *grammar*)
      (dolist (glf (sequence-leaves p (seq-of elem-type)))
        (let ((g-tm (car glf)) (g-pos (reindex home (cdr glf))))
          (loop for cls across (bank-all coord-bank)
                when (and (eq :int (cls-type cls)) (<= (cls-size cls) max-coord) (binder-free-p (cls-term cls)))
                do (let ((ctm (cls-term cls)) (ccol (cls-col cls)))
                     (cond
                       ;; Row expression R-EXPR independent of inner IDX -> (at (at g r-expr) idx)
                       ((not (member idx (term-variables ctm) :test #'eq))
                        (let ((pcol (pullback-2d-slice-col g-pos ccol idx-col npos)))
                          (when (and pcol (non-constant-col-p pcol)
                                     (not (find pcol scored :key #'cddr :test #'col=)))
                            (let ((dcost (if outer-lf
                                             (slice-coord-locality-cost ctm ccol (car outer-lf) (cdr outer-lf) npos)
                                             1000000)))
                              (push (cons dcost (cons (app 'at (app 'at g-tm ctm) idx) pcol)) scored)))))
                       ;; Column expression C-EXPR varying with IDX at outer row index -> (at (at g outer) c-expr)
                       (outer-lf
                        (let ((pcol (pullback-2d-slice-col g-pos (cdr outer-lf) ccol npos)))
                          (when (and pcol (non-constant-col-p pcol)
                                     (not (find pcol scored :key #'cddr :test #'col=)))
                            (let ((dcost (slice-coord-locality-cost ctm ccol idx idx-col npos)))
                              (push (cons dcost (cons (app 'at (app 'at g-tm (car outer-lf)) ctm) pcol))
                                    scored)))))))))))
    (mapcar #'cdr (stable-sort (nreverse scored) #'< :key #'car))))

(defun functorial-slice-length-term (p len-prob lengths idx slice-tm)
  "When LEN-PROB solved to a bare constant literal (risking fixed-width overfitting on uniform-width
training grids) while SLICE-TM is (AT SEQ-TM IDX) over a container SEQ-TM whose row lengths equal
LENGTHS across P's space, prefer the functorial ZIP_WITH length (LENGTH SEQ-TM)."
  (let ((lsol (problem-solution len-prob)))
    (or (when (and lsol (eq :const (term-kind lsol))
                   (eq :app (term-kind slice-tm))
                   (eq 'at (op-name (term-head slice-tm)))
                   (eq idx (second (term-args slice-tm))))
          (let* ((seq-tm (first (term-args slice-tm)))
                 (vcols (mapcar (lambda (cv) (cons (term-head (car cv)) (cdr cv))) (context-variables p)))
                 (scol (and (not (member idx (term-variables seq-tm) :test #'eq))
                            (eval-clean-col seq-tm (problem-space p) vcols (search-ledger *search*)))))
            (when (and scol (every (lambda (s l) (and (simple-vector-p s) (= (length s) l))) scol lengths))
              (app 'length seq-tm))))
        lsol)))

(defun try-zip-pullback-slices (p len-prob positions home idx idx-col lengths target-elem pulled-bound slices cbank left-fn)
  "Stage-0 Prelude ZIP_WITH relational functional-dependency pullback across 1D/2D coordinate slices:
whenever (COL1, COL2) jointly determine TARGET-ELEM (DEPENDENCY = 1) on POSITIONS without either slice
determining TARGET-ELEM alone, solve over the honestly priced slice ASTs via SOLVE-MAP-SUBPROBLEM
(docs/v2_kernel_assessment_and_experiments.md §4, §7.1-7.2)."
  (let* ((npos (space-n positions))
         (elem-type (second (problem-type p)))
         (ledger (search-ledger *search*))
         (capped (subseq slices 0 (min 14 (length slices))))
         (pair-checks 0))
    (when (and (>= npos 8) (>= (length capped) 2)
               (find 'zip_with (kernel-prelude-hofs *kernel*) :key #'entry-name))
      (loop for (s1 . rest) on capped
            while (and (active-p p) (> (funcall left-fn) 4000))
            do (dolist (s2 rest)
                 (unless (and (active-p p) (> (funcall left-fn) 4000)) (return))
                 (incf pair-checks)
                 (let ((c1 (cdr s1)) (c2 (cdr s2)))
                   (multiple-value-bind (groups ngroups) (group-rows (list c1 c2) npos)
                     (charge ledger :dependency (* 2 npos))
                     (when (and (< 1 ngroups (min 24 (1+ (floor (* 2 npos) 3))))
                                (or (min-group-size>=2-p groups ngroups) (<= ngroups (floor npos 2)))
                                (= 1 (nth-value 1 (dependency target-elem (list c1 c2) npos))))
                       (multiple-value-bind (msol mev mtries)
                           (solve-map-subproblem p 1 positions
                                                 (list s1 s2)
                                                 (cons (cons idx idx-col) pulled-bound)
                                                 elem-type target-elem
                                                 (min (funcall left-fn) 250000) home)
                         (declare (ignore mev))
                         (when msol
                           (let* ((ltm (functorial-slice-length-term p len-prob lengths idx (car s1)))
                                  (cand (app 'tabulate ltm (lam (list idx) msol))))
                             (offer p cand
                                    :evidence (pullback-offer-evidence
                                               p cand cbank (+ (problem-tries len-prob) pair-checks mtries))))))))))))))

(defun try-cross-space-pullbacks (p len-prob positions home idx idx-col lengths target-elem pulled-p pulled-bound coord-bank left-fn &optional (max-coord 6d0) skip-bank)
  (let* ((npos (space-n positions))
         (elem-type (second (problem-type p)))
         (ledger (search-ledger *search*))
         (1d-exact '()))
    (dolist (slf (sequence-leaves p elem-type))
      (let ((xs-term (car slf)) (xs-pos (reindex home (cdr slf))))
        (loop for cls across (bank-all coord-bank)
              while (and (active-p p) (> (funcall left-fn) 1000))
              unless (and skip-bank (eq :int (cls-type cls)) (lookup skip-bank (cls-col cls) :int))
              do (when (and (eq :int (cls-type cls)) (<= (cls-size cls) max-coord) (binder-free-p (cls-term cls)))
                   (multiple-value-bind (pcol exact-p)
                       (pullback-column-for (cls-col cls) xs-pos nil target-elem elem-type)
                     (when (and pcol exact-p (non-constant-col-p pcol)
                                (not (find pcol 1d-exact :key #'cdr :test #'col=)))
                       (push (cons (app 'at xs-term (cls-term cls)) pcol) 1d-exact))))
                 (try-one-pullback p len-prob positions home idx idx-col target-elem pulled-bound
                                   xs-term xs-pos cls coord-bank left-fn))))
    (let ((2d-slices (and (active-p p) (> (funcall left-fn) 2000)
                          (collect-2d-pullback-slices p home idx idx-col pulled-p coord-bank elem-type npos max-coord)))
          (unary-det '())
          (slice-checks 0))
      ;; Unary 2D slice pullbacks (e.g. 2D reflections/crops/shifts)
      (dolist (sl 2d-slices)
        (unless (and (active-p p) (> (funcall left-fn) 2000)) (return))
        (incf slice-checks)
        (when (col= (cdr sl) target-elem)
          (push sl unary-det)
          (let ((cand (app 'tabulate (problem-solution len-prob) (lam (list idx) (car sl)))))
            (offer p cand :evidence (pullback-offer-evidence p cand coord-bank
                                                             (+ (problem-tries len-prob) slice-checks)))))
        (when (active-p p)
          (multiple-value-bind (groups ngroups) (group-rows (list (cdr sl)) npos)
            (charge ledger :dependency (* 2 npos))
            (when (and (< ngroups npos)
                       (or (min-group-size>=2-p groups ngroups) (<= ngroups (floor (* 2 npos) 3)))
                       (= 1 (nth-value 1 (dependency target-elem (list (cdr sl)) npos))))
              (push sl unary-det)
              (multiple-value-bind (msol mev mtries)
                  (solve-map-subproblem p 1 positions (list sl)
                                        (cons (cons idx idx-col) pulled-bound)
                                        elem-type target-elem (min (funcall left-fn) 200000) home)
                (declare (ignore mev))
                (when msol
                  (let ((cand (app 'tabulate (problem-solution len-prob) (lam (list idx) msol))))
                    (offer p cand
                           :evidence (pullback-offer-evidence
                                      p cand coord-bank (+ (problem-tries len-prob) slice-checks mtries))))))))))
      ;; Binary Stage-0 ZIP_WITH functional-dependency pullback over non-individually-determining slices
      (when (active-p p)
        (let ((pair-cands (remove-if (lambda (sl) (member sl unary-det :test #'eq))
                                     (append (nreverse 1d-exact) 2d-slices))))
          (try-zip-pullback-slices p len-prob positions home idx idx-col lengths target-elem
                                   pulled-bound pair-cands coord-bank left-fn))))))

(defun stride-realizes-map-p (stride indices predecessors)
  "True when a fold of stride STRIDE visits, at each position, the predecessor the map names.
A fold of stride s that ends at position i starts at i mod s and steps floor(i/s) times, so its
roots are exactly the first s positions of a row. Where the map has a predecessor in range it must
be i - s; where it has none, i must be one of those roots. Comparing distances only where a
predecessor exists accepted a stride whose fold started somewhere else (found when an X6 transfer
task stopped a gate; weekend-second-audit.md section 9.2 on branch weekend-astra)."
  (every (lambda (s i c)
           (and (integerp s) (plusp s)
                (if (< -1 c i) (= c (- i s)) (< i s))))
         stride indices predecessors))

(defun find-endomap-stride (coord-bank idx idx-col ccol)
  (loop for cand across (bank-all coord-bank)
        when (eq :int (cls-type cand)) when (binder-free-p (cls-term cand))
        unless (member idx (term-variables (cls-term cand)))
        when (stride-realizes-map-p (cls-col cand) idx-col ccol)
          return (cls-term cand)))

(defun build-endomap-elem (p idx cterm ccol one-step-p stride-term prev-var base-sol step-sol)
  (if one-step-p
      (let* ((base-c (substitute-term base-sol (list (cons idx cterm))))
             (stepped (substitute-term step-sol (list (cons prev-var base-c))))
             (inner (app 'if (app '< cterm idx) stepped base-sol)))
        (if (notany #'minusp ccol)
            inner
            (app 'if (app '< (const -1 :int) cterm) inner base-sol)))
      (let* ((kvar (bound-var (+ 2 (problem-depth p)) :int))
             (unit-p (equal stride-term (const 1 :int)))
             (i0 (if unit-p (const 0 :int) (app 'mod idx stride-term)))
             (q (if unit-p idx (app '/ idx stride-term)))
             (base-0 (substitute-term base-sol (list (cons idx i0)))))
        (app 'fold base-0 (lam (list prev-var kvar) step-sol) (app 'tabulate q (lam (list kvar) kvar))))))

(defun try-one-endomap (p len-prob positions home idx idx-col starts target-elem pulled-leaves pulled-bound coord-bank cls left-fn)
  (let ((ccol (cls-col cls)) (npos (space-n positions)))
    (unless (and (eq :int (cls-type cls)) (every #'integerp ccol)) (return-from try-one-endomap nil))
    (let* ((m-mask (map 'simple-vector (lambda (c i) (and (< -1 c i) t)) ccol idx-col))
           (m-count (count t m-mask)))
      (unless (and (>= m-count (max 2 (floor npos 3))) (>= (- npos m-count) 2))
        (return-from try-one-endomap nil))
      (let* ((phi (map 'simple-vector (lambda (m r c) (if m (+ (svref starts r) c) *none*)) m-mask home ccol))
             (elem-type (second (problem-type p))))
        (multiple-value-bind (m-space m-back) (subspace positions m-mask :name :step-pos)
          (let* ((prev-m (reindex m-back (reindex phi target-elem)))
                 (targ-m (reindex m-back target-elem))
                 (scalars (loop for lf in pulled-leaves when (eq :int (term-type (car lf)))
                                collect (cons (car lf) (reindex m-back (cdr lf)))))
                 (one-step-p (every (lambda (k) (null (svref m-mask (svref phi k)))) m-back))
                 (stride (or one-step-p (find-endomap-stride coord-bank idx idx-col ccol))))
            (unless stride (return-from try-one-endomap nil))
            (charge (search-ledger *search*) :dependency (space-n m-space))
            (unless (= 1 (nth-value 1 (dependency targ-m (cons prev-m (mapcar #'cdr scalars)) (space-n m-space))))
              (return-from try-one-endomap nil))
            (multiple-value-bind (b-space b-back) (subspace positions (map 'simple-vector #'not m-mask) :name :base-pos)
              (multiple-value-bind (bsol bev)
                  (solve-map-subproblem p 1 b-space (cons (cons idx (reindex b-back idx-col)) (pulled-leaves b-back pulled-leaves))
                                        (pulled-leaves b-back pulled-bound) elem-type (reindex b-back target-elem)
                                        (min (floor (funcall left-fn) 2) 300000)
                                        (and home (reindex b-back home)))
                (unless bsol (return-from try-one-endomap nil))
                (let ((pvar (bound-var (1+ (problem-depth p)) elem-type)))
                  (multiple-value-bind (ssol sev)
                      (solve-map-subproblem p (if one-step-p 2 3) m-space (cons (cons pvar prev-m) scalars)
                                            (pulled-leaves m-back pulled-bound) elem-type targ-m
                                            (min (funcall left-fn) 300000)
                                            (and home (reindex m-back home))
                                            (and (seq-int-carrier-p (problem-type p)) (list pvar)))
                    (when ssol
                      (let* ((elem (build-endomap-elem p idx (cls-term cls) ccol one-step-p stride pvar bsol ssol))
                             (lterm (problem-solution len-prob)))
                        (offer p (app 'tabulate lterm (lam (list idx) elem))
                               :evidence (+ (or (problem-evidence len-prob) 0) bev sev))))))))))))))

(defun try-position-endomaps (p len-prob positions home idx idx-col lengths target-elem pulled-leaves pulled-bound coord-bank left-fn &optional skip-bank)
  (let ((starts (position-starts lengths)))
    (loop for cls across (bank-all coord-bank)
          while (and (active-p p) (> (funcall left-fn) 2000))
          unless (and skip-bank (eq :int (cls-type cls)) (lookup skip-bank (cls-col cls) :int))
          do (try-one-endomap p len-prob positions home idx idx-col starts target-elem
                              pulled-leaves pulled-bound coord-bank cls left-fn))))

(defun seed-tabulate-coord-bank (p positions home idx idx-col lengths lsol pulled-p icoords ops cat)
  (let ((cbank (make-bank positions ops :types '(:int))))
    (when cat
      (setf (bank-skip-candidate cbank)
            (lambda (op args) (symmetric-redundant-candidate-p cbank cat op args nil))))
    (add-leaf cbank idx idx-col)
    (stage-or-enter-bank-leaf cbank (term-size lsol) lsol (reindex home lengths))
    (dolist (lf pulled-p)
      (cond ((eq :int (term-type (car lf)))
             (stage-or-enter-bank-leaf cbank (term-size (car lf)) (car lf) (cdr lf)))
            ((seq-type-p (term-type (car lf)))
             (let ((ltm (app 'length (car lf))))
               (stage-or-enter-bank-leaf cbank (term-size ltm) ltm (map 'simple-vector #'length (cdr lf)))))))
    (dolist (rc (subseq icoords 0 (min 6 (length icoords))))
      (stage-or-enter-bank-leaf cbank (term-size (car rc)) (car rc) (reindex home (cdr rc))))
    (add-constant cbank 0 :int) (add-constant cbank 1 :int)
    (let ((bb (ensure-blackboard p)))
      (bb-publish-problem-scale-nouns! bb p)
      (bb-pull-nouns-into-bank bb cbank p :int-consts-only t))
    cbank))

(defun try-tabulate-maps (p len-prob positions home idx idx-col lengths target-elem budget)
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger))
         (cap (min (max (min budget 180000) (floor budget 4)) 1000000))
         (pulled-p (pulled-leaves home (problem-leaves p)))
         (pulled-b (pulled-leaves home (context-variables p)))
         (cat (and *use-symmetry* (scope-sym-catalog)))
         (icoords (remove :int (ensure-problem-coords p)
                          :key (lambda (rc) (term-type (car rc))) :test-not #'eq))
         (lsol (problem-solution len-prob))
         (coord-max (min 9d0 (max (if icoords 7d0 6d0)
                                  (if (> (term-size lsol) 2d0) (+ 4d0 (term-size lsol)) 6d0)))))
    (flet ((left () (max 0 (- cap (- (ledger-total ledger) start)))))
      ;; Stage 1: honest-size affine (+ -) coordinate bank reaches reflections & landmark offsets cheaply
      (let ((abank (seed-tabulate-coord-bank p positions home idx idx-col lengths lsol pulled-p
                                             icoords '(+ -) cat)))
        (enumerate abank coord-max ledger (min (floor (* 2 cap) 5) 90000))
        (try-cross-space-pullbacks p len-prob positions home idx idx-col lengths target-elem
                                   pulled-p pulled-b abank #'left coord-max)
        (when (and (active-p p) (null (problem-held p)) (>= (problem-n p) 6))
          (try-position-endomaps p len-prob positions home idx idx-col lengths target-elem
                                 pulled-p pulled-b abank #'left))
        ;; Stage 2: honest-size multiplicative/modular (+ - * / mod) bank up to size 5.5 when affine didn't fit
        (when (and (active-p p) (null (problem-held p)) (> (left) 4000))
          (let ((mbank (seed-tabulate-coord-bank p positions home idx idx-col lengths lsol pulled-p
                                                 icoords '(+ - * / mod) cat))
                (mmax (min 5.5d0 coord-max)))
            (enumerate mbank mmax ledger (min (floor (left) 2) 45000))
            (try-cross-space-pullbacks p len-prob positions home idx idx-col lengths target-elem
                                       pulled-p pulled-b mbank #'left mmax abank)
            (when (and (active-p p) (null (problem-held p)) (>= (problem-n p) 6))
              (try-position-endomaps p len-prob positions home idx idx-col lengths target-elem
                                     pulled-p pulled-b mbank #'left abank))))))))

(defun tabulate-maps-ready-p (p element-problem maps-tried)
  (and *use-endomaps* (not maps-tried) (>= (problem-n p) 6)
       element-problem (active-p p)
       (not (problem-solution element-problem))
       (not (problem-held element-problem))
       (notany (lambda (lf) (eq :fn (type-kind (term-type (car lf))))) (problem-leaves p))
       (cond ((null (sequence-leaves p)) t)
             ((notany (lambda (nm)
                        (some (lambda (d) (and (in-scope-p d) (seq-type-p (opdef-res d))))
                              (gethash nm (kernel-opdefs *kernel*))))
                      (remove-if #'op-reflected-p *library*))
              (or (>= (bank-done (ensure-bank element-problem)) 3)
                  (>= (problem-spent element-problem) (* 64 (problem-n element-problem)))))
             (t (>= (problem-spent element-problem) 12000000)))))

(defun make-tabulate-elem-problem (p space lengths target length-problem index element)
  (multiple-value-bind (positions home index-column) (explode space lengths :name :positions)
    (let* ((ep (make-problem :label "element" :space positions
                             :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
                             :bound (pulled-leaves home (problem-bound p))
                             :type (second (problem-type p))
                             :target (element-column (reindex home target) index-column)
                             :depth (1+ (problem-depth p)) :hole element
                             :construct (pull-back p (app 'tabulate (problem-solution length-problem)
                                                          (lam (list index) element)))
                             :home home))
           (amap (root-nonsquare-axis-map (problem-root p))))
      (when amap
        (dolist (g (problem-guards p))
          (when (integerp (cdr g))
            (pushnew g (problem-guards ep) :test #'equal)))
        (let ((ax (term-inferred-axis (problem-solution length-problem) (problem-guards ep) amap)))
          (when ax (pushnew (cons index ax) (problem-guards ep) :test #'equal))))
      (values positions home index-column ep))))

(defun tabulate-route (p)
  "(tabulate ?n (lambda (i) ?e)): the length on this space, the element on the space of the
output's positions, sharing LENGTH-PROBLEM with cross-space pullbacks and (:row positions) endomaps."
  (let* ((target (problem-target p)) (space (problem-space p))
         (lengths (map 'simple-vector #'length target))
         (index (bound-var (problem-depth p) :int))
         (count (hole '?n :int)) (element (hole '?e (second (problem-type p))))
         (length-problem (mark-problem-length-hole
                          (make-problem :label "length" :space space :leaves (problem-leaves p)
                                        :bound (problem-bound p)
                                        :type :int :target lengths :depth (problem-depth p)
                                        :hole count
                                        :construct (pull-back p (app 'tabulate count
                                                                     (lam (list index) element))))))
         (element-problem nil) (pos-space nil) (home-map nil) (idx-col nil) (maps-tried nil))
    (make-route
     :name :tabulate
     :cost (lambda ()
             (cond ((tabulate-maps-ready-p p element-problem maps-tried)
                    (max 60000 (problem-next-cost element-problem)))
                   (element-problem (problem-next-cost element-problem))
                   ((problem-solution length-problem) (problem-n p))
                   (t (problem-next-cost length-problem))))
     :bound (lambda () (+ (price 'tabulate) (problem-lower-bound length-problem)
                          (if element-problem (problem-lower-bound element-problem) 1)))
     :step
     (lambda (budget)
       (block step
         (when (zerop (reduce #'+ lengths))
           (mark-problem-reason p :empty-fiber)
           (return-from step :exhausted))
         (unless (problem-solution length-problem)
           (step-problem length-problem budget)
           (return-from step (if (and (closed-p length-problem) (not (problem-solution length-problem)))
                                 :exhausted :working)))
         (unless element-problem
           (multiple-value-setq (pos-space home-map idx-col element-problem)
             (make-tabulate-elem-problem p space lengths target length-problem index element)))
         (cond ((and (tabulate-maps-ready-p p element-problem maps-tried) (>= budget 60000))
                (setf maps-tried t)
                (try-tabulate-maps p length-problem pos-space home-map index idx-col
                                   lengths (problem-target element-problem) budget))
               (t (step-problem element-problem budget)))
         (when (problem-solution element-problem)
           (offer p (app 'tabulate (problem-solution length-problem)
                         (lam (list index) (problem-solution element-problem)))
                  :evidence (+ (or (problem-evidence length-problem) 0)
                               (or (problem-evidence element-problem) 0)))
           (return-from step :exhausted))
         (if (or (not (active-p p)) (closed-p element-problem)) :exhausted :working))))))

;;; --- Relational fibres on sequence constructs (store.lisp §6.2 P3) ---

(defun only-position (value sequence)
  (let ((w (nth-value 1 (index-fiber (make-space 1) (vector value) (vector sequence)))))
    (if w (svref w 0) *none*)))

(defun kept-positions (short long &optional (every-way t))
  "Fibre of (GATHER long (WHERE (LENGTH long) ...)) for SHORT: NIL when empty, or T/NIL/*NONE* per position."
  (order-fiber short long #'cell= every-way))

(defun gather-where-term (xs index keep)
  (app 'gather xs (app 'where (app 'length xs) (lam (list index) keep))))

(defun select-route (p leaf &optional unnest kept)
  "(gather xs (where (length xs) (lambda (j) ?keep))) for the sequence leaf XS, seeded with
ORDER-FIBER relational constraints when KEPT is present (§4.5 Step 4b, §6.2 P3)."
  (destructuring-bind (xs . column) leaf
    (let ((index (bound-var (problem-depth p) :int)) (slot (hole '?keep :bool)))
      (sub-route
       :select p (+ (price 'gather) (price 'where) (price 'length) (* 2 (term-size xs)))
       (lambda ()
         (multiple-value-bind (positions home index-column)
             (if unnest (funcall unnest) (explode (problem-space p) (map 'simple-vector #'length column) :name :input-positions))
           (make-problem
            :label "keep" :space positions :type :bool :owner p
            :fiber (and kept (make-relational-fiber positions :bool
                                                    :exact (map 'simple-vector #'svref (reindex home kept) index-column)))
            :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
            :depth (1+ (problem-depth p)) :hole slot :rows (requirement-rows p)
            :reader (reader-under index (position-starts (map 'simple-vector #'length column)))
            :requirement (pull-back p (gather-where-term xs index slot)) :home home)))
       (lambda (sub) (offer p (gather-where-term xs index (problem-solution sub)) :place (place sub)))
       nil (constantly t)))))

(defun non-none-col (col) (map 'simple-vector (complement #'none-p) col))

(defun determined-problem (space wanted leaves bound &rest keys)
  "The problem for a hole that its requirement determines on some rows of SPACE. WANTED holds the
hole's value on those rows and NONE on the others; LEAVES and BOUND are the context on SPACE."
  (let ((known (non-none-col wanted)))
    (cond ((notany #'identity known) nil)
          ((every #'identity known)
           (apply #'make-problem :space space :leaves leaves :bound bound :target wanted keys))
          (t (multiple-value-bind (rows back) (subspace space known :name :determined)
               (let ((home (getf keys :home)) (fib (getf keys :fiber)))
                 (apply #'make-problem :space rows :leaves (pulled-leaves back leaves)
                        :bound (pulled-leaves back bound) :target (reindex back wanted)
                        :fiber (and fib (fiber-reindex back fib rows))
                        (if home (list* :home (reindex back home) keys) keys))))))))

(defun probe-determined-alternates (space wanted leaves type)
  "When a determined fibre has >= *MIN-DETERMINED-ROWS* rows (< *MIN-DETERMINED-SHARE* of SPACE),
enumerate size-<=3 collapses on that fibre unless level-1/2 classes or a solver constant residual already
fit its target, so FIND-RIVAL still sees local subterm equivalences without posing a full subspace."
  (unless (and *search* (search-alternates *search*)) (return-from probe-determined-alternates nil))
  (multiple-value-bind (rows back) (subspace space (non-none-col wanted) :name :determined-probe)
    (let* ((sub-target (reindex back wanted))
           (stub (%make-problem :space rows :type type :leaves (pulled-leaves back leaves)))
           (bank (ensure-bank stub)) (ledger (search-ledger *search*))
           (dsols (and *use-decode* (ensure-decode-solvers type))))
      (enumerate bank 2 ledger 300)
      (unless (or (lookup bank sub-target type)
                  (some (lambda (c)
                          (and (<= (cls-size c) 1)
                               (some (lambda (s) (try-one-inverse stub c s bank sub-target rows ledger 1 nil t))
                                     dsols)))
                        (bank-all bank)))
        (enumerate bank 3 ledger 1000)))))

(defun supported-determined-problem (space wanted leaves bound &rest keys)
  "Pose DETERMINED-PROBLEM when every row is determined, or when a proper subspace has at least
*MIN-DETERMINED-ROWS* rows and *MIN-DETERMINED-SHARE* of SPACE."
  (let* ((n (length wanted))
         (known (count-if-not #'none-p wanted)))
    (cond ((or (and (plusp n) (= known n))
               (and (>= known *min-determined-rows*)
                    (>= (/ known (max 1 n)) *min-determined-share*)))
           (apply #'determined-problem space wanted leaves bound keys))
          ((>= known *min-determined-rows*)
           (probe-determined-alternates space wanted leaves (or (getf keys :type) :int))
           nil))))

(defun first-failing-requirement-row (p term)
  "Reference check matching SATISFIES-P cell-for-cell while returning the index of the first
counterexample row on (PROBLEM-SPACE P), or NIL when TERM satisfies every row."
  (let ((filled (pull-back p term)) (r -1))
    (dolist (env (requirement-rows p) nil)
      (incf r)
      (multiple-value-bind (value work) (run-term-adaptive filled env :fuel 1000000)
        (charge (ledger-in-hand) :verify (max 1 work))
        (unless (eq value t) (return r))))))

(defun find-determined-alternate-term (p sub term)
  "When SUB's primary solution fails outside SUB's determined subspace, test already-enumerated
equal-size alternates of (PROBLEM-SOLUTION SUB) on all rows of P before discarding SUB."
  (let* ((sol (problem-solution sub))
         (sub-vars (and sub (mapcar #'car (context-variables sub))))
         (pvars (mapcar #'car (context-variables p)))
         (alts (and sol (search-alternates *search*) (gethash sol (search-alternates *search*)))))
    (loop for alt in alts
          when (subsetp (term-variables alt) sub-vars :test #'eq)
            do (let ((cand (substitute-term term (list (cons sol alt)))))
                 (when (and (not (eq cand term))
                            (subsetp (term-variables cand) pvars :test #'eq)
                            (null (first-failing-requirement-row p cand)))
                   (return cand))))))

(defun offer-determined (p sub space term otherwise &rest keys)
  "Offer P the TERM built on the solution of SUB, which DETERMINED-PROBLEM made for a hole on
SPACE. Unless SUB is on SPACE itself, TERM is first checked on every row of P, publishing any
refuting witness row onto the propagator blackboard and checking equal-size alternates of SUB."
  (let ((fail-row (unless (eq space (problem-space sub))
                    (first-failing-requirement-row p term))))
    (when (null fail-row)
      (return-from offer-determined
        (apply #'offer p term :evidence (or (problem-evidence sub) 0) keys)))
    (bb-publish-conflict (ensure-blackboard p) (problem-space p)
                         (vector fail-row) :witness :tags '(:cegar))
    (let ((alt-term (find-determined-alternate-term p sub term)))
      (if alt-term
          (apply #'offer p alt-term :evidence (or (problem-evidence sub) 0) keys)
          (progn
            (push (format nil "~a: ~a fits the ~d rows that determine it and not every row"
                          (problem-label sub) term (problem-n sub))
                  (search-notes *search*))
            (funcall otherwise))))))

(defun make-aligned-keep-problem (p xs column index slot unnest precomputed-kept every-way)
  (multiple-value-bind (positions home index-column) (funcall unnest)
    (let ((kept (or (and every-way precomputed-kept)
                    (map 'simple-vector (lambda (y s) (kept-positions y s every-way)) (problem-target p) column))))
      (determined-problem positions (map 'simple-vector #'svref (reindex home kept) index-column)
                          (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
                          (pulled-leaves home (problem-bound p))
                          :label (if every-way "keep, determined" "keep, aligned")
                          :type :bool :depth (1+ (problem-depth p))
                          :hole slot :construct (pull-back p (gather-where-term xs index slot)) :home home))))

(defun aligned-route (p leaf unnest &optional precomputed-kept)
  "(gather xs (where (length xs) (lambda (j) ?keep))) for the sequence leaf XS, using the order
fibre PRECOMPUTED-KEPT first and falling back to leftmost alignment (claim_c_audit.md §6 Step 1d)."
  (destructuring-bind (xs . column) leaf
    (let ((index (bound-var (problem-depth p) :int)) (slot (hole '?keep :bool)))
      (sub-route
       :aligned p (+ (price 'gather) (price 'where) (price 'length) (* 2 (term-size xs)))
       (lambda () (or (and *use-determined* (make-aligned-keep-problem p xs column index slot unnest precomputed-kept t))
                      (make-aligned-keep-problem p xs column index slot unnest precomputed-kept nil)))
       (lambda (sub)
         (offer-determined p sub (funcall unnest) (gather-where-term xs index (problem-solution sub))
                           (lambda () (make-aligned-keep-problem p xs column index slot unnest precomputed-kept nil))))))))

;;; --- 1D induced order geometry: (order_by xs (lambda (v0) ?key)) ---

(defun try-order-by-lex-tiebreak (p xs elem sub ofib)
  "Check whether any zero-reversal :INT class K1 in SUB's bank pairs with a second :INT class K2
satisfying the tied-edge :ORD fiber, yielding (ORDER_BY XS (LAMBDA (ELEM) (TUPLE K1 K2)))."
  (let* ((bank (problem-bank sub))
         (ints (and bank (loop for c across (bank-all bank)
                               when (and (eq :int (cls-type c)) (<= (cls-size c) 4d0)
                                         (values-only-p (cls-col c)) (non-constant-col-p (cls-col c)))
                                 collect c)))
         (n-ints (length ints)))
    (when (and (>= n-ints 2) (<= n-ints 96))
      (dolist (c1 ints)
        (multiple-value-bind (ok tied resolved has-strict) (fiber-order-tie-edges ofib (cls-col c1))
          (when (and ok has-strict (plusp resolved))
            (let ((tfib (make-relational-fiber (fiber-space ofib) :int :orders tied)))
              (unless (fiber-empty-p tfib)
                (dolist (c2 ints)
                  (unless (eq c1 c2)
                    (when (fiber-admits-col-p tfib (cls-col c2))
                      (let ((cand (app 'order_by xs (lam (list elem) (app 'tuple (cls-term c1) (cls-term c2))))))
                        (when (null (first-failing-requirement-row p cand))
                          (offer p cand :place (max 2 (+ (place sub) (cls-id c1) (cls-id c2))))
                          (return-from try-order-by-lex-tiebreak t))))))))))))))

(defun order-by-route (p leaf pos-sp home elem-col ofib)
  "(order_by xs (lambda (v) ?key)) over 1D :ORD fiber OFIB on POS-SP, with lexicographic tie-breaking."
  (destructuring-bind (xs . column) leaf
    (declare (ignore column))
    (let* ((elem (bound-var (problem-depth p) (second (term-type xs))))
           (slot (hole '?key :int))
           (sub nil)
           (last-tie-done 0d0)
           (overhead (+ (price 'order_by) (term-size xs))))
      (make-route
       :name :order-by
       :cost (lambda () (if sub (problem-next-cost sub) (problem-n p)))
       :bound (lambda () (+ overhead (if sub (problem-lower-bound sub) 1)))
       :targetless (constantly nil)
       :step
       (lambda (budget)
         (block step
           (unless sub
             (setf sub
                   (make-problem
                    :label "order-key" :space pos-sp :type :int :owner p :fiber ofib
                    :leaves (cons (cons elem elem-col) (pulled-leaves home (problem-leaves p)))
                    :bound (pulled-leaves home (problem-bound p))
                    :depth (1+ (problem-depth p)) :hole slot :rows (requirement-rows p)
                    :reader #'reader-by-term
                    :requirement (pull-back p (app 'order_by xs (lam (list elem) slot)))
                    :home home)))
           (step-problem sub budget)
           (when (problem-solution sub)
             (offer p (app 'order_by xs (lam (list elem) (problem-solution sub))) :place (place sub))
             (return-from step :exhausted))
           (let ((done (and (problem-bank sub) (bank-done (problem-bank sub)))))
             (when (and (active-p p) (not (closed-p sub)) done (>= done 2d0) (<= done 4d0)
                        (> done last-tie-done))
               (setf last-tie-done done)
               (when (try-order-by-lex-tiebreak p xs elem sub ofib)
                 (return-from step :exhausted))))
           (if (or (not (active-p p)) (closed-p sub)) :exhausted :working)))))))

;;; --- the index row: (at xs ?j) ---

(defun make-forward-index-problem (p xs slot fib)
  (mark-problem-cardinal-hole
   (make-problem
    :label "index" :space (problem-space p) :leaves (problem-leaves p) :type :int :owner p
    :depth (problem-depth p) :bound (problem-bound p)
    :fiber (and *use-determined* fib (not (fiber-singleton-p fib)) fib)
    :hole slot :rows (requirement-rows p) :requirement (pull-back p (app 'at xs slot)))))

(defun index-route (p leaf &optional precomputed-wanted precomputed-fiber)
  "(at xs ?j) for the sequence leaf XS, taking its determined wanted column and candidate fiber
from INDEX-FIBER (store.lisp §6.2 P3)."
  (destructuring-bind (xs . column) leaf
    (let ((slot (hole '?j :int)))
      (sub-route
       :index p (+ (price 'at) (term-size xs))
       (lambda ()
         (multiple-value-bind (wanted fib)
             (if precomputed-wanted
                 (values precomputed-wanted precomputed-fiber)
                 (multiple-value-bind (ok w counts f) (index-fiber (problem-space p) (problem-target p) column)
                   (declare (ignore counts))
                   (values (and ok w) (and ok f))))
           (or (and *use-determined* wanted
                    (mark-problem-cardinal-hole
                     (supported-determined-problem
                      (problem-space p) wanted (problem-leaves p) (problem-bound p)
                      :label "index, determined" :type :int :depth (problem-depth p)
                      :hole slot :construct (pull-back p (app 'at xs slot)))))
               (make-forward-index-problem p xs slot fib))))
       (lambda (sub)
         (let ((term (app 'at xs (problem-solution sub))))
           (if (problem-target sub)
               (offer-determined p sub (problem-space p) term
                                 (lambda () (make-forward-index-problem p xs slot precomputed-fiber)) :strict t)
               (offer p term :strict t :place (place sub)))))))))

;;; --- the scan row ---

(defun make-scan-step-problem (p xs column acc x)
  (let ((target (problem-target p)) (space (problem-space p)) (depth (problem-depth p)))
    (multiple-value-bind (positions home index)
        (explode space (map 'simple-vector #'length target) :name :positions)
      (multiple-value-bind (later back)
          (subspace positions (map 'simple-vector #'plusp index) :name :later-positions)
        (let* ((outputs (reindex home target))
               (inputs (reindex home column))
               (step-leaves (list* (cons acc (reindex back (element-column outputs index -1)))
                                   (cons x (reindex back (element-column inputs index)))
                                   (pulled-leaves back (pulled-leaves home (problem-leaves p)))))
               (step-bound (pulled-leaves back (pulled-leaves home (problem-bound p))))
               (step-target (reindex back (element-column outputs index))))
          (when (plusp (space-n later))
            (charge (search-ledger *search*) :dependency (* 2 (space-n later)))
            (when (= 1 (nth-value 1 (dependency step-target
                                                (mapcar #'cdr (append step-leaves step-bound))
                                                (space-n later))))
              (mark-problem-cat-ports
               (make-problem
                :label "step" :space later :type (term-type acc) :depth (+ 2 depth)
                :hole (hole '?step (term-type acc))
                :construct (pull-back p (app 'scan (hole '?start (term-type acc))
                                             (lam (list acc x) (hole '?step (term-type acc))) xs))
                :leaves step-leaves :bound step-bound :target step-target)
               (append (and (seq-int-carrier-p (problem-type p)) (list acc))
                       (and (pure-term-cat-p xs) (list x)))))))))))

(defun make-scan-start-problem (p xs acc x step-term)
  (let* ((target (problem-target p))
         (rows (loop for r below (problem-n p) when (plusp (length (svref target r))) collect r))
         (slot (hole '?start (term-type acc))))
    (make-problem
     :label "start" :space (problem-space p) :leaves (problem-leaves p)
     :type (term-type acc) :depth (problem-depth p) :bound (problem-bound p)
     :baseline (column-bits (map 'simple-vector (lambda (r) (svref (svref target r) 0)) rows)
                            (term-type acc))
     :hole slot :rows (requirement-rows p)
     :requirement (pull-back p (app 'scan slot (lam (list acc x) step-term) xs)))))

(defun scan-route (p leaf)
  "(scan ?init (lambda (acc x) ?step) xs) for the sequence leaf XS, which is as long as the output
on every row."
  (destructuring-bind (xs . column) leaf
    (let* ((depth (problem-depth p))
           (acc (bound-var depth (second (problem-type p))))
           (x (bound-var (1+ depth) (second (term-type xs))))
           (step-sol nil) (step-ev 0))
      (sub-route
       :scan p (+ (price 'scan) (term-size xs) 1)
       (lambda () (make-scan-step-problem p xs column acc x))
       (lambda (sub)
         (if (null step-sol)
             (progn (setf step-sol (problem-solution sub) step-ev (or (problem-evidence sub) 0))
                    (make-scan-start-problem p xs acc x step-sol))
             (progn (offer p (app 'scan (problem-solution sub) (lam (list acc x) step-sol) xs)
                           :evidence (+ step-ev (- (problem-baseline sub) (+ 1 (log2 (problem-tries sub))))))
                    nil)))))))

;;; --- the fold row (plan section 7.3 case 4; claim_c_audit.md section 6 Step 4) ---

(defun probe-values (type target-value row-values)
  "Values of TYPE on which to try a step function's accumulator: boundary sentinels and row values."
  (case (type-kind type)
    (:bool (list nil t))
    (:int (let ((seen '()))
            (dolist (v (append (list 0 1 -1 2) (list target-value) row-values))
              (when (integerp v) (pushnew v seen)))
            (let ((sorted (sort seen #'<)))
              (subseq sorted 0 (min 8 (length sorted))))))
    (:gf (let ((m (second type)) (seen '()))
           (dolist (v (append (list 0 1 (1- (second type))) (list target-value) row-values))
             (when (and (integerp v) (< -1 v m)) (pushnew v seen)))
           (let ((sorted (sort seen #'<)))
             (subseq sorted 0 (min 8 (length sorted))))))
    ((:seq :tuple)
     (let ((seen '()))
       (dolist (v (append (list target-value)
                          row-values
                          (list (boundary-probe-cell 'acc type 0)
                                (boundary-probe-cell 'acc type 1))))
         (unless (status-p v) (pushnew v seen :test #'cell=)))
       (let ((rev (nreverse seen)))
         (subseq rev 0 (min 4 (length rev))))))
    (t nil)))

(defun make-probe-grid-fold (p xs column acc x)
  "Target-less probe-grid FOLD subproblem (prefix folds go via Stage-0 :PRELUDE fold_map)."
  (let* ((target (problem-target p)) (space (problem-space p)) (n (problem-n p))
         (type (problem-type p)) (depth (problem-depth p)) (bank (ensure-bank p))
         (probes (coerce (loop for r below n
                               collect (coerce (probe-values type (svref target r)
                                                             (loop for (ltm . col) in (problem-leaves p)
                                                                   when (equal type (term-type ltm))
                                                                     collect (svref col r)))
                                               'simple-vector))
                         'simple-vector))
         (starts (loop for c across (bank-all bank)
                       when (= 1 (cls-size c)) when (equal type (cls-type c))
                       when (or (null *vocabulary*) (null target)
                                (every (lambda (s y v) (or (plusp (length s)) (none-p y) (cell= v y)))
                                       column target (cls-col c)))
                         collect (cls-term c))))
    (when (or (null starts) (zerop n) (zerop (length (svref probes 0))))
      (return-from make-probe-grid-fold nil))
    (multiple-value-bind (positions home index-column) (explode space (map 'simple-vector #'length column))
      (let ((elements (element-column (reindex home column) index-column))
            (probes-at-position (reindex home probes)))
        (multiple-value-bind (grid position probe-index)
            (explode positions (map 'simple-vector #'length probes-at-position) :name :probe)
          (when (zerop (space-n grid)) (return-from make-probe-grid-fold nil))
          (let* ((slot (hole '?step type)) (init (hole '?init type))
                 (requirement (pull-back p (app 'fold init (lam (list acc x) slot) xs)))
                 (acc-col (map 'simple-vector #'svref (reindex position probes-at-position) probe-index))
                 (s0-cls (and target (null (cdr starts))
                              (find (first starts) (bank-all bank) :key #'cls-term :test #'eq)))
                 (fex (and s0-cls
                           (map 'simple-vector
                                (lambda (pos a)
                                  (let ((r (svref home pos)))
                                    (if (and (= 1 (length (svref column r))) (cell= a (svref (cls-col s0-cls) r)))
                                        (svref target r) *none*)))
                                position acc-col))))
            (mark-problem-cat-ports
             (make-problem
              :label "step" :space grid :type type :depth (+ 2 depth) :owner p
              :fiber (and fex (make-relational-fiber grid type :exact fex))
              :home (reindex position home)
              :leaves (list* (cons acc acc-col) (cons x (reindex position elements))
                             (pulled-leaves position (pulled-leaves home (problem-leaves p))))
              :hole slot :rows (requirement-rows p) :reader #'reader-by-term :requirement requirement
              :variants (loop for start in starts
                              collect (cons start (substitute-term requirement (list (cons init start))))))
             (append (and (seq-int-carrier-p type) (list acc))
                     (and (pure-term-cat-p xs) (list x))))))))))

(defun seq-prefix-step-p (sa sb)
  "True when sequence SB equals SA ++ [v] for a single appended element v."
  (and (simple-vector-p sa) (simple-vector-p sb)
       (= (length sb) (1+ (length sa)))
       (null (mismatch sa sb :end2 (length sa) :test #'cell=))))

(defun fold-prefix-pairs (p xs column)
  "Find row pairs (RA . RB) where XS[RB] = XS[RA] ++ [v] and all other leaves/bound vars agree."
  (let ((target (problem-target p)) (n (problem-n p))
        (others (append (remove xs (problem-leaves p) :key #'car :test #'eq) (problem-bound p))))
    (when (and target (>= n 2) (values-only-p target))
      (loop for ra below n nconc
            (loop for rb below n
                  when (and (seq-prefix-step-p (svref column ra) (svref column rb))
                            (every (lambda (lf) (cell= (svref (cdr lf) ra) (svref (cdr lf) rb))) others))
                    collect (cons ra rb))))))

(defun slice-leaves-by-pairs (leaves pairs &optional skip)
  (loop for (ltm . col) in leaves
        unless (and skip (eq ltm skip))
          collect (cons ltm (map 'simple-vector (lambda (pr) (svref col (cdr pr))) pairs))))

(defun make-prefix-fold-step (p xs column acc x pairs)
  "When training rows witness >=2 functionally determined 1-step prefix transitions XS_b = XS_a ++ [v],
build a targeted STEP subproblem (ACC=Y_a, X=v, other-leaves) -> Y_b supporting early comparison,
decode, inverses, and split-route conditionals (P4)."
  (let* ((m (length pairs)) (target (problem-target p)) (type (problem-type p))
         (sp (make-space m :name :fold-prefix))
         (acc-col (map 'simple-vector (lambda (pr) (svref target (car pr))) pairs))
         (x-col (map 'simple-vector
                     (lambda (pr)
                       (let ((sb (svref column (cdr pr)))) (svref sb (1- (length sb)))))
                     pairs))
         (ptarg (map 'simple-vector (lambda (pr) (svref target (cdr pr))) pairs))
         (leaves (list* (cons acc acc-col) (cons x x-col)
                        (slice-leaves-by-pairs (problem-leaves p) pairs xs)))
         (bound (slice-leaves-by-pairs (problem-bound p) pairs))
         (all-cols (mapcar #'cdr (append leaves bound)))
         (dep (nth-value 1 (dependency ptarg all-cols m))))
    (charge (search-ledger *search*) :dependency (* m (1+ (length all-cols))))
    (when (= dep 1)
      (mark-problem-cat-ports
       (make-problem
        :label "step" :space sp :type type :depth (+ 2 (problem-depth p))
        :hole (hole '?step type)
        :construct (pull-back p (app 'fold (hole '?init type) (lam (list acc x) (hole '?step type)) xs))
        :leaves leaves :bound bound :target ptarg)
       (append (and (seq-int-carrier-p type) (list acc))
               (and (pure-term-cat-p xs) (list x)))))))

(defun fold-prefix-inits (p xs column type)
  "Candidate ?INIT terms to pair with a prefix-supervised FOLD step, verified against all rows of P."
  (let* ((target (problem-target p)) (bank (ensure-bank p))
         (z-row (and target (position-if (lambda (s) (and (simple-vector-p s) (zerop (length s)))) column)))
         (cands (and z-row (not (status-p (svref target z-row)))
                     (list (const (svref target z-row) type)))))
    (loop for c across (bank-all bank)
          when (and (= 1 (cls-size c)) (equal type (cls-type c)))
            do (pushnew (cls-term c) cands :test #'eq))
    (when (and (equal type (second (term-type xs)))
               (every (lambda (s) (and (simple-vector-p s) (plusp (length s)))) column))
      (pushnew (app 'at xs (const 0 :int)) cands :test #'eq))
    (nreverse cands)))

(defun fold-prefix-route (p leaf pairs)
  "Targeted FOLD route supervised by passive prefix pairs XS_b = XS_a ++ [v] => step(Y_a, v) = Y_b."
  (destructuring-bind (xs . column) leaf
    (let* ((type (problem-type p)) (depth (problem-depth p))
           (acc (bound-var depth type)) (x (bound-var (1+ depth) (second (term-type xs)))))
      (sub-route
       :fold p (+ (price 'fold) (term-size xs) 1)
       (lambda () (make-prefix-fold-step p xs column acc x pairs))
       (lambda (sub)
         (let* ((step-tm (problem-solution sub))
                (hit (loop for init in (fold-prefix-inits p xs column type)
                           for cand = (app 'fold init (lam (list acc x) step-tm) xs)
                           when (satisfies-p p cand) return cand)))
           (when hit (offer p hit :evidence (problem-evidence sub)))
           nil))))))

(defun fold-route (p leaf)
  "(fold ?init (lambda (acc x) ?step) xs) for the sequence leaf XS."
  (destructuring-bind (xs . column) leaf
    (let* ((depth (problem-depth p)) (type (problem-type p))
           (acc (bound-var depth type)) (x (bound-var (1+ depth) (second (term-type xs)))))
      (sub-route
       :fold p (+ (price 'fold) (term-size xs) 1)
       (lambda () (make-probe-grid-fold p xs column acc x))
       (lambda (sub)
         (offer p (app 'fold (problem-witness sub) (lam (list acc x) (problem-solution sub)) xs)
                :place (place sub))
         nil)
       nil (constantly t)))))

;;; --- the aggregate row ---

(defun unary-pullback-target-mask (op target &optional counts)
  "Coarse VBUNDLE preimage bitmask vector for unary OP against TARGET, or NIL (§4.5 Step 4b)."
  (let ((vb (and *vocabulary* (vocabulary-vbundle *vocabulary*))))
    (when (and vb (fboundp 'kw-nondegenerate-vbundle-p) (funcall 'kw-nondegenerate-vbundle-p vb)
               (fboundp 'kw-unary-preimage-masks))
      (funcall 'kw-unary-preimage-masks vb op target counts))))

(defun lookup-unary-op-fiber (name arg-type)
  (when *use-symmetry*
    (find-if (lambda (f)
               (and (eq name (op-fiber-op f))
                    (equal (list arg-type) (op-fiber-arg-types f))))
             (sym-catalog-fibers (scope-sym-catalog)))))

(defun aggregate-preimage-status (name elem-type counts target)
  "Check whether (:AGGREGATE NAME) over TABULATE lengths COUNTS can reach TARGET (§4.5 Step 4b, §7.1)."
  (let ((op (find-op name (list (seq-of elem-type)) nil))
        (fb (lookup-unary-op-fiber name (seq-of elem-type))))
    (unless op (return-from aggregate-preimage-status :impossible))
    (when (find 0 counts)
      (let* ((*spent* 0) (*fuel* 10000) (out (funcall (op-fn op) #())))
        (if *search* (charge (search-ledger *search*) :compare (1+ *spent*)))
        (when (loop for c across counts for y across target thereis (and (eql 0 c) (not (cell= out y))))
          (return-from aggregate-preimage-status :impossible))))
    (cond ((and fb (op-fiber-nonneg-out-p fb)
                (some (lambda (y) (and (integerp y) (minusp y))) target))
           :defer)
          ((and *vocabulary* (nth-value 1 (unary-pullback-target-mask op target counts)))
           :defer)
          (t :ok))))

(defun aggregate-functions (element-type result-type)
  "The library functions in scope that take one sequence of ELEMENT-TYPE to RESULT-TYPE,
excluding reflected subterms/replay wrappers (§4.2 Stage 1, Exp 3B)."
  (loop for name in *library*
        for e = (gethash name (kernel-library-entries *kernel*))
        for op = (and (or (null e) (not (eq :reflected (entry-note e))))
                      (find-op name (list (seq-of element-type)) nil))
        when op when (equal result-type (op-res op))
          collect name))

(defun aggregate-route (p name count-term count-column &optional unnest (ways 1) preimage-deferred (elem-type :int))
  "(NAME (tabulate COUNT (lambda (i) ?e))): ?e is not observed, so each element class on the
space of COUNT positions is collected, given to the library function NAME, and compared.
PREIMAGE-DEFERRED marks routes whose coarse verb-table preimage is empty on some row (§4.5 Step 4b)."
  (let ((space (problem-space p)) (index (bound-var (problem-depth p) :int)))
    (sub-route
     (list :aggregate name) p (+ (price name) (price 'tabulate) (term-size count-term))
     (lambda ()
       (when (and (every #'integerp count-column) (notany #'minusp count-column)
                  (plusp (reduce #'+ count-column)))
         (multiple-value-bind (positions home index-column)
             (if unnest (funcall unnest) (explode space count-column))
           (let ((slot (hole '?e elem-type)))
             (make-problem
              :label "element" :space positions :type elem-type :owner p :ways ways
              :home home
              :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
              :depth (1+ (problem-depth p))
              :hole slot :rows (requirement-rows p)
              :reader (reader-under index (position-starts count-column))
              :requirement (pull-back p (app name (app 'tabulate count-term
                                                       (lam (list index) slot)))))))))
     (lambda (sub)
       (offer p (app name (app 'tabulate count-term (lam (list index) (problem-solution sub))))
              :place (place sub)))
     nil (if preimage-deferred (constantly :preimage-refuted) (constantly t)))))

;;; --- the tuple row ---

(defun tuple-route (p)
  "(tuple ?s0 ?s1): one requirement for each slot."
  (let* ((target (problem-target p)) (types (rest (problem-type p)))
         (slots (loop for type in types for k from 0
                      collect (hole (intern (format nil "?S~d" k) '#:lisploop2) type)))
         (construct (pull-back p (apply #'app 'tuple slots)))
         (parts (loop for type in types for slot in slots for k from 0
                      collect (make-problem :label (format nil "slot ~d" k)
                                            :space (problem-space p) :leaves (problem-leaves p)
                                            :bound (problem-bound p)
                                            :type type :depth (problem-depth p)
                                            :hole slot :construct construct
                                            :target (map 'simple-vector (lambda (v) (nth k v)) target)))))
    (make-route
     :name :tuple
     :cost (lambda ()
             (let ((open (remove-if #'closed-p parts)))
               (if open (reduce #'min (mapcar #'problem-next-cost open)) 1)))
     :bound (lambda () (+ (price 'tuple) (reduce #'+ (mapcar #'problem-lower-bound parts))))
     :step
     (lambda (budget)
       (let ((open (remove-if #'closed-p parts)))
         (when open
           (step-problem (first (sort (copy-list open) #'< :key #'problem-next-cost)) budget))
         (cond ((every #'problem-solution parts)
                (offer p (apply #'app 'tuple (mapcar #'problem-solution parts))
                       :evidence (reduce #'+ (mapcar (lambda (q) (or (problem-evidence q) 0)) parts)))
                :exhausted)
               ;; A slot without an answer ends this route and no other: P's leaf route goes
               ;; on. A slot that the evidence rule closed stays on record among the problems of the search,
               ;; where the task's verdict reads it once every route of the root has ended.
               ((some (lambda (part) (and (closed-p part) (not (problem-solution part)))) parts)
                :exhausted)
               (t :working)))))))

;;; --- Unified chart-route & reflected readings (claim_c_reflection_plan.md §5 Phase 2.1 & 3; claim_c_audit.md §4, §6 Step 3) ---

(defun place-name (k) (intern (format nil "$~d" k) '#:lisploop2))
(defun place-var (k type) (var (place-name k) type))

(defun place-var-p (v)
  "True when V is a parameter-anonymized placeholder variable ($0, $1, ...)."
  (and (term-p v) (eq :var (term-kind v))
       (let ((s (symbol-name (term-head v))))
         (and (plusp (length s)) (char= #\$ (char s 0))))))

(defun leaf-plus-default-candidates (pat leaves used allow-defaults n)
  (let ((dtypes (and allow-defaults
                     (cond ((member pat '(:int :bool)) (list pat))
                           ((numeric-type-variable-p pat) '(:int))
                           ((type-variable-p pat) '(:int :bool))))))
    (nconc (mapcan (lambda (lf)
                     (unless (or (member lf used :test #'eq)
                                 (eq :fail (match-type pat (term-type (car lf)) nil)))
                       (list (list (car lf) (cdr lf) (term-type (car lf)) lf))))
                   leaves)
           (mapcar (lambda (dtp) (list nil (make-array n :initial-element (if (eq dtp :int) 1 t)) dtp nil))
                   dtypes))))

(defun match-typed-leaves (ptypes leaves bindings used allow-defaults n cap &optional extra-fn chosen)
  "Return up to CAP (ITEMS . BINDINGS) pairs where ITEMS is ((VAR-OR-NIL COL . TYPE) ...) matching PTYPES."
  (when (null ptypes) (return-from match-typed-leaves (list (cons (reverse chosen) bindings))))
  (let* ((pat (partial-substitute (first ptypes) bindings))
         (cands (nconc (leaf-plus-default-candidates pat leaves used allow-defaults n)
                       (and extra-fn (funcall extra-fn pat chosen))))
         (all (mapcan (lambda (cand)
                        (destructuring-bind (v col tp lf) cand
                          (let ((nb (match-type pat tp bindings)))
                            (unless (eq nb :fail)
                              (match-typed-leaves (rest ptypes) leaves nb (if lf (cons lf used) used)
                                                  allow-defaults n cap extra-fn (cons (list* v col tp) chosen))))))
                      cands)))
    (subseq all 0 (min cap (length all)))))

(defun dedup-chart-classes (classes)
  "Deduplicate chart classes by (type, col-hash, col=), keeping the smallest AST representative
without mutating input CLS structs shared across callers."
  (let ((table (make-hash-table)) (kept '()))
    (dolist (c classes (nreverse kept))
      (let* (( copy (%make-cls :col (cls-col c) :type (cls-type c) :size (cls-size c) :term (cls-term c)))
             (h (col-hash (cls-col copy)))
             (hit (find-if (lambda (old) (and (equal (cls-type copy) (cls-type old))
                                              (col= (cls-col copy) (cls-col old))))
                           (gethash h table))))
        (cond ((null hit)
               (push copy (gethash h table))
               (push copy kept))
              ((< (term-size (cls-term copy)) (term-size (cls-term hit)))
               (setf (cls-term hit) (cls-term copy))))))))

(defun non-constant-col-p (col)
  (and (values-only-p col) (plusp (length col)) (position (svref col 0) col :test-not #'cell=) t))

(defun chart-groups-compressed-p (groups count n mode)
  "Group-count compression gate per chart MODE before checking DEPENDENCY."
  (and (< count n)
       (ecase mode
         (:base (min-group-size>=2-p groups count))
         (:reading (if (>= n 24) (<= (* 2 count) n) (min-group-size>=2-p groups count)))
         (:reading-triple (<= (* 3 count) n))
         (:bottleneck (and (<= (* 2 count) n)
                           (>= (- n count) 4)
                           (or (>= (- n count) 16) (min-group-size>=2-p groups count)))))))

(defun record-chart-conflicts (p groups count n)
  "Emit up to 8 witness conflict pairs (R0 . R) onto (PROBLEM-FIBER P) when a compressing near-chart
achieves >= 1/2 determination share yet collides on rows with distinct TARGET values (§7.1 #1, P3)."
  (let ((fib (problem-fiber p)) (target (problem-target p)))
    (unless (and fib target (< (length (fiber-conflicts fib)) 8))
      (return-from record-chart-conflicts nil))
    (let ((rep (make-array count :initial-element nil)))
      (loop for r below n while (< (length (fiber-conflicts fib)) 8)
            for g = (svref groups r) and yr = (svref target r)
            for r0 = (svref rep g) do
              (cond ((null r0) (setf (svref rep g) r))
                    ((not (cell= (svref target r0) yr))
                     (let ((bb (ensure-blackboard p)))
                       (if bb
                           (progn
                             (bb-publish-conflict bb (problem-space p) (vector r0 r) :all-equal
                                                  :owner p)
                             (bb-sync-problem-conflicts! bb p))
                           (pushnew (canon-fiber-conflict (cons r0 r))
                                    (fiber-conflicts fib) :test #'equalp)))))))))

;;; --- Stage 4: Behavioral RUN-EXPERIMENT + shallow base-bank novelty scope guards on :PROBLEMS (§5.3) ---

(declaim (ftype function problem-signature kw-wake-sleeping-ops advance))

(defun ensure-root-base-bank (root ledger)
  (let ((hit (assoc :base-bank (problem-guards root) :test #'eq)))
    (if hit
        (cdr hit)
        (let* ((btypes (remove-duplicates
                        (append (collect-type-parts (problem-type root))
                                (mapcan (lambda (lf) (collect-type-parts (term-type (car lf)))) (problem-leaves root))
                                '(:int :bool))
                        :test #'equal :from-end t))
               (ops (intersection '(+ - length at) *grammar* :test #'eq))
               (bank (make-bank (problem-space root) ops :types (remove-if #'fn-type-p btypes)))
               (use-led (or ledger (make-ledger))))
          (loop for (tm . col) in (problem-leaves root)
                when (values-only-p col) do (stage-or-enter-bank-leaf bank (term-size tm) tm col))
          (add-constant bank 0 :int) (add-constant bank 1 :int)
          (add-constant bank nil :bool) (add-constant bank t :bool)
          (raw-enumerate bank 4 use-led 400)
          (cdar (push (cons :base-bank bank) (problem-guards root)))))))

(defun col-novel-over-base-p (out res-type root ledger)
  (let ((n (length out)) (min-d (length out)))
    (loop for c across (bank-all (ensure-root-base-bank root ledger))
          when (equal res-type (cls-type c))
            do (setf min-d (min min-d (loop for x across out for y across (cls-col c) count (not (cell= x y))))))
    (and (>= (* 3 min-d) n)
         (or (not (seq-type-p res-type))
             (some (lambda (v) (and (simple-vector-p v) (non-constant-col-p v))) out))
         t)))

(defun match-entry-probe-cols (root ptypes n &optional allow-defaults)
  (let ((hit (first (match-typed-leaves ptypes (remove-if-not #'values-only-p (problem-leaves root) :key #'cdr)
                                        nil nil allow-defaults n 1))))
    (when hit (values (mapcar #'second (car hit)) (mapcar #'cddr (car hit))))))

(defun sentinel-probe-fnval (ftype)
  (let ((ret (third ftype)))
    (when (member (type-kind ret) '(:int :bool :gf))
      (let ((val (case (type-kind ret) (:int 2) (:bool t) (:gf (min 1 (1- (second ret)))))))
        (make-fnval (list :probe ftype) (length (second ftype))
                    (lambda (&rest xs) (declare (ignore xs)) val))))))

(defun build-hof-probe-call (root entry n)
  (multiple-value-bind (fsym ftype dspecs fspecs) (hof-entry-spec entry)
    (declare (ignore ftype))
    (multiple-value-bind (dcols dtypes) (and fsym (match-entry-probe-cols root (mapcar #'second dspecs) n))
      (let ((db0 (if dcols (match-type (mapcar #'second dspecs) dtypes nil) :fail)))
        (when (eq db0 :fail) (return-from build-hof-probe-call nil))
        (let* ((rb (match-type (entry-returns entry) (problem-type root) db0))
               (db (if (eq rb :fail) db0 rb))
               (ptypes (mapcar (lambda (sp) (default-vocab-type (partial-substitute (second sp) db)))
                               (entry-params entry)))
               (di -1)
               (cols (loop for (ps) in (entry-params entry) for pt in ptypes
                           collect (if (assoc ps fspecs :test #'eq)
                                       (make-array n :initial-element
                                                   (or (sentinel-probe-fnval pt)
                                                       (return-from build-hof-probe-call nil)))
                                       (nth (incf di) dcols)))))
          (values (find-op (entry-name entry) ptypes nil) cols))))))

(defun resolve-entry-probe-call (root entry n)
  (if (eq :hof (entry-origin entry))
      (build-hof-probe-call root entry n)
      (let* ((ptypes (mapcar #'second (entry-params entry)))
             (allow-def (not (and (cdr ptypes) (member :int ptypes :test #'eq)))))
        (multiple-value-bind (cs cts) (match-entry-probe-cols root ptypes n allow-def)
          (values (and cs (find-op (entry-name entry) cts nil)) cs)))))

(defun same-nondiscrete-scalar-kernel-p (out res-type root n)
  (when (and (>= n 6) (scalar-reading-type-p res-type) (values-only-p out))
    (multiple-value-bind (og oc) (group-rows (list out) n)
      (and (< oc n)
           (some (lambda (lf)
                   (and (scalar-reading-type-p (term-type (car lf)))
                        (values-only-p (cdr lf))
                        (equalp og (group-rows (list (cdr lf)) n))))
                 (problem-leaves root))))))

(defun vocab-outer-preimage-compatible-p (op tgt tp)
  (let ((vb (and *vocabulary* op (= 1 (op-arity op)) (equal (op-res op) tp)
                 tgt (values-only-p tgt) (fboundp 'kw-unary-preimage-masks)
                 (vocabulary-vbundle *vocabulary*))))
    (and vb (multiple-value-bind (masks empty) (funcall 'kw-unary-preimage-masks vb op tgt)
              (and masks (not empty))))))

(defun eval-entry-probe-on-root (root entry ledger)
  "Probe ENTRY on ROOT via 400-cell RUN-EXPERIMENT, returning (VALUES DEFINED-P NONCONST-P NOVEL-P OP) (§5.3)."
  (let ((n (problem-n root)))
    (multiple-value-bind (op acols) (and (plusp n) (resolve-entry-probe-call root entry n))
      (unless op (return-from eval-entry-probe-on-root nil))
      (let* ((leaves (loop for c in acols for k from 0 collect (cons k c)))
             (out (bb-ask-experiment (ensure-blackboard root) op (problem-space root) leaves
                                     :fuel 400 :ledger ledger :charge-tag :label :persist nil)))
        (when (>= (* 2 (count-if-not #'status-p out)) n)
          (let ((nc (non-constant-col-p (remove-if #'status-p out))))
            (values t nc
                    (and nc (not (same-nondiscrete-scalar-kernel-p out (op-res op) root n))
                         (col-novel-over-base-p out (op-res op) root ledger))
                    op)))))))

(defun seq-col-quotient-compressed-p (slf)
  (let ((etp (and slf (second (term-type (car slf))))))
    (unless (and slf (not (eq :bool etp))) (return-from seq-col-quotient-compressed-p nil))
    (let ((free 0) (coll 0) (parts '()))
      (loop for s across (cdr slf) when (simple-vector-p s) do
        (push s parts)
        (when (> (length s) 1)
          (incf free (1- (length s)))
          (incf coll (- (length s) (nth-value 1 (group-rows (list s) (length s)))))))
      (or (and (>= free 4) (>= (* 2 coll) free))
          (let* ((flat (apply #'concatenate 'simple-vector (nreverse parts))) (nf (length flat)))
            (and (>= nf 6)
                 (>= (* 3 (reduce #'max (column-named 'count (nth-value 1 (tally (list (cons (var 'e etp) flat)) '() nf)))
                                  :initial-value 0))
                     nf)))))))

(defun collect-value-atoms (val acc)
  (cond ((status-p val) acc)
        ((simple-vector-p val) (loop for e across val do (setf acc (collect-value-atoms e acc))) acc)
        ((consp val) (dolist (e val acc) (setf acc (collect-value-atoms e acc))))
        (t (cons val acc))))

(defun seq-len-relation-flags (tgt s0 seq-ret-p)
  (unless (and s0 tgt seq-ret-p (values-only-p tgt))
    (return-from seq-len-relation-flags (values nil nil nil)))
  (let ((le t) (ge t) (lt nil) (gt nil))
    (loop for y across tgt for x across s0
          for ly = (length y) and lx = (length x) do
            (if (< ly lx) (setf lt t ge nil))
            (if (> ly lx) (setf gt t le nil)))
    (values (and le ge) (and le lt) (and ge gt))))

(defun target-sparse-edit-p (tgt tp leaves)
  "True when some matching-type input leaf agrees elementwise with TGT on >= 1/2 of cells (while != TGT)."
  (when (and tgt (values-only-p tgt))
    (some (lambda (lf)
            (let ((col (cdr lf)))
              (and (equal tp (term-type (car lf))) (values-only-p col) (not (col= tgt col))
                   (let ((same 0) (tot 0))
                     (if (seq-type-p tp)
                         (loop for y across tgt for x across col do
                           (incf tot (max (length y) (length x)))
                           (loop for ey across y for ex across x when (cell= ey ex) do (incf same)))
                         (loop for y across tgt for x across col do
                           (incf tot) (if (cell= y x) (incf same))))
                     (and (plusp tot) (>= (* 2 same) tot))))))
          leaves)))

(defun target-support-subset-p (tgt leaves)
  "True when every non-{0,1,T,NIL} atomic output cell on row R appears in row R's clean inputs."
  (let ((clean (and tgt (values-only-p tgt) (plusp (length tgt))
                    (remove-if-not (lambda (lf) (values-only-p (cdr lf))) leaves))))
    (and clean
         (dotimes (r (length tgt) t)
           (let ((in-atoms '()))
             (dolist (lf clean) (setf in-atoms (collect-value-atoms (svref (cdr lf) r) in-atoms)))
             (dolist (ya (collect-value-atoms (svref tgt r) '()))
               (unless (or (member ya '(0 1 nil t) :test #'equal) (member ya in-atoms :test #'cell=))
                 (return-from target-support-subset-p nil))))))))

(defun problem-domain-laws-p (root entry)
  "True when ROOT's actual input (and target) columns satisfy every applicable kernel-synthesized
:DATASET-LAWS & :DATASET-IO-LAWS equation of ENTRY's provenance dataset in KERNEL-INSTANCES,
evaluated strictly on ROOT's data with zero nominal dataset-name shortcutting (IRAE.md §14.7)."
  (let ((eds (and entry (entry-dataset entry))))
    (when (null eds) (return-from problem-domain-laws-p t))
    (let* ((leaves (problem-leaves root))
           (pvars (mapcar #'car leaves))
           (io-laws (dataset-io-laws eds (mapcar #'term-type pvars) (problem-type root))))
      (and (every (lambda (lf)
                    (let* ((tp (term-type (car lf))) (col (cdr lf))
                           (laws (and (values-only-p col) (dataset-input-laws eds tp))))
                      (or (null laws) (dataset-laws-hold-on-col-p laws tp col))))
                  leaves)
           (or (null io-laws)
               (dataset-io-laws-hold-on-leaves-p
                io-laws pvars leaves
                (and (problem-target root) (values-only-p (problem-target root))
                     (problem-target root))))))))

(defun problem-same-dataset-p (root entry)
  "Opaque coincidence relation: true when ENTRY is universal (no single-dataset provenance),
when ROOT coincides with ENTRY's dataset, or when ROOT is unlabelled (NIL) and does not violate
any learned :DATASET-LAWS / :DATASET-IO-LAWS of ENTRY's dataset (IRAE.md §14.7)."
  (let ((eds (and entry (entry-dataset entry)))
        (rds (problem-dataset root)))
    (or (null eds)
        (eq eds rds)
        (and (null rds) (problem-domain-laws-p root entry)))))

(defun problem-guard-features (root entry &optional (ledger (ledger-in-hand)))
  "18-Boolean domain-agnostic relational I/O action, residual, behavioral RUN-EXPERIMENT,
synthesized dataset-law compatibility, and coincidence fallback profile of ROOT for ENTRY
(docs/information_routing_and_experimentation.md §5.3, §14.6, §14.7)."
  (let* ((tp (problem-type root)) (tgt (problem-target root)) (leaves (problem-leaves root))
         (seqs (sequence-leaves root)) (s0 (cdar seqs)) (seq-ret (seq-type-p tp))
         (sig (problem-signature root))
         (has-sc (some (lambda (lf) (not (seq-type-p (term-type (car lf))))) leaves)))
    (multiple-value-bind (same-len len-shrinks len-grows) (seq-len-relation-flags tgt s0 seq-ret)
      (multiple-value-bind (def-p nc-p novel-p op) (eval-entry-probe-on-root root entry ledger)
        (mapcar (lambda (x) (and x t))
                (list (not (or (eq :bool tp) seq-ret (eq :tuple (type-kind tp))))
                      (eq :bool tp) seq-ret seqs (cdr seqs) has-sc
                      same-len len-shrinks len-grows
                      (target-sparse-edit-p tgt tp leaves)
                      (target-support-subset-p tgt leaves)
                      (seq-col-quotient-compressed-p (first seqs))
                      (or (logtest #x924000 sig) (vocab-outer-preimage-compatible-p op tgt tp))
                      def-p nc-p novel-p
                      (problem-domain-laws-p root entry)
                      (problem-same-dataset-p root entry)))))))

(defun bank-carrier-types (bank)
  (remove-duplicates
   (append (bank-types bank)
           (map 'list #'cls-type (bank-all bank))
           (mapcar (lambda (late) (term-type (second late))) (bank-late-leaves bank)))
   :test #'equal :from-end t))

(defun sleeping-op-wake-score (nm &optional root)
  (let ((e (gethash nm (kernel-library-entries *kernel*))))
    (if (null e)
        0d0
        (+ (float (entry-minton-utility e) 1d0)
           (if (eq :l3 (entry-tier e)) 50000d0 0d0)
           (cond ((eq 'false (entry-guard e)) -100000d0)
                 ((and root (entry-guard-fn e) (entry-admitted-on-root-p root nm)) 200000d0)
                 (t 0d0))
           (* 1000d0 (float (or (entry-evidence e) 0d0) 1d0))))))

(defun select-sleeping-ops-to-wake (bank asleep max-wake &optional root)
  (let* ((btypes (bank-carrier-types bank))
         (active (remove-if-not (lambda (nm) (op-instances (list nm) btypes)) asleep)))
    (if (or (null max-wake) (<= (length active) max-wake))
        (values active '())
        (let* ((ranked (stable-sort (copy-list active) #'>
                                    :key (lambda (nm) (sleeping-op-wake-score nm root))))
               (pick (subseq ranked 0 max-wake)))
          (values (remove-if-not (lambda (nm) (member nm pick :test #'eq)) active)
                  (remove-if (lambda (nm) (member nm pick :test #'eq)) active))))))

(defun wake-shared-sleeping-ops (shared &optional (wake-guards t) (wake-cat t) max-wake root)
  (let ((bank (shared-bank shared)))
    (multiple-value-bind (woken rem-asleep)
        (if wake-guards
            (select-sleeping-ops-to-wake bank (shared-sleeping-ops shared) max-wake root)
            (values '() (shared-sleeping-ops shared)))
      (let ((was-cat (and wake-cat (shiftf (shared-cat-defer shared) nil))))
        (when wake-guards (setf (shared-sleeping-ops shared) rem-asleep))
        (unless (or woken was-cat) (return-from wake-shared-sleeping-ops nil))
        (when (and woken *blackboard*)
          (dolist (nm woken) (pushnew nm (bb-woken-lib-ops *blackboard*) :test #'eq)))
        (let* ((n0 (bank-size bank)) (d0 (bank-done bank))
               (old-ops (copy-list (fix-operators bank)))
               (old-skip (bank-skip-candidate bank)))
          (when woken
            (setf (bank-op-names bank) (append (bank-op-names bank) woken)
                  (bank-operators bank) :unset))
          (setf (bank-done bank) 1d0
                (bank-next bank) nil
                (bank-cursor bank) nil
                (bank-staged bank) nil
                (bank-debt bank) 0
                (bank-marks bank) nil
                (bank-ranks bank) '()
                (bank-waiting bank) 0
                (bank-pass-starts bank) nil
                (shared-costs shared) '()
                (shared-pruned shared) nil
                (shared-wake-cut shared) (list d0 n0 old-ops was-cat)
                (bank-skip-op bank) nil
                (bank-skip-candidate bank)
                (lambda (op args)
                  (or (already-explored-before-wake-p shared op args)
                      (and old-skip (funcall old-skip op args)))))
          (kw-wake-sleeping-ops bank)
          t)))))

(declaim (ftype function sample-route open-root-lifting-fit-p entry-admitted-on-root-p hof-entry-spec))

(defun reopen-guarded-problem (q woken-shared ledger &optional step-limit)
  (setf (problem-coords q) :unset)
  (when (and (null (problem-solution q)) (not (eq :empty-fiber (problem-reason q))))
    (let ((woke-bank-p (member (problem-shared q) woken-shared :test #'eq))
          (was-exh (problem-exhausted q)))
      (setf (problem-exhausted q) nil
            (problem-undetermined q) nil
            (problem-routes q)
            (mapcar (lambda (r)
                      (case (route-name r)
                        (:leaf (if woke-bank-p (leaf-route q ledger t step-limit) r))
                        (:hof (hof-library-route q))
                        (:sample (if woke-bank-p (sample-route q) r))
                        ((:tabulate :scan :fold :scatter :object)
                         (when (and was-exh (eq :exhausted (route-status r)))
                           (setf (route-status r) :open))
                         r)
                        (t r)))
                    (problem-routes q))))))

(defun has-sleeping-library-reserve-p (root)
  "True when any shared bank holds sleeping *LIBRARY*/:L2 ops or any scope-guarded/:L2 entry awaits wakeup."
  (and *use-scope-guards*
       (not (bb-stage-woken-p (ensure-blackboard root) :guarded-lib))
       (or (some #'shared-sleeping-ops (search-banks *search*))
           (rassoc nil (problem-guards root))
           (some (lambda (nm)
                   (let ((e (gethash nm (kernel-library-entries *kernel*))))
                     (and e (not (eq :l1 (entry-tier e)))
                          (or (eq :l2 (entry-tier e))
                              (not (entry-admitted-on-root-p root nm))))))
                 *library*))))

(defun wake-sleeping-hof-ops! (bb root max-wake)
  "Wake sleeping :HOF *LIBRARY* entries matching ROOT's return type (up to min(2, MAX-WAKE) when
MAX-WAKE is set) into BB-WOKEN-LIB-OPS so reopened HOF-LIBRARY-ROUTE pulls them back."
  (when (and bb root *use-hof-routes* *library*)
    (let* ((cands (loop for nm in *library*
                        for e = (gethash nm (kernel-library-entries *kernel*))
                        when (and e (not (eq :l1 (entry-tier e)))
                                  (hof-entry-spec e)
                                  (not (member nm (bb-woken-lib-ops bb) :test #'eq))
                                  (not (eq :fail (match-type (entry-returns e) (problem-type root) nil)))
                                  (or (eq :l2 (entry-tier e))
                                      (and *use-scope-guards* (not (entry-admitted-on-root-p root nm)))))
                          collect nm))
           (ranked (stable-sort cands #'> :key (lambda (nm) (sleeping-op-wake-score nm root))))
           (cap (if max-wake (min 2 max-wake) (length ranked)))
           (picked (subseq ranked 0 (min cap (length ranked)))))
      (dolist (nm picked) (pushnew nm (bb-woken-lib-ops bb) :test #'eq))
      (> (length ranked) (length picked)))))

(defun wake-reserve-in-place (root limit &key wake-cat wake-guards max-wake)
  "Wake deferred Erlangen cross-sort candidates (WAKE-CAT) and/or sleeping guard-deferred/:L2
*LIBRARY* operators (WAKE-GUARDS, bounded to top MAX-WAKE by Minton utility & guard match per
type-compatible bank when MAX-WAKE is set) in-place on existing banks, returning T when woken."
  (let* ((bb (ensure-blackboard root))
         (do-cat (and wake-cat
                      (not (bb-stage-woken-p bb :cat-sort))
                      (plusp (search-cat-put-off *search*))
                      (not (open-root-lifting-fit-p root))))
         (do-guards (and wake-guards
                         (has-sleeping-library-reserve-p root)
                         (or (null max-wake) (not (bb-stage-woken-p bb :guarded-lib-top)))
                         (not (open-root-lifting-fit-p root))))
         (ledger (search-ledger *search*)))
    (when (and (null (problem-held root))
               (<= (search-classes *search*) *max-classes*)
               (< (ledger-total ledger) limit)
               (or do-cat do-guards))
      (when do-cat (bb-wake-stage! bb :cat-sort))
      (when do-guards
        (when (null (bb-lib-wake-spent bb))
          (setf (bb-lib-wake-spent bb) (ledger-total ledger)))
        (if max-wake
            (bb-wake-stage! bb :guarded-lib-top)
            (bb-wake-stage! bb :guarded-lib)))
      (let ((woken-shared '())
            (rem-hofs (and do-guards (wake-sleeping-hof-ops! bb root max-wake))))
        (dolist (sh (search-banks *search*))
          (when (wake-shared-sleeping-ops sh do-guards do-cat max-wake root)
            (setf (shared-goals sh) '() (shared-problems sh) '())
            (push sh woken-shared)))
        (when (and do-guards max-wake (not rem-hofs)
                   (not (some #'shared-sleeping-ops (search-banks *search*))))
          (bb-wake-stage! bb :guarded-lib))
        (dolist (q (search-problems *search*))
          (reopen-guarded-problem q woken-shared ledger limit)))
      t)))

(defun wake-guarded-reserve (root start budget &optional force-cat-p force-guard-p)
  "Wake sleeping guard-deferred/:L2 *LIBRARY* operators and/or deferred Erlangen cross-sort candidates
in-place on existing banks and advance ROOT through the remaining budget (§5.3 #3, §14.7)."
  (let* ((limit (+ start budget))
         (woke (wake-reserve-in-place root limit
                                      :wake-cat (or force-cat-p (problem-exhausted root))
                                      :wake-guards (or force-guard-p (problem-exhausted root))))
         (rem (max 0 (- limit (ledger-total (search-ledger *search*))))))
    (and woke (plusp rem) (advance root rem))))

(defun entry-admitted-on-root-p (root name)
  "Evaluate NAME's compiled Stage 3 scope guard once per ROOT problem (cached on PROBLEM-GUARDS)."
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (when (or (null e) (null (entry-guard-fn e))) (return-from entry-admitted-on-root-p t))
    (let ((hit (assoc name (problem-guards root) :test #'eq)))
      (when hit (return-from entry-admitted-on-root-p (cdr hit)))
      (let* ((*spent* 0) (*fuel* 10000)
             (ans (eq t (apply (entry-guard-fn e) (problem-guard-features root e)))))
        (if (ledger-in-hand) (charge (ledger-in-hand) :label (max 1 *spent*)))
        (cdar (push (cons name ans) (problem-guards root)))))))

(defun chart-coord-rank (c)
  (let ((tm (cls-term c)))
    (cond ((<= (cls-size c) 2) 0)
          ((not (eq :app (term-kind tm))) 0)
          ((member (op-name (term-head tm)) '(< = not at try) :test #'eq) 0)
          ((member (op-name (term-head tm)) '(+ -) :test #'eq) 1)
          (t 2))))

(defun chart-triples (items)
  (loop for (a . t1) on (subseq items 0 (min 18 (length items)))
        append (loop for (b . t2) on t1
                     append (loop for c in t2 collect (list a b c)))))

(defun cheap-chart-classes (bank max-sz)
  (remove-if-not #'non-constant-col-p
                 (remove max-sz (coerce (bank-all bank) 'list) :key #'cls-size :test #'<)
                 :key #'cls-col))

(defun consider-chart-tuple (p classes mode best ledger)
  (let ((cols (mapcar #'cls-col classes)) (n (problem-n p)))
    (multiple-value-bind (groups count) (group-rows cols n)
      (charge ledger :dependency (* 2 n))
      (if (and (or (null best) (< count (third best)))
               (chart-groups-compressed-p groups count n mode))
          (let ((share (nth-value 1 (dependency (problem-target p) cols n))))
            (cond ((= 1 share) (list classes groups count))
                  (t (when (>= share 1/2)
                       (record-chart-conflicts p groups count n)
                       (bb-record-near-chart! (ensure-blackboard p) p classes groups count share))
                     best)))
          best))))

(defun consider-chart-list (p tuples mode best ledger)
  (reduce (lambda (b ts) (consider-chart-tuple p ts mode b ledger)) tuples :initial-value best))

(defun chart-pairs (xs ys)
  (mapcan (lambda (a)
            (mapcar (lambda (b) (list a b))
                    (remove (cls-col a) ys :key #'cls-col :test #'col=)))
          xs))

(defun term-contains-any-subterm-p (tm subterms)
  (or (member tm subterms :test #'eq)
      (and (eq :app (term-kind tm))
           (some (lambda (a) (term-contains-any-subterm-p a subterms)) (term-args tm)))))

(defun repair-chart-fault-cls (p c)
  (let* ((col (cls-col c)) (tp (cls-type c))
         (fmask (and (member 'try *grammar*) (equal tp (problem-type p))
                     (bool-col-mask (map 'simple-vector #'fault-p col))))
         (clean (and fmask (count-if-not #'status-p col))))
    (unless (and clean (>= clean 3) (= (+ clean (logcount fmask)) (length col)))
      (return-from repair-chart-fault-cls nil))
    (multiple-value-bind (fill ok) (constant-on-mask (problem-target p) fmask tp 1)
      (let ((rcol (and ok (map 'simple-vector (lambda (v) (if (fault-p v) fill v)) col))))
        (when (and rcol (non-constant-col-p rcol))
          (%make-cls :col rcol :type tp :size (cls-size c)
                     :term (app 'try (cls-term c) (const fill tp))))))))

(defun eval-chart-step-cls (p nm a b ledger)
  (let ((op (and (member nm *grammar*) (find-op nm (list (cls-type a) (cls-type b)) nil))))
    (unless op (return-from eval-chart-step-cls nil))
    (let ((col (make-array (problem-n p))))
      (multiple-value-bind (h any ex) (apply-op-column op (list (cls-col a) (cls-col b)) col (problem-n p))
        (declare (ignore h any))
        (charge ledger :chart (+ (problem-n p) ex))
        (let ((raw (%make-cls :col col :type (op-res op) :size (+ 1d0 (cls-size a) (cls-size b))
                              :term (app-op op (list (cls-term a) (cls-term b))))))
          (if (non-constant-col-p col) raw (and (eq nm 'at) (repair-chart-fault-cls p raw))))))))

(defun chart-step-product (p ops as bs ledger)
  (remove nil
          (mapcan (lambda (nm)
                    (mapcan (lambda (a) (mapcar (lambda (b) (eval-chart-step-cls p nm a b ledger)) bs)) as))
                  ops)))

(defun coord-base-classes (p bank cterms)
  (remove nil
          (mapcar (lambda (c)
                    (and (<= (cls-size c) 2) (not (seq-type-p (cls-type c)))
                         (term-contains-any-subterm-p (cls-term c) cterms)
                         (if (non-constant-col-p (cls-col c)) c (repair-chart-fault-cls p c))))
                  (coerce (bank-all bank) 'list))))

(defun coord-chart-search (p ivars base-coords cheap epartners ledger)
  (unless (and base-coords (not (problem-held (problem-root p))))
    (return-from coord-chart-search nil))
  (let* ((cclasses (dedup-chart-classes (append base-coords
                                                (chart-step-product p '(< =) ivars base-coords ledger)
                                                (chart-step-product p '(<) base-coords ivars ledger))))
         (pool (stable-sort (dedup-chart-classes (append cclasses epartners (remove 1 cheap :key #'cls-size :test #'<)))
                            #'< :key #'chart-coord-rank))
         (cset (mapcar #'cls-term cclasses))
         (best (consider-chart-list p (chart-pairs cclasses pool) :reading
                                    (consider-chart-list p (mapcar #'list cclasses) :reading nil ledger)
                                    ledger)))
    (or best
        (and (>= (problem-n p) 16) (cddr pool)
             (consider-chart-list
              p (remove-if-not (lambda (tr) (intersection (mapcar #'cls-term tr) cset :test #'eq))
                               (chart-triples pool))
              :reading-triple nil ledger)))))

(defun dip-separator-classes (p bank scalars confs ledger)
  (let* ((bb (ensure-blackboard p))
         (sp (problem-space p))
         (cached (loop for m in (bb-space-nouns bb sp :subkind :dip-sep)
                       for col = (and (pmsg-col m) (= (length (pmsg-col m)) (space-n sp)) (pmsg-col m))
                       when col
                         collect (%make-cls :col col :type :bool :size (pmsg-bits m) :term (pmsg-term m))))
         (sc (subseq scalars 0 (min 8 (length scalars))))
         (raw (dedup-chart-classes
               (append cached
                       (remove-if-not #'non-constant-col-p
                                      (remove :bool (remove 3 (coerce (bank-all bank) 'list) :key #'cls-size :test #'<)
                                              :key #'cls-type :test-not #'eq)
                                      :key #'cls-col)
                       (chart-step-product p '(< =) sc sc ledger))))
         (scored (loop for g in raw
                       for hits = (count-if-not (lambda (cf) (conflict-violated-p cf (cls-col g))) confs)
                       when (plusp hits) collect (cons hits g)))
         (winners (mapcar #'cdr (subseq (stable-sort scored #'> :key #'car) 0 (min 6 (length scored))))))
    (when bb
      (dolist (w (subseq winners 0 (min 3 (length winners))))
        (bb-publish-noun bb (cls-term w) :subkind :dip-sep :space sp
                         :col (cls-col w) :bits (cls-size w) :tags '(:dip-sep))))
    winners))

(defun dip-conflict-chart-search (p bank cheap epartners pairs ledger)
  "Extend near-charts Z (1/2 <= share < 1) with a P3 conflict-separating Boolean predicate G (§7.2 #5)."
  (let ((confs (fiber-conflicts (problem-fiber p))))
    (unless (and confs (>= (problem-n p) 8) (not (problem-held (problem-root p))))
      (return-from dip-conflict-chart-search nil))
    (let* ((zpool (remove :bool (append cheap epartners) :key #'cls-type :test #'eq))
           (seps (dip-separator-classes p bank zpool confs ledger))
           (z1 (subseq zpool 0 (min 12 (length zpool)))))
      (unless seps (return-from dip-conflict-chart-search nil))
      (or (consider-chart-list p (chart-pairs z1 seps) :reading nil ledger)
          (and (>= (problem-n p) 12)
               (consider-chart-list
                p (loop for zp in (subseq pairs 0 (min 16 (length pairs)))
                        append (loop for g in (subseq seps 0 (min 3 (length seps)))
                                     collect (append zp (list g))))
                :reading-triple nil ledger))))))

(defun determining-chart (p &optional (level 2))
  "Find the coarsest supported chart from BANK classes at LEVEL (§4.2 Stage 1)."
  (let ((bank (ensure-bank p)) (ledger (search-ledger *search*)))
    (if (/= level 2)
        (consider-chart-list
         p (mapcar #'list (remove-if-not (lambda (c)
                                           (and (= (round (cls-size c)) level)
                                                (scalar-reading-type-p (cls-type c))
                                                (non-constant-col-p (cls-col c))))
                                         (coerce (bank-all bank) 'list)))
         :bottleneck nil ledger)
        (let* ((l1 (remove 1 (coerce (bank-all bank) 'list) :key #'cls-size :test #'<))
               (ivars (remove-if-not (lambda (c) (and (eq :int (cls-type c)) (eq :var (term-kind (cls-term c))))) l1))
               (pcoords (ensure-problem-coords p))
               (cterms (remove-if #'seq-type-p (mapcar #'car pcoords) :key #'term-type))
               (seq-coords (loop for (tm . col) in pcoords when (seq-type-p (term-type tm))
                                 collect (%make-cls :col col :type (term-type tm) :size (term-size tm) :term tm)))
               (base-coords (and cterms (coord-base-classes p bank cterms)))
               (epartners (and (problem-home p)
                               (dedup-chart-classes
                                (remove-if-not #'values-only-p
                                               (chart-step-product p '(at)
                                                                   (append (remove-if-not #'seq-type-p l1 :key #'cls-type)
                                                                           seq-coords)
                                                                   (remove :int (append ivars base-coords) :key #'cls-type :test-not #'eq)
                                                                   ledger)
                                               :key #'cls-col))))
               (cheap (if (problem-home p)
                          (remove-if #'seq-type-p (cheap-chart-classes bank 2) :key #'cls-type)
                          (cheap-chart-classes bank 2)))
               (pairs (append (mapcon (lambda (tail) (chart-pairs (list (car tail)) (cdr tail))) cheap)
                              (chart-pairs cheap epartners))))
          (or (consider-chart-list p pairs :base
                                   (consider-chart-list p (mapcar #'list cheap) :base nil ledger) ledger)
              (coord-chart-search p ivars base-coords cheap epartners ledger)
              (dip-conflict-chart-search p bank cheap epartners pairs ledger))))))

(defun projected-problem (p classes groups count)
  "P on the space of the COUNT groups of rows that agree on CLASSES, with those classes as the
only leaves. GROUPS gives the group of each row of P."
  (let ((first-row (group-first-rows groups count)))
    (make-problem :label (format nil "~a, as a function of ~{~a~^ and ~}" (problem-label p)
                                 (mapcar #'cls-term classes))
                  :space (make-space count :name :groups)
                  :leaves (loop for c in classes collect (cons (cls-term c) (reindex first-row (cls-col c))))
                  :type (problem-type p) :depth (problem-depth p)
                  :hole (problem-hole p) :construct (problem-requirement p)
                  :target (reindex first-row (problem-target p))
                  :bound (pulled-leaves first-row (context-variables p))
                  :projected t
                  :proj-map (cons groups first-row))))

(defun leaf-route-of (p) (find :leaf (problem-routes p) :key #'route-name))

(defun defer-behind-leaf-cost (p &optional (closed-cost most-positive-fixnum))
  (let ((lr (leaf-route-of p)))
    (if (and lr (eq :open (route-status lr)))
        (min most-positive-fixnum (1+ (effective-route-cost p lr)))
        closed-cost)))

(defun commit-alone-projection (p)
  (when (eq *use-projection* :alone)
    (setf (problem-held p) nil (problem-alone p) t)
    (dolist (other (problem-routes p))
      (unless (eq :project (route-name other)) (setf (route-status other) :exhausted)))))

(defun chart-route (p)
  "Unified coordinate-chart & sufficient-statistic bottleneck route (:PROJECT)."
  (let* ((bank (ensure-bank p)) (sub nil)
         (levels (if (and *max-chart-size* (> *max-chart-size* 2)
                          (null (problem-parent p)) (>= (problem-n p) 6))
                     (loop for l from 2 to *max-chart-size* collect l)
                     '(2))))
    (make-route
     :name :project
     :cost (lambda ()
             (cond (sub (problem-next-cost sub))
                   ((null levels) most-positive-fixnum)
                   ((>= (bank-done bank) (first levels)) (problem-n p))
                   (t (defer-behind-leaf-cost p))))
     :bound (lambda () (if sub (problem-lower-bound sub) 1))
     :step (lambda (budget)
             (cond (sub
                    (step-problem sub budget)
                    (if (problem-solution sub)
                        (offer p (problem-solution sub) :evidence (or (problem-evidence sub) 0)))
                    (if (or (problem-solution sub) (closed-p sub)) :exhausted :working))
                   ((or (null levels) (< (bank-done bank) (first levels))) :exhausted)
                   (t (let ((found (determining-chart p (pop levels))))
                        (cond (found (setf sub (apply #'projected-problem p found))
                                     (commit-alone-projection p)
                                     :working)
                              (levels :working)
                              (t :exhausted)))))))))

;;; --- Stage 2 & Stage 3 (P4a): Compositional multi-hole AST fiber pullbacks for HOF entries (§4.3, §6.2 P4a) ---

(defun term-mentions-var-p (tm v)
  (and (term-p tm) (member v (term-variables tm) :test #'eq) t))

(defun term-mentions-any-var-p (tm vars)
  (and (term-p tm) (intersection vars (term-variables tm) :test #'eq) t))

(defun eval-on-space (tm space vcols ledger)
  "Evaluate TM on SPACE using VCOLS = ((SYM . COL) ...), charging LEDGER (:CHART)."
  (multiple-value-bind (col work) (term-column tm space vcols (make-hash-table :test 'eq) t)
    (charge ledger :chart (max 1 work))
    col))

(defun lam-arity-p (tm k)
  (and (eq :lam (term-kind tm)) (= k (length (term-head tm)))))

(defun eval-clean-col (tm space vcols ledger)
  (let ((c (eval-on-space tm space vcols ledger)))
    (and c (values-only-p c) c)))

(defun eval-clean-cols (terms space vcols ledger)
  (let ((cs (mapcar (lambda (tm) (eval-clean-col tm space vcols ledger)) terms)))
    (unless (member nil cs) cs)))

(defvar *law-solvers*)
(declaim (ftype function entry-specialized-ast))

(defun active-spine-solvers ()
  (append *solvers* (effective-law-solvers)
          (and *use-symmetry*
               (mapcan (lambda (f) (copy-list (op-fiber-solvers f)))
                       (sym-catalog-fibers (scope-sym-catalog))))))

(defun instantiate-spine-match (all solver uk inner others tbindings)
  (let ((sothers (if tbindings
                     (mapcar (lambda (vp) (cons (instantiate-term-types (car vp) tbindings) (cdr vp))) others)
                     others))
        (sibs (loop for s in all
                    when (and (eq (solver-term s) (solver-term solver)) (eq (solver-unknown s) uk))
                      collect (if tbindings (specialize-solver-types s tbindings) s))))
    (values sibs inner sothers)))

(defun find-spine-solver (tm f-var)
  "Return (VALUES SOLVERS INNER KNOWN-BINDINGS) when single-valued or finite-branch OP-FIBER solvers
invert TM along its unique F-VAR-bearing argument, instantiating schematic solvers (IRAE.md §10.3 #2)."
  (let ((all (active-spine-solvers)))
    (dolist (solver all)
      (multiple-value-bind (bindings tbindings) (match-pattern (solver-term solver) tm nil t)
        (let* ((uk (solver-unknown solver))
               (inner (unless (eq bindings :fail) (cdr (assoc uk bindings))))
               (others (and inner (remove uk bindings :key #'car :test #'eq))))
          (when (and inner (term-mentions-var-p inner f-var)
                     (not (find f-var (mapcan #'term-variables (mapcar #'cdr others)) :test #'eq)))
            (return (instantiate-spine-match all solver uk inner others tbindings))))))))

(defun eta-expand-fvar (tm f-vars next-b)
  (if (and (eq :var (term-kind tm)) (member tm f-vars :test #'eq))
      (let ((pvars (loop for tp in (second (term-type tm)) for k from 0
                         collect (var (bound-name (+ next-b k)) tp))))
        (lam pvars (apply #'app 'call tm pvars)))
      tm))

(defun unfold-hof-app (cur f-vars depth space vcols)
  "Unfold non-primitive *LIBRARY* and Stage-0 :PRELUDE HOF calls along F-VARS and immediately
beta-reduce (CALL (LAMBDA (B1..BK) BODY) A1..AK) redexes created when ETA-EXPAND-FVAR or a caller
passes a lambda into a nested HOF, enabling multi-pass compositional HOF pullbacks
(docs/v2_kernel_assessment_and_experiments.md §5 #4, §7.1)."
  (let* ((op (term-head cur)) (nm (op-name op)) (targs (term-args cur))
         (args (if (and (eq 'call nm) (member (first targs) f-vars :test #'eq))
                   (cons (first targs) (mapcar (lambda (a) (unfold-hof-spine a f-vars depth space vcols)) (rest targs)))
                   (mapcar (lambda (a) (unfold-hof-spine a f-vars depth space vcols)) targs))))
    ;; Beta-reduce (call (lambda (p1..pk) body) a1..ak) -> body[pi := ai]
    (when (and (eq 'call nm) (consp args) (eq :lam (term-kind (first args)))
               (= (length (term-head (first args))) (length (rest args))))
      (let* ((lam-tm (canonical-term (first args) (* 12 (1+ depth))))
             (reduced (substitute-free (term-body lam-tm)
                                       (mapcar #'cons (term-head lam-tm) (rest args)))))
        (return-from unfold-hof-app
          (unfold-hof-spine reduced f-vars (1+ depth) space vcols))))
    (let* ((rebuilt (app-op op args))
           (norm (simp-normalize rebuilt :space space :leaves vcols :allow-partial t)))
      (unless (eq norm rebuilt)
        (return-from unfold-hof-app (unfold-hof-spine norm f-vars (1+ depth) space vcols)))
      (let* ((sub-e (and (not (member nm '(tabulate at gather scatter quotient group_by local_quotient order_by where scan fold call if try) :test #'eq))
                         (not (and (null (cdr f-vars)) (find-spine-solver rebuilt (first f-vars))))
                         (or (gethash nm (kernel-library-entries *kernel*))
                             (find nm (kernel-prelude-hofs *kernel*) :key #'entry-name))))
             (atypes (and sub-e (mapcar #'term-type args)))
             (raw-sub (and sub-e (entry-specialized-ast sub-e atypes)))
             (sub-ast (and raw-sub (canonical-term raw-sub (* 10 (1+ depth))))))
        (if sub-ast
            (let ((pvars (mapcar (lambda (sp at) (var (first sp) at)) (entry-params sub-e) atypes)))
              (unfold-hof-spine (substitute-free sub-ast (mapcar #'cons pvars args))
                                f-vars (1+ depth) space vcols))
            rebuilt)))))

(defun unfold-hof-spine (tm f-vars &optional (depth 0) space vcols)
  "Normalize TM via P5 SIMP-NORMALIZE (retiring SIMPLIFY-SPINE-TERM), eta-expand bare :FN variables,
and unfold non-primitive *LIBRARY* entries along F-VARS up to DEPTH 3 (§4.3, §6.2 P4a/P5)."
  (let ((cur (eta-expand-fvar (simp-normalize tm :space space :leaves vcols :allow-partial t)
                              f-vars (+ 40 (* 10 depth)))))
    (cond ((eq :lam (term-kind cur))
           (lam (term-head cur) (unfold-hof-spine (term-body cur) f-vars depth space vcols)))
          ((or (>= depth 3) (not (eq :app (term-kind cur))) (not (term-mentions-any-var-p cur f-vars))) cur)
          (t (unfold-hof-app cur f-vars depth space vcols)))))

(defun hof-entry-in-library-p (entry)
  (and (entry-definition entry) (in-scope-p (entry-definition entry))))

(defun hof-entry-spec (entry)
  "When ENTRY is an active 1..3-function-parameter, 0..3-data-parameter HOF (*LIBRARY* or :PRELUDE),
return (VALUES FIRST-F-SYM FIRST-F-TYPE DATA-SPECS F-SPECS)."
  (let* ((params (entry-params entry))
         (f-specs (remove-if-not #'fn-type-p params :key #'second))
         (d-specs (remove-if #'fn-type-p params :key #'second)))
    (when (and (<= 1 (length f-specs) 3) (<= 0 (length d-specs) 3)
               (or (hof-entry-in-library-p entry)
                   (let ((ast (and (eq :prelude (entry-origin entry)) (entry-specialized-ast entry))))
                     (and ast (subsetp (term-operators ast)
                                       (list* 'if 'call 'gather 'order_by 'tuple (append *grammar* *library*)))))))
      (values (caar f-specs) (cadar f-specs) d-specs f-specs))))

(defun beta-reduce-hof-calls (tm f-map reserved)
  (case (term-kind tm)
    (:lam (let ((bvars (term-head tm)))
            (lam bvars (beta-reduce-hof-calls (term-body tm) f-map
                                              (append (mapcar #'term-head bvars) reserved)))))
    (:app (let* ((op (term-head tm))
                 (rargs (mapcar (lambda (a) (beta-reduce-hof-calls a f-map reserved)) (term-args tm)))
                 (hit (and (eq 'call (op-name op)) (assoc (first rargs) f-map :test #'eq))))
            (if (null hit)
                (app-op op rargs)
                (let* ((fparams (second hit)) (sol (cddr hit))
                       (fsol (if (binder-free-p sol) sol (canonical-term sol 20 reserved))))
                  (substitute-free fsol (mapcar #'cons fparams (rest rargs)))))))
    (t tm)))

(defun reconstruct-hof-term (p entry c-params subst inst-ast f-bindings)
  "Reconstruct an application (ENTRY (LAMBDA ...) ...) when ENTRY is in *LIBRARY*, or beta-reduce
F-BINDINGS = ((F-VAR FPARAMS . SOL) ...) into INST-AST for pure-*GRAMMAR* Stage-0 :PRELUDE HOFs."
  (if (hof-entry-in-library-p entry)
      (apply #'app (entry-name entry)
             (loop for (ps pt) in c-params
                   for fhit = (find ps f-bindings :key (lambda (fb) (term-head (first fb))) :test #'eq)
                   collect (if fhit
                               (lam (second fhit) (cddr fhit))
                               (cdr (assoc (var ps pt) subst :test #'eq)))))
      (when (every (lambda (fb)
                     (or (null (second fb)) (eq :hole (term-kind (cddr fb)))
                         (eq :dual-chart (entry-origin entry))
                         (term-mentions-any-var-p (cddr fb) (second fb))))
                   f-bindings)
        (let* ((pvars (mapcar (lambda (cv) (term-head (car cv))) (context-variables p)))
               (res (union pvars *reserved-inputs*))
               (raw (beta-reduce-hof-calls inst-ast f-bindings res)))
          (canonical-term raw (problem-depth p) res)))))

(defun boundary-where-eligible-p (p)
  (and (>= (problem-n p) 6)
       (or (zerop (problem-depth p))
           (and (<= (problem-n p) 64) (problem-parent p) (eq 'at (first (problem-step-tag p)))))))

(defun has-repair-ancestor-p (p)
  (loop for cur = p then (problem-parent cur) while cur
        thereis (member (problem-label cur) '("fault-sub" "if-sub") :test #'string=)))

(defun hof-det-subspace (cur-sp cur-w cur-cols rmap)
  (let* ((n (space-n cur-sp)) (mask (non-none-col cur-w)) (ndet (count t mask)))
    (when (plusp ndet)
      (if (= ndet n)
          (values cur-sp cur-w cur-cols rmap mask ndet)
          (multiple-value-bind (sp back) (subspace cur-sp mask :name :hof-det)
            (values sp (reindex back cur-w) (pulled-leaves back cur-cols)
                    (and rmap (reindex back rmap)) mask ndet))))))

(defun valid-hof-lengths-p (lcol cur-w check-match-p)
  (when lcol
    (let ((tot 0))
      (loop for l across lcol for w across cur-w
            always (and (integerp l) (<= 0 l 10000) (<= (incf tot l) 32768)
                        (or (not check-match-p) (none-p w)
                            (and (simple-vector-p w) (= l (length w)))))))))

(defun top-repair-subproblems (p scored target type label)
  (loop for (nil mask build-fn) in (subseq (sort scored #'> :key #'first) 0 (min 2 (length scored)))
        collect (multiple-value-bind (rows back) (subspace (problem-space p) mask :name :hof-repair)
                  (let* ((slot (hole '?patch type))
                         (sub (make-problem :label label :space rows
                                            :leaves (pulled-leaves back (problem-leaves p))
                                            :bound (pulled-leaves back (problem-bound p))
                                            :type type :target (reindex back target)
                                            :depth (problem-depth p) :hole slot
                                            :construct (pull-back p (funcall build-fn slot))
                                            :home (and (problem-home p) (reindex back (problem-home p))))))
                    (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
                    (list* build-fn 4 nil sub)))))

(defun try-immediate-repair-patch (p mask target type bank build-fn alts-base)
  (let ((mbit (bool-col-mask mask)))
    (multiple-value-bind (cval ok) (constant-on-mask target mbit type 1)
      (when ok
        (return-from try-immediate-repair-patch
          (offer p (funcall build-fn (const cval type))
                 :alternatives (* alts-base (expt 2 (raw-value-bits cval type))) :strict t))))
    (let ((hit (and bank (find-if (lambda (c)
                                    (and (<= (cls-size c) 4) (equal type (cls-type c))
                                         (every (lambda (m y h) (or (not m) (cell= y h))) mask target (cls-col c))))
                                  (bank-all bank)))))
      (if hit (offer p (funcall build-fn (cls-term hit))
                     :alternatives (* alts-base (1+ (cls-id hit))) :strict t)))))

(defun consider-guard-repair-pair (target type n mc dbit clean gc scored)
  (let* ((gcol (cls-col gc)) (gbit (bool-col-mask gcol)) (half (max 1 (floor n 2))) (g-true (logcount gbit))
         (base (- (* 6d0 clean) (* 0.25d0 (correction-bits target (cls-col mc) type))
                  (cls-size gc) (cls-size mc)))
         (gtm (cls-term gc)) (m1 (cls-term mc)))
    (if (and (<= 1 g-true half) (zerop (logandc2 dbit gbit)))
        (push (list base gcol (lambda (patch) (app 'if gtm patch m1))) scored))
    (if (and (<= 1 (- n g-true) half) (zerop (logand dbit gbit)))
        (push (list base (map 'simple-vector #'not gcol) (lambda (patch) (app 'if gtm m1 patch))) scored))
    scored))

(defun bind-free-hof-type-vars (tvs carriers bindings &optional (cap 4))
  (if (null tvs)
      (list bindings)
      (let* ((v (first tvs))
             (all (if (assoc v bindings)
                      (bind-free-hof-type-vars (rest tvs) carriers bindings cap)
                      (mapcan (lambda (tp)
                                (let ((b (match-type v tp bindings)))
                                  (unless (eq b :fail) (bind-free-hof-type-vars (rest tvs) carriers b cap))))
                              carriers))))
        (subseq all 0 (min cap (length all))))))

(defun const-fallback-item (val pat n)
  (list (const val pat) (make-array n :initial-element val) pat nil))

(defun row-excess-cells (y x)
  (let ((xc (make-hash-table :test 'equalp)) (out '()))
    (loop for v across x do (incf (gethash v xc 0)))
    (loop for v across y do (if (plusp (gethash v xc 0)) (decf (gethash v xc)) (push v out)))
    out))

(defun infer-seq-pad-cell (target xcol)
  (let ((all-y (loop for y across target append (coerce y 'list)))
        (excess (and xcol (loop for y across target for x across xcol append (row-excess-cells y x)))))
    (multiple-value-bind (eb ec) (modal-cell-stats excess)
      (multiple-value-bind (mb mc tot) (modal-cell-stats all-y)
        (when (or (>= ec 2) (>= mc 2))
          (let ((pad (if (or (>= (* 3 mc) tot) (< ec 2)) mb eb)))
            (if (>= (- tot (count pad all-y :test #'cell=)) *min-determined-rows*)
                (values pad t))))))))

(defun infer-int-fallback-item (target seq-tm scol n)
  (let* ((lens (map 'simple-vector #'length scol))
         (oob-m (bool-col-mask (map 'simple-vector (lambda (y l) (not (< -1 y l))) target lens)))
         (l-oob (masked-col-values lens oob-m)))
    (cond ((zerop oob-m) (list (const-fallback-item 0 :int n)))
          ((and (some #'plusp l-oob) (equal (masked-col-values target oob-m) l-oob))
           (list (list (app 'length seq-tm) lens :int nil)))
          (t (multiple-value-bind (y0 ok) (constant-on-mask target oob-m :int 1)
               (if ok (list (const-fallback-item y0 :int n))))))))

(defun default-fallback-cells (pat)
  (case pat (:int '(0 1)) (:bool '(nil t)) (otherwise (if (seq-type-p pat) '(#())))))

(defun infer-prelude-fallback-cands (p pat chosen)
  "Infer fiber-consistent fallback terms for unbound scalar parameters of Stage-0 :PRELUDE HOFs (§6.2 P3/P4a)."
  (let* ((target (problem-target p)) (n (problem-n p)) (ptype (problem-type p))
         (seq-item (find-if (lambda (it) (seq-type-p (cddr it))) chosen)))
    (when (and (eq pat :int) (eq :int ptype) seq-item)
      (return-from infer-prelude-fallback-cands
        (infer-int-fallback-item target (first seq-item) (second seq-item) n)))
    (when (and (seq-type-p ptype) (equal pat (second ptype)) seq-item)
      (multiple-value-bind (pad ok) (infer-seq-pad-cell target (second seq-item))
        (return-from infer-prelude-fallback-cands (and ok (list (const-fallback-item pad pat n))))))
    (when (and (null chosen) (equal pat ptype) (sequence-leaves p))
      (let* ((scol (cdar (sequence-leaves p)))
             (em (bool-col-mask (map 'simple-vector (lambda (s) (zerop (length s))) scol))))
        (if (zerop em)
            (mapcar (lambda (v) (const-fallback-item v pat n)) (default-fallback-cells pat))
            (multiple-value-bind (y0 ok) (constant-on-mask target em pat 1)
              (and ok (list (const-fallback-item y0 pat n)))))))))

(defun hof-place-instantiations (p entry d-specs f-specs p-cvars ret-b &optional (cap 4))
  "Injective (DATA-ALIST . TYPE-BINDINGS) pairs matching D-SPECS against P-CVARS under RET-B,
instantiating any unbound intermediate type variable over P's carrier sub-types (Contraindication B)."
  (let ((carriers '()) (ptvs (type-variables (mapcar #'second (entry-params entry))))
        (eff-cap (if (cdr f-specs) 1 cap))
        (extra (and (eq :prelude (entry-origin entry)) (not (hof-entry-in-library-p entry))
                    (lambda (pat chosen) (infer-prelude-fallback-cands p pat chosen)))))
    (dolist (rt (cons (problem-type p) (mapcar (lambda (cv) (term-type (car cv))) p-cvars)))
      (setf carriers (collect-type-parts rt carriers)))
    (setf carriers (remove-if #'fn-type-p (remove-duplicates (append (nreverse carriers) '(:int :bool))
                                                             :test #'equal :from-end t)))
    (let ((all (mapcan (lambda (m)
                         (let ((da (mapcar (lambda (ds it) (cons (first ds) (first it))) d-specs (car m))))
                           (mapcar (lambda (fb) (cons da fb))
                                   (bind-free-hof-type-vars ptvs carriers (cdr m) eff-cap))))
                       (match-typed-leaves (mapcar #'second d-specs) p-cvars ret-b nil nil (problem-n p) eff-cap extra))))
      (subseq all 0 (min eff-cap (length all))))))

(declaim (ftype function pull-hof-node))

(defun fiber-wanted (fib)
  (or (fiber-exact fib) (make-array (space-n (fiber-space fib)) :initial-element *none*)))

(defun wrap-exact-fiber (space exact &optional type)
  (make-relational-fiber space type :exact exact))

(defun fiber-row-constrained-p (fib r)
  (let ((ex (fiber-exact fib)) (cs (fiber-candidates fib)) (ivs (fiber-intervals fib)))
    (or (and ex (not (none-p (svref ex r))))
        (and cs (svref cs r))
        (and ivs (svref ivs r)))))

(defun fiber-row-admits-cell-p (fib r val)
  (let ((ex (fiber-exact fib)) (cs (fiber-candidates fib)) (ivs (fiber-intervals fib)))
    (and (not (status-p val))
         (or (null ex) (none-p (svref ex r)) (cell= val (svref ex r)))
         (or (null cs) (null (svref cs r)) (find val (svref cs r) :test #'cell=))
         (or (null ivs) (row-interval-admits-p (svref ivs r) val)))))

(defun hole-under-binder-p (tm hole)
  (case (term-kind tm)
    (:lam (plusp (length (intersection (list hole) (term-holes (term-body tm)) :test #'eq))))
    (:app (some (lambda (a) (hole-under-binder-p a hole)) (term-args tm)))
    (t nil)))

(defun step-hof-exploded (ctx body pos-sp home pbindings efib cur-sp cur-cols stack rmap ledger)
  (let ((pcols (append pbindings (pulled-leaves home cur-cols))))
    (pull-hof-node ctx body pos-sp efib pcols (cons (list cur-sp home cur-cols rmap) stack) (reindex home rmap) ledger)))

(defun make-projected-hof-body (p fparams acols ret-tp p-cvars det-sp det-w det-rmap groups count)
  (let* ((g-cls (mapcar (lambda (pv ac) (%make-cls :col ac :type (term-type pv) :size 1d0 :term pv)) fparams acols))
         (stub (%make-problem :label "hof-body" :space det-sp :leaves (mapcar #'cons fparams acols)
                              :bound (pulled-leaves det-rmap p-cvars) :type ret-tp
                              :depth (+ (length fparams) (problem-depth p)) :hole (hole '?f ret-tp)
                              :requirement (app '= (hole '?f ret-tp) (wanted ret-tp)) :target det-w))
         (sub (projected-problem stub g-cls groups count)))
    (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (column-bits det-w ret-tp)))
    sub))

(defun make-fiber-hof-body (p cur-sp cur-fib ret-tp depth leaves bound slot req rmap)
  (when (and *use-determined* (not (eq :bool ret-tp))
             (or (fiber-candidates cur-fib) (fiber-orders cur-fib))
             (<= (space-n cur-sp) (if (fiber-orders cur-fib) 128 64)))
    (let ((direct-p (and (equalp rmap (iota-vector (problem-n p))) (not (hole-under-binder-p req slot)))))
      (make-problem :label "hof-body, fiber" :space cur-sp :type ret-tp :depth depth
                    :leaves leaves :bound bound :fiber cur-fib :owner p :hole slot
                    :rows (requirement-rows p) :requirement req
                    :reader (unless direct-p #'reader-by-term)))))

(defun pull-cur-hof-call (p prelude-p fparams ret-tp build cargs cur-sp cur-fib cur-cols rmap ledger)
  (let* ((acols (eval-clean-cols cargs cur-sp cur-cols ledger)) (slot (hole '?f ret-tp))
         (built (and acols (funcall build slot))) (req (and built (pull-back p built))))
    (unless req (return-from pull-cur-hof-call nil))
    (let* ((fleaves (mapcar #'cons fparams acols))
           (pleaves (append fleaves (pulled-leaves rmap (problem-leaves p))))
           (pbound (pulled-leaves rmap (problem-bound p)))
           (use-outer (or prelude-p (not (null (fiber-orders cur-fib)))))
           (depth (+ (length fparams) (problem-depth p)))
           (cw (fiber-wanted cur-fib))
           (use-det (and prelude-p
                         (or (null (fiber-candidates cur-fib))
                             (>= (count-if-not #'none-p cw) *min-determined-rows*))))
           (sub (or (and use-det
                         (funcall (if (eq :bool ret-tp) #'supported-determined-problem #'determined-problem)
                                  cur-sp cw pleaves pbound
                                  :fiber cur-fib :type ret-tp :depth depth :hole slot :construct req :home rmap
                                  :label (if (eq :bool ret-tp) "hof-pred, determined" "hof-body, determined")))
                    (make-fiber-hof-body p cur-sp cur-fib ret-tp depth
                                         (if use-outer pleaves fleaves)
                                         (if use-outer pbound (pulled-leaves rmap (context-variables p)))
                                         slot req rmap))))
      (when sub
        (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
        (list (list* build 2 (not prelude-p) sub))))))

(defun pull-library-hof-call (p entry fparams ret-tp build bare-map-p p-cvars cargs cur-sp cur-fib cur-cols rmap ledger)
  (multiple-value-bind (det-sp det-w det-cols det-rmap mask ndet)
      (hof-det-subspace cur-sp (fiber-wanted cur-fib) cur-cols rmap)
    (declare (ignore mask))
    (let ((acols (and det-sp (eval-clean-cols cargs det-sp det-cols ledger)))
          (dc-p (eq :dual-chart (entry-origin entry))))
      (unless acols (return-from pull-library-hof-call nil))
      (multiple-value-bind (groups count) (group-rows acols ndet)
        (charge ledger :dependency (* 2 ndet))
        (unless (and (or (not bare-map-p) (cdr cargs) (<= (* 2 count) ndet))
                     (or (not dc-p) (< count (if (cdr cargs) (- ndet 2) (floor (* 3 ndet) 4))))
                     (= 1 (nth-value 1 (dependency det-w acols ndet))))
          (return-from pull-library-hof-call nil))
        (let ((sub (let ((*library* (if dc-p (first-order-library-names) *library*)))
                     (make-projected-hof-body p fparams acols ret-tp p-cvars
                                              det-sp det-w det-rmap groups count)))
              (tag (if dc-p (or (entry-work entry) 2) t)))
          (list (list* build 1 tag sub)))))))

(defun pull-hof-call (ctx cargs cur-sp cur-fib cur-cols rmap ledger)
  (destructuring-bind (p entry c-params f-vars subst bare-map-p p-cvars inst-ast) ctx
    (let* ((f-var (first f-vars)) (f-type (term-type f-var)) (ret-tp (third f-type)) (k -1)
           (fparams (mapcar (lambda (tp) (bound-var (+ (problem-depth p) (incf k)) tp)) (second f-type)))
           (build (lambda (sol) (reconstruct-hof-term p entry c-params subst inst-ast (list (list* f-var fparams sol)))))
           (prelude-p (and (eq :prelude (entry-origin entry)) (not (hof-entry-in-library-p entry))))
           (items (or (and (not prelude-p)
                           (pull-library-hof-call p entry fparams ret-tp build bare-map-p p-cvars cargs cur-sp cur-fib cur-cols rmap ledger))
                      (and (not (eq :dual-chart (entry-origin entry)))
                           (pull-cur-hof-call p prelude-p fparams ret-tp build cargs cur-sp cur-fib cur-cols rmap ledger)))))
      (dolist (it items items)
        (when (problem-p (cdddr it))
          (loop for fp in fparams for ca in cargs
                when (pure-term-cat-p ca) do (push (cons fp :cat) (problem-guards (cdddr it)))))))))

(defun explode-tabulate-cands (home idx-col lcol fcs)
  (when fcs
    (let ((row-seqs (map 'simple-vector
                         (lambda (cs l)
                           (and cs (remove-if-not (lambda (s) (and (simple-vector-p s) (= (length s) l))) cs)))
                         fcs lcol)))
      (if (some (lambda (cs rs) (and cs (zerop (length rs)))) fcs row-seqs)
          :empty
          (map 'simple-vector
               (lambda (r i) (let ((rs (svref row-seqs r))) (and rs (map 'simple-vector (lambda (s) (svref s i)) rs))))
               home idx-col)))))

(defun pull-hof-tabulate (ctx args f-var cur-sp cur-fib cur-cols stack rmap ledger)
  "Explode a TABULATE HOF spine (used by dual-chart HOFs and fallback when no :HOF-WITNESS applies)."
  (let ((cur-w (fiber-wanted cur-fib)) (len-tm (first args)) (lam-tm (second args)))
    (unless (and (lam-arity-p lam-tm 1) (not (term-mentions-var-p len-tm f-var)))
      (return-from pull-hof-tabulate nil))
    (let ((lcol (eval-on-space len-tm cur-sp cur-cols ledger)))
      (when (valid-hof-lengths-p lcol cur-w t)
        (let ((per-row (map 'simple-vector
                            (lambda (w l) (if (none-p w) (make-array l :initial-element *none*) w))
                            cur-w lcol)))
          (multiple-value-bind (pos-sp home idx-col) (explode cur-sp lcol :name :positions)
            (let* ((etp (term-type (term-body lam-tm)))
                   (ecands (explode-tabulate-cands home idx-col lcol (fiber-candidates cur-fib)))
                   (efib (make-relational-fiber pos-sp etp
                                                :exact (element-column (reindex home per-row) idx-col)
                                                :candidates (and (not (eq ecands :empty)) ecands)
                                                :empty-p (eq ecands :empty))))
              (unless (fiber-empty-p efib)
                (step-hof-exploded ctx (term-body lam-tm) pos-sp home
                                   (list (cons (term-head (first (term-head lam-tm))) idx-col))
                                   efib cur-sp cur-cols stack rmap ledger)))))))))

;;; Bespoke 1-hole HOF AST walkers (PULL-HOF-WHERE-EXTREMUM, PULL-HOF-AT, PULL-HOF-EXPLODED-AT,
;;; KNOWN-SEQ-INDEX-FIBER, PULL-HOF-SCAN, PULL-HOF-ORDER-BY, SEQ-SPINE-LENGTHS, HOF-ROW-FIBER,
;;; WHERE-CALL-ARGS, and the WHERE / GATHER+WHERE branches of PULL-HOF-SEQ) were retired from
;;; PULL-HOF-NODE: Generalized X2 traced-execution witness learning (LEARN-HOF-WITNESS /
;;; APPLY-HOF-WITNESS) derives exact, candidate-domain, and pairwise :ORD backward propagators
;;; directly from black-box execution traces and caches them as :HOF-WITNESS data in :INSTANCES /
;;; prelude.sexp (see v2/notes/retired-mechanisms.md).

(defun prefix-fold-endomap (p xs column ledger)
  (let* ((n (problem-n p)) (others (remove xs (context-variables p) :key #'car :test #'eq)))
    (unless (and (>= n 2) (problem-target p) (values-only-p column) (values-only-p (problem-target p))
                 (every (lambda (lf) (values-only-p (cdr lf))) others))
      (return-from prefix-fold-endomap nil))
    (let* ((2n (* 2 n))
           (sstack (concatenate 'simple-vector column
                                (map 'simple-vector
                                     (lambda (s) (if (plusp (length s)) (subseq s 0 (1- (length s))) *none*))
                                     column)))
           (ostacks (mapcar (lambda (lf) (concatenate 'simple-vector (cdr lf) (cdr lf))) others)))
      (multiple-value-bind (groups ngroups) (group-rows (cons sstack ostacks) 2n)
        (charge ledger :dependency 2n)
        (let ((rep (make-array ngroups :initial-element nil))
              (prev (make-array n :initial-element *none*)) (hits 0))
          (dotimes (q n) (unless (svref rep (svref groups q)) (setf (svref rep (svref groups q)) q)))
          (loop for r below n
                for q = (and (plusp (length (svref column r))) (svref rep (svref groups (+ n r))))
                when q do (setf (svref prev r) q) (incf hits))
          (and (>= hits 2) prev))))))

(defun pull-hof-prefix-fold (ctx init-tm lam-tm seq-tm f-var cur-sp cur-w cur-cols stack rmap ledger)
  (let* ((p (first ctx))
         (icol (and (null stack) (not (term-mentions-var-p seq-tm f-var))
                    (term-mentions-var-p lam-tm f-var) (eval-clean-col init-tm cur-sp cur-cols ledger)))
         (scol (and icol (eval-clean-col seq-tm cur-sp cur-cols ledger)))
         (prev (and scol (every (lambda (s iv y) (or (plusp (length s)) (cell= iv y))) scol icol cur-w)
                    (prefix-fold-endomap p seq-tm scol ledger))))
    (unless prev (return-from pull-hof-prefix-fold nil))
    (destructuring-bind (av xv) (term-head lam-tm)
      (multiple-value-bind (step-sp back) (subspace cur-sp (non-none-col prev) :name :prefix-fold)
        (let ((sw (reindex back cur-w))
              (pcols (list* (cons (term-head av) (reindex (reindex back prev) cur-w))
                            (cons (term-head xv)
                                  (map 'simple-vector (lambda (s) (svref s (1- (length s)))) (reindex back scol)))
                            (pulled-leaves back cur-cols))))
          (charge ledger :dependency (* 2 (space-n step-sp)))
          (when (= 1 (nth-value 1 (dependency sw (mapcar #'cdr pcols) (space-n step-sp))))
            (pull-hof-node ctx (term-body lam-tm) step-sp
                           (wrap-exact-fiber step-sp sw (term-type (term-body lam-tm)))
                           pcols stack (reindex back rmap) ledger)))))))

(defun pull-hof-fold (ctx args f-var cur-sp cur-fib cur-cols stack rmap ledger)
  (let ((init-tm (first args)) (lam-tm (second args)) (seq-tm (third args)))
    (when (and (lam-arity-p lam-tm 2) (not (term-mentions-var-p init-tm f-var)))
      (pull-hof-prefix-fold ctx init-tm lam-tm seq-tm f-var cur-sp (fiber-wanted cur-fib)
                            cur-cols stack rmap ledger))))

(defun consider-fault-repair-class (p bank target type n mc scored)
  (let* ((col (cls-col mc)) (fmask (map 'simple-vector #'fault-p col))
         (faults (count t fmask)) (clean (- n faults)))
    (when (and (<= 1 faults (max 1 (floor n 2))) (>= clean (max 2 (ceiling n 2)))
               (every (lambda (v y) (or (fault-p v) (and (not (status-p v)) (cell= v y)))) col target))
      (let* ((m1 (cls-term mc)) (build (lambda (patch) (app 'try m1 patch))))
        (unless (try-immediate-repair-patch p fmask target type bank build (1+ (cls-id mc)))
          (push (list (- (* 8d0 clean) (cls-size mc) faults) fmask build) scored)))))
  scored)

(defun pull-hof-fault-repair (p bank target type)
  (let ((n (length target)) (scored '()))
    (when (and bank (>= n 3))
      (loop for mc across (bank-all bank) while (and (active-p p) (<= (cls-size mc) 6))
            when (equal type (cls-type mc))
              do (setf scored (consider-fault-repair-class p bank target type n mc scored)))
      (if (active-p p) (top-repair-subproblems p scored target type "fault-sub")))))

(defun mask-fiber-vec (keep vec fill)
  (and vec (map 'simple-vector (lambda (k v) (if k v fill)) keep vec)))

(defun strip-try-fallback-fiber (cur-sp cur-fib fb-col type)
  (let ((keep (map 'simple-vector
                   (lambda (r fb)
                     (and (fiber-row-constrained-p cur-fib r)
                          (not (fiber-row-admits-cell-p cur-fib r fb))))
                   (iota-vector (space-n cur-sp)) fb-col)))
    (when (some #'identity keep)
      (make-relational-fiber
       cur-sp type
       :exact (mask-fiber-vec keep (fiber-exact cur-fib) *none*)
       :candidates (mask-fiber-vec keep (fiber-candidates cur-fib) nil)
       :intervals (mask-fiber-vec keep (fiber-intervals cur-fib) nil)
       :masks (mask-fiber-vec keep (fiber-masks cur-fib) -1)
       :conflicts (remove-if-not (lambda (c) (every (lambda (r) (svref keep r)) (car (canon-fiber-conflict c))))
                                 (fiber-conflicts cur-fib))))))

(defun pull-hof-try-1hole (ctx e1 e2 cur-sp cur-fib cur-cols stack rmap ledger)
  (let ((fb-col (eval-clean-col e2 cur-sp cur-cols ledger)))
    (when fb-col
      (let ((sfib (and *use-determined* (strip-try-fallback-fiber cur-sp cur-fib fb-col (term-type e1)))))
        (when (fiber-constrains-p sfib)
          (pull-hof-node ctx e1 cur-sp sfib cur-cols stack rmap ledger))))))

(defun pull-hof-try (ctx args f-vars cur-sp cur-fib cur-cols stack rmap ledger)
  (let ((p (first ctx)) (e1 (first args)) (e2 (second args)) (f-var (first f-vars))
        (cur-w (fiber-wanted cur-fib)))
    (cond ((and (cdr f-vars) (null stack) (eq cur-sp (problem-space p))
                (term-mentions-var-p e1 f-var) (term-mentions-var-p e2 (second f-vars)))
           (pull-hof-fault-repair p (problem-bank p) cur-w (problem-type p)))
          ((and (null (cdr f-vars)) (term-mentions-var-p e1 f-var) (not (term-mentions-var-p e2 f-var)))
           (pull-hof-try-1hole ctx e1 e2 cur-sp cur-fib cur-cols stack rmap ledger)))))

(defun consider-if-repair-class (cur-w type n bools mc scored)
  (let* ((dbit (bool-col-mask (map 'simple-vector (complement #'cell=) (cls-col mc) cur-w)))
         (diffs (logcount dbit)) (clean (- n diffs)))
    (if (and (>= clean (max 3 (ceiling (* 2 n) 3))) (<= 1 diffs (max 1 (floor n 3))))
        (reduce (lambda (acc gc) (consider-guard-repair-pair cur-w type n mc dbit clean gc acc))
                bools :initial-value scored)
        scored)))

(defun pull-hof-if (p f-vars cur-sp cur-fib)
  (let* ((cur-w (fiber-wanted cur-fib))
         (bank (problem-bank p)) (type (problem-type p)) (n (length cur-w))
         (bools (and (= 3 (length f-vars)) (eq cur-sp (problem-space p)) bank
                     (remove-if-not #'values-only-p
                                    (remove :bool (remove 4 (coerce (bank-all bank) 'list) :key #'cls-size :test #'<)
                                            :key #'cls-type :test-not #'eq)
                                    :key #'cls-col)))
         (scored '()) (checked 0))
    (when bools
      (loop for mc across (bank-all bank) while (and (<= (cls-size mc) 4) (<= checked 35))
            when (equal type (cls-type mc))
              do (incf checked) (setf scored (consider-if-repair-class cur-w type n bools mc scored)))
      (top-repair-subproblems p scored cur-w type "if-sub"))))

(defun pull-solver-cand-row (solvers cands knowns kcols r ledger)
  (let ((m (length cands)) (sp (make-space (length cands) :name :solver-cands)) (kept '()))
    (dolist (solver solvers)
      (let* ((scols (acons (term-head (solver-result solver)) cands
                           (mapcar (lambda (kv kc)
                                     (cons (term-head (car kv)) (make-array m :initial-element (svref kc r))))
                                   knowns kcols)))
             (invs (eval-on-space (solver-answer solver) sp scols ledger))
             (grds (and invs (eval-on-space (solver-guard solver) sp scols ledger))))
        (when grds
          (loop for inv across invs for g across grds
                when (and (eq g t) (not (status-p inv))) do (pushnew inv kept :test #'cell=)))))
    (and kept (coerce (nreverse kept) 'simple-vector))))

(defun step-hof-solver-row (solvers r cur-w fcs knowns kcols nw ncs ledger)
  (let* ((w (svref cur-w r)) (cs (and fcs (svref fcs r)))
         (src (cond ((not (none-p w)) (vector w)) ((and cs (<= 1 (length cs) 8)) cs))))
    (unless src (return-from step-hof-solver-row t))
    (let ((sc (pull-solver-cand-row solvers src knowns kcols r ledger)))
      (when (and sc (or (cdr solvers) (none-p w) (= 1 (length sc))))
        (if (= 1 (length sc)) (setf (svref nw r) (svref sc 0)) (setf (svref ncs r) sc))
        t))))

(defun pull-hof-solver (ctx cur-tm f-var cur-sp cur-fib cur-cols stack rmap ledger)
  (multiple-value-bind (solvers inner knowns) (find-spine-solver cur-tm f-var)
    (let ((kcols (and solvers (eval-clean-cols (mapcar #'cdr knowns) cur-sp cur-cols ledger))))
      (unless (and solvers (or (null knowns) kcols)) (return-from pull-hof-solver nil))
      (let* ((n (space-n cur-sp)) (cur-w (fiber-wanted cur-fib)) (fcs (fiber-candidates cur-fib))
             (nw (make-array n :initial-element *none*)) (ncs (make-array n :initial-element nil)))
        (dotimes (r n)
          (unless (step-hof-solver-row solvers r cur-w fcs knowns kcols nw ncs ledger)
            (return-from pull-hof-solver nil)))
        (let ((nfib (make-relational-fiber cur-sp (term-type inner) :exact nw
                                           :candidates (and (some #'identity ncs) ncs)
                                           :conflicts (fiber-conflicts cur-fib))))
          (and (fiber-constrains-p nfib)
               (pull-hof-node ctx inner cur-sp nfib cur-cols stack rmap ledger)))))))

(defun pull-hof-node (ctx cur-tm cur-sp cur-fib cur-cols stack rmap ledger)
  (unless (and (not (fiber-empty-p cur-fib)) (eq :app (term-kind cur-tm)))
    (return-from pull-hof-node nil))
  (let* ((f-vars (fourth ctx)) (f-var (first f-vars))
         (nm (op-name (term-head cur-tm))) (args (term-args cur-tm)))
    (cond ((eq nm 'try) (pull-hof-try ctx args f-vars cur-sp cur-fib cur-cols stack rmap ledger))
          ((eq nm 'if) (pull-hof-if (first ctx) f-vars cur-sp cur-fib))
          ((cdr f-vars) nil)
          ((and (eq nm 'call) (eq (first args) f-var))
           (pull-hof-call ctx (rest args) cur-sp cur-fib cur-cols rmap ledger))
          ((eq nm 'tabulate)
           (pull-hof-tabulate ctx args f-var cur-sp cur-fib cur-cols stack rmap ledger))
          ((eq nm 'fold) (pull-hof-fold ctx args f-var cur-sp cur-fib cur-cols stack rmap ledger))
          (t (pull-hof-solver ctx cur-tm f-var cur-sp cur-fib cur-cols stack rmap ledger)))))

(defun collect-parametric-cells (val pat tv acc)
  (cond ((status-p val) acc)
        ((eq pat tv) (cons val acc))
        ((and (seq-type-p pat) (simple-vector-p val))
         (let ((sub (second pat)))
           (loop for e across val do (setf acc (collect-parametric-cells e sub tv acc)))
           acc))
        ((and (consp pat) (eq :tuple (first pat)) (listp val))
         (loop for e in val for sp in (rest pat) do (setf acc (collect-parametric-cells e sp tv acc)))
         acc)
        (t acc)))

(defun hof-parametric-tvar (entry f-specs)
  "Return a :ANY or :EQ return type variable TV of ENTRY when no (:FN ...) hole produces TV (IRAE.md §10.3 #1)."
  (let* ((ret (entry-returns entry))
         (tv (cond ((type-variable-p ret) ret)
                   ((and (seq-type-p ret) (type-variable-p (second ret))) (second ret)))))
    (and tv (member (type-variable-sort tv) '(:any :eq))
         (notany (lambda (fs) (member tv (type-variables (third (second fs))))) f-specs)
         tv)))

(defun hof-param-source-col (lf p-cols n)
  (case (term-kind lf)
    (:var (cdr (assoc (term-head lf) p-cols)))
    (:const (make-array n :initial-element (term-head lf)))))

(defun hof-row-support-ok-p (srcs ret tv y)
  (let ((avail '()))
    (dolist (sc srcs)
      (when (status-p (cdr sc)) (return-from hof-row-support-ok-p t))
      (setf avail (collect-parametric-cells (cdr sc) (car sc) tv avail)))
    (every (lambda (w) (member w avail :test #'cell=))
           (collect-parametric-cells y ret tv '()))))

(defun hof-inst-parametric-support-ok-p (p entry f-specs d-alist p-cols)
  "Certified Reynolds-Wadler backward support refutation: when ENTRY cannot fabricate TV-typed cells,
every target TV-cell on row R must appear in the bound data leaves of D-ALIST on row R (IRAE.md §10.3 #1)."
  (let ((tv (hof-parametric-tvar entry f-specs)) (target (problem-target p)))
    (unless (and tv target (values-only-p target)) (return-from hof-inst-parametric-support-ok-p t))
    (let ((n (length target)) (srcs '()) (ret (entry-returns entry)))
      (dolist (da d-alist)
        (let ((pat (second (assoc (car da) (entry-params entry)))))
          (when (member tv (type-variables pat))
            (let ((col (hof-param-source-col (cdr da) p-cols n)))
              (unless col (return-from hof-inst-parametric-support-ok-p t))
              (push (cons pat col) srcs)))))
      (dotimes (r n t)
        (let ((rsrcs (mapcar (lambda (sc) (cons (car sc) (svref (cdr sc) r))) srcs)))
          (unless (hof-row-support-ok-p rsrcs ret tv (svref target r))
            (return-from hof-inst-parametric-support-ok-p nil)))))))

;;; --- Uniform Interpreter for Generalized X2 Learned :HOF-WITNESS Propagators ---

(defun witness-eval-sexp (sexp env-types sp cols ledger &optional allow-faults)
  (if (or (eq sexp t) (eq sexp 'true))
      (make-array (space-n sp) :initial-element t)
      (if (or (null sexp) (eq sexp 'false))
          (make-array (space-n sp) :initial-element nil)
          (let ((tm (ignore-errors (parse-term sexp env-types))))
            (and tm (if allow-faults
                        (eval-on-space tm sp cols ledger)
                        (eval-clean-col tm sp cols ledger)))))))

(defun witness-check-row-guards (w p row-types row-cols d-cols y-col ledger)
  (let ((pidx (hof-witness-perm-seq-idx w))
        (sidx (hof-witness-subseq-seq-idx w))
        (ltm (hof-witness-len-term w)))
    (and (or (null pidx)
             (every (lambda (y x) (multiset-stable-perm y x)) y-col (nth pidx d-cols)))
         (or (null sidx)
             (every (lambda (y x) (multiset-stable-positions y x)) y-col (nth sidx d-cols)))
         (or (null ltm)
             (let ((lc (witness-eval-sexp ltm row-types (problem-space p) row-cols ledger)))
               (and lc (every (lambda (y l) (and (simple-vector-p y) (eql (length y) l))) y-col lc)))))))

(defun witness-build-call-space (w p row-types row-cols d-cols y-col ledger)
  "Reconstruct call space (VALUES POS-SP HOME STEP-COL ARG-COLS COUNTS) from learned HOF-WITNESS W."
  (let ((nr (problem-n p)))
    (ecase (hof-witness-domain-mode w)
      (:chron
       (let ((counts (witness-eval-sexp (hof-witness-call-count-sexp w) row-types
                                        (problem-space p) row-cols ledger)))
         (when (and counts (every (lambda (c) (and (integerp c) (>= c 0))) counts) (some #'plusp counts))
           (multiple-value-bind (pos-sp home step-col) (explode (problem-space p) counts :name :hof-calls)
             (let* ((ctypes (cons (cons '%step :int) row-types))
                    (ccols (cons (cons '%step step-col)
                                 (mapcar (lambda (kc) (cons (car kc) (reindex home (cdr kc)))) row-cols)))
                    (acols (loop for asx in (hof-witness-arg-sexps w)
                                 for ac = (witness-eval-sexp asx ctypes pos-sp ccols ledger)
                                 unless ac do (return-from witness-build-call-space nil)
                                 collect ac)))
               (values pos-sp home step-col acols counts))))))
      (:source-set
       (destructuring-bind (scalars . seqs) (hof-witness-source-specs w)
         (let* ((row-elems (make-array nr))
                (counts (make-array nr :initial-element 0)))
           (dotimes (r nr)
             (let ((el (append (loop for si in scalars collect (svref (nth si d-cols) r))
                               (loop for qi in seqs append (coerce (svref (nth qi d-cols) r) 'list)))))
               (setf (svref row-elems r) (coerce el 'simple-vector)
                     (svref counts r) (length el))))
           (when (some #'plusp counts)
             (multiple-value-bind (pos-sp home step-col) (explode (problem-space p) counts :name :hof-calls)
               (let ((arg0 (make-array (space-n pos-sp))) (pos 0))
                 (dotimes (r nr)
                   (loop for v across (svref row-elems r) do (setf (svref arg0 pos) v) (incf pos)))
                 (values pos-sp home step-col (list arg0) counts))))))))))

(defun witness-out-positions (mode arg0 y-col counts)
  "Compute (VALUES OUT-POS OUT-RANK) on exploded call space under MODE (:SEQ-POS or :SCALAR-WIN)."
  (unless mode (return-from witness-out-positions (values t nil nil)))
  (let* ((tn (length arg0))
         (out-pos (make-array tn :initial-element -1))
         (out-rank (make-array tn :initial-element 0))
         (base 0))
    (loop for c across counts for y across y-col do
      (cond ((zerop c)
             (when (or (eq mode :scalar-win)
                       (not (and (simple-vector-p y) (zerop (length y)))))
               (return-from witness-out-positions (values nil nil nil))))
            (t
             (let ((avec (subseq arg0 base (+ base c))))
               (if (eq mode :seq-pos)
                   (let ((pos (multiset-stable-positions y avec)))
                     (unless pos (return-from witness-out-positions (values nil nil nil)))
                     (dotimes (j c)
                       (let ((p (aref pos j)))
                         (setf (svref out-pos (+ base j)) p
                               (svref out-rank (+ base j)) (if (>= p 0) p c)))))
                   (let ((win (position y avec :test #'cell=)))
                     (unless win (return-from witness-out-positions (values nil nil nil)))
                     (dotimes (j c)
                       (setf (svref out-pos (+ base j)) (if (= j win) 0 -1)
                             (svref out-rank (+ base j)) (if (= j win) 0 1))))))
             (incf base c))))
    (values t out-pos out-rank)))

(defun witness-eval-order-edges (w arg0 out-rank counts ledger)
  "Evaluate learned pairwise :ORD witness guards on within-row call pairs to produce FIBER-ORDERS."
  (let ((le-s (hof-witness-order-le-sexp w)) (lt-s (hof-witness-order-lt-sexp w)))
    (unless (or le-s lt-s) (return-from witness-eval-order-edges (values t nil)))
    (let ((u-idx '()) (v-idx '()) (s1 '()) (s2 '()) (o1 '()) (o2 '()) (eq-edges '()) (base 0))
      (loop for c across counts do
        (when (> (* c c) 1024) (return-from witness-eval-order-edges (values nil nil)))
        (dotimes (i c)
          (dotimes (j c)
            (when (/= i j)
              (let ((gi (+ base i)) (gj (+ base j)))
                (if (cell= (svref arg0 gi) (svref arg0 gj))
                    (push (list* gi gj nil) eq-edges)
                    (progn (push gi u-idx) (push gj v-idx)
                           (push i s1) (push j s2)
                           (push (svref out-rank gi) o1) (push (svref out-rank gj) o2)))))))
        (incf base c))
      (when (null u-idx) (return-from witness-eval-order-edges (values nil nil)))
      (let* ((np (length u-idx))
             (psp (make-space np :name :hof-ord-p))
             (ptypes '((%step1 . :int) (%step2 . :int) (%out1 . :int) (%out2 . :int)))
             (pcols (list (cons '%step1 (coerce (nreverse s1) 'simple-vector))
                          (cons '%step2 (coerce (nreverse s2) 'simple-vector))
                          (cons '%out1 (coerce (nreverse o1) 'simple-vector))
                          (cons '%out2 (coerce (nreverse o2) 'simple-vector))))
             (le-c (and le-s (witness-eval-sexp le-s ptypes psp pcols ledger)))
             (lt-c (and lt-s (witness-eval-sexp lt-s ptypes psp pcols ledger)))
             (edges eq-edges) (any-strict nil) (any-rel nil))
        (loop for u in (nreverse u-idx) for v in (nreverse v-idx) for k from 0 do
          (let ((st (and lt-c (eq t (svref lt-c k))))
                (le (and le-c (eq t (svref le-c k)))))
            (cond (st (push (list* u v t) edges) (setf any-strict t any-rel t))
                  (le (push (list* u v nil) edges) (setf any-rel t)))))
        (values (and any-rel (or (null lt-s) any-strict)) edges)))))

(defun witness-materialize-fiber (w pos-sp home step-col arg0 out-pos out-rank counts
                                  row-types row-cols d-cols ret-tp ledger)
  "Evaluate learned exact, candidate-domain, and pairwise order laws on POS-SP to build a FIBER."
  (let* ((tn (space-n pos-sp))
         (ctypes (append (and out-pos '((%out_pos . :int))) (cons (cons '%step :int) row-types)))
         (ccols (append (and out-pos (list (cons '%out_pos out-pos)))
                        (cons (cons '%step step-col)
                              (mapcar (lambda (kc) (cons (car kc) (reindex home (cdr kc)))) row-cols))))
         (exact (when (hof-witness-exact-laws w) (make-array tn :initial-element *none*)))
         (cands nil) (orders nil))
    (when exact
      (dolist (law (hof-witness-exact-laws w))
        (let ((gc (witness-eval-sexp (car law) ctypes pos-sp ccols ledger))
              (vc (witness-eval-sexp (cdr law) ctypes pos-sp ccols ledger t)))
          (unless (and gc vc) (return-from witness-materialize-fiber nil))
          (dotimes (k tn)
            (when (eq t (svref gc k))
              (let ((v (svref vc k)) (prev (svref exact k)))
                (when (or (status-p v) (and (not (none-p prev)) (not (cell= prev v))))
                  (return-from witness-materialize-fiber nil))
                (setf (svref exact k) v))))))
      (when (and (eq :bool ret-tp) (position *none* exact :test #'eq)
                 (not (and (position t exact) (position nil exact))))
        (return-from witness-materialize-fiber nil)))
    (when (hof-witness-cand-law w)
      (destructuring-bind (g-s sidx v-s) (hof-witness-cand-law w)
        (let ((gc (witness-eval-sexp g-s ctypes pos-sp ccols ledger))
              (vc (witness-eval-sexp v-s ctypes pos-sp ccols ledger))
              (sc (reindex home (nth sidx d-cols))))
          (unless (and gc vc) (return-from witness-materialize-fiber nil))
          (setf cands (make-array tn :initial-element nil))
          (dotimes (k tn)
            (when (eq t (svref gc k))
              (let* ((s (svref sc k)) (val (svref vc k))
                     (hits (and (simple-vector-p s) (not (status-p val))
                                (loop for j below (length s) when (cell= (svref s j) val) collect j))))
                (unless hits (return-from witness-materialize-fiber nil))
                (setf (svref cands k) (coerce hits 'simple-vector))))))))
    (multiple-value-bind (o-ok o-edges) (witness-eval-order-edges w arg0 out-rank counts ledger)
      (unless o-ok (return-from witness-materialize-fiber nil))
      (setf orders o-edges))
    (let ((fib (make-relational-fiber pos-sp ret-tp :exact exact :candidates cands :orders orders)))
      (and (fiber-constrains-p fib) fib))))

(defun apply-hof-witness (ctx w p f-var subst p-cols ledger)
  "Apply learned Generalized X2 HOF-WITNESS W to instantiate a backward fiber subproblem via PULL-HOF-CALL."
  (let* ((d-names (hof-witness-param-names w))
         (d-specs '()) (d-cols '()) (y-col (problem-target p)))
    (dolist (dn d-names)
      (let* ((pair (find dn subst :key (lambda (kv) (term-head (car kv))) :test #'eq))
             (col (and pair (eval-clean-col (cdr pair) (problem-space p) p-cols ledger))))
        (unless col (return-from apply-hof-witness nil))
        (push (cons dn (term-type (car pair))) d-specs)
        (push col d-cols)))
    (setf d-specs (nreverse d-specs) d-cols (nreverse d-cols))
    (let ((row-types (append d-specs (list (cons '%y (problem-type p)))))
          (row-cols (append (mapcar (lambda (ds c) (cons (car ds) c)) d-specs d-cols)
                            (list (cons '%y y-col)))))
      (unless (witness-check-row-guards w p row-types row-cols d-cols y-col ledger)
        (return-from apply-hof-witness nil))
      (multiple-value-bind (pos-sp home step-col arg-cols counts)
          (witness-build-call-space w p row-types row-cols d-cols y-col ledger)
        (when pos-sp
          (multiple-value-bind (op-ok out-pos out-rank)
              (witness-out-positions (hof-witness-out-pos-mode w) (first arg-cols) y-col counts)
            (when op-ok
              (let* ((f-atypes (second (term-type f-var)))
                     (ret-tp (third (term-type f-var)))
                     (fib (witness-materialize-fiber w pos-sp home step-col (first arg-cols)
                                                     out-pos out-rank counts row-types row-cols
                                                     d-cols ret-tp ledger)))
                (when fib
                  (let* ((avars (loop for tp in f-atypes for k from 0
                                      collect (var (intern (format nil "%HA~d" k) '#:lisploop2) tp)))
                         (cur-cols (append (mapcar (lambda (v c) (cons (term-head v) c)) avars arg-cols)
                                           (pulled-leaves home p-cols))))
                    (copy-list (pull-hof-call ctx avars pos-sp fib cur-cols home ledger))))))))))))

(defun eta-fvar-p (arg f-var)
  (or (eq arg f-var)
      (and (eq :lam (term-kind arg))
           (prim-app-p (term-body arg) 'call)
           (eq f-var (first (term-args (term-body arg))))
           (equal (term-head arg) (rest (term-args (term-body arg)))))))

(defun find-certified-hof-witness-by-name (name)
  "Look up a current :CERTIFIED :HOF-WITNESS for NAME in KERNEL-INSTANCES."
  (maphash (lambda (k row)
             (declare (ignore k))
             (when (and (eq :hof-witness (instance-row-trait row))
                        (eq name (instance-row-name row))
                        (eq :certified (instance-row-grade row))
                        (hof-witness-p (instance-row-data row))
                        (instance-current-p row))
               (return-from find-certified-hof-witness-by-name (instance-row-data row))))
           (kernel-instances *kernel*))
  nil)

(defun normalized-hof-witness-dispatch (ctx entry inst-ast p f-var p-cols ledger)
  "When UNFOLD-HOF-SPINE simplified INST-AST via certified inductive laws to a direct call (H2 ...)
whose operator H2 already has a current :CERTIFIED :HOF-WITNESS, apply H2's witness directly."
  (when (eq :app (term-kind inst-ast))
    (let* ((h2-nm (op-name (term-head inst-ast)))
           (hargs (term-args inst-ast))
           (w2 (and (not (eq h2-nm (entry-name entry)))
                    (find-certified-hof-witness-by-name h2-nm))))
      (when (and w2 (= 1 (count-if (lambda (a) (eta-fvar-p a f-var)) hargs)))
        (let ((dargs (remove-if (lambda (a) (eta-fvar-p a f-var)) hargs)))
          (when (and (= (length dargs) (length (hof-witness-param-names w2)))
                     (notany (lambda (da) (member f-var (term-variables da) :test #'eq)) dargs))
            (let ((h2-subst (mapcar (lambda (pn da) (cons (var pn (term-type da)) da))
                                    (hof-witness-param-names w2) dargs)))
              (apply-hof-witness ctx w2 p f-var h2-subst p-cols ledger))))))))

(defun pullback-one-hof-inst (p entry f-specs p-cvars p-cols root-rmap inst ledger)
  (destructuring-bind (d-alist . b) inst
    (unless (hof-inst-parametric-support-ok-p p entry f-specs d-alist p-cols)
      (return-from pullback-one-hof-inst nil))
    (let* ((c-params (mapcar (lambda (sp) (list (first sp) (substitute-type (second sp) b))) (entry-params entry)))
           (f-vars (mapcar (lambda (fs) (var (first fs) (substitute-type (second fs) b))) f-specs))
           (subst (mapcar (lambda (da) (cons (var (car da) (second (assoc (car da) c-params))) (cdr da))) d-alist))
           (raw-ast (entry-specialized-ast entry (mapcar #'second c-params)))
           (inst-ast (and raw-ast (unfold-hof-spine (substitute-free (canonical-term raw-ast 0) subst)
                                                    f-vars 0 (problem-space p) p-cols)))
           (bare-map-p (and inst-ast (eq :app (term-kind inst-ast))
                            (eq 'tabulate (op-name (term-head inst-ast)))
                            (<= (term-size (first (term-args inst-ast))) 2.1d0)))
           (root-fib (or (problem-fiber p) (wrap-exact-fiber (problem-space p) (problem-target p) (problem-type p))))
           (ctx (list p entry c-params f-vars subst bare-map-p p-cvars inst-ast)))
      (when inst-ast
        (or (and *use-learned-hof-witnesses* (null (cdr f-vars))
                 (not (eq :dual-chart (entry-origin entry)))
                 (normalized-hof-witness-dispatch ctx entry inst-ast p (first f-vars) p-cols ledger))
            (let ((w (and *use-learned-hof-witnesses* (null (cdr f-vars))
                          (not (eq :dual-chart (entry-origin entry)))
                          (ensure-hof-witness entry))))
              (if w
                  (apply-hof-witness ctx w p (first f-vars) subst p-cols ledger)
                  (copy-list (pull-hof-node ctx inst-ast (problem-space p) root-fib
                                            p-cols '() root-rmap ledger)))))))))

(defun pullback-ast-fiber (p entry &optional (ledger (search-ledger *search*)))
  "Pull P's target column backward through 1..3-hole higher-order *LIBRARY* or Stage-0 :PRELUDE
ENTRY's execution graph without host spy closures (§4.3, §6.2 P4a, §6.5)."
  (multiple-value-bind (f-sym f-type d-specs f-specs) (hof-entry-spec entry)
    (declare (ignore f-type))
    (let ((ret-b (and f-sym (match-type (entry-returns entry) (problem-type p) nil))))
      (when (and f-sym (not (eq ret-b :fail)) (problem-target p) (values-only-p (problem-target p)))
        (let* ((p-cvars (context-variables p))
               (p-cols (mapcar (lambda (cv) (cons (term-head (car cv)) (cdr cv))) p-cvars))
               (root-rmap (iota-vector (problem-n p))))
          (mapcan (lambda (inst) (pullback-one-hof-inst p entry f-specs p-cvars p-cols root-rmap inst ledger))
                  (hof-place-instantiations p entry d-specs f-specs p-cvars ret-b)))))))

(defun prelude-hof-admission-kind (p pe)
  (multiple-value-bind (f-sym f-type d-specs f-specs) (hof-entry-spec pe)
    (declare (ignore f-sym f-type))
    (let ((nf (length f-specs))
          (nseq-params (count-if #'seq-type-p d-specs :key #'second))
          (n (problem-n p)))
      (unless (and (plusp nf) (not (hof-entry-in-library-p pe))
                   (not (eq :fail (match-type (entry-returns pe) (problem-type p) nil))))
        (return-from prelude-hof-admission-kind nil))
      (cond ((= nf 1)
             ;; Require at least as many sequence leaves on P as sequence parameters on PE (e.g. >= 2 for ZIP_WITH)
             (and (>= (length (sequence-leaves p)) (max 1 nseq-params))
                  (if (seq-type-p (entry-returns pe))
                      (< (problem-depth p) 2)
                      (and (< (problem-tree-depth p) 2)
                           (boundary-where-eligible-p p)))
                  :admitted))
            ((and (< (problem-tree-depth p) 2) (not (has-repair-ancestor-p p))
                  (if (= nf 2)
                      (and (member 'try *grammar*) (>= n (if (sequence-leaves p) 6 8)))
                      (and (not (eq :bool (problem-type p))) (<= *min-residual-rows* n 128))))
             :repair)))))

(defun active-hof-entries (p)
  (let ((admitted '()) (reserve '()) (repairs '()) (n-lib 0)
        (bb (ensure-blackboard p)))
    (dolist (nm (and (zerop (problem-depth p)) *use-hof-routes* *library*))
      (let ((e (gethash nm (kernel-library-entries *kernel*))))
        (when (and e (not (eq :l1 (entry-tier e)))
                   (hof-entry-spec e)
                   (not (eq :fail (match-type (entry-returns e) (problem-type p) nil))))
          (incf n-lib)
          (if (or (bb-stage-woken-p bb :guarded-lib)
                  (and bb (member nm (bb-woken-lib-ops bb) :test #'eq))
                  (and (not (eq :l2 (entry-tier e)))
                       (or (not *use-scope-guards*) (entry-admitted-on-root-p (problem-root p) nm))))
              (push e admitted)
              (push e reserve)))))
    (dolist (pe (kernel-prelude-hofs *kernel*))
      (case (prelude-hof-admission-kind p pe)
        (:admitted (push pe admitted))
        (:repair (push pe repairs))))
    (values (nreverse admitted) (nreverse reserve) (nreverse repairs) (max 1 n-lib))))

(defun primal-seq-coupled-p (in-cols target lcol n ledger)
  (when (every (lambda (col)
                 (every (lambda (s l) (and (simple-vector-p s) (>= l 2) (= (length s) l))) col lcol))
               in-cols)
    (multiple-value-bind (pos home idx) (explode (make-space n) lcol :name :dual-primal)
      (let ((npos (space-n pos)))
        (when (>= npos 12)
          (charge ledger :dependency npos)
          (< (nth-value 1 (dependency (element-column (reindex home target) idx)
                                      (mapcar (lambda (c) (element-column (reindex home c) idx)) in-cols)
                                      npos))
             1))))))

(defun dual-chart-eligible-p (p)
  (let ((leaves (problem-leaves p)) (tp (problem-type p)))
    (and (null (problem-parent p)) *library*
         (or (eq *use-dual-charts* t) (and (eq *use-dual-charts* :auto) *use-symmetry*))
         (seq-type-p tp) (problem-target p) (values-only-p (problem-target p))
         (<= 1 (length leaves) 2)
         (every (lambda (lf) (and (equal tp (term-type (car lf))) (values-only-p (cdr lf)))) leaves))))

(defun build-one-dual-chart-picks (p dc leaves dtarg p-cvars p-cols root-rmap n-mult ledger)
  (let* ((stp (problem-type p)) (etp (second stp)) (phi (dual-chart-phi dc)) (psi (dual-chart-psi dc))
         (f-var (var 'f (fn-type (make-list (length leaves) :initial-element etp) etp)))
         (kv (bound-var (problem-depth p) :int))
         (dfib (wrap-exact-fiber (problem-space p) dtarg stp))
         (entry (make-entry :name phi :origin :dual-chart :work n-mult))
         (out '()))
    (dolist (dual-ins-p '(t nil) out)
      (let* ((wrapped (mapcar (lambda (lf) (if dual-ins-p (app phi (car lf)) (car lf))) leaves))
             (seq-dual (app 'tabulate (app 'length (first wrapped))
                            (lam (list kv)
                                 (apply #'app 'call f-var (mapcar (lambda (w) (app 'at w kv)) wrapped)))))
             (inst-ast (subst-var-by-name psi 'c seq-dual))
             (ctx (list p entry '() (list f-var) '() nil p-cvars inst-ast)))
        (setf out (nconc out (copy-list (pull-hof-node ctx seq-dual (problem-space p) dfib
                                                       p-cols '() root-rmap ledger))))))))

(defun dual-chart-hof-picks (p ledger)
  "Synthesize 1-hole dual-chart HOF subproblems (Psi (tabulate ... (call f (at (Phi x) i))))
via PULL-HOF-NODE across any (:SEQ E) carrier (retiring DUAL-CHART-ROUTE; §6.2 P4b, §9 Stage 5)."
  (unless (dual-chart-eligible-p p) (return-from dual-chart-hof-picks nil))
  (let* ((stp (problem-type p)) (target (problem-target p)) (n (problem-n p))
         (lcol (map 'simple-vector #'length target))
         (leaves (problem-leaves p)) (in-cols (mapcar #'cdr leaves))
         (charts (remove stp (scope-dual-charts) :key #'dual-chart-type :test-not #'equal)))
    (unless (and charts (primal-seq-coupled-p in-cols target lcol n ledger))
      (return-from dual-chart-hof-picks nil))
    (let ((p-cvars (context-variables p))
          (p-cols (mapcar (lambda (cv) (cons (term-head (car cv)) (cdr cv))) (context-variables p)))
          (root-rmap (iota-vector n))
          (n-mult (* 2 (max 1 (length charts))))
          (yvar (var 'y stp))
          (picks '()))
      (dolist (dc charts picks)
        (let ((dtarg (eval-clean-col (app (dual-chart-phi dc) yvar) (problem-space p)
                                     (list (cons 'y target)) ledger)))
          (when (and dtarg (every (lambda (s l) (and (simple-vector-p s) (= (length s) l))) dtarg lcol))
            (setf picks (nconc picks (build-one-dual-chart-picks
                                      p dc leaves dtarg p-cvars p-cols root-rmap n-mult ledger)))))))))

(defun has-hof-entries-p (p)
  (or (multiple-value-bind (adm res rep) (active-hof-entries p) (or adm res rep))
      (and (dual-chart-eligible-p p) (scope-dual-charts))))

(defun hof-pick-sub (pick) (cdddr pick))

(defun hof-pick-bound (pick)
  (let ((sub (hof-pick-sub pick)))
    (+ (1- (term-size (funcall (first pick) (hole '?b (problem-type sub)))))
       (problem-lower-bound sub))))

(declaim (ftype function total-search-tries))

(defun subproblem-pid-cost (sub raw-cost)
  "Scale multi-pick child SUB's predicted cost by its closed-loop PID stall multiplier when active."
  (if (and *use-anytime-pid* (problem-pid sub) (null (problem-held sub)))
      (max 1 (round (* raw-cost (exp (pid-out (problem-pid sub))))))
      raw-cost))

(defun update-subproblem-pick-pid (sub spent new-cls new-tries &optional (sig-bonus 0d0))
  "Update child SUB's closed-loop PID controller when competing picks share a parent route
(:HOF / :OBJECT), crediting live blackboard :FRAME (:HORA/:COORD) and :NOUN L1 cache signals."
  (when (and *use-anytime-pid*
             (active-p sub)
             (null (problem-solution sub))
             (or (>= spent (max 45000 (* 64 (max 1 (problem-n sub)))))
                 (and (plusp sig-bonus) (>= spent 2000))))
    (let* ((ctrl (or (problem-pid sub)
                     (setf (problem-pid sub)
                           (make-pid :kp 0.45d0 :ki 0.12d0 :kd 0.18d0 :cap 2.5d0))))
           (work-eq (* (max 1 (problem-n sub)) (+ (* 4 (max 0 new-cls)) (max 0 new-tries))))
           (raw-yield (min 1d0 (/ (float work-eq 1d0) (max 1d0 (float spent 1d0)))))
           (yield (if (problem-held sub)
                      1d0
                      (min 1d0 (+ raw-yield (float sig-bonus 1d0))))))
      (pid-update ctrl (- 0.25d0 yield) -0.40d0 1.25d0))))

(defun hof-pick-cost (pick)
  (let ((sub (hof-pick-sub pick)))
    (subproblem-pid-cost sub (* (second pick) (max 1 (problem-next-cost sub))))))

(defun complement-subspace-split (sub sol)
  (let ((bank (problem-bank sub)))
    (when (and bank (top-conditional-p sol))
      (destructuring-bind (g th el) (term-args sol)
        (let* ((g-cls (find g (bank-all bank) :key #'cls-term :test #'eq))
               (not-g (and g-cls (lookup bank (map 'simple-vector #'not (cls-col g-cls)) :bool))))
          (and not-g (app 'if (cls-term not-g) el th)))))))

(defun try-offer-hof-solution (p sub build n-hofs)
  (let* ((sol (problem-solution sub))
         (comp (complement-subspace-split sub sol)))
    (dolist (cand (if comp (list sol comp) (list sol)))
      (let ((ans (funcall build cand)))
        (when (and ans (satisfies-p p ans)
                   (or (not (top-conditional-p ans))
                       (<= (term-size ans) (1+ *max-size*))
                       (macro-conditional-supported-p p ans nil)))
          (offer p ans :alternatives (* n-hofs (max 1 (place sub))) :strict (top-conditional-p ans))
          (return))))))

(defun step-one-hof-pick (p active lib-hofs budget)
  (let* ((pick (first (stable-sort (copy-list active) #'< :key #'hof-pick-cost)))
         (sub (hof-pick-sub pick))
         (tag (third pick))
         (n-alts (cond ((integerp tag) tag) (tag lib-hofs) (t 1)))
         (sbud (if (= 4 (second pick))
                   (min budget (max 5000 (floor budget 2)))
                   budget))
         (multi-p (and *use-anytime-pid* (cdr active)))
         (s0 (if multi-p (ledger-total (search-ledger *search*)) 0))
         (c0 (if multi-p (search-classes *search*) 0))
         (t0 (if multi-p (total-search-tries) 0))
         (log0 (if multi-p (bb-log-cursor *blackboard*) 0)))
    (step-problem sub sbud)
    (when multi-p
      (update-subproblem-pick-pid sub
                                  (- (ledger-total (search-ledger *search*)) s0)
                                  (- (search-classes *search*) c0)
                                  (- (total-search-tries) t0)
                                  (bb-step-signal-bonus *blackboard* log0)))
    (when (and (null (problem-solution sub)) (problem-held sub)
               (not (fit-strict (problem-held sub)))
               (>= (problem-spent sub) (problem-confirm-limit sub)))
      (finalize sub))
    (when (problem-solution sub)
      (try-offer-hof-solution p sub (first pick) n-alts))
    (remove-if (lambda (h) (let ((s (hof-pick-sub h))) (or (problem-solution s) (closed-p s)))) active)))

(defun hof-bank-ready-p (p bank &optional (lv 2))
  (or (>= (bank-done bank) lv) (zerop (defer-behind-leaf-cost p 0))))

(defun hof-stage-due-p (p bank checked dcharts repairs reserve active)
  (or (not checked)
      (and dcharts (hof-bank-ready-p p bank 3))
      (and repairs (not (problem-held p)) (hof-bank-ready-p p bank 5))
      (and (null active) reserve (hof-bank-ready-p p bank 6))))

(defun hof-pending-work-p (p dcharts repairs reserve)
  (or dcharts reserve (and repairs (not (problem-held p)))))

(defun hof-library-route (p)
  "Top-down search route synthesized automatically from 1..3-hole higher-order (:FN ...) *LIBRARY*,
Stage-0 :PRELUDE, and polymorphic dual-chart entries via fiber-carried PULLBACK-AST-FIBER (§4.3, §6.2 P3/P4)."
  (let ((bank (ensure-bank p)) (checked nil) (dcharts (dual-chart-eligible-p p))
        (reserve '()) (repairs '()) (active '()) (lib-hofs 1))
    (flet ((pull-all (entries)
             (mapcan (lambda (e) (pullback-ast-fiber p e (search-ledger *search*))) entries)))
      (make-route
       :name :hof
       :cost (lambda ()
               (cond ((not (hof-bank-ready-p p bank)) (defer-behind-leaf-cost p (problem-n p)))
                     ((hof-stage-due-p p bank checked dcharts repairs reserve active) (problem-n p))
                     (active (reduce #'min active :key #'hof-pick-cost))
                     (t most-positive-fixnum)))
       :bound (lambda ()
                (cond (active (reduce #'min active :key #'hof-pick-bound))
                      ((or (not checked) (hof-pending-work-p p dcharts repairs reserve))
                       (+ 2 (max 1 (bank-done bank))))
                      (t most-positive-fixnum)))
       :step
       (lambda (budget)
         (block step
           (unless (hof-bank-ready-p p bank) (return-from step :working))
           (unless checked
             (setf checked t)
             (multiple-value-bind (adm res rep nlib) (active-hof-entries p)
               (setf reserve res repairs rep lib-hofs nlib active (pull-all adm))))
           (when (and (active-p p) dcharts (hof-bank-ready-p p bank 3))
             (setf dcharts nil active (nconc active (dual-chart-hof-picks p (search-ledger *search*)))))
           (when (and (active-p p) repairs (not (problem-held p)) (hof-bank-ready-p p bank 5))
             (setf active (nconc active (pull-all (shiftf repairs '())))))
           (when (and (null active) reserve (hof-bank-ready-p p bank 6))
             (setf active (pull-all (shiftf reserve '()))))
           (if active
               (setf active (step-one-hof-pick p active lib-hofs budget))
               (charge (search-ledger *search*) :split 1))
           (if (and (active-p p) (or active (hof-pending-work-p p dcharts repairs reserve)))
               :working :exhausted)))))))

;;; --- Polymorphic quotient-reading MITM clique-join route (§6.2 P4b, §9 Stage 5) ---

(defun make-clique-problem (parent space leaf res-type target)
  (let* ((prob (%make-problem :parent parent :space space :type res-type :leaves (list leaf) :target target
                              :fiber (make-relational-fiber space res-type :exact target)))
         (*grammar* '()) (*constants* '()))
    (ensure-bank prob)
    prob))

;;; Homomorphism pre-filtering (BUILD-CLIQUE-HOM-FILTERS / CLIQUE-HOM-ADMITS-P) was retired from
;;; CLIQUE-ROUTE: TRY-PARTNER-INVERSE already probes banks in O(1) via exploded qsolver inversion,
;;; making post-lookup homomorphism filtering tautological on :exact qsolvers and net-negative on
;;; non-hit levels (see v2/notes/retired-mechanisms.md).

(defun join-clique-qsolver (qs u-prob from-u k-prob from-k target space ledger stop-at hits)
  (let* ((s (qsolver-solver qs)) (unknown (and s (solver-unknown s)))
         (kvar (and s (first (remove unknown (term-variables (solver-term s)) :test #'eq))))
         (u-bank (problem-bank u-prob)) (k-bank (problem-bank k-prob)))
    (when (and s kvar)
      (loop for j below (bank-size k-bank) while (< (ledger-total ledger) stop-at)
            for kcls = (aref (bank-all k-bank) j)
            when (equal (term-type kvar) (cls-type kcls)) do
              (let* ((admit (lambda (ucls)
                              (or (>= j from-k) (>= (cls-id ucls) from-u))))
                     (hit (try-partner-inverse u-prob kcls s u-bank target space kvar unknown 1 ledger admit)))
                (if hit (push hit hits)))))
    hits))

(defun offer-best-clique-hit (p hits n-qsolvers)
  (let* ((sorted (sort (remove-duplicates hits :test #'eq :key #'car)
                       (lambda (a b)
                         (let ((sa (term-size (car a))) (sb (term-size (car b))))
                           (if (= sa sb) (< (cdr a) (cdr b)) (< sa sb))))))
         (best-hit (first sorted)) (best (car best-hit)) (min-s (term-size best)))
    (loop for (alt) in (and (search-alternates *search*) (rest sorted))
          when (= (term-size alt) min-s)
            do (pushnew alt (gethash best (search-alternates *search*))))
    (offer p best :alternatives (* (max 1 n-qsolvers) (cdr best-hit)))))

(defun clique-ready-p (p main-bank sz)
  (let ((lr (leaf-route-of p)))
    (or (null lr) (eq :exhausted (route-status lr))
        (and (or (>= (bank-done main-bank) 4)
                 (and (>= (bank-done main-bank) 3) (> (problem-spent p) 6000000)))
             (> (effective-route-cost p lr) 2000000)
             (or (< sz 4) (> (problem-spent p) 15000000))))))

(defun collect-clique-level-hits (qsolvers p0 prev0 p1 prev1 target space ledger stop-at)
  (let ((hits '()))
    (dolist (qs qsolvers hits)
      (when (and (< (ledger-total ledger) stop-at)
                 (or (zerop (qsolver-pos qs))
                     (not (find (qsolver-op qs) qsolvers
                                :key (lambda (q) (and (zerop (qsolver-pos q)) (qsolver-op q)))))))
        (setf hits (join-clique-qsolver qs p0 prev0 p1 prev1 target space ledger stop-at hits)
              hits (join-clique-qsolver qs p1 prev1 p0 prev0 target space ledger stop-at hits))))))

(defun clique-route (p)
  (let* ((main-bank (ensure-bank p)) (space (problem-space p)) (n (problem-n p))
         (target (problem-target p)) (res-type (problem-type p))
         (leaves (problem-leaves p)) (p0 nil) (p1 nil)
         (idx0 0) (idx1 0) (sz 1) (max-sz 5))
    (make-route
     :name :law
     :cost (lambda ()
             (cond ((> sz max-sz) most-positive-fixnum)
                   ((clique-ready-p p main-bank sz) (* n (expt 15 (min 4 sz))))
                   (t (defer-behind-leaf-cost p))))
     :bound (lambda () (if (> sz max-sz) most-positive-fixnum (+ 1 (* 2 (max 2 sz)))))
     :step
     (lambda (budget)
       (block step
         (let* ((ledger (search-ledger *search*)) (stop-at (+ (ledger-total ledger) budget))
                (qsolvers (remove res-type (scope-qsolvers) :key #'qsolver-res-type :test-not #'equal)))
           (when (or (null qsolvers) (<= budget 0) (> sz max-sz) (not (active-p p))
                     (not (clique-ready-p p main-bank sz)))
             (return-from step :exhausted))
           (unless p0
             (setf p0 (make-clique-problem p space (first leaves) res-type target)
                   p1 (make-clique-problem p space (second leaves) res-type target)))
           (incf sz)
           (let ((ebud (if (< sz 5) budget (max 0 (- budget (min 2000000 (floor budget 8))))))
                 (b0 (problem-bank p0)) (b1 (problem-bank p1)))
             (enumerate b0 sz ledger (floor ebud 2))
             (enumerate b1 sz ledger (- ebud (floor ebud 2)))
             (let ((prev0 idx0) (prev1 idx1))
               (setf idx0 (bank-size b0) idx1 (bank-size b1))
               (let ((hits (collect-clique-level-hits qsolvers p0 prev0 p1 prev1 target
                                                      space ledger stop-at)))
                 (unless hits (return-from step (if (> sz max-sz) :exhausted :working)))
                 (offer-best-clique-hit p hits (length qsolvers))
                 :exhausted)))))))))

(defun sequence-leaves (p &optional element-type)
  (remove-if-not (lambda (leaf)
                   (let ((type (term-type (car leaf))))
                     (and (seq-type-p type)
                          (or (null element-type) (equal element-type (second type)))
                          (values-only-p (cdr leaf)))))
                 (problem-leaves p)))

(defun solver-applicable-to-root-p (s ptype ltypes)
  (let ((tb (and (>= (solver-share s) 9/10)
                 (or *law-solvers* (opdef-library (op-def (term-head (solver-term s)))))
                 (match-type (term-type (solver-unknown s)) ptype nil))))
    (and tb (not (eq tb :fail))
         (every (lambda (v)
                  (or (eq v (solver-unknown s))
                      (some (lambda (lt) (not (eq :fail (match-type (term-type v) lt tb)))) ltypes)))
                (term-args (solver-term s))))))

(defun root-conservation-eligible-p (p)
  (and (null (problem-parent p))
       (let ((ltypes (mapcar (lambda (l) (term-type (car l))) (problem-leaves p))))
         (or (>= (count :int ltypes) 2)
             (some (lambda (s) (solver-applicable-to-root-p s (problem-type p) ltypes))
                   (effective-law-solvers))))))

(defun root-homomorphism-eligible-p (p)
  (and (null (problem-parent p))
       (problem-target p)
       (values-only-p (problem-target p))
       (>= (problem-n p) 2)
       (or (seq-type-p (problem-type p))
           (eq :int (problem-type p)))))

(defun add-root-reorient-routes (p type tdepth add-fn)
  (cond ((and (eq *use-laws* t) (< tdepth 5)) (funcall add-fn (law-route p)))
        ((and (eq *use-laws* :auto) *use-symmetry* (root-conservation-eligible-p p))
         (funcall add-fn (law-route p :gated t))))
  (let ((leaves (problem-leaves p)))
    (when (and (null (problem-parent p)) *library* (seq-type-p type) (= 2 (length leaves))
               (clique-cuts-active-p)
               (find type (scope-qsolvers) :key #'qsolver-res-type :test #'equal))
      (funcall add-fn (clique-route p)))))

(defun make-lazy-unnest (space lengths name)
  (let ((made nil))
    (lambda ()
      (values-list (or made (setf made (multiple-value-list (explode space lengths :name name))))))))

(defun coord-sequence-leaves (p &optional element-type)
  "Up to 4 guard-admitted unary *LIBRARY* sequence coordinates on root problem P matching ELEMENT-TYPE."
  (when (and (null (problem-parent p)) *library*)
    (loop for leaf in (ensure-problem-coords p)
          for tp = (term-type (car leaf))
          when (and (seq-type-p tp)
                    (or (null element-type) (equal element-type (second tp)))
                    (values-only-p (cdr leaf)))
            collect leaf into hits
          when (= (length hits) 4) return hits
          finally (return hits))))

(defun add-sequence-routes (p type target add-fn)
  (funcall add-fn (tabulate-route p))
  (loop for leaf in (and *use-scan* (some (lambda (y) (> (length y) 1)) target)
                         (append (sequence-leaves p) (coord-sequence-leaves p)))
        when (every (lambda (y s) (= (length y) (length s))) target (cdr leaf))
          do (funcall add-fn (scan-route p leaf)))
  ;; selection: guard and determined column from ORDER-FIBER
  (loop for leaf in (sequence-leaves p (second type))
        for kept = (map 'simple-vector (lambda (y s) (kept-positions y s *use-determined*))
                        target (cdr leaf))
        when (every #'identity kept) do
          (let ((unnest (make-lazy-unnest (problem-space p) (map 'simple-vector #'length (cdr leaf))
                                          :input-positions)))
            (if *use-alignment*
                (funcall add-fn (aligned-route p leaf unnest (and *use-determined* kept))))
            (funcall add-fn (select-route p leaf unnest kept))))
  ;; covariant single-point pushforward dual to GATHER selection
  (dolist (leaf (sequence-leaves p (second type)))
    (when (scatter-point-eligible-leaf-p target (cdr leaf))
      (funcall add-fn (scatter-point-route p leaf))))
  ;; 1D induced linear-order geometry: (order_by xs (lambda (v) ?key))
  (when *use-order-by*
    (dolist (leaf (sequence-leaves p (second type)))
      (multiple-value-bind (ok pos-sp home elem-col ofib)
          (order-by-fiber (problem-space p) target (cdr leaf) :int)
        (when ok
          (funcall add-fn (order-by-route p leaf pos-sp home elem-col ofib)))))))

(defun add-scalar-routes (p type target add-fn)
  (dolist (leaf (sequence-leaves p))
    (let ((pairs (fold-prefix-pairs p (car leaf) (cdr leaf))))
      (if (>= (length pairs) 2) (funcall add-fn (fold-prefix-route p leaf pairs))))
    (funcall add-fn (fold-route p leaf)))
  (unless (numeric-type-p type) (return-from add-scalar-routes nil))
  (let* ((unnests (loop for leaf in (sequence-leaves p)
                        for counts = (map 'simple-vector #'length (cdr leaf))
                        collect (list leaf counts (make-lazy-unnest (problem-space p) counts :element-positions))))
         (agg-specs (loop for name in (aggregate-functions type type)
                          append (loop for (leaf counts unnest) in unnests
                                       for st = (aggregate-preimage-status name type counts target)
                                       unless (eq st :impossible)
                                         collect (list name leaf counts unnest (eq st :defer))))))
    (dolist (spec agg-specs)
      (destructuring-bind (name leaf counts unnest defer-p) spec
        (funcall add-fn (aggregate-route p name (app 'length (car leaf)) counts unnest
                                         (max 1 (length agg-specs)) defer-p type))))))

(defun add-index-routes (p type target add-fn)
  (dolist (leaf (sequence-leaves p type))
    (multiple-value-bind (ok wanted counts fib) (index-fiber (problem-space p) target (cdr leaf))
      (declare (ignore counts))
      (if ok (funcall add-fn (index-route p leaf wanted fib))))))

;;; --- Anytime Closed-Loop PID Active-Sample CEGIS Route (:SAMPLE) ---
;;;
;;; References:
;;;   - docs/arc_agi_2_deep_8pass_report.md §4.1 (10x-25x cell-budget dilution on 30x30 exploded grids)
;;;   - docs/v2_kernel_assessment_and_experiments.md §6.1, §7
;;;
;;; Regulates active subspace resolution m(t) in [48..N] on large target spaces (N >= *MIN-SAMPLE-ROWS*)
;;; via a discrete PID controller tracking full-space counterexample rate |R_ce|/N:
;;;   - Starts on a stratified 48-row witness mask (covering parent boundaries, every distinct target
;;;     symbol, and leaf!=target edit sites) so 64-bit fixnum splits and bank enumeration run up to
;;;     56x deeper per cell budget.
;;;   - Immediately tests any held or accepted subproblem fit across all N rows of P; zero-error fits
;;;     are offered directly to P (100% full-space verified), while counterexamples feed PID-UPDATE
;;;     to grow m(t) adaptively and damp route priority if repeated aliasing occurs.

(defun sample-route-eligible-p (p)
  (and *use-anytime-pid*
       (>= (problem-n p) *min-sample-rows*)
       (problem-target p)
       (values-only-p (problem-target p))
       (not (problem-projected p))
       (not (equal "sample" (problem-label p)))
       (member (type-kind (problem-type p)) '(:int :bool :gf))))

(defun initial-sample-mask (p &optional (cap 48))
  "Select a deterministic stratified CAP-row witness mask across parent boundaries, distinct target
values, leaf!=target diff positions, and uniform strides."
  (let* ((n (problem-n p))
         (target (problem-target p))
         (home (problem-home p))
         (mask (make-array n :initial-element nil))
         (picked 0)
         (val-cnt (make-hash-table :test 'equal))
         (diff-cols (loop for (tm . col) in (problem-leaves p)
                          when (and (equal (problem-type p) (term-type tm)) (values-only-p col))
                            collect col)))
    (flet ((take (r)
             (when (and (< picked cap) (< -1 r n) (null (svref mask r)))
               (setf (svref mask r) t)
               (incf picked))))
      ;; 0. Prior CEGIS / CEGAR witness counterexamples published on the blackboard for SPACE
      (dolist (wr (bb-witness-rows (ensure-blackboard p) (problem-space p)))
        (take wr))
      ;; 1. First and last index of each parent example along HOME
      (when (and home (plusp n))
        (take 0) (take (1- n))
        (loop for r from 1 below n
              while (< picked (floor cap 4))
              unless (eql (svref home r) (svref home (1- r)))
                do (take (1- r)) (take r)))
      ;; 2. Up to 3 witnesses for every distinct target value (preserves rare foreground symbols)
      (dotimes (r n)
        (when (>= picked (floor (* 5 cap) 8)) (return))
        (let* ((y (svref target r))
               (c (gethash y val-cnt 0)))
          (when (< c 3)
            (setf (gethash y val-cnt) (1+ c))
            (take r))))
      ;; 3. Leaf!=target edit witnesses
      (when diff-cols
        (let ((step (max 1 (floor n (max 1 (- cap picked))))))
          (loop for r from 0 below n by step
                while (< picked (floor (* 7 cap) 8))
                when (some (lambda (dc) (not (cell= (svref target r) (svref dc r)))) diff-cols)
                  do (take r))))
      ;; 4. Uniform stride fill up to CAP
      (let ((step (max 1 (floor n (max 1 (- cap picked))))))
        (loop for r from 0 below n by step while (< picked cap) do (take r)))
      (loop for r below n while (< picked cap) do (take r)))
    mask))

(defun sample-counterexamples (p vcols cand ledger)
  "Pose a :CEGIS question on the propagator blackboard testing CAND across all N rows of P."
  (values (bb-ask-cegis (ensure-blackboard p) (problem-space p) cand (problem-target p) vcols ledger)))

(defun expand-sample-mask-pid (mask ce-rows n m pid)
  "Feed counterexample rate |CE-ROWS|/N into PID and fold an adaptive strided witness slice into MASK."
  (let* ((nce (length ce-rows))
         (err (max 0.08d0 (/ (float nce 1d0) (float (max 1 n) 1d0))))
         (u (pid-update pid err 0d0 2d0))
         (want (min nce (max 8 (round (* m (+ 0.25d0 u))))))
         (step (max 1 (floor nce (max 1 want))))
         (added 0))
    (loop for idx from 0 below nce by step
          while (< added want)
          for r = (nth idx ce-rows)
          unless (svref mask r)
            do (setf (svref mask r) t) (incf added))
    (dolist (r ce-rows)
      (when (>= added want) (return))
      (unless (svref mask r)
        (setf (svref mask r) t) (incf added)))
    (count t mask)))

(defun make-sample-subproblem (p mask)
  (multiple-value-bind (rows back) (subspace (problem-space p) mask :name :sample)
    (let ((sub (make-problem :label "sample" :space rows
                             :leaves (pulled-leaves back (problem-leaves p))
                             :bound (pulled-leaves back (problem-bound p))
                             :type (problem-type p)
                             :target (reindex back (problem-target p))
                             :depth (problem-depth p)
                             :hole (problem-hole p)
                             :construct (problem-requirement p)
                             :home (and (problem-home p) (reindex back (problem-home p))))))
      (dolist (g (problem-guards p))
        (when (eq :cat (cdr g)) (pushnew g (problem-guards sub) :test #'equal)))
      (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (or (problem-baseline p) 0)))
      sub)))

(defun sample-sub-ruled-out-smaller-p (sub cand)
  "True only when SUB exhaustively ruled out every smaller term than CAND on S <= P and finished
own-level rival comparison (sound contrapositive: no smaller term fits P)."
  (let ((held (problem-held sub)))
    (and (eq cand (problem-solution sub))
         held
         (not (top-conditional-p cand))
         (<= (term-size cand) *max-size*)
         (smaller-terms-ruled-out-p sub held)
         (every (lambda (r)
                  (and (>= (funcall (route-bound r)) (rule-size held))
                       (not (funcall (route-own r)))))
                (open-routes sub)))))

(defun sample-route (p)
  "Anytime PID-controlled active-sample CEGIS route (:SAMPLE) for large target spaces."
  (let ((bank (ensure-bank p))
        (n (problem-n p))
        (pid (make-pid :kp 0.75d0 :ki 0.20d0 :kd 0.25d0 :cap 3.0d0))
        (mask nil)
        (m 0)
        (sub nil)
        (cum-tries 0)
        (checked-held nil)
        (vcols nil))
    (make-route
     :name :sample
     :cost (lambda ()
             (cond ((not (hof-bank-ready-p p bank 3))
                    (defer-behind-leaf-cost p n))
                   ((null sub) (min n 64))
                   ((closed-p sub) most-positive-fixnum)
                   (t (round (* (max 1d0 (exp (max 0d0 (pid-out pid))))
                                (max m (problem-next-cost sub)))))))
     :bound (lambda ()
              (cond ((null sub) 3)
                    ((closed-p sub) most-positive-fixnum)
                    (t (problem-lower-bound sub))))
     :step (lambda (budget)
             (block step
               (unless (hof-bank-ready-p p bank 3) (return-from step :working))
               (unless vcols
                 (setf vcols (loop for (tm . col) in (context-variables p)
                                   collect (cons (term-head tm) col))))
               (unless sub
                 (setf mask (initial-sample-mask p 48)
                       m (count t mask))
                 (when (>= m (floor (* 3 n) 4)) (return-from step :exhausted))
                 (setf sub (make-sample-subproblem p mask)))
               (step-problem sub (min budget (max 16000 (* 512 (max 1 m)))))
               (when (and (null (problem-solution sub)) (problem-held sub)
                          (not (fit-strict (problem-held sub)))
                          (>= (problem-spent sub) (problem-confirm-limit sub)))
                 (finalize sub))
               (let ((cand (or (problem-solution sub)
                               (and (problem-held sub)
                                    (not (eq (held-term sub) checked-held))
                                    (held-term sub)))))
                 (when cand
                   (let ((ce (sample-counterexamples p vcols cand (search-ledger *search*))))
                     (cond (ce
                            (incf cum-tries (max 1 (problem-tries sub)))
                            (setf m (expand-sample-mask-pid mask ce n m pid)
                                  checked-held nil)
                            (when (>= m (floor (* 3 n) 4))
                              (return-from step :exhausted))
                            (setf sub (make-sample-subproblem p mask))
                            (return-from step :working))
                           (t
                            (setf checked-held cand)
                            (pid-update pid -0.15d0 -0.3d0 2d0)
                            (offer p cand
                                   :alternatives (max 2 (+ cum-tries (place sub)))
                                   :strict (top-conditional-p cand))
                            (when (and (problem-held p)
                                       (eq (held-term p) cand)
                                       (not (fit-strict (problem-held p)))
                                       (sample-sub-ruled-out-smaller-p sub cand))
                              (finalize p)))))))
               (if (and (active-p p) sub (not (closed-p sub))) :working :exhausted))))))

(defun make-routes (p)
  "The routes for P: a short fixed list keyed on the type of the hole, using CONSTRUCT-FIBER and
ORDER-FIBER both to guard constructs and to supply their determined wanted columns."
  (let ((type (problem-type p)) (target (problem-target p)) (tdepth (problem-tree-depth p))
        (routes (list (leaf-route p (search-ledger *search*)))))
    (unless (and target (values-only-p target)) (return-from make-routes routes))
    (flet ((add (r) (push r routes)))
      (if (and *use-projection* (not (problem-projected p)) (< tdepth 5)) (add (chart-route p)))
      (if (sample-route-eligible-p p) (add (sample-route p)))
      (add-root-reorient-routes p type tdepth #'add)
      (if (and *use-index* (< tdepth 4)) (add-index-routes p type target #'add))
      (if (and *use-object-spaces* (object-space-eligible-p p)) (add (object-space-route p)))
      (if (and (< tdepth 4) (has-hof-entries-p p)) (add (hof-library-route p)))
      (when (and (< (problem-depth p) 2) (< tdepth 5))
        (case (type-kind type)
          (:seq (add-sequence-routes p type target #'add))
          (:tuple (add (tuple-route p)))
          (t (add-scalar-routes p type target #'add)))))
    (nreverse routes)))

(defun open-routes (p) (remove :exhausted (problem-routes p) :key #'route-status))

(declaim (ftype function route-cost-multiplier))

(defun route-confirm-cap (p r)
  (let* ((lim (problem-confirm-limit p))
         (held (problem-held p))
         (mult (route-cost-multiplier p r)))
    (if (or (null held) (fit-strict held) (<= mult *targetless-route-prior*) (> (rule-size held) *max-size*))
        lim
        (min lim (+ (fit-find-spent held)
                    (max 400 (* 25 (problem-n p))
                         (ceiling (* *targetless-route-prior* (max 0 (- lim (fit-find-spent held)))) mult)))))))

(defun live-routes (p)
  "The routes of P that may be stepped next."
  (let ((open (open-routes p)) (held (problem-held p)))
    (when (null held) (return-from live-routes open))
    (let ((rivals (remove-if-not (lambda (r) (< (funcall (route-bound r)) (rule-size held))) open)))
      (or (cond ((and (fit-strict held) (find :leaf rivals :key #'route-name)) rivals)
                ((< (problem-spent p) (problem-confirm-limit p))
                 (remove-if-not (lambda (r) (< (problem-spent p) (route-confirm-cap p r))) rivals)))
          (remove-if-not #'funcall open :key #'route-own)))))

(defun smaller-terms-ruled-out-p (p held)
  "True when P's leaf route has enumerated every size below that of the term HELD."
  (let ((leaf (leaf-route-of p)))
    (or (null leaf) (>= (funcall (route-bound leaf)) (rule-size held)))))

(defun settle (p)
  "Close P if no route is left that could change its answer: accept the held term, or mark P exhausted."
  (unless (and (problem-routes p) (not (closed-p p)) (null (live-routes p)))
    (return-from settle nil))
  (let ((held (problem-held p)))
    (when (or (null held) (and (fit-strict held) (not (smaller-terms-ruled-out-p p held))))
      (setf (problem-exhausted p) t)
      (return-from settle nil))
    (let ((cut (remove-if-not (lambda (r) (< (funcall (route-bound r)) (rule-size held))) (open-routes p))))
      (when cut
        (push (format nil "~a: ~a was accepted before every smaller term was ruled out (~{~a~^, ~})"
                      (problem-label p) (fit-term held)
                      (mapcar (lambda (r) (format nil "~(~a~) reached size ~d" (route-name r)
                                                  (nodes (1- (funcall (route-bound r))))))
                              cut))
              (search-notes *search*))))
    (finalize p)))

(defun confirming-under-prior-p (p)
  "True while P holds a non-strict fit awaiting confirmation under target-less route prior deferral."
  (and (> *targetless-route-prior* 1)
       (problem-held p) (not (fit-strict (problem-held p)))
       (< (problem-spent p) (problem-confirm-limit p))))

(defun route-cost-multiplier (p r)
  "Prior + structural route multiplier for R on P (retiring offline global REFLECT-POLICY in favor
of static *TARGETLESS-ROUTE-PRIOR* + live intra-episode ROUTE-PID driven by propagator signals;
docs/v2_kernel_assessment_and_experiments.md §4)."
  (let* ((rname (route-name r))
         (base-key (if (consp rname) (first rname) rname))
         (targetless (funcall (route-targetless r))))
    (unless targetless (return-from route-cost-multiplier 1))
    (when (and *use-scope-guards*
               (not (bb-stage-woken-p (ensure-blackboard p) :guarded-lib))
               (consp rname) (eq :aggregate base-key)
               (not (entry-admitted-on-root-p (problem-root p) (second rname))))
      (return-from route-cost-multiplier 24))
    (max (if (eq targetless :preimage-refuted) 16 1)
         (if (and *vocabulary* (plusp (problem-tree-depth p))) (* 4 *targetless-route-prior*) 1)
         *targetless-route-prior*)))

(defun effective-route-cost (p r)
  "Predicted step cost of route R on P, scaled by ROUTE-COST-MULTIPLIER and live closed-loop
ROUTE-PID pacing driven by search yield plus propagator :FRAME (:HORA/:COORD) and :NOUN signals."
  (let ((raw (funcall (route-cost r))))
    (when (>= raw (floor most-positive-fixnum 64)) (return-from effective-route-cost raw))
    (let* ((held (problem-held p))
           (base (* raw (max 1 (route-cost-multiplier p r)))))
      (if (and *use-anytime-pid* (route-pid r) (null held))
          (max 1 (round (* base (exp (pid-out (route-pid r))))))
          base))))

(defun problem-next-cost (p)
  "The predicted cost of the cheapest next step anywhere under P."
  (when (null (problem-routes p)) (return-from problem-next-cost (problem-n p)))
  (when (closed-p p) (return-from problem-next-cost most-positive-fixnum))
  (let ((live (live-routes p)) (conf-p (confirming-under-prior-p p)))
    (if (null live)
        1
        (reduce #'min live
                :key (lambda (r)
                       (let ((c (effective-route-cost p r)))
                         (if conf-p
                             (min c (max (problem-n p) (- (route-confirm-cap p r) (problem-spent p))))
                             c)))))))

;;; --- The Problem Memo across branches, HOLD-BACK checks, and tasks (docs/plan_v2c.md §7.4 #1, §11.2 X7) ---

(defstruct memo-key hash sig cols lterms)
;;; An entry is a solution and nothing else (defect A of docs/v2_integration_audit.md on branch
;;; weekend-astra: a verdict of one search was served to a search under other bounds). "Exhausted"
;;; and "undetermined" describe one search under its bounds, its policy and its pass; they are not
;;; refutations that hold for a later search, so they are not kept. A solution can be kept because
;;; a hit is checked again against the rows of the problem that asks (TRY-PROBLEM-MEMO).
(defstruct memo-entry key sexp evidence rivals)

(defun active-problem-memo-table ()
  (case *use-problem-memo*
    ((nil) nil)
    ((:task :frozen) (let ((bb (ensure-blackboard))) (and bb (bb-task-memo bb))))
    (t (kernel-problem-memo *kernel*))))

(defun lookup-problem-memo-entry (key)
  (flet ((hit-in (tbl)
           (and tbl (find-if (lambda (e) (memo-keys-equal-p key (memo-entry-key e)))
                             (gethash (memo-key-hash key) tbl)))))
    (or (hit-in (active-problem-memo-table))
        (and (eq *use-problem-memo* :frozen) (hit-in (kernel-problem-memo *kernel*))))))

(defun memo-var-name (k) (intern (format nil "%M~d" k) '#:lisploop2))
(defun memo-var (k type) (var (memo-var-name k) type))

(defun memo-var-p (v)
  (and (term-p v) (eq :var (term-kind v))
       (let ((s (symbol-name (term-head v))))
         (and (> (length s) 2) (char= #\% (char s 0)) (char= #\M (char s 1))))))

(defun templatize-term-ast (tm leaf-terms)
  (let ((pos (position tm leaf-terms :test #'eq)))
    (if pos
        (memo-var pos (term-type tm))
        (case (term-kind tm)
          (:app (app-op (term-head tm) (mapcar (lambda (a) (templatize-term-ast a leaf-terms)) (term-args tm))))
          (:lam (lam (term-head tm) (templatize-term-ast (term-body tm) leaf-terms)))
          (t tm)))))

(defun templatize-by-leaves (term leaf-terms)
  "Replace exact occurrences of P's LEAF-TERMS in TERM with positional (%M0, %M1, ...) placeholders.
Returns an s-expression template when no non-leaf free variables remain, or NIL."
  ;; The binders are renamed away from the names of the leaves first, so that a leaf named like a
  ;; binder is not mistaken for it.
  (let* ((vars (mapcan #'term-variables (copy-list leaf-terms)))
         (anon (templatize-term-ast (canonical-term term 0 (mapcar #'term-head vars)) leaf-terms)))
    (when (and (null (term-holes anon)) (every #'memo-var-p (term-variables anon)))
      (term->sexp anon))))

(defun instantiate-by-leaves (sexp leaf-terms expected-type)
  "Rehydrate a memoized leaf template SEXP against P's actual LEAF-TERMS in active scope."
  (let* ((env (loop for lf in leaf-terms for k from 0
                    collect (cons (memo-var-name k) (term-type lf))))
         (base (ignore-errors (parse-term sexp env expected-type))))
    (when (and base (equal (term-type base) expected-type) (term-in-scope-p base)
               (subsetp (term-operators base) (scope-names)))
      (let ((subst (loop for lf in leaf-terms for k from 0
                         collect (cons (memo-var k (term-type lf)) lf))))
        (substitute-free base subst)))))

(defun memoizable-problem-p (p)
  (and (problem-target p)
       (plusp (problem-n p))
       (<= (problem-n p) 256)
       (null (problem-owner p))
       (null (problem-variants p))
       (values-only-p (problem-target p))
       (every (lambda (lf) (values-only-p (cdr lf))) (problem-leaves p))))

(defun canonical-problem-row-order (all-cols n)
  "Permutation of 0..N-1 sorting rows lexicographically by ALL-COLS under CANONICAL-CELL<."
  (stable-sort (iota-vector n)
               (lambda (a b)
                 (loop for c in all-cols for ca = (svref c a) and cb = (svref c b)
                       unless (cell= ca cb) return (canonical-cell< ca cb)))))

(defun canonical-memo-leaves (leaves target n)
  "Canonicalize order within equal-(type, size) leaf blocks by row-permutation-invariant (leaf, target)
profiles so symmetric subproblems (f a b) and (f b a) hit one memo entry."
  (let ((specs (mapcar (lambda (lf) (cons (term-type (car lf)) (round (* 100 (term-size (car lf)))))) leaves)))
    (when (or (not *use-symmetry*) (null (cdr leaves))
              (= (length specs) (length (remove-duplicates specs :test #'equal))))
      (return-from canonical-memo-leaves leaves))
    (let ((profs (map 'simple-vector
                      (lambda (lf)
                        (let ((ord (canonical-problem-row-order (list (cdr lf) target) n)))
                          (vector (reindex ord (cdr lf)) (reindex ord target))))
                      leaves))
          (svec (coerce specs 'simple-vector))
          (lvec (coerce leaves 'simple-vector))
          (out (coerce leaves 'simple-vector)))
      (dolist (g (remove-duplicates specs :test #'equal) (coerce out 'list))
        (let ((pos (loop for i below (length svec) when (equal g (svref svec i)) collect i)))
          (loop for dst in pos
                for src in (stable-sort (copy-list pos) #'canonical-cell< :key (lambda (i) (svref profs i)))
                do (setf (svref out dst) (svref lvec src))))))))

(defun build-problem-memo-key (p ledger)
  (let* ((n (problem-n p))
         (leaves (canonical-memo-leaves (problem-leaves p) (problem-target p) n))
         (all-cols (cons (problem-target p) (mapcar #'cdr leaves)))
         (order (canonical-problem-row-order all-cols n))
         (s-cols (mapcar (lambda (c) (reindex order c)) all-cols))
         (lspecs (mapcar (lambda (lf) (cons (term-type (car lf)) (round (* 100 (term-size (car lf)))))) leaves))
         ;; The size bound and what it is measured in are part of the question: an answer found
         ;; under a larger bound, or other prices or constants, is not an answer under these.
         (sig (list n (problem-type p) lspecs *grammar* *library* *use-evidence* *price-by-names*
                    (and (eq *price-by-names* :use) *name-counts*) *strict-conditionals-only* *use-size-order*
                    *max-size* *size-measure* *prices* *constants* *categorical-const-cost* *use-laws* *use-symmetry*
                    *use-dual-charts* *use-clique-cuts* *use-hof-routes* *use-scope-guards*
                    *use-endomaps* *use-decode*))
         (h (reduce #'sb-int:mix (mapcar #'col-hash s-cols)
                    :initial-value (sxhash (list n (problem-type p) lspecs)))))
    (charge ledger :memo (* n (length all-cols)))
    (make-memo-key :hash h :sig sig :cols s-cols :lterms (mapcar #'car leaves))))

(defun memo-keys-equal-p (a b)
  (and (equal (memo-key-sig a) (memo-key-sig b))
       (every #'col= (memo-key-cols a) (memo-key-cols b))))

(defun try-problem-memo (p)
  "Check the active problem memo before creating P's routes; returns T when P closed from memo."
  (unless (and (or (active-problem-memo-table) (eq *use-problem-memo* :frozen))
               (memoizable-problem-p p))
    (return-from try-problem-memo nil))
  (let* ((key (build-problem-memo-key p (search-ledger *search*)))
         (hit (lookup-problem-memo-entry key)))
    (setf (problem-memo-probe p) key)
    (unless hit (return-from try-problem-memo nil))
    (let* ((leaf-terms (or (memo-key-lterms key) (mapcar #'car (problem-leaves p))))
           (inst (instantiate-by-leaves (memo-entry-sexp hit) leaf-terms (problem-type p))))
      (when (and inst (satisfies-p p inst))
        (loop for rsexp in (and (search-alternates *search*) (memo-entry-rivals hit))
              for rinst = (instantiate-by-leaves rsexp leaf-terms (problem-type p))
              when rinst unless (eq rinst inst)
                do (pushnew rinst (gethash inst (search-alternates *search*)) :test #'eq))
        (setf (problem-solution p) inst
              (problem-evidence p) (memo-entry-evidence hit)
              (problem-winner p) :memo)
        (bb-publish-solved-nouns! (ensure-blackboard p) p)
        t))))

(defun store-problem-memo (p)
  "Record P's solution in the problem memo, as a template over P's leaves. A problem that closed
without one leaves nothing: see MEMO-ENTRY."
  (let ((table (active-problem-memo-table)) (key (problem-memo-probe p)))
    (unless (and table key (problem-solution p) (< (hash-table-count table) *max-problem-memo-entries*)
                 (not (find-if (lambda (e) (memo-keys-equal-p key (memo-entry-key e)))
                               (gethash (memo-key-hash key) table))))
      (return-from store-problem-memo nil))
    (let* ((lterms (or (memo-key-lterms key) (mapcar #'car (problem-leaves p))))
           (sol (problem-solution p))
           (sexp (templatize-by-leaves sol lterms))
           (alts (and sexp (search-alternates *search*) (gethash sol (search-alternates *search*)))))
      (when sexp
        (push (make-memo-entry :key key :sexp sexp :evidence (problem-evidence p)
                               :rivals (remove nil (mapcar (lambda (r) (templatize-by-leaves r lterms)) alts)))
              (gethash (memo-key-hash key) table))))))

(defun total-search-tries ()
  (reduce #'+ (search-problems *search*) :key #'problem-tries))

(defun total-search-progress-cells ()
  "Dimensionally exact semantic progress volume in cell-equivalents across all spaces of *SEARCH*."
  (+ (loop for q in (search-problems *search*)
           sum (* (max 1 (problem-n q)) (problem-tries q)))
     (loop for sh in (search-banks *search*)
           sum (* 4 (max 1 (space-n (shared-space sh))) (bank-size (shared-bank sh))))))

(defun update-route-pacing-pid (p route spent new-cls new-tries got-fit status &optional (sig-bonus 0d0))
  "Update ROUTE's closed-loop PID pacing controller when competing routes are active on P,
counting bank classes, early comparisons, and live propagator :FRAME (:HORA/:COORD) / :NOUN signals."
  (when (and *use-anytime-pid*
             (not (eq status :exhausted))
             (or (>= spent (max 200000 (* 128 (max 1 (problem-n p)))))
                 (and (plusp sig-bonus) (>= spent 2000)))
             (cdr (open-routes p)))
    (let* ((ctrl (or (route-pid route)
                     (setf (route-pid route)
                           (make-pid :kp 0.45d0 :ki 0.12d0 :kd 0.18d0 :cap 2.5d0))))
           (work-eq (* (max 1 (problem-n p)) (+ (* 4 (max 0 new-cls)) (max 0 new-tries))))
           (raw-yield (min 1d0 (/ (float work-eq 1d0) (max 1d0 (float spent 1d0)))))
           (yield (if got-fit
                      1d0
                      (min 1d0 (+ raw-yield (float sig-bonus 1d0))))))
      (pid-update ctrl (- 0.25d0 yield) -0.45d0 1.25d0))))

(defun execute-route-step (p route budget before classes held sol)
  (let* ((tries-before (if *use-anytime-pid* (total-search-tries) 0))
         (log0 (if *use-anytime-pid* (bb-log-cursor *blackboard*) 0))
         (step-budget
           (if (and (confirming-under-prior-p p) (not (funcall (route-own route))))
               (min budget (max (problem-n p) (- (route-confirm-cap p route) (problem-spent p))))
               budget))
         (raw-predicted (if *record* (funcall (route-cost route))))
         (predicted (if *trace-steps* (effective-route-cost p route)))
         (prev-end (search-step-end *search*))
         (status (progn
                   (if (search-wakes *search*)
                       (setf (search-step-end *search*)
                             (min (or prev-end most-positive-fixnum) (+ before step-budget))))
                   (unwind-protect
                        (catch 'kw-step-pause (funcall (route-step route) step-budget))
                     (setf (search-step-end *search*) prev-end))))
         (spent (- (ledger-total (search-ledger *search*)) before))
         (new-cls (- (search-classes *search*) classes))
         (new-tries (if *use-anytime-pid* (- (total-search-tries) tries-before) 0))
         (sig-bonus (if *use-anytime-pid* (bb-step-signal-bonus *blackboard* log0) 0d0)))
    (if *record*
        (record-step p route raw-predicted spent new-cls (eq status :exhausted)))
    (if *trace-steps*
        (format t "~&step ~a/~(~a~): predicted ~:d, spent ~:d, total ~:d~@[, holds ~a~]~%"
                (problem-label p) (route-name route) predicted spent
                (ledger-total (search-ledger *search*)) (held-term p)))
    (incf (problem-spent p) (max 1 spent))
    (when (and (problem-held p) (not (eq held (problem-held p))))
      (setf (problem-winner p) route)
      (set-confirm-limit p))
    (if (and (problem-solution p) (not (eq sol (problem-solution p))))
        (setf (problem-winner p) route))
    (if (eq status :exhausted) (setf (route-status route) :exhausted))
    (update-route-pacing-pid p route spent new-cls new-tries
                             (or (not (eq held (problem-held p)))
                                 (not (eq sol (problem-solution p))))
                             status sig-bonus)
    (settle p)))

(defun note-init-closed-problem (p before classes memo-hit)
  (let ((spent (- (ledger-total (search-ledger *search*)) before)))
    (when (or memo-hit (plusp spent))
      (if memo-hit (incf (problem-spent p) (max 1 spent)))
      (if *record*
          (record-step p (and memo-hit :memo) (and memo-hit (problem-n p))
                       spent (- (search-classes *search*) classes) t)))))

(defun step-problem (p budget)
  "Take the one step under P that is predicted to be cheapest, within BUDGET. The first step
also makes P's routes, and what that costs is part of the step."
  (let* ((init-w (if (and (null (problem-parent p)) (null (problem-routes p)) (zerop (problem-spent p)))
                     (shiftf (search-init-work *search*) 0)
                     0))
         (before (- (ledger-total (search-ledger *search*)) init-w))
         (held (problem-held p))
         (sol (problem-solution p)) (classes (search-classes *search*))
         (was-closed (closed-p p)) (memo-hit nil) (*stepping* p)
         (bb (ensure-blackboard p))
         (*active-question* (or (and bb (gethash p (bb-problem-qids bb))) *active-question*)))
    (if (and (null (problem-routes p)) (not was-closed) (active-problem-memo-table))
        (setf memo-hit (try-problem-memo p)))
    (unless (or (closed-p p) (problem-routes p)) (setf (problem-routes p) (make-routes p)))
    (settle p)
    (if (and (closed-p p) (not was-closed)) (note-init-closed-problem p before classes memo-hit))
    (unless (closed-p p)
      (let ((route (first (sort (copy-list (live-routes p)) #'<
                                :key (lambda (r) (effective-route-cost p r))))))
        (execute-route-step p route budget before classes held sol)))
    (when (and (not was-closed) (closed-p p))
      (bb-settle-expand-question! bb p)
      (if (and (not memo-hit) (problem-memo-probe p))
          (store-problem-memo p)))))

(defun advance (p budget)
  "Spend up to BUDGET on P, one cheapest step at a time, in the search in hand (*SEARCH*).
Returns P's solution, or nil. P can be advanced again in the same search."
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger)))
    (loop
      (when (closed-p p) (return (problem-solution p)))
      (let ((left (- budget (- (ledger-total ledger) start))))
        (when (<= left 0) (return nil))
        (step-problem p left)))))
