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
(defvar *solvers* '() "Solvers found by reorientation, for the inverse row.")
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
(declaim (ftype function law-route effective-law-solvers))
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
;; Per second audit section 10 D9, keep endomaps on by default (confirmed on symmetry panel) and
;; leave chart levels 3-4, clique cuts, and dual charts off by default outside Phase 2 tests/suites.
(defvar *max-chart-size* 2
  "Largest single-column scalar bottleneck size tested passively by CHART-ROUTE (2 when nil).")
(defvar *use-endomaps* t
  "When true, TABULATE-ROUTE tests cross-space AT pullbacks and well-founded (:row positions) endomaps.")
(defvar *use-clique-cuts* :auto
  "Quotient clique-cut route control: T or :AUTO (under *USE-SYMMETRY*) joins 1-parameter clique banks.")
(defvar *use-dual-charts* :auto
  "Invertible dual-chart route control: T or :AUTO (under *USE-SYMMETRY*) tests non-local (Phi, Psi) charts.")
(defvar *targetless-route-prior* 4
  "Unreflected prior cost multiplier for target-less routes (:FOLD without prefix rows, :AGGREGATE,
:SELECT), dividing by their 1/4 prior win probability (Simon & Kadane 1975; second audit §8.1, §10 D4).")
(defvar *use-prefix-fold* t
  "When true, FOLD-ROUTE detects prefix-row partial endomaps (:ROW SPACE) via GROUP-ROWS so ?STEP gets
a wanted column on prefix-linked rows before falling back to probe-grid fold (plan §7.3 case 4;
claim_c_audit.md §6 Step 4).")
;;; --- Reflection & Memoization Ablation Switches (docs/coarsening_physics_and_biology.md §4.1-§4.4) ---
(defvar *use-problem-memo* nil
  "Controls canonical sub-problem memoization across branches and tasks (docs/plan_v2c.md §7.4 #1,
§11.2 X7): NIL off, :TASK within one SOLVE-TASK (across sibling routes and HOLD-BACK runs), T across
tasks in KERNEL-PROBLEM-MEMO.")
(defvar *use-scope-order* t
  "When true, LEAF-ROUTE ranks empirically active (:OPS . PATH) operators ahead of unused training
operators during early comparison and pass deferral (docs/plan_v2c.md §11.2 X7; audit Step 2).")
(defvar *use-route-policy* t
  "When true, POLICY-ROUTE-MULTIPLIER applies store-derived count multipliers from
KERNEL-ROUTE-POLICY; when NIL, falls back to unreflected *TARGETLESS-ROUTE-PRIOR*.")
(defvar *use-hof-routes* t
  "When true, root problems pull target fibers backward through higher-order (:FN ...) *LIBRARY*
entries via PULLBACK-AST-FIBER / HOF-LIBRARY-ROUTE (docs/coarsening_physics_and_biology.md §4.3).")
(defvar *use-scope-guards* t
  "When true, compiled Boolean scope guards synthesized on :PROBLEMS via self-referential SOLVE-TASK
defer non-matching *LIBRARY* entries to the reserve pass (docs/coarsening_physics_and_biology.md §4.4).")
(defvar *max-problem-memo-entries* 32768
  "Maximum canonical sub-problem entries retained in a problem memo table.")
(defvar *task-problem-memo* nil
  "Per-SOLVE-TASK canonical problem memo table when *USE-PROBLEM-MEMO* is :TASK.")
(declaim (ftype function dual-chart-route record-problem record-step route-number))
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
  ;; Recurring integer constants observed across the task's given rows and entered as late leaves
  ;; priced by CONSTANT-SIZE (Elias-delta bits; second audit section 10 D7).
  (extra-constants '())
  ;; Thread-local per-search multi-step wake-sleep bank states and Knuth DP memo (wake.lisp; D11).
  (wakes nil)
  (wake-dp nil)
  (step-end nil)
  (last-cursor nil))

(defvar *search* nil "The state of the search in hand: a SEARCH-STATE.")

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
  target-mask               ; optional coarse VBUNDLE macrostate bitmask vector for :TARGET NIL pullbacks (§4.5 4b)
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
  alone                     ; true once the problem is solved on its projection alone (*USE-PROJECTION*)
  shared                    ; the bank of this problem's space and leaves, with those who share it
  readings                  ; for the inverse row: (reading classes-read . table), one for each
                            ; reading of a solver in use here (see READ-CLASS)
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
  home                      ; (:row parent-space) map when exploded from parent, or nil
  (coords :unset)           ; lazy root-evaluated unary scalar *LIBRARY* coordinates moved by REINDEX (§4.2 Stage 1)
  (guards '())              ; per-root cache of (ENTRY-NAME . ADMITTED-P) under Stage 3 scope guards (§4.4)
  memo-probe                ; cached MEMO-KEY computed on first step under *USE-PROBLEM-MEMO*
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
  (status :open))

(defun log2 (x) (/ (log (max 1 x)) (log 2)))

(defun raw-value-bits (value type)
  (let ((bits 0))
    (emit-value value type (lambda (w v) (declare (ignore v)) (incf bits w)))
    bits))

(defun column-bits (column type)
  "The bits to write COLUMN out cell by cell: what an underived column costs."
  (reduce #'+ column :key (lambda (v) (raw-value-bits v type))))

(defun elias-delta-bits (positive-int)
  (let ((bits 0))
    (emit-positive positive-int (lambda (w v) (declare (ignore v)) (incf bits w)))
    bits))

(declaim (ftype function value-delta-bits two-mode-correction-bits))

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
  ;; Charge 16 bits when WANT is a status cell so status discrepancies never under-charge
  ;; (docs/claim_c_phase3_4_audit.md section 1.1.1).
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

(defun cell-of-class (class r) "The reader for a hole on the class's own space." (svref (cls-col class) r))

(defun make-problem (&rest keys)
  (let ((p (apply #'%make-problem :parent *stepping* keys)))
    (cond ((problem-target p)
           ;; the hole is the one the construct left open, where the caller names it
           (unless (problem-hole p) (setf (problem-hole p) (hole '?h (problem-type p))))
           (setf (problem-requirement p) (app '= (problem-hole p) (wanted (problem-type p) p))
                 (problem-baseline p) (column-bits (problem-target p) (problem-type p))))
          (t (assert (and (problem-requirement p) (problem-hole p) (problem-rows p)))
             ;; a requirement that was pulled back is itself the parent's with the construct in it
             (unless (problem-construct p) (setf (problem-construct p) (problem-requirement p)))))
    (unless (problem-reader p) (setf (problem-reader p) #'cell-of-class))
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

(declaim (ftype function non-constant-col-p path-scope-rank order-library-by-counts has-exploded-ancestor-p))

(defun iota-vector (n)
  (let ((v (make-array n))) (dotimes (i n v) (setf (svref v i) i))))

(defun eval-one-root-coord (root fname v col n ledger)
  (let ((e (gethash fname (kernel-library-entries *kernel*))))
    (when (or (null e) (member (entry-origin e) '(:found :replay))
              (not (some #'in-scope-p (gethash fname (kernel-opdefs *kernel*)))))
      (return-from eval-one-root-coord nil))
    (let ((op (find-op fname (list (term-type v)) nil)))
      (unless (and op (member (type-kind (op-res op)) '(:int :bool :gf))
                   (or (not *use-scope-guards*) (entry-admitted-on-root-p root fname))
                   (zerop (path-scope-rank root op)))
        (return-from eval-one-root-coord nil))
      (let ((buf (make-array n)))
        (multiple-value-bind (hash any extra) (apply-op-column op (list col) buf n)
          (declare (ignore hash any))
          (if ledger (charge ledger :enumerate (+ n extra)))
          (if (non-constant-col-p buf) (list (cons (app-op op (list v)) buf))))))))

(defun eval-root-coords (root)
  "Evaluate admitted non-replay unary scalar *LIBRARY* functions once on ROOT's N rows, keeping
non-constant coordinate columns (docs/coarsening_physics_and_biology.md §4.2 Stage 1)."
  (when (or (null *library*) (problem-projected root)) (return-from eval-root-coords '()))
  (let ((n (problem-n root))
        (lib (if *use-scope-order* (order-library-by-counts *library*) *library*))
        (ledger (if *search* (search-ledger *search*))))
    (loop for (v . col) in (problem-leaves root)
          when (eq :var (term-kind v)) when (values-only-p col)
            append (loop for fname in lib append (eval-one-root-coord root fname v col n ledger)))))

(defun valid-home-map-p (home len)
  (and home (loop for idx across home always (< idx len))))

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

(defun replay-entry-name-p (name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (eq :replay (entry-origin e)))))

;;; The role of a replay entry (docs/coarsening_physics_and_biology.md section 4.1): it is the saved
;;; answer of a whole task, and it may answer a whole task again. It is not an operator of the
;;; grammar: no term is built over it or under it. At 2e896cd that held only while
;;; *USE-EARLY-COMPARISON* was on, because the bank left replay entries out only then; with the
;;; switch off, (+ x (increment-k x)) was found (weekend-second-audit.md section 9.2 on branch
;;; weekend-astra). The rule is now stated here and read where a term is published (OFFER, a memo
;;; hit) and where a candidate is compared outside the bank's own filter.

(defun direct-replay-p (p arguments)
  "True when a replay entry applied to ARGUMENTS would answer P as a whole task: P is a root
with a target, and every argument is an input or a constant."
  (and (null (problem-parent p)) (problem-target p)
       (every (lambda (a) (member (term-kind a) '(:var :const))) arguments)))

(defun dual-charts-active-p ()
  (or (eq *use-dual-charts* t) (and (eq *use-dual-charts* :auto) *use-symmetry*)))

(defun clique-cuts-active-p ()
  (or (eq *use-clique-cuts* t) (and (eq *use-clique-cuts* :auto) *use-symmetry*)))

(defun bank-has-const-col-p (bank res-type val)
  (let ((n (and bank (space-n (bank-space bank)))))
    (and n (plusp n)
         (lookup bank (make-array n :initial-element val) res-type))))

(defun symmetric-redundant-candidate-p (bank cat op args alts)
  "Pre-evaluation algebraic orbit pruning from CAT: canonicalize commutative binary argument pairs by
CLS-ID, prune idempotent (op c c) -> c, and prune constant-diagonal (op c c) -> k once k is in BANK."
  (unless (and cat (= 2 (op-arity op))) (return-from symmetric-redundant-candidate-p nil))
  (let ((c1 (first args)) (c2 (second args)))
    (cond ((not (eq c1 c2))
           (and (> (cls-id c1) (cls-id c2)) (gethash op (sym-catalog-comm-ops cat))))
          ((gethash op (sym-catalog-idem-ops cat)) t)
          (t (let ((diag (gethash op (sym-catalog-diag-ops cat))))
               (and diag
                    (null (and alts (gethash (cls-term c1) alts)))
                    (values-only-p (cls-col c1))
                    (bank-has-const-col-p bank (car diag) (cdr diag))))))))

(declaim (inline comparison-permitted-p))
(defun comparison-permitted-p (p op args)
  "May OP on the classes ARGS be compared with P's target? Look-ahead, catch-up and the search
for rivals do not pass through the bank's filter, so they ask here."
  (and (or (not (opdef-library (op-def op))) (not (replay-entry-name-p (op-name op)))
           (direct-replay-p p (mapcar #'cls-term args)))
       (not (symmetric-redundant-candidate-p
             (problem-bank p) (and *use-symmetry* (scope-sym-catalog))
             op args (search-alternates *search*)))))

(defun replay-in-its-role-p (p term)
  "True when TERM uses no replay entry, or is one replay entry answering the root P directly."
  (loop for name in (term-operators term)
        always (or (not (replay-entry-name-p name))
                   (and (eq :app (term-kind term))
                        (eq name (op-name (term-head term)))
                        (direct-replay-p p (term-args term))))))

(defun omit-from-bank-p (p root name)
  (let ((e (gethash name (kernel-library-entries *kernel*))))
    (and e (or (and *use-scope-guards* (not (entry-admitted-on-root-p root name)))
               (and (problem-parent p)
                    (or (eq :replay (entry-origin e))
                        (and (has-exploded-ancestor-p p) (not (seq-type-p (problem-type p)))
                             (eq :reflected (entry-note e))
                             (or (seq-type-p (entry-returns e)) (eq :found (entry-origin e))))))))))

(defun problem-root-map (p)
  "Composed space map (:ROW ROOT-SPACE) from P's space back to (PROBLEM-ROOT P), or NIL."
  (let ((par (problem-parent p)) (home (problem-home p)))
    (cond ((problem-projected p) nil)
          ((null par) (iota-vector (problem-n p)))
          ((eq (problem-space p) (problem-space par)) (problem-root-map par))
          ((eql (length home) (problem-n p))
           (let ((pm (problem-root-map par)))
             (when (valid-home-map-p home (length pm)) (reindex home pm)))))))

(defun seed-shared-bank-leaves (bank p root rmap)
  (let ((rcvars (if rmap (context-variables root)))
        (rcoords (if rmap (ensure-problem-coords root)))
        (alts (search-alternates *search*))
        (pre-terms '()))
    (loop for (term . column) in (problem-leaves p)
          for class = (add-leaf bank term column)
          for rcol = (cdr (assoc term rcvars :test #'eq)) do
            (if (and rcol (= (length rcol) (problem-n root)) (null (cls-base class))
                     (col= column (reindex rmap rcol)))
                (setf (cls-base class) rcol))
            (if (and alts (not (eq term (cls-term class))))
                (pushnew term (gethash (cls-term class) alts))))
    (loop for (tm . col) in (and (problem-home p) (ensure-problem-coords p)) do
      (push (list (term-size tm) tm col (cdr (assoc tm rcoords :test #'eq)))
            (bank-late-leaves bank))
      (push tm pre-terms))
    pre-terms))

(defun new-shared-bank (p terms)
  (let* ((root (problem-root p))
         (ord (if *use-scope-order* (order-library-by-counts *library*) *library*))
         (lib (remove-if (lambda (nm) (omit-from-bank-p p root nm)) ord))
         (bank (make-bank (problem-space p) (append *grammar* lib)
                          :types (list (problem-type p) :int :bool)))
         (shared (make-shared :bank bank :space (problem-space p) :terms terms))
         (rmap (if (and (problem-parent p) (> (problem-n p) (* 2 (problem-n root)))
                        (or *vocabulary* (plusp (hash-table-count (kernel-library-entries *kernel*)))))
                   (problem-root-map p)))
         (alts (search-alternates *search*)))
    (setf (bank-costs bank) (search-costs *search*))
    (if rmap (setf (bank-base-map bank) rmap (bank-base-n bank) (problem-n root)))
    (when (and (null (problem-parent p)) (some #'replay-entry-name-p lib))
      (setf (bank-skip-op bank)
            (lambda (op size)
              (and (replay-entry-name-p (op-name op))
                   (or (> size (+ (price (op-name op)) (op-arity op)))
                       (not (equal (op-res op) (problem-type p))))))))
    (let ((pre-terms (seed-shared-bank-leaves bank p root rmap))
          (cat (and *use-symmetry* (scope-sym-catalog))))
      (setf (bank-skip-candidate bank)
            (lambda (op args)
              (or (replay-entry-name-p (op-name op))   ; never a production: see DIRECT-REPLAY-P
                  (and pre-terms (= 1 (op-arity op))
                       (member (app-op op (list (cls-term (first args)))) pre-terms :test #'eq))
                  (symmetric-redundant-candidate-p bank cat op args alts)))
            (bank-on-new bank)
            (lambda (class)
              (incf (search-classes *search*))
              (some (lambda (goal) (funcall goal class)) (shared-goals shared)))
            (bank-on-collision bank)
            (lambda (class op args)
              (if (and alts (bank-cursor bank) (= (cls-size class) (cursor-size (bank-cursor bank)))
                       (< (length (gethash (cls-term class) alts)) *alternates-kept*))
                  (push (app-op op (mapcar #'cls-term args)) (gethash (cls-term class) alts)))
              nil)))
    (dolist (pair *constants*)
      (dolist (entry (cdr pair)) (add-constant bank (constant-entry-value entry) (car pair))))
    (mapc (lambda (c) (add-constant bank c :int)) (search-extra-constants *search*))
    (push shared (search-banks *search*))
    (if (and (or (problem-target p) (problem-target-mask p)) (fboundp 'kw-attach-bank))
        (funcall 'kw-attach-bank shared p))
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
    (lambda (env) (ev term env))))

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
             (multiple-value-bind (value work) (run-term filled env :fuel 1000000)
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
  (sort (remove-duplicates (append *grammar* *library* (list 'if 'gather 'tuple)))
        #'string< :key #'symbol-name))

(defun use-prices ()
  "The price in bits of each name in scope under a code built from counts of use: minus the
logarithm of the name's share of the uses. Every name in scope starts with one use, so a name
never used has a price, and the prices are the lengths of a complete prefix code. Reads explicit
*NAME-COUNTS* first, falling back to reflected :NAME-COUNTS in KERNEL-ROUTE-POLICY (plan §11.2 X7)."
  (let* ((counts (or *name-counts*
                     (gethash :name-counts (kernel-route-policy *kernel*))))
         (names (scope-names)) (table (make-hash-table :test 'eq))
         (uses (mapcar (lambda (name) (1+ (or (cdr (assoc name counts)) 0))) names))
         (total (float (reduce #'+ uses) 1d0)))
    (loop for name in names for use in uses
          do (setf (gethash name table) (log (/ total use) 2)))
    (setf (gethash t table) (loop for name in names minimize (gethash name table))
          (gethash :unused table) (log total 2))
    table))

(defun order-library-by-counts (names &optional (counts (or *name-counts*
                                                            (gethash :name-counts
                                                                     (kernel-route-policy *kernel*)))))
  "Stable-sort library NAMES by descending operator counts from COUNTS (plan §11.2 X4 arm 4 / X7)."
  (if (null counts)
      names
      (stable-sort (copy-list names) #'> :key (lambda (nm) (or (cdr (assoc nm counts)) 0)))))

(defun use-adjustment (term)
  "What pricing names by use adds to the flat code of TERM: for each application in it, the
price of its name less the flat bits to pick one name in scope."
  (let ((flat (index-width (length (operator-names)))) (sum 0d0))
    (labels ((walk (term)
               (case (term-kind term)
                 (:app (incf sum (- (gethash (op-name (term-head term)) *name-prices*
                                             (gethash :unused *name-prices*))
                                    flat))
                       (mapc #'walk (term-args term)))
                 (:lam (walk (term-body term))))))
      (walk term))
    sum))

(defun name-bits (p term)
  "The bits of TERM's code, given the variables in scope at P. Under the measure :USE each
name costs its price by use, in place of the flat bits to pick one name in scope."
  (let ((bits (term-bits term (union (term-variables term)
                                     (loop for (leaf) in (problem-leaves p)
                                           when (eq :var (term-kind leaf)) collect leaf)))))
    (if *name-prices* (+ bits (use-adjustment term)) bits)))

(defun least-bits (size)
  "A lower bound on the code of any term of SIZE nodes: two bits for each node, and the price of
a name for each application, of which a term of SIZE nodes has at least a third of SIZE - 1.
The price of a name is the flat one, or under the measure :USE that of the cheapest name."
  (+ (* 2 size) (* (if *name-prices* (gethash t *name-prices*) (index-width (length (operator-names))))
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

(defun effective-fit-size (term &optional size)
  (if size (as-cost size) (term-size term)))

(defun max-row-exceptions (p)
  (let ((n (problem-n p)))
    (if (and *residual-mdl* (null (problem-parent p)) (>= n *min-residual-rows*))
        (max 1 (floor n 16))
        0)))

(defun row-cell-diffs (want have)
  (cond ((not (and (simple-vector-p want) (simple-vector-p have))) 1)
        ((/= (length want) (length have)) (+ 2 (abs (- (length want) (length have)))))
        (t (loop for w across want for h across have count (not (cell= w h))))))

(defun clean-rows-equal-p (target col1 col2)
  (every (lambda (y a b) (eq (cell= y a) (cell= y b))) target col1 col2))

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
                    (clean-rows-equal-p target (res-cand-col cur) col))
               (pushnew term (res-cand-rivals cur))))))))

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

(defun note-near-miss (p class)
  "A small class that does not denote the target of P may still be the best description of it
so far: its place in the search, and the corrections that turn its column into the target."
  (record-residual-candidate p (cls-term class) (cls-col class))
  (when (and *use-evidence* (<= (cls-size class) 3)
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

(defun offer (p term &key (alternatives 1) strict evidence place size)
  "Offer TERM, which fits P's requirement, as P's solution. It is held if naming it beats the
baseline and it is smaller than what is held already. Returns true when TERM is now held."
  (when (blocking-held-p (problem-held p) term strict)
    (return-from offer nil))
  ;; A construct may have put a replay entry inside a larger term. This is the one place every
  ;; published term passes, so the role is checked here.
  (unless (or (zerop (hash-table-count (kernel-library-entries *kernel*)))
              (replay-in-its-role-p p term))
    (return-from offer nil))
  (unless (satisfies-p p term)
    (incf (kernel-offers-refused *kernel*))
    (push (format nil "~a: DEFECT: ~a was offered and does not meet the requirement ~a"
                  (problem-label p) term (problem-requirement p))
          (search-notes *search*))
    (return-from offer nil))
  (let* ((candidate-size (effective-fit-size term size))
         (place-n (or place (if (> alternatives 1) alternatives (max 1 (problem-tries p)))))
         (bits (if *price-by-names* (name-bits p term) (+ 1 (log2 place-n))))
         (base (problem-baseline p))
         (ev (or (and (not *price-by-names*) evidence) (and base (- base bits))))
         (strict-p (and strict (or *use-size-order* (needs-strict-conditional-p p term ev)))))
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
          (problem-solution p) (fit-term fit))))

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
                   (every (lambda (argument) (member argument have :test #'equal)) (op-args op)))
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

(defun step-split-mask (bank mask a not-a masks by-mask full small-bools n best-sz record-fn)
  (let ((g (lookup-mask-guard bank mask n)) (not-g (lookup-mask-guard bank not-a n)) (work (* 2 n)))
    (when (or g not-g)
      (let ((b (loop for other in masks do (incf work)
                     when (= full (logior mask other)) return (gethash other by-mask))))
        (when b
          (if g (funcall record-fn g a b))
          (if not-g (funcall record-fn not-g b a))))
      (return-from step-split-mask work))
    (if (and small-bools (<= (cls-size a) 4))
        (+ work (try-overlap-splits mask a not-a masks by-mask full small-bools best-sz record-fn))
        work)))

(defun find-split (p ledger)
  "The smallest conditional (if g a b) that denotes the target of P, with g, a and b classes of
P's bank."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (type (problem-type p))
         (n (problem-n p)) (full (1- (ash 1 n))) (best nil) (best-alternatives 1)
         (small-bools (small-bool-masks bank n))
         (least-rest (+ (price 'if)
                        (loop for c across (bank-all bank)
                              when (eq :bool (cls-type c)) minimize (cls-size c) into guard
                              when (equal type (cls-type c)) minimize (cls-size c) into branch
                              finally (return (+ (or guard 0) (or branch 0)))))))
    (multiple-value-bind (by-mask masks mwork) (collect-partial-fit-masks bank target type n full)
      (let ((work (+ (* n (length small-bools)) mwork)))
        (flet ((record-split (guard th el)
                 (let ((form (app 'if (cls-term guard) (cls-term th) (cls-term el))))
                   (when (or (null best) (< (term-size form) (term-size best)))
                     (setf best form
                           best-alternatives (* (1+ (cls-id guard)) (1+ (cls-id th)) (1+ (cls-id el))))))))
          (loop for mask in masks for a = (gethash mask by-mask)
                when (or (null best) (< (+ least-rest (cls-size a)) (term-size best))) do
                  (incf work (step-split-mask bank mask a (logxor full mask) masks by-mask full
                                              small-bools n (and best (term-size best)) #'record-split))))
        (charge ledger :split work)
        (values best best-alternatives)))))

;;; --- the inverse row: (f ?z k), through a solver found by reorientation ---

(defun read-class (p solver wanted leaves ledger)
  "The oldest class of P's bank that SOLVER's reading, with P's target for the result, reads as
the column WANTED, and that gives the target when it is put for the unknown in the solver's term
beside the known of LEAVES. P keeps, for each reading, the classes of the unknown's type under
the hash of what they read as; the classes entered since the last call are read first. The
reading only narrows the search: the forward check decides."
  (let* ((bank (problem-bank p)) (space (problem-space p)) (unknown (solver-unknown solver))
         (result (assoc (term-head (solver-result solver)) leaves))
         (entry (or (assoc (solver-reading solver) (problem-readings p))
                    (first (push (list* (solver-reading solver) 0 (make-hash-table))
                                 (problem-readings p))))))
    (flet ((column (term leaves)
             (multiple-value-bind (column work) (term-column term space leaves)
               (charge ledger :inverse work)
               column)))
      (loop for i from (second entry) below (bank-size bank)
            for c = (aref (bank-all bank) i)
            when (equal (term-type unknown) (cls-type c))
              do (push c (gethash (col-hash (column (solver-reading solver)
                                                    (list (cons (term-head unknown) (cls-col c)) result)))
                                  (cddr entry))))
      (setf (second entry) (bank-size bank))
      (find-if (lambda (c)
                 (col= (problem-target p)
                       (column (solver-term solver) (acons (term-head unknown) (cls-col c) leaves))))
               (reverse (gethash (col-hash wanted) (cddr entry)))))))

(defun literal-bits (value) (raw-value-bits value :int))

(defun binder-free-p (term)
  "True when TERM holds no lambda. Bound variables are named by their depth, so only such a term
can be put under a new binder as it stands."
  (case (term-kind term)
    (:lam nil)
    (:app (every #'binder-free-p (term-args term)))
    (t t)))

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

(defun flatten-matching-seq-pair (target col)
  (when (every (lambda (y h) (and (simple-vector-p y) (simple-vector-p h) (= (length y) (length h))
                                  (notany #'status-p y) (notany #'status-p h)))
               target col)
    (let ((ft (apply #'concatenate 'simple-vector (coerce target 'list))))
      (when (plusp (length ft))
        (values ft (apply #'concatenate 'simple-vector (coerce col 'list)))))))

(defun row-uniform-scalars (seq-col)
  (let ((out (map 'simple-vector (lambda (s) (if (plusp (length s)) (svref s 0) *none*)) seq-col)))
    (and (notevery #'none-p out)
         (every (lambda (s v) (and (not (status-p v)) (not (position v s :test-not #'cell=)))) seq-col out)
         out)))

(defun build-lifted-solver-term (p model-tm solver known-var unknown-var u-term seq-u-p)
  (let* ((i (bound-var (problem-depth p) :int))
         (u-i (if seq-u-p (app 'at u-term i) u-term))
         (body (substitute-term (solver-term solver)
                                (list (cons known-var (app 'at model-tm i)) (cons unknown-var u-i)))))
    (app 'tabulate (app 'length model-tm) (lam (list i) body))))

(defun try-lifted-seq-bank-residual (p class solver bank kvar unknown espace ft fc target base-alts ledger)
  (let* ((leaves (list (cons (term-head kvar) fc) (cons (term-head (solver-result solver)) ft)))
         (memo (make-hash-table :test 'eq)) (ptype (problem-type p)) (utype (term-type unknown)))
    (multiple-value-bind (wanted work) (term-column (solver-answer solver) espace leaves memo)
      (charge ledger :inverse work)
      (unless (values-only-p wanted) (return-from try-lifted-seq-bank-residual nil))
      (multiple-value-bind (guard gw) (term-column (solver-guard solver) espace leaves memo)
        (charge ledger :inverse gw)
        (when (position t guard :test-not #'eq) (return-from try-lifted-seq-bank-residual nil)))
      (let* ((k 0)
             (unflat (map 'simple-vector (lambda (s) (prog1 (subseq wanted k (+ k (length s))) (incf k (length s))))
                          target))
             (seq-hit (and (equal utype (second ptype)) (lookup bank unflat ptype))))
        (when (and seq-hit (binder-free-p (cls-term seq-hit)))
          (return-from try-lifted-seq-bank-residual
            (cons (build-lifted-solver-term p (cls-term class) solver kvar unknown (cls-term seq-hit) t)
                  (* base-alts (1+ (cls-id seq-hit))))))
        (let* ((per-row (row-uniform-scalars unflat))
               (row-hit (and per-row
                             (find-if (lambda (c)
                                        (and (<= (cls-size c) 3) (equal utype (cls-type c))
                                             (binder-free-p (cls-term c))
                                             (every (lambda (w h) (or (none-p w) (cell= w h))) per-row (cls-col c))))
                                      (bank-all bank)))))
          (when row-hit
            (cons (build-lifted-solver-term p (cls-term class) solver kvar unknown (cls-term row-hit) nil)
                  (* base-alts (1+ (cls-id row-hit))))))))))

(defun try-lifted-seq-inverse (p class solver bank target ledger &optional (nsolvers 1))
  "Lift scalar SOLVER across (:SEQ E) elementwise for any element type E (:INT, :BOOL, (:GF P))."
  (let* ((ptype (problem-type p)) (etype (and (seq-type-p ptype) (second ptype)))
         (term (solver-term solver)) (unknown (solver-unknown solver))
         (knowns (remove unknown (term-variables term))))
    (unless (and etype (equal ptype (cls-type class)) (= 1 (length knowns))
                 (equal etype (term-type term)) (equal etype (term-type (first knowns)))
                 (subsetp '(tabulate length at) *grammar*) (binder-free-p (cls-term class)))
      (return-from try-lifted-seq-inverse nil))
    (multiple-value-bind (ft fc) (flatten-matching-seq-pair target (cls-col class))
      (unless ft (return-from try-lifted-seq-inverse nil))
      (let* ((espace (make-space (length ft) :name :lifted-inv)) (utype (term-type unknown))
             (base-alts (* (1+ (cls-id class)) (max 1 nsolvers)))
             (cval (extract-verified-solver-constant solver espace (first knowns) fc unknown ft ledger)))
        (if cval
            (cons (build-lifted-solver-term p (cls-term class) solver (first knowns) unknown
                                            (const cval utype) nil)
                  (* base-alts (expt 2 (raw-value-bits cval utype))))
            (try-lifted-seq-bank-residual p class solver bank (first knowns) unknown
                                          espace ft fc target base-alts ledger))))))

(defun try-partner-inverse (p class solver bank target space kvar unknown nsolvers ledger)
  (let ((leaves (list (cons (term-head kvar) (cls-col class))
                      (cons (term-head (solver-result solver)) target)))
        (memo (make-hash-table :test 'eq)))
    (multiple-value-bind (wanted work) (term-column (solver-answer solver) space leaves memo)
      (charge ledger :inverse work)
      (let ((other (if (solver-reading solver)
                       (read-class p solver wanted leaves ledger)
                       (let ((exact (lookup bank wanted (term-type unknown))))
                         (when exact
                           (multiple-value-bind (g gw) (term-column (solver-guard solver) space leaves memo)
                             (charge ledger :inverse gw)
                             (unless (position t g :test-not #'eq) exact)))))))
        (when other
          (cons (substitute-term (solver-term solver)
                                 (list (cons unknown (cls-term other)) (cons kvar (cls-term class))))
                (* (1+ (cls-id other)) (1+ (cls-id class)) (max 1 nsolvers))))))))

(defun try-one-inverse (p class solver bank target space ledger
                        &optional (nsolvers (length *solvers*)) (allow-partner t) (allow-residual *use-decode*))
  (unless (subsetp (term-operators (solver-term solver)) (append *grammar* *library*))
    (return-from try-one-inverse nil))
  (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
         (knowns (remove unknown (term-variables term))) (kvar (first knowns)))
    (when (and (= 1 (length knowns))
               (equal (term-type term) (problem-type p))
               (equal (term-type kvar) (cls-type class)))
      (let ((hit (and allow-partner
                      (try-partner-inverse p class solver bank target space kvar unknown nsolvers ledger))))
        (when hit (return-from try-one-inverse hit)))
      (let ((cval (and allow-residual (null (solver-reading solver))
                       (extract-verified-solver-constant solver space kvar (cls-col class)
                                                         unknown target ledger))))
        (when cval
          (return-from try-one-inverse
            (cons (substitute-term term (list (cons unknown (const cval (term-type unknown)))
                                              (cons kvar (cls-term class))))
                  (* (1+ (cls-id class)) (expt 2 (raw-value-bits cval (term-type unknown)))
                     (max 1 nsolvers)))))))
    (when (and allow-residual (null (solver-reading solver)))
      (try-lifted-seq-inverse p class solver bank target ledger nsolvers))))

(defun active-inverse-solvers ()
  (if (and *use-symmetry* *library*)
      (append *solvers*
              (remove-if-not (lambda (s)
                               (let ((def (op-def (term-head (solver-term s)))))
                                 (and (opdef-library def) (in-scope-p def))))
                             (sym-catalog-law-solvers (scope-sym-catalog))))
      *solvers*))

(defun try-inverses (p class ledger)
  "Probe algebraic solver inverses and substrate-general constant/lifted residuals on CLASS
(retiring monomorphic RESIDUAL-PROPOSALS; docs/information_routing_and_experimentation.md §2.5, §6.2 P3)."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (space (problem-space p))
         (partners (and *use-inverses* *solvers* (active-inverse-solvers)))
         (decodes (and *use-decode*
                       (remove-if (lambda (ds) (member (solver-term ds) partners :key #'solver-term :test #'eq))
                                  (ensure-decode-solvers (problem-type p)))))
         (n-part (max 1 (length partners)))
         (n-dec (max 1 (+ (length decodes) (length partners)))))
    (when decodes (charge ledger :decode (problem-n p)))
    (loop for s in decodes while (active-p p)
          for hit = (try-one-inverse p class s bank target space ledger n-dec nil t)
          when hit do (offer p (car hit) :alternatives (cdr hit) :strict t))
    (loop for s in partners while (active-p p)
          for hit = (try-one-inverse p class s bank target space ledger n-part t *use-decode*)
          when hit do (offer p (car hit) :alternatives (cdr hit) :strict t))))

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

(defun path-scope-rank (p op)
  "0 when OP is empirically active at P's semantic path (or in *GRAMMAR* / added after reflection), else 1."
  (if (not *use-scope-order*)
      0
      (let* ((nm (op-name op))
             (policy (kernel-route-policy *kernel*))
             (seen (if (plusp (hash-table-count policy)) (gethash :seen-scope policy)))
             (scope (if seen (gethash (cons :ops (semantic-path-chain (problem-path-chain p))) policy))))
        (if (and scope (not (member nm *grammar*)) (find nm seen :test #'eq) (not (find nm scope :test #'eq)))
            1 0))))

(defun order-ops-for-problem (p ops)
  "Stable-sort OPS so empirically active *LIBRARY* operators come before reserve-deferred
operators during early comparison, keeping 100% fallback in the same cursor."
  (if (not *use-scope-order*)
      ops
      (stable-sort (copy-list ops) #'< :key (lambda (op) (path-scope-rank p op)))))

(defun examine-leaf-class (p c type target compared step-limit ledger)
  "Compare CLASS C with P's requirement; true to pause the enumeration."
  (when (not (active-p p)) (return-from examine-leaf-class nil))
  (when (and step-limit (>= (ledger-total ledger) step-limit)) (return-from examine-leaf-class t))
  (when (not (equal type (cls-type c))) (return-from examine-leaf-class nil))
  (when (null target)
    (when (meets-requirement-p p c)
      (setf (problem-solution p) (cls-term c) (problem-winner p) :leaf)
      (return-from examine-leaf-class t))
    (return-from examine-leaf-class (not (active-p p))))
  (unless (and compared (= compared (cls-size c))) (count-try p))
  (when (col= (cls-col c) target)
    (if (and compared (= compared (cls-size c)) *vocabulary* (eq *label-mode* :filter)
             (not (eq (held-term p) (cls-term c))))
        (incf (third (kernel-label-counts *kernel*))))
    (offer p (cls-term c))
    (return-from examine-leaf-class t))
  (note-near-miss p c)
  (when (and (or *use-decode* *use-inverses*) (active-p p))
    (try-inverses p c ledger))
  (not (active-p p)))

(defun scope-deferring-p (p)
  (and *use-scope-order*
       (find-if-not #'op-reflected-p *library*)
       (let ((pol (kernel-route-policy *kernel*)))
         (and (plusp (hash-table-count pol))
              (gethash (cons :ops (semantic-path-chain (problem-path-chain p))) pol)
              t))))

(defun finish-own-level-note (p level part fitted start first ledger)
  (decf (fit-own (problem-held p)) (- (ledger-total ledger) start))
  (setf (gethash first (search-alternates *search*))
        (remove first (gethash first (search-alternates *search*))))
  (push (format nil "~a: at ~:d cells, the level of the held term's own size (~d nodes) was compared~:[~; without the candidates that take a term of the level below~]~:[~;, until the work allowed ran out~]: ~[no rival is~;a rival is~:;~:*~d rivals are~] on record"
                (problem-label p) (ledger-total ledger) (nodes level)
                (eq part :without) (eq fitted :cut)
                (length (gethash first (search-alternates *search*))))
        (search-notes *search*)))

(defun make-leaf-compare-cursor (p bank type level part below own terminal-ops split window)
  (make-cursor :size level :every own
               :need (and (member part '(:with :passes :rest)) below)
               :without (and (eq part :without) below)
               :window (and (member part '(:passes :rest))
                            (list (car split) (car window) (cdr window)))
               :ops (order-ops-for-problem
                     p (if (eq part :terminal) terminal-ops
                           (remove-if-not (lambda (op) (equal type (op-res op)))
                                          (fix-operators bank))))))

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
      (compare-problem-candidate p op args target (problem-n p))
    (charge ledger :compare (+ rows extra))
    (when fits
      (case part
        (:passes (incf (second (kernel-defer-counts *kernel*))))
        (:without (incf (third (kernel-defer-counts *kernel*)))))
      (app-op op (mapcar #'cls-term args)))))

(defun after-leaf-level (p target next-cost ledger)
  (when (and *price-by-names* *use-evidence* target (active-p p) (not (problem-held p))
             (>= (least-bits (funcall next-cost)) (problem-baseline p)))
    (push (format nil "~a: a term of ~d nodes costs at least ~,1f bits to name, and the best description without one takes ~,1f bits"
                  (problem-label p) (nodes (funcall next-cost))
                  (least-bits (funcall next-cost)) (problem-baseline p))
          (search-notes *search*))
    (setf (problem-undetermined p) t))
  (when (and target (active-p p))
    (multiple-value-bind (sp alternatives) (find-split p ledger)
      (if sp (offer p sp :alternatives alternatives :strict t)))))

(defstruct leaf-label-cache
  target-labels
  (signatures (make-hash-table :test 'eq))
  (signature-ids (make-hash-table :test 'equalp))
  (signature-labels (make-hash-table))
  (decided (make-hash-table :test 'equal))
  (labelled (make-array 256 :initial-element nil))
  (reads 0 :type fixnum))

(defun charge-leaf-reads (lc ledger &optional (least 1))
  (when (>= (leaf-label-cache-reads lc) least)
    (charge ledger :label (leaf-label-cache-reads lc))
    (setf (leaf-label-cache-reads lc) 0)))

(defun leaf-class-signature (lc c n ledger)
  (or (gethash c (leaf-label-cache-signatures lc))
      (let ((labels (column-labels *vocabulary* (cls-col c))))
        (charge ledger :label (* n (length labels)))
        (setf (gethash c (leaf-label-cache-signatures lc))
              (or (gethash labels (leaf-label-cache-signature-ids lc))
                  (let ((id (hash-table-count (leaf-label-cache-signature-ids lc))))
                    (setf (gethash id (leaf-label-cache-signature-labels lc)) labels
                          (gethash labels (leaf-label-cache-signature-ids lc)) id)))))))

(defun leaf-cand-admitted-p (lc op args n ledger)
  (let ((key (cons (op-name op) (mapcar (lambda (a) (leaf-class-signature lc a n ledger)) args))))
    (charge ledger :label 1)
    (multiple-value-bind (answer known) (gethash key (leaf-label-cache-decided lc))
      (if known
          answer
          (setf (gethash key (leaf-label-cache-decided lc))
                (labels-admit-p *vocabulary* (op-name op)
                                (mapcar (lambda (id) (gethash id (leaf-label-cache-signature-labels lc)))
                                        (rest key))
                                (leaf-label-cache-target-labels lc)))))))

(defun leaf-class-labels (lc c)
  (let ((id (cls-id c)) (vec (leaf-label-cache-labelled lc)))
    (when (>= id (length vec))
      (setf vec (replace (make-array (* 2 (1+ id)) :initial-element nil) vec)
            (leaf-label-cache-labelled lc) vec))
    (or (svref vec id)
        (multiple-value-bind (signature work) (column-signature *vocabulary* (cls-col c) (cls-type c))
          (incf (leaf-label-cache-reads lc) work)
          (setf (svref vec id) signature)))))

(defun make-aim-defer-fn (p bank lc level target type ledger)
  (let* ((vocabulary (and (eq *defer-mode* :labels) *vocabulary*))
         (aim (multiple-value-bind (aim work) (aim-at (consumers bank level type) vocabulary target type)
                (incf (leaf-label-cache-reads lc) work) aim))
         (n (problem-n p)) (last nil) (view nil))
    (lambda (op args)
      (unless (eq op last) (setf last op view (aim-view aim vocabulary op)))
      (let ((rank (+ (path-scope-rank p op)
                     (case view
                       (:keep 0)
                       (:put-off (if vocabulary 2 1))
                       (t (multiple-value-bind (reach count)
                              (labels-reach-p view (mapcar (lambda (a) (leaf-class-labels lc a)) args) n)
                            (incf (leaf-label-cache-reads lc) count)
                            (if reach 0 1)))))))
        (if (plusp rank) (incf (first (kernel-defer-counts *kernel*))))
        (charge-leaf-reads lc ledger 1024)
        rank))))

(defun leaf-route (p ledger)
  "The route that looks for P's term among the classes of P's bank. The bank may be shared: a
size that another problem has already enumerated is caught up with at no cost but P's own search
for a conditional."
  (let* ((bank (ensure-bank p)) (shared (problem-shared p))
         (target (problem-target p)) (type (problem-type p))
         ;; the last level this problem has taken account of: one behind the bank's, so that
         ;; its first step looks for a conditional among the classes already there
         (my-done (or (level-before bank (bank-done bank)) (bank-done bank)))
         (step-limit nil)    ; the ledger total at which the step in progress must stop
         (next-cost nil)
         (compared nil)      ; the level whose candidates have all been compared with the target
         ;; Replay entries are never stored in BANK. Early comparison meets them before storing;
         ;; without it they need a comparison of their own, at the root only: REPLAYED is the
         ;; level it was last made at, TERMINAL-OPS the replay operators of the result type.
         (replayed nil)
         (terminal-ops
           (when (and (not *use-early-comparison*) target (null (problem-parent p))
                      (some #'replay-entry-name-p *library*))
             (loop for op in (fix-operators bank)
                   when (and (equal type (op-res op)) (replay-entry-name-p (op-name op))) collect op)))
         (cleared nil)       ; the level up to which every candidate was compared and none fitted
         (comparing nil)     ; the cursor of a comparison in progress
         (in-hand nil)       ; that comparison: (level . which part of it)
         (own nil)           ; true in a step that compares the held term's own level for rivals
         (pass 1)            ; 1: the candidates the verb tables admit; 2: the others
         (lc (make-leaf-label-cache))
         ;; passes: see *DEFER-MODE*
         (zeroed nil)        ; (level . the level below it): the candidates of that level that take
                             ; nothing from the level below have been compared
         (tentative nil)     ; (level . k): that level has been compared on the classes that the
                             ; first k passes of the level below it stored
         (split nil)         ; (level . ids): that level is being enumerated in passes, and those
                             ; are the ids at which its passes after the first began
         (window nil)        ; (lo . hi): the ids of the classes of that level which the comparison
                             ; in hand is for, as for a cursor's window
         (window-passes 0)   ; how many passes of that level were over when that comparison began
         (ahead nil)         ; (level classes . cells), for the cost of comparing that level: what
                             ; one row of its candidates of P's type is expected to cost, worked
                             ; out when the bank had that many classes
         (hook nil)          ; (level . the DEFER function for it)
         (producible :unknown))   ; can any term of the bank have P's type? Asked at the first step
    (labels ((examine (c) (examine-leaf-class p c type target compared step-limit ledger))
             (deferring-p () (and (or *defer-mode* (scope-deferring-p p)) *use-early-comparison* target t))
             (defer-function (level)
               (unless (and hook (= level (car hook)))
                 (setf hook
                       (cons level
                             (if *defer-mode*
                                 (make-aim-defer-fn p bank lc level target type ledger)
                                 (lambda (op args)
                                   (declare (ignore args))
                                   (let ((rank (path-scope-rank p op)))
                                     (if (plusp rank) (incf (first (kernel-defer-counts *kernel*))))
                                     rank))))))
               (cdr hook))
             (charge-reads (&optional (least 1)) (charge-leaf-reads lc ledger least))
             (finish-compare (level part below mode start first fitted)
               (when own (finish-own-level-note p level part fitted start first ledger))
               (setf comparing nil pass 1 in-hand nil)
               (case part
                 (:terminal (setf replayed level))
                 (:without (setf zeroed (cons level below)))
                 (:passes (setf tentative (cons level window-passes)))
                 (t (setf compared level)
                    (unless (or fitted (eq mode :filter)) (setf cleared level)))))
             (step-compare-cand (op args level part below mode start first)
               (cond ((null op)
                      (if (and (eq mode :order) (= pass 1))
                          (progn (setf comparing nil pass 2) first)
                          (progn (finish-compare level part below mode start first first) :done)))
                     ((not (comparison-permitted-p p op args)) first)
                     ((and mode (not (eq (= pass 1) (and (leaf-cand-admitted-p lc op args (problem-n p) ledger) t))))
                      (if (and (= pass 1) (null first)) (incf (first (kernel-label-counts *kernel*))))
                      first)
                     (first (compare-rival-cand op args first target (problem-n p) ledger) first)
                     (t (let ((term (compare-fresh-cand p op args part target ledger)))
                          (cond ((null term) nil)
                                ((and (offer p term) *finish-the-level* (search-alternates *search*))
                                 (setf (cursor-every comparing) t) term)
                                (t (finish-compare level part below mode start nil t) :done))))))
             (compare-level (level start budget part &optional below)
               (let* ((mode (and (eq part :all) *vocabulary* *label-mode*))
                      (first (and own (held-term p))))
                 (if (and mode (null (leaf-label-cache-target-labels lc)))
                     (setf (leaf-label-cache-target-labels lc) (column-labels *vocabulary* target)))
                 (if own
                     (setf budget (setf (fit-own (problem-held p)) (min budget (fit-own (problem-held p))))))
                 (setf in-hand (list level part below))
                 (loop
                   (when (>= (- (ledger-total ledger) start) budget)
                     (if first (finish-compare level part below mode start first :cut))
                     (return :working))
                   (unless (or first (active-p p)) (return :working))
                   (unless comparing
                     (setf comparing (make-leaf-compare-cursor p bank type level part below
                                                               own terminal-ops split window)))
                   (multiple-value-bind (op args) (next-candidate bank comparing)
                     (let ((next-f (step-compare-cand op args level part below mode start first)))
                       (when (eq next-f :done) (return :working))
                       (setf first next-f))))))
             (comparison-level (next)
               ;; the level that this route compares next, or 0 when its next step with nothing
               ;; held is not a comparison: the one in hand, the level NEXT, or the candidates
               ;; of the level after NEXT that take nothing from NEXT
               (cond (in-hand (first in-hand))
                     ((and *use-early-comparison* target (not (and compared (= compared next)))) next)
                     ((ahead-p next) (level-above bank next))
                     (t 0)))
             (own-level-p (&optional (next (funcall next-cost)))
               ;; Is the comparison that this route makes next of the level of the size of a term
               ;; that P holds under the size-order rule, with work still allowed for it?
               ;; *COMPARE-OWN-LEVEL* says when such a comparison is made at all: by default,
               ;; while the law route is on. The comparisons of that level are those that the
               ;; classes stored allow: the whole level when the level below it is complete, and
               ;; otherwise the candidates that take nothing from the level below. Nothing is
               ;; enumerated for them.
               (let ((held (problem-held p)))
                 (and (if (eq *compare-own-level* :with-laws)
                          (find :law (problem-routes p) :key #'route-name)
                          *compare-own-level*)
                      held (fit-strict held) (plusp (fit-own held))
                      (search-alternates *search*)
                      (= (rule-size held) (comparison-level next)))))
             (ahead-p (next)
               ;; is the part of the level after NEXT that takes nothing from NEXT still to be compared?
               (and (eq *use-early-comparison* t) target (null *label-mode*)
                    compared (= compared next)
                    (let ((above (level-above bank next)))
                      (and above (<= above *max-size*)
                           (not (and zeroed (= (car zeroed) above)))))))
             (passes-compared (level)
               ;; how many passes of the level below LEVEL has been compared on
               (if (and tentative (= (car tentative) level)) (cdr tentative) 0))
             (compare-cost (level)
               (if (>= level most-positive-fixnum)
                   most-positive-fixnum
                   (progn
                     (unless (and ahead (= level (car ahead)) (= (bank-size bank) (cadr ahead)))
                       (setf ahead (list* level (bank-size bank) (nth-value 1 (level-candidates bank level type)))))
                     (max 1 (cddr ahead)))))
             (bound ()
               ;; The least cost of anything this route may still find. A level that the early
               ;; comparison has cleared holds no answer, and what the route puts together from
               ;; the classes of a level (a conditional, a decode, an inverse) costs more than it.
               (let ((next (funcall next-cost)))
                 (if (and cleared (>= cleared next))
                     (or (level-above bank cleared) most-positive-fixnum)
                     next)))
             (start-early-compare (next start budget)
               (let ((below (and zeroed (= (car zeroed) next) (cdr zeroed)))
                     (passes (passes-compared next)))
                 (if (plusp passes) (setf window (cons (nth (1- passes) (cdr split)) nil)))
                 (compare-level next start budget
                                (cond ((plusp passes) :rest) ((null below) :all) (t :with))
                                below)))
             (try-between-passes-compare (next start budget)
               (when (and (deferring-p) (between-passes-p bank next))
                 (let ((above (level-above bank next)) (over (passes-over bank next)))
                   (when (and above (<= above *max-size*) (< (passes-compared above) over))
                     (let ((done (passes-compared above)) (starts (cdr (bank-pass-starts bank))))
                       (setf split (cons next (copy-list starts))
                             window (cons (and (plusp done) (nth (1- done) starts)) (nth (1- over) starts))
                             window-passes over)
                       (compare-level above start budget :passes
                                      (and zeroed (= (car zeroed) above) next)))))))
             (after-level () (after-leaf-level p target next-cost ledger)))
      (push #'examine (shared-goals shared))
      (push p (shared-problems shared))
      (setf next-cost
            (lambda ()
              (if (< my-done (bank-done bank))
                  (or (level-after bank my-done) (bank-done bank))
                  (or (next-level bank) most-positive-fixnum))))
      (loop for c across (bank-all bank) do (examine c))
      (make-route
       :name :leaf
       :cost (lambda ()
               (let* ((next (funcall next-cost)) (level (comparison-level next)))
                 (cond ((< my-done (bank-done bank)) (problem-n p))
                       ((plusp level) (compare-cost level))
                       ((between-passes-p bank next)
                        (let ((above (level-above bank next)))
                          (if (and (deferring-p) above (<= above *max-size*)
                                   (< (passes-compared above) (passes-over bank next)))
                              (compare-cost above)
                              (predicted-level-cost shared (problem-n p) (bank-waiting bank)))))
                       (t (predicted-level-cost shared (problem-n p))))))
       :bound #'bound
       :own #'own-level-p
       :step
       (lambda (budget)
         (block step
           (let ((start (ledger-total ledger)) (next (funcall next-cost)))
             (if (eq producible :unknown) (setf producible (producible-p bank type)))
             (setf own (own-level-p next))
             (when (not (active-p p)) (return-from step :exhausted))
             (unless producible (mark-problem-reason p :empty-fiber) (return-from step :exhausted))
             (when (or (> next *max-size*)
                       (and (problem-held p) (not own) (>= (bound) (rule-size (problem-held p)))))
               (return-from step :exhausted))
             (when (and (not own) (< my-done (bank-done bank)))
               (setf my-done (min next (bank-done bank)))
               (after-level)
               (return-from step :working))
             (when (> (search-classes *search*) *max-classes*)
               (pushnew (format nil "the task's banks reached ~:d classes, the most a task may store" *max-classes*)
                        (search-notes *search*) :test #'string=)
               (return-from step :exhausted))
             (when in-hand
               (return-from step (compare-level (first in-hand) start budget (second in-hand) (third in-hand))))
             (when (and *use-early-comparison* target (not (and compared (= compared next))))
               (return-from step (start-early-compare next start budget)))
             (when (and terminal-ops (not (eql next replayed))
                        (some (lambda (op) (<= next (+ (price (op-name op)) (op-arity op)))) terminal-ops))
               (return-from step (compare-level next start budget :terminal)))
             (when (ahead-p next)
               (return-from step (compare-level (level-above bank next) start budget :without next)))
             (let ((pstep (try-between-passes-compare next start budget)))
               (when pstep (return-from step pstep)))
             (setf step-limit (+ start budget)
                   (bank-defer bank) (and (deferring-p) (defer-function next)))
             (let ((result (unwind-protect (enumerate bank next ledger budget)
                             (setf step-limit nil (bank-defer bank) nil))))
               (charge-reads)
               (when (eq result :done)
                 (setf my-done (bank-done bank))
                 (after-level))
               :working))))))))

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
  (let ((sub nil) (dead nil))
    (make-route
     :name name
     :cost (lambda () (if sub (problem-next-cost sub) (problem-n p)))
     :bound (lambda () (+ overhead (if sub (problem-lower-bound sub) 1)))
     :targetless targetless
      :step
      (lambda (budget)
        (block step
          (unless (or sub dead)
            (setf sub (funcall make-sub))
            (unless sub (setf dead t)))
          (when (or dead (and max-spent (>= (problem-spent sub) max-spent)))
            (return-from step :exhausted))
          (step-problem sub (if max-spent (min budget (- max-spent (problem-spent sub))) budget))
          (when (problem-solution sub)
            (let ((next (funcall finish sub)))
              (when (problem-p next) (setf sub next) (return-from step :working))
              (return-from step :exhausted)))
          (if (or (closed-p sub) (and max-spent (>= (problem-spent sub) max-spent)))
              :exhausted :working))))))

(defvar *reserved-inputs* nil
  "The names of the inputs of the task being solved (SOLVE-TASK). A binder takes none of them.")

(defun bound-var (depth type)
  "The variable a construct binds at DEPTH: V0, V1, ... by depth, skipping the names of the task's
inputs. A task may name its inputs V0 and V1, and a binder of that name captured the input
(weekend-second-audit.md section 9.2 on branch weekend-astra). DEPTH counts binders, not the
names skipped, so two binders at different depths still get different names after a skip."
  (var (if *reserved-inputs*
           (loop for i from 0 for name = (bound-name i)
                 unless (member name *reserved-inputs*) do
                   (when (zerop depth) (return name)) (decf depth))
           (bound-name depth))
       type))
(defun values-only-p (column) (notany #'status-p column))

(defun min-group-size>=2-p (groups count)
  (let ((sizes (make-array count :initial-element 0)))
    (loop for g across groups do (incf (svref sizes g)))
    (every (lambda (s) (>= s 2)) sizes)))

;;; --- Tabulate, cross-space pullbacks & (:row positions) endomaps (claim_c_reflection_plan.md §5 Phase 2.2) ---

(defun solve-map-subproblem (parent slots space leaves bound type target budget &optional home)
  "Solve for TARGET on SPACE, inside the frame of PARENT. SLOTS is how many variables the
construct binds around the answer: one for an element (its index), two for a recurrence (the
predecessor as well), three for a fold with a stride (its counter). The sub-problem binds below
those; at a fixed depth of 1 a nested TABULATE gave a sequence and a new accumulator one name."
  (when (> budget 0)
    (let ((sub (make-problem :label "map-sub" :parent parent :home home
                             :space space :leaves leaves :bound bound
                             :type type :target target :depth (+ slots (problem-depth parent)))))
      (advance sub budget)
      (when (and (null (problem-solution sub)) (problem-held sub) (not (fit-strict (problem-held sub))))
        (finalize sub))
      (values (problem-solution sub) (or (problem-evidence sub) 0)))))

(defun oob-mode-value (ccol xs-pos target-elem)
  "Return (VALUES MODE-VAL ALL-EQUAL-P ANY-OOB-P) on positions where CCOL falls outside XS-POS
(second audit section 10 D7: OOB padding value determined from OOB rows rather than hardcoded 0)."
  (let ((counts (make-hash-table :test 'equal)) (best 0) (best-cnt 0) (total 0))
    (loop for j across ccol for s across xs-pos for y across target-elem
          unless (< -1 j (length s)) unless (status-p y)
            do (incf total)
               (let ((c (incf (gethash y counts 0))))
                 (when (> c best-cnt) (setf best y best-cnt c))))
    (values best (= best-cnt total) (plusp total))))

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

(defun solve-oob-pad-hole (p positions home idx idx-col ccol xs-pos target-elem pulled-leaves pulled-bound budget)
  "Solve the fallback hole ?PAD of (TRY (AT xs c) ?PAD) on the subspace of out-of-bounds positions
when every in-bounds position matches TARGET-ELEM directly (second audit section 10 D7)."
  (let ((oob-mask (map 'simple-vector (lambda (s j) (not (< -1 j (length s)))) xs-pos ccol)))
    (unless (and (position t oob-mask)
                 (every (lambda (m s j y) (or m (cell= (svref s j) y))) oob-mask xs-pos ccol target-elem))
      (return-from solve-oob-pad-hole nil))
    (multiple-value-bind (oob-sp oob-back) (subspace positions oob-mask :name :oob-pad)
      (solve-map-subproblem p 1 oob-sp
                            (cons (cons idx (reindex oob-back idx-col)) (pulled-leaves oob-back pulled-leaves))
                            (pulled-leaves oob-back pulled-bound)
                            (second (problem-type p)) (reindex oob-back target-elem)
                            (min budget 150000)
                            (and home (reindex oob-back home))))))

(defun try-one-pullback (p len-prob positions home idx idx-col target-elem pulled-leaves pulled-bound xs-term xs-pos cls left-fn)
  (unless (and (eq :int (cls-type cls)) (> (cls-size cls) 1))
    (return-from try-one-pullback nil))
  (let* ((npos (space-n positions)) (ccol (cls-col cls)) (ledger (search-ledger *search*))
         (elem-type (second (problem-type p)))
         (allow-oob (and (member 'try *grammar*) (eq :int elem-type) (>= npos 24))))
    (multiple-value-bind (pulled-x exact-p fill-c oob-const-p)
        (pullback-column-for ccol xs-pos allow-oob target-elem elem-type)
      (unless (and pulled-x (or exact-p (non-constant-col-p pulled-x)))
        (return-from try-one-pullback nil))
      (unless (or exact-p oob-const-p)
        (multiple-value-bind (psol pev)
            (solve-oob-pad-hole p positions home idx idx-col ccol xs-pos target-elem
                                pulled-leaves pulled-bound (funcall left-fn))
          (when psol
            (offer p (app 'tabulate (problem-solution len-prob)
                          (lam (list idx) (app 'try (app 'at xs-term (cls-term cls)) psol)))
                   :evidence (+ (or (problem-evidence len-prob) 0) pev))
            (return-from try-one-pullback nil))))
      (multiple-value-bind (groups ngroups) (group-rows (list pulled-x) npos)
        (charge ledger :dependency (* 2 npos))
        (unless (and (< ngroups npos)
                     (or (min-group-size>=2-p groups ngroups) (<= ngroups (floor (* 2 npos) 3)))
                     (= 1 (nth-value 1 (dependency target-elem (list pulled-x) npos))))
          (return-from try-one-pullback nil))
        (let ((pull-tm (if exact-p
                           (app 'at xs-term (cls-term cls))
                           (app 'try (app 'at xs-term (cls-term cls)) (const fill-c elem-type)))))
          (multiple-value-bind (msol mev)
              (solve-map-subproblem p 1 positions (list (cons pull-tm pulled-x))
                                    (cons (cons idx idx-col) pulled-bound)
                                    elem-type target-elem (min (funcall left-fn) 250000) home)
            (when msol
              (offer p (app 'tabulate (problem-solution len-prob) (lam (list idx) msol))
                     :evidence (+ (or (problem-evidence len-prob) 0) mev)))))))))

(defun try-cross-space-pullbacks (p len-prob positions home idx idx-col target-elem pulled-leaves pulled-bound coord-bank left-fn)
  (dolist (slf (sequence-leaves p (second (problem-type p))))
    (let ((xs-term (car slf)) (xs-pos (reindex home (cdr slf))))
      (loop for cls across (bank-all coord-bank)
            while (and (active-p p) (> (funcall left-fn) 1000))
            do (try-one-pullback p len-prob positions home idx idx-col target-elem pulled-leaves pulled-bound
                                 xs-term xs-pos cls left-fn)))))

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
        (if (every (lambda (v) (>= v 0)) ccol)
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
                                            (and home (reindex m-back home)))
                    (when ssol
                      (let* ((elem (build-endomap-elem p idx (cls-term cls) ccol one-step-p stride pvar bsol ssol))
                             (lterm (problem-solution len-prob)))
                        (offer p (app 'tabulate lterm (lam (list idx) elem))
                               :evidence (+ (or (problem-evidence len-prob) 0) bev sev))))))))))))))

(defun try-position-endomaps (p len-prob positions home idx idx-col lengths target-elem pulled-leaves pulled-bound coord-bank left-fn)
  (let ((starts (position-starts lengths)))
    (loop for cls across (bank-all coord-bank)
          while (and (active-p p) (> (funcall left-fn) 2000))
          do (try-one-endomap p len-prob positions home idx idx-col starts target-elem
                              pulled-leaves pulled-bound coord-bank cls left-fn))))

(defun int-problem-coords (p cap)
  (let ((cs (remove-if-not (lambda (rc) (eq :int (term-type (car rc)))) (ensure-problem-coords p))))
    (subseq cs 0 (min cap (length cs)))))

(defun try-tabulate-maps (p len-prob positions home idx idx-col lengths target-elem budget)
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger))
         (cap (min (floor budget 3) 1000000))
         (pulled-p (pulled-leaves home (problem-leaves p)))
         (pulled-b (pulled-leaves home (context-variables p)))
         (cbank (make-bank positions '(+ - * / mod) :types '(:int)))
         (cat (and *use-symmetry* (scope-sym-catalog))))
    (when cat
      (setf (bank-skip-candidate cbank)
            (lambda (op args) (symmetric-redundant-candidate-p cbank cat op args nil))))
    (flet ((left () (max 0 (- cap (- (ledger-total ledger) start)))))
      (add-leaf cbank idx idx-col)
      (add-leaf cbank (problem-solution len-prob) (reindex home lengths))
      (dolist (lf pulled-p)
        (cond ((eq :int (term-type (car lf))) (add-leaf cbank (car lf) (cdr lf)))
              ((seq-type-p (term-type (car lf)))
               (add-leaf cbank (app 'length (car lf)) (map 'simple-vector #'length (cdr lf))))))
      ;; Propagate root-evaluated unary :INT *LIBRARY* coordinates via REINDEX (§4.2 Stage 1).
      (dolist (rc (int-problem-coords p 6)) (add-leaf cbank (car rc) (reindex home (cdr rc))))
      (add-constant cbank 0 :int) (add-constant cbank 1 :int)
      (enumerate cbank 5 ledger (min (left) 200000))
      (try-cross-space-pullbacks p len-prob positions home idx idx-col target-elem pulled-p pulled-b cbank #'left)
      (when (and (active-p p) (>= (problem-n p) 6))
        (try-position-endomaps p len-prob positions home idx idx-col lengths target-elem pulled-p pulled-b cbank #'left)))))

(defun library-has-seq-ops-p ()
  (some (lambda (nm)
          (some (lambda (d) (and (in-scope-p d) (seq-type-p (opdef-res d))))
                (gethash nm (kernel-opdefs *kernel*))))
        (remove-if #'op-reflected-p *library*)))

(defun tabulate-maps-ready-p (p element-problem maps-tried)
  (and *use-endomaps* (not maps-tried) (>= (problem-n p) 6)
       element-problem (active-p p)
       (not (problem-solution element-problem))
       (not (problem-held element-problem))
       (notany (lambda (lf) (eq :fn (type-kind (term-type (car lf))))) (problem-leaves p))
       (cond ((null (sequence-leaves p)) t)
             ((not (library-has-seq-ops-p)) (>= (bank-done (ensure-bank element-problem)) 3))
             (t (>= (problem-spent element-problem) 12000000)))))

(defun make-tabulate-elem-problem (p space lengths target length-problem index element)
  (multiple-value-bind (positions home index-column) (explode space lengths :name :positions)
    (values positions home index-column
            (make-problem :label "element" :space positions
                          :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
                          :bound (pulled-leaves home (problem-bound p))
                          :type (second (problem-type p))
                          :target (element-column (reindex home target) index-column)
                          :depth (1+ (problem-depth p)) :hole element
                          :construct (pull-back p (app 'tabulate (problem-solution length-problem)
                                                       (lam (list index) element)))
                          :home home))))

(defun tabulate-route (p)
  "(tabulate ?n (lambda (i) ?e)): the length on this space, the element on the space of the
output's positions, sharing LENGTH-PROBLEM with cross-space pullbacks and (:row positions) endomaps."
  (let* ((target (problem-target p)) (space (problem-space p))
         (lengths (map 'simple-vector #'length target))
         (index (bound-var (problem-depth p) :int))
         (count (hole '?n :int)) (element (hole '?e (second (problem-type p))))
         (length-problem (make-problem :label "length" :space space :leaves (problem-leaves p)
                                       :bound (problem-bound p)
                                       :type :int :target lengths :depth (problem-depth p)
                                       :hole count
                                       :construct (pull-back p (app 'tabulate count
                                                                    (lam (list index) element)))))
         (element-problem nil) (pos-space nil) (home-map nil) (idx-col nil) (maps-tried nil))
    (make-route
     :name :tabulate
     :cost (lambda ()
             (cond ((tabulate-maps-ready-p p element-problem maps-tried)
                    (max 50000 (problem-next-cost element-problem)))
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

;;; --- Construct fibres: guard and wanted column as one operation (claim_c_audit.md §3.1, §6 Step 1) ---

(defun construct-fiber (n home candidates values target)
  "Group CANDIDATES on an exploded space (mapped back by HOME to 0..N-1) whose evaluated VALUES
equal TARGET on their parent row (claim_c_audit.md section 3.1, Step 1b). Returns
(VALUES NONEMPTY-P WANTED COUNTS): NONEMPTY-P is the construct guard (every row has >= 1 match);
WANTED holds the unique candidate value on singleton-value fibres, and *NONE* otherwise."
  (let ((counts (make-array n :initial-element 0))
        (wanted (make-array n :initial-element *none*)))
    (loop for r across home
          for cand across candidates
          for val across values
          when (cell= val (svref target r))
            do (let ((c (incf (svref counts r))))
                 (cond ((= c 1) (setf (svref wanted r) cand))
                       ((not (cell= cand (svref wanted r))) (setf (svref wanted r) *none*)))))
    (values (every #'plusp counts) wanted counts)))

(defun index-fiber (space target column)
  "The fibre of (AT xs ?j) on SPACE: both the index-route guard and its determined wanted column."
  (let ((n (space-n space)) (counts (map 'simple-vector #'length column)))
    (when (some #'zerop counts) (return-from index-fiber (values nil nil)))
    (multiple-value-bind (positions home idx) (explode space counts :name :index-fiber)
      (declare (ignore positions))
      (construct-fiber n home idx (element-column (reindex home column) idx) target))))

(defun left-monotone-positions (short long match)
  (let* ((k (length short)) (left (make-array k :initial-element 0)) (s 0))
    (loop for x across long for j from 0 while (< s k)
          when (funcall match (svref short s) x) do (setf (svref left s) j) (incf s))
    (and (= s k) left)))

(defun order-fiber (short long &optional (match #'cell=) (every-way t))
  "Propagate monotone order bounds [L[s], R[s]] for matching SHORT across positions 0..|LONG|-1
under (FUNCALL MATCH SHORT[s] LONG[j]) (claim_c_audit.md section 3.1, Step 1d)."
  (let ((left (left-monotone-positions short long match))
        (k (length short)) (m (length long)))
    (unless left (return-from order-fiber nil))
    (let ((right (if (not every-way)
                     left
                     (reverse (map 'simple-vector (lambda (x) (- (1- m) x))
                                   (left-monotone-positions (reverse short) (reverse long) match)))))
          (out (make-array m :initial-element nil)))
      (dotimes (j m out)
        (loop for i below k for l = (svref left i) and r = (svref right i) do
          (cond ((= l j r) (setf (svref out j) t) (return))
                ((and (<= l j r) (funcall match (svref short i) (svref long j)))
                 (setf (svref out j) *none*))))))))

(defun kept-positions (short long &optional (every-way t))
  "Fibre of (GATHER long (WHERE (LENGTH long) ...)) for SHORT: NIL when empty, or T/NIL/*NONE* per position."
  (order-fiber short long #'cell= every-way))

(defun active-vbundle-full-mask (type)
  (let ((vb (and *vocabulary* (vocabulary-vbundle *vocabulary*))))
    (when (and vb (fboundp 'kw-vbundle-type-info))
      (funcall 'kw-vbundle-type-info vb type))))

(defun select-route (p leaf &optional unnest kept)
  "(gather xs (where (length xs) (lambda (j) ?keep))) for the sequence leaf XS: ?keep on the
space of the positions of xs, checked forward without alignment, seeded with ORDER-FIBER coarse
target masks when KEPT and *VOCABULARY* are active (§4.5 Step 4b)."
  (destructuring-bind (xs . column) leaf
    (let* ((space (problem-space p))
           (index (bound-var (problem-depth p) :int)))
      (sub-route
       :select p (+ (price 'gather) (price 'where) (price 'length) (* 2 (term-size xs)))
       (lambda ()
         (multiple-value-bind (positions home index-column)
             (if unnest
                 (funcall unnest)
                 (explode space (map 'simple-vector #'length column) :name :input-positions))
           (let ((slot (hole '?keep :bool))
                 (tmask (and kept (active-vbundle-full-mask :bool)
                             (map 'simple-vector
                                  (lambda (r i) (case (svref (svref kept r) i) ((t) 2) ((nil) 1) (t 3)))
                                  home index-column))))
             (make-problem
              :label "keep" :space positions :type :bool :owner p :target-mask tmask
              :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
              :depth (1+ (problem-depth p))
              :hole slot :rows (requirement-rows p)
              :reader (reader-under index (position-starts (map 'simple-vector #'length column)))
              :requirement (pull-back p (app 'gather xs (app 'where (app 'length xs)
                                                             (lam (list index) slot))))
              :home home))))
       (lambda (sub)
         (offer p (app 'gather xs (app 'where (app 'length xs)
                                       (lam (list index) (problem-solution sub))))
                :place (place sub)))
       nil (constantly t)))))

(defun determined-problem (space wanted leaves bound &rest keys)
  "The problem for a hole that its requirement determines on some rows of SPACE. WANTED holds the
hole's value on those rows and NONE on the others; LEAVES and BOUND are the context on SPACE."
  (let ((known (map 'simple-vector (lambda (value) (not (none-p value))) wanted)))
    (cond ((notany #'identity known) nil)
          ((every #'identity known)
           (apply #'make-problem :space space :leaves leaves :bound bound :target wanted keys))
          (t (multiple-value-bind (rows back) (subspace space known :name :determined)
               (let ((home (getf keys :home)))
                 (apply #'make-problem :space rows :leaves (pulled-leaves back leaves)
                        :bound (pulled-leaves back bound) :target (reindex back wanted)
                        (if home (list* :home (reindex back home) keys) keys))))))))

(defun probe-determined-alternates (space wanted leaves type)
  "When a determined fibre has >= *MIN-DETERMINED-ROWS* rows (< *MIN-DETERMINED-SHARE* of SPACE),
enumerate size-<=3 collapses on that fibre unless level-1/2 classes or a solver constant residual already
fit its target, so FIND-RIVAL still sees local subterm equivalences without posing a full subspace."
  (unless (and *search* (search-alternates *search*)) (return-from probe-determined-alternates nil))
  (multiple-value-bind (rows back)
      (subspace space (map 'simple-vector (lambda (v) (not (none-p v))) wanted) :name :determined-probe)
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

(defun offer-determined (p sub space term otherwise &rest keys)
  "Offer P the TERM built on the solution of SUB, which DETERMINED-PROBLEM made for a hole on
SPACE. Unless SUB is on SPACE itself, TERM is first checked on every row of P."
  (cond ((or (eq space (problem-space sub)) (satisfies-p p term))
         (apply #'offer p term :evidence (or (problem-evidence sub) 0) keys))
        (t (push (format nil "~a: ~a fits the ~d rows that determine it and not every row"
                         (problem-label sub) term (problem-n sub))
                 (search-notes *search*))
           (funcall otherwise))))

(defun aligned-route (p leaf unnest &optional precomputed-kept)
  "(gather xs (where (length xs) (lambda (j) ?keep))) for the sequence leaf XS, using the order
fibre PRECOMPUTED-KEPT first and falling back to leftmost alignment (claim_c_audit.md §6 Step 1d)."
  (destructuring-bind (xs . column) leaf
    (let* ((index (bound-var (problem-depth p) :int))
           (slot (hole '?keep :bool))
           (build (lambda (keep) (app 'gather xs (app 'where (app 'length xs) (lam (list index) keep))))))
      (flet ((ask (every-way)
               (multiple-value-bind (positions home index-column) (funcall unnest)
                 (let ((kept (or (and every-way precomputed-kept)
                                 (map 'simple-vector (lambda (y s) (kept-positions y s every-way))
                                      (problem-target p) column))))
                   (determined-problem positions (map 'simple-vector #'svref (reindex home kept) index-column)
                                       (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
                                       (pulled-leaves home (problem-bound p))
                                       :label (if every-way "keep, determined" "keep, aligned")
                                       :type :bool :depth (1+ (problem-depth p))
                                       :hole slot :construct (pull-back p (funcall build slot))
                                       :home home)))))
        (sub-route
         :aligned p (+ (price 'gather) (price 'where) (price 'length) (* 2 (term-size xs)))
         (lambda () (or (and *use-determined* (ask t)) (ask nil)))
         (lambda (sub)
           (offer-determined p sub (funcall unnest) (funcall build (problem-solution sub))
                             (lambda () (ask nil)))))))))

(defun where-route (p leaf &optional precomputed-kept)
  "(where (length xs) (lambda (j) ?keep)) for the sequence leaf XS, taking its exact boolean
target on positions from ORDER-FIBER."
  (destructuring-bind (xs . column) leaf
    (let* ((target (problem-target p)) (space (problem-space p))
           (index (bound-var (problem-depth p) :int)))
      (sub-route
       :where p (+ (price 'where) (price 'length) (term-size xs))
       (lambda ()
         (multiple-value-bind (positions home index-column)
             (explode space (map 'simple-vector #'length column) :name :input-positions)
           (and (plusp (space-n positions))
                (let ((kept (or precomputed-kept
                                (map 'simple-vector
                                     (lambda (y s) (order-fiber y (iota-vector (length s)) #'eql nil))
                                     target column)))
                      (slot (hole '?keep :bool)))
                  (make-problem :label "keep" :space positions :type :bool
                                :leaves (cons (cons index index-column)
                                              (pulled-leaves home (problem-leaves p)))
                                :bound (pulled-leaves home (problem-bound p))
                                :depth (1+ (problem-depth p))
                                :hole slot
                                :construct (pull-back p (app 'where (app 'length xs)
                                                             (lam (list index) slot)))
                                :target (map 'simple-vector #'svref (reindex home kept) index-column)
                                :home home)))))
       (lambda (sub)
         (offer p (app 'where (app 'length xs) (lam (list index) (problem-solution sub)))
                :evidence (or (problem-evidence sub) 0)))))))

(defun where-empty-fallback-term (p xs target counts oob-rows)
  "Synthesize the empty-match fallback term F on OOB-ROWS (rows where TARGET lies outside 0..LEN-1):
returns (LENGTH xs), a constant integer C, or an :INT leaf variable V of P when unique and consistent,
or NIL when OOB-ROWS have no consistent leaf/constant reading (docs/claim_c_phase3_4_audit.md S2)."
  (cond ((and (some (lambda (r) (plusp (svref counts r))) oob-rows)
              (every (lambda (r) (= (svref target r) (svref counts r))) oob-rows))
         (app 'length xs))
        ((let ((y0 (svref target (first oob-rows))))
           (every (lambda (r) (= (svref target r) y0)) (rest oob-rows)))
         (const (svref target (first oob-rows)) :int))
        (t (let ((hit (find-if (lambda (lf)
                                 (and (eq :int (term-type (car lf)))
                                      (values-only-p (cdr lf))
                                      (every (lambda (r) (= (svref target r) (svref (cdr lf) r))) oob-rows)))
                               (problem-leaves p))))
             (and hit (car hit))))))

(defun where-boundary-fallback (p xs target counts mode)
  "Validate TARGET as a non-trivial :FIRST or :LAST index of (WHERE (LENGTH xs) ...) with arbitrary
consistent empty-match fallback (e.g. -1, (LENGTH xs), 0 on OOB rows, or an :INT parameter leaf).
Returns (VALUES VALID-P FALLBACK-TERM), where FALLBACK-TERM is NIL when every row matched in-bounds."
  (unless (and (every #'integerp target)
               (if (eq mode :first) (member 'at *grammar*) (or (member 'fold *grammar*) (subsetp '(try at - length) *grammar*))))
    (return-from where-boundary-fallback nil))
  (let ((inb '()) (oob '()))
    (dotimes (r (length target))
      (if (< -1 (svref target r) (svref counts r)) (push r inb) (push r oob)))
    (unless (and inb (some (lambda (r) (< (if (eq mode :first) 0 (svref target r))
                                          (if (eq mode :first) (svref target r) (1- (svref counts r)))))
                           inb))
      (return-from where-boundary-fallback nil))
    (if (null oob)
        (values t nil)
        (let ((fb (where-empty-fallback-term p xs target counts (nreverse oob))))
          (if (and fb (or (eq mode :last) (member 'try *grammar*))) (values t fb))))))

(defun where-index-route (p leaf unnest mode &optional (ways 1))
  "Synthesize first or last matching index of (WHERE (LENGTH xs) (lambda (j) ?keep)) via its
determined prefix/suffix position fibre, deriving any empty-match fallback directly from empty-fibre
rows rather than hardcoding benchmark sentinels (claim_c_audit.md §3.1; claim_c_phase3_4_audit.md S2)."
  (destructuring-bind (xs . column) leaf
    (let* ((target (problem-target p)) (counts (map 'simple-vector #'length column))
           (depth (problem-depth p)) (index (bound-var depth :int)) (slot (hole '?keep :bool))
           (fallback (nth-value 1 (where-boundary-fallback p xs target counts mode))))
      (flet ((build (keep)
               (let ((w (app 'where (app 'length xs) (lam (list index) keep))))
                 (cond ((and (eq mode :first) fallback) (app 'try (app 'at w (const 0 :int)) fallback))
                       ((eq mode :first) (app 'at w (const 0 :int)))
                       ((member 'fold *grammar*)
                        (let ((acc (bound-var depth :int)) (jv (bound-var (1+ depth) :int)))
                          (app 'fold (or fallback (const 0 :int)) (lam (list acc jv) jv) w)))
                       (t (app 'try (app 'at w (app '- (app 'length w) (const 1 :int)))
                               (or fallback (const -1 :int))))))))
        (sub-route
         :where p (1- (term-size (build slot)))
         (lambda ()
           (multiple-value-bind (positions home idx-col) (funcall unnest)
             (let ((wanted (map 'simple-vector
                                (lambda (y n j)
                                  (cond ((not (< -1 y n)) nil)
                                        ((= j y) t)
                                        ((if (eq mode :first) (< j y) (> j y)) nil)
                                        (t *none*)))
                                (reindex home target) (reindex home counts) idx-col)))
               (and (position t wanted) (position nil wanted)
                    (supported-determined-problem
                     positions wanted
                     (cons (cons index idx-col) (pulled-leaves home (problem-leaves p)))
                     (pulled-leaves home (problem-bound p))
                     :label (if (eq mode :first) "where-first, determined" "where-last, determined")
                     :type :bool :depth (1+ depth)
                     :hole slot :construct (pull-back p (build slot))
                     :home home)))))
         (lambda (sub)
           (let ((term (build (problem-solution sub))))
             (when (satisfies-p p term)
               (offer p term :alternatives (* ways (max 1 (problem-tries sub)))))))
         (and (problem-parent p) 100000))))))

;;; --- the index row: (at xs ?j) ---

(defun only-position (y xs)
  "The position of XS that holds Y when one alone does, and NONE otherwise (via INDEX-FIBER)."
  (multiple-value-bind (ok wanted) (index-fiber (make-space 1) (vector y) (vector xs))
    (if ok (svref wanted 0) *none*)))

(defun index-route (p leaf &optional precomputed-wanted)
  "(at xs ?j) for the sequence leaf XS, taking its determined wanted column from INDEX-FIBER
(claim_c_audit.md section 3.1, Step 1b)."
  (destructuring-bind (xs . column) leaf
    (let ((slot (hole '?j :int)))
      (flet ((forward ()
               (make-problem
                :label "index" :space (problem-space p) :leaves (problem-leaves p) :type :int :owner p
                :depth (problem-depth p) :bound (problem-bound p)
                :hole slot :rows (requirement-rows p)
                :requirement (pull-back p (app 'at xs slot)))))
        (sub-route
         :index p (+ (price 'at) (term-size xs))
         (lambda ()
           (or (and *use-determined*
                    (let ((wanted (or precomputed-wanted
                                      (nth-value 1 (index-fiber (problem-space p) (problem-target p) column)))))
                      (and wanted
                           (supported-determined-problem
                            (problem-space p) wanted
                            (problem-leaves p) (problem-bound p)
                            :label "index, determined" :type :int :depth (problem-depth p)
                            :hole slot :construct (pull-back p (app 'at xs slot))))))
               (forward)))
         (lambda (sub)
           (let ((term (app 'at xs (problem-solution sub))))
             (if (problem-target sub)
                 (offer-determined p sub (problem-space p) term #'forward :strict t)
                 (offer p term :strict t :place (place sub))))))))))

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
              (make-problem
               :label "step" :space later :type (term-type acc) :depth (+ 2 depth)
               :hole (hole '?step (term-type acc))
               :construct (pull-back p (app 'scan (hole '?start (term-type acc))
                                            (lam (list acc x) (hole '?step (term-type acc))) xs))
               :leaves step-leaves :bound step-bound :target step-target))))))))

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
    (let* ((n (problem-n p)) (depth (problem-depth p))
           (acc (bound-var depth (second (problem-type p))))
           (x (bound-var (1+ depth) (second (term-type xs))))
           (step nil) (start nil) (dead nil))
      (make-route
       :name :scan
       :cost (lambda ()
               (cond (dead most-positive-fixnum)
                     (start (problem-next-cost start))
                     ((and step (problem-solution step)) n)
                     (step (problem-next-cost step))
                     (t n)))
       :bound (lambda () (+ (price 'scan) (term-size xs) (if step (problem-lower-bound step) 1)
                            (if start (problem-lower-bound start) 1)))
       :step
       (lambda (budget)
         (block step-fn
           (when dead (return-from step-fn :exhausted))
           (unless step
             (setf step (make-scan-step-problem p xs column acc x))
             (return-from step-fn (if step :working (progn (setf dead t) :exhausted))))
           (unless (problem-solution step)
             (step-problem step budget)
             (return-from step-fn
               (if (and (closed-p step) (not (problem-solution step)))
                   (progn (setf dead t) :exhausted)
                   :working)))
           (unless start (setf start (make-scan-start-problem p xs acc x (problem-solution step))))
           (step-problem start budget)
           (when (problem-solution start)
             (offer p (app 'scan (problem-solution start) (lam (list acc x) (problem-solution step)) xs)
                    :evidence (+ (or (problem-evidence step) 0)
                                 (- (problem-baseline start) (+ 1 (log2 (problem-tries start)))))))
           (if (or (problem-solution start) (closed-p start))
               (progn (setf dead t) :exhausted)
               :working)))))))

;;; --- the fold row (plan section 7.3 case 4; claim_c_audit.md section 6 Step 4) ---

(defun probe-values (type target-value row-values)
  "Values of TYPE on which to try a step function's accumulator: a few made up, and the ones
this row offers."
  (case (type-kind type)
    (:bool (list nil t))
    (:int (let ((seen '()))
            (dolist (v (append (list 0 1 -1 2) (list target-value) row-values))
              (when (integerp v) (pushnew v seen)))
            (let ((sorted (sort seen #'<)))
              (subseq sorted 0 (min 8 (length sorted))))))
    (t nil)))

(defun prefix-fold-endomap (p xs column)
  "Detect a partial prefix endomap PREV-ROW : (:ROW SPACE) via store GROUP-ROWS where XS[PREV-ROW[r]]
is (BUTLAST XS[r]) and all other context variables of P agree on row r and PREV-ROW[r]
(plan_v2c.md section 7.3 case 4; claim_c_audit.md section 6 Step 4)."
  (let ((n (problem-n p))
        (others (remove xs (context-variables p) :key #'car :test #'eq)))
    (unless (and *use-prefix-fold* (>= n 2) (problem-target p)
                 (values-only-p column) (values-only-p (problem-target p))
                 (every (lambda (lf) (values-only-p (cdr lf))) others))
      (return-from prefix-fold-endomap nil))
    (let* ((2n (* 2 n))
           (seq-stack (concatenate 'simple-vector column
                                   (map 'simple-vector
                                        (lambda (s) (if (plusp (length s)) (subseq s 0 (1- (length s))) *none*))
                                        column)))
           (other-stacks (mapcar (lambda (lf) (concatenate 'simple-vector (cdr lf) (cdr lf))) others)))
      (multiple-value-bind (groups ngroups) (group-rows (cons seq-stack other-stacks) 2n)
        (charge (search-ledger *search*) :dependency 2n)
        (let ((rep (make-array ngroups :initial-element nil))
              (prev (make-array n :initial-element *none*))
              (hits 0))
          (dotimes (q n) (unless (svref rep (svref groups q)) (setf (svref rep (svref groups q)) q)))
          (loop for r below n
                for q = (and (plusp (length (svref column r))) (svref rep (svref groups (+ n r))))
                when q do (setf (svref prev r) q) (incf hits))
          (and (>= hits 2) prev))))))

(defun make-prefix-fold-step (p xs column prev-row acc x)
  "Pose ?STEP on the prefix-linked subspace of P with observed (ACC, X) -> TARGET[r] when
DEPENDENCY = 1 holds, so ?STEP can synthesize calls to learned *LIBRARY* operators, conditionals,
inverses, and offsets."
  (let ((target (problem-target p)))
    (multiple-value-bind (step-sp back)
        (subspace (problem-space p) (map 'simple-vector (lambda (q) (not (none-p q))) prev-row)
                  :name :prefix-fold)
      (let* ((acc-col (map 'simple-vector (lambda (r) (svref target (svref prev-row r))) back))
             (x-col (map 'simple-vector (lambda (r)
                                          (let ((s (svref column r))) (svref s (1- (length s)))))
                         back))
             (step-leaves (list* (cons acc acc-col) (cons x x-col)
                                 (pulled-leaves back (problem-leaves p))))
             (step-bound (pulled-leaves back (problem-bound p)))
             (step-target (reindex back target)))
        (charge (search-ledger *search*) :dependency (* 2 (space-n step-sp)))
        (when (= 1 (nth-value 1 (dependency step-target
                                            (mapcar #'cdr (append step-leaves step-bound))
                                            (space-n step-sp))))
          (let ((sub (make-problem
                      :label "step, prefix" :space step-sp :type (problem-type p)
                      :depth (+ 2 (problem-depth p))
                      :hole (hole '?step (problem-type p))
                      :construct (pull-back p (app 'fold (hole '?init (problem-type p))
                                                   (lam (list acc x) (hole '?step (problem-type p)))
                                                   xs))
                      :leaves step-leaves :bound step-bound :target step-target)))
            (setf (problem-baseline sub) (max (or (problem-baseline sub) 0)
                                              (or (problem-baseline p) 0)))
            sub))))))

(defun make-prefix-fold-start (p xs acc x step-term)
  "Pose ?INIT across all rows of P with P's full baseline (matching SCAN-ROUTE MAKE-START so a single
empty-list row () -> 0 is judged by fitting every row of P rather than a 1-bit singleton target)."
  (let* ((type (problem-type p))
         (slot (hole '?init type)))
    (make-problem :label "start" :space (problem-space p) :leaves (problem-leaves p)
                  :bound (problem-bound p) :type type :depth (problem-depth p)
                  :baseline (column-bits (problem-target p) type)
                  :hole slot :rows (requirement-rows p)
                  :requirement (pull-back p (app 'fold slot (lam (list acc x) step-term) xs)))))

(defun seed-fold-singleton-mask (tmask grid home position column target acc-col s0-cls type)
  (unless s0-cls (return-from seed-fold-singleton-mask nil))
  (let ((vb (vocabulary-vbundle *vocabulary*)))
    (multiple-value-bind (fg gk mg) (funcall 'kw-vbundle-type-info vb type)
      (declare (ignore fg))
      (unless gk (return-from seed-fold-singleton-mask nil))
      (loop for g below (space-n grid) for r = (svref home (svref position g))
            when (= 1 (length (svref column r))) unless (none-p (svref target r))
            when (cell= (svref acc-col g) (svref (cls-col s0-cls) r)) do
              (multiple-value-bind (lab cost) (funcall 'kw-cell-label vb gk (svref target r))
                (if (and *search* (plusp cost)) (charge (search-ledger *search*) :label cost))
                (if (< lab mg) (setf (svref tmask g) (ash 1 lab))))))))

(defun make-probe-grid-fold (p xs column acc x)
  "Target-less probe-grid FOLD subproblem (the 100% fallback when no prefix endomap solves P)."
  (let* ((target (problem-target p)) (space (problem-space p)) (n (problem-n p))
         (type (problem-type p)) (depth (problem-depth p)) (bank (ensure-bank p))
         (probes (coerce (loop for r below n
                               collect (coerce (probe-values type (svref target r)
                                                             (loop for (nil . col) in (problem-leaves p)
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
                 (full-g (active-vbundle-full-mask type))
                 (tmask (if full-g (make-array (space-n grid) :initial-element full-g)))
                 (s0-cls (if (and tmask target (null (cdr starts)))
                             (find (first starts) (bank-all bank) :key #'cls-term :test #'eq))))
            (seed-fold-singleton-mask tmask grid home position column target acc-col s0-cls type)
            (make-problem
             :label "step" :space grid :type type :depth (+ 2 depth) :owner p :target-mask tmask
             :home (reindex position home)
             :leaves (list* (cons acc acc-col) (cons x (reindex position elements))
                            (pulled-leaves position (pulled-leaves home (problem-leaves p))))
             :hole slot :rows (requirement-rows p) :reader #'reader-by-term :requirement requirement
             :variants (loop for start in starts
                             collect (cons start (substitute-term requirement (list (cons init start))))))))))))

(defun step-grid-fold (p grid-sub xs acc x budget)
  (step-problem grid-sub budget)
  (when (problem-solution grid-sub)
    (offer p (app 'fold (problem-witness grid-sub)
                  (lam (list acc x) (problem-solution grid-sub)) xs)
           :place (place grid-sub)))
  (or (problem-solution grid-sub) (closed-p grid-sub)))

(defun step-prefix-fold-start (p start step xs acc x budget)
  (step-problem start budget)
  (let ((full (and (problem-solution start)
                   (app 'fold (problem-solution start)
                        (lam (list acc x) (problem-solution step)) xs))))
    (when (and full (satisfies-p p full))
      (offer p full :evidence (+ (or (problem-evidence step) 0)
                                 (- (problem-baseline start)
                                    (+ 1 (log2 (max 1 (problem-tries start)))))))
      t)))

(defun fold-route (p leaf)
  "(fold ?init (lambda (acc x) ?step) xs) for the sequence leaf XS."
  (destructuring-bind (xs . column) leaf
    (let* ((n (problem-n p)) (type (problem-type p)) (depth (problem-depth p))
           (acc (bound-var depth type))
           (x (bound-var (1+ depth) (second (term-type xs))))
           (prev-row (prefix-fold-endomap p xs column))
           (mode (if prev-row :prefix :grid))
           (step nil) (start nil) (grid-sub nil) (dead nil))
      (flet ((enter-grid ()
               (setf mode :grid step nil start nil
                     grid-sub (make-probe-grid-fold p xs column acc x))
               (if grid-sub :working (progn (setf dead t) :exhausted)))
             (lb (q) (if q (problem-lower-bound q) 1)))
        (make-route
         :name :fold
         :targetless (lambda () (eq mode :grid))
         :cost (lambda ()
                 (cond (dead most-positive-fixnum)
                       ((eq mode :grid) (if grid-sub (problem-next-cost grid-sub) (* 16 n)))
                       (start (problem-next-cost start))
                       ((and step (problem-solution step)) n)
                       (step (problem-next-cost step))
                       (t n)))
         :bound (lambda ()
                  (+ (price 'fold) (term-size xs)
                     (if (eq mode :grid) (+ 1 (lb grid-sub)) (+ (lb step) (lb start)))))
         :step
         (lambda (budget)
           (block step-fn
             (when (and (eq mode :prefix) (null step))
               (setf step (make-prefix-fold-step p xs column prev-row acc x))
               (unless step (enter-grid)))
             (if (and (eq mode :grid) (null grid-sub) (not dead)) (enter-grid))
             (when dead (return-from step-fn :exhausted))
             (when (eq mode :grid)
               (when (step-grid-fold p grid-sub xs acc x budget)
                 (setf dead t)
                 (return-from step-fn :exhausted))
               (return-from step-fn :working))
             (unless (problem-solution step)
               (step-problem step budget)
               (return-from step-fn (if (and (closed-p step) (not (problem-solution step))) (enter-grid) :working)))
             (unless start (setf start (make-prefix-fold-start p xs acc x (problem-solution step))))
             (when (step-prefix-fold-start p start step xs acc x budget)
               (setf dead t)
               (return-from step-fn :exhausted))
             (if (closed-p start) (enter-grid) :working))))))))

;;; --- the aggregate row ---

(defun unary-pullback-target-mask (op target &optional counts)
  "Coarse VBUNDLE preimage bitmask vector for unary OP against TARGET, or NIL (§4.5 Step 4b)."
  (let ((vb (and *vocabulary* (vocabulary-vbundle *vocabulary*))))
    (when (and vb (fboundp 'kw-nondegenerate-vbundle-p) (funcall 'kw-nondegenerate-vbundle-p vb)
               (fboundp 'kw-unary-preimage-masks))
      (funcall 'kw-unary-preimage-masks vb op target counts))))

(defun aggregate-preimage-status (name elem-type counts target)
  "Check whether (:AGGREGATE NAME) over TABULATE lengths COUNTS can reach TARGET (§4.5 Step 4b)."
  (let ((op (find-op name (list (seq-of elem-type)) nil)))
    (unless (and op *vocabulary*) (return-from aggregate-preimage-status (if op :ok :impossible)))
    (when (find 0 counts)
      (let* ((*spent* 0) (*fuel* 10000) (out (funcall (op-fn op) #())))
        (if *search* (charge (search-ledger *search*) :compare (1+ *spent*)))
        (when (loop for c across counts for y across target thereis (and (eql 0 c) (not (cell= out y))))
          (return-from aggregate-preimage-status :impossible))))
    (if (nth-value 1 (unary-pullback-target-mask op target counts)) :defer :ok)))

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
           (let* ((slot (hole '?e elem-type))
                  (full-i (active-vbundle-full-mask elem-type))
                  (tmask (and full-i (make-array (space-n positions) :initial-element full-i))))
             (make-problem
              :label "element" :space positions :type elem-type :owner p :ways ways :target-mask tmask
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

(defun match-typed-leaves (ptypes leaves bindings used allow-defaults n cap)
  "Return up to CAP (ITEMS . BINDINGS) pairs where ITEMS is ((VAR-OR-NIL COL . TYPE) ...) matching PTYPES."
  (when (null ptypes) (return-from match-typed-leaves (list (cons nil bindings))))
  (let* ((pat (partial-substitute (first ptypes) bindings))
         (all (mapcan (lambda (cand)
                        (destructuring-bind (v col tp lf) cand
                          (let ((nb (match-type pat tp bindings)))
                            (mapcar (lambda (tail) (cons (cons (list* v col tp) (car tail)) (cdr tail)))
                                    (match-typed-leaves (rest ptypes) leaves nb
                                                        (if lf (cons lf used) used) allow-defaults n cap)))))
                      (leaf-plus-default-candidates pat leaves used allow-defaults n))))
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
  (and (values-only-p col) (not (every (lambda (v) (cell= v (svref col 0))) col))))

(defun valid-chart-groups-p (target cols groups count n mode)
  "Information-theoretic group compression and DEPENDENCY = 1 gate for CHART-ROUTE."
  (and (< count n)
       (ecase mode
         (:base (min-group-size>=2-p groups count))
         (:reading (if (>= n 24) (<= (* 2 count) n) (min-group-size>=2-p groups count)))
         (:reading-triple (<= (* 3 count) n))
         (:bottleneck (and (<= (* 2 count) n)
                           (>= (- n count) 4)
                           (or (>= (- n count) 16) (min-group-size>=2-p groups count)))))
       (= 1 (nth-value 1 (dependency target cols n)))))

;;; --- Stage 3: Row-permutation-invariant features & compiled scope guards on :PROBLEMS (§4.4) ---

(defun match-entry-probe-cols (root ptypes n &optional allow-defaults)
  (let ((hit (first (match-typed-leaves ptypes (remove-if-not #'values-only-p (problem-leaves root) :key #'cdr)
                                        nil nil allow-defaults n 1))))
    (when hit (values (mapcar #'second (car hit)) (mapcar #'cddr (car hit))))))

(defun eval-hof-probe-on-root (root entry)
  (multiple-value-bind (fsym ftype dspecs) (hof-entry-spec entry)
    (declare (ignore ftype))
    (let ((ok (and fsym (nth-value 0 (match-entry-probe-cols root (mapcar #'second dspecs) (problem-n root))) t)))
      (values ok ok ok))))

(defun eval-entry-probe-on-root (root entry ledger)
  "Evaluate ENTRY once on ROOT's leaves (binding any missing scalar parameter to default 1 / T) to
read (VALUES DEFINED-P NONCONST-P IN-BOUNDS-P) in O(N) metered cells (§4.4.2)."
  (let ((n (problem-n root)))
    (when (zerop n) (return-from eval-entry-probe-on-root nil))
    (when (eq :hof (entry-origin entry)) (return-from eval-entry-probe-on-root (eval-hof-probe-on-root root entry)))
    (multiple-value-bind (acols ctypes)
        (match-entry-probe-cols root (mapcar #'second (entry-params entry)) n t)
      (let ((op (and acols (find-op (entry-name entry) ctypes nil))))
        (unless op (return-from eval-entry-probe-on-root nil))
        (let ((buf (make-array n)) (s0 (cdar (sequence-leaves root :int))))
          (multiple-value-bind (hash any extra) (apply-op-column op acols buf n)
            (declare (ignore hash any))
            (if ledger (charge ledger :label (+ n extra)))
            (unless (values-only-p buf) (return-from eval-entry-probe-on-root nil))
            (let ((ib (count t (map 'list (lambda (v sv) (< -1 v (length sv)))
                                    (if (eq :int (op-res op)) (coerce buf 'list))
                                    (coerce s0 'list)))))
              (values t (and (non-constant-col-p buf) t)
                      (and (>= ib (min 2 n)) (>= (* 2 ib) n) t)))))))))

(defun problem-guard-features (root entry &optional (ledger (ledger-in-hand)))
  "12-Boolean row-permutation-invariant profile of ROOT with respect to ENTRY, matching
*GUARD-FEATURE-NAMES* (docs/coarsening_physics_and_biology.md §3.4 Exp 3B & §4.4.2)."
  (let* ((tp (problem-type root)) (tgt (problem-target root))
         (seqs (sequence-leaves root)) (s0 (cdar (sequence-leaves root :int)))
         (has-int (some (lambda (lf) (eq :int (term-type (car lf)))) (problem-leaves root)))
         (same-len (and s0 tgt (seq-type-p tp) (values-only-p tgt)
                        (every (lambda (y s) (= (length y) (length s))) tgt s0)))
         (nonneg (and s0 (every (lambda (s) (notany #'minusp s)) s0)))
         (has-z (and s0 (every (lambda (s) (> (length s) 1)) s0)
                     (>= (* 5 (reduce #'+ s0 :key (lambda (s) (count 0 s))))
                         (max 1 (reduce #'+ s0 :key #'length))))))
    (multiple-value-bind (def-p nc-p ib-p) (eval-entry-probe-on-root root entry ledger)
      (mapcar (lambda (x) (and x t))
              (list (eq :int tp) (eq :bool tp) (seq-type-p tp) seqs (cdr seqs) has-int
                    same-len nonneg has-z def-p nc-p ib-p)))))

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

(defun chart-triples (items)
  (let ((top (subseq items 0 (min 15 (length items)))) (out '()))
    (loop for (a . r1) on top
          do (loop for (b . r2) on r1
                   do (dolist (c r2) (push (list a b c) out))))
    (nreverse out)))

(defun cheap-chart-classes (bank max-sz)
  (loop for c across (bank-all bank)
        when (<= (cls-size c) max-sz) when (non-constant-col-p (cls-col c))
          collect c))

(defun consider-chart-tuple (p classes mode best ledger)
  (let ((cols (mapcar #'cls-col classes)) (n (problem-n p)))
    (multiple-value-bind (groups count) (group-rows cols n)
      (charge ledger :dependency (* 2 n))
      (if (and (or (null best) (< count (third best)))
               (valid-chart-groups-p (problem-target p) cols groups count n mode))
          (list classes groups count)
          best))))

(defun local-position-index-leaf (p)
  (let ((root-vars (mapcar #'car (context-variables (problem-root p)))))
    (loop for lf in (problem-leaves p)
          when (eq :var (term-kind (car lf))) when (eq :int (term-type (car lf)))
          unless (member (car lf) root-vars :test #'eq) return lf)))

(defun position-element-partners (p ledger)
  "Unconditional (AT XS V0) and root-coordinate sequence accesses (AT XS (F XS)) on exploded position
problem P, offered as pair/triple partners in CHART-ROUTE without requiring any side table
(docs/coarsening_physics_and_biology.md §4.2 Stage 1; docs/x7_audit.md §2.2)."
  (unless (and (problem-home p) (member 'at *grammar*))
    (return-from position-element-partners nil))
  (let* ((idx-lf (local-position-index-leaf p))
         (indices (append (if idx-lf (list idx-lf)) (int-problem-coords p 4)))
         (allow-oob (member 'try *grammar*)))
    (dedup-chart-classes
     (loop for (xs . xs-pos) in (sequence-leaves p)
           for etype = (second (term-type xs))
           append (loop for ilf in indices
                        for (pcol exact-p fill all-eq) =
                          (multiple-value-list
                           (pullback-column-for (cdr ilf) xs-pos
                                                (and allow-oob (eq :int etype) (eq :int (problem-type p))
                                                     (not (eq ilf idx-lf)))
                                                (problem-target p) etype))
                        when pcol when (or exact-p all-eq)
                        do (charge ledger :chart (problem-n p))
                        when (non-constant-col-p pcol)
                          collect (%make-cls :col pcol :type etype :size 1d0
                                             :term (if exact-p
                                                       (app 'at xs (car ilf))
                                                       (app 'try (app 'at xs (car ilf)) (const fill etype)))))))))

(defun coord-order-classes (tm col idx-lf rels n ledger)
  (unless (and rels (eq :int (term-type tm)) (values-only-p col))
    (return-from coord-order-classes nil))
  (loop for (op-sym fn idx-first) in rels
        for lcol = (if idx-first (cdr idx-lf) col) and rcol = (if idx-first col (cdr idx-lf))
        for bcol = (map 'simple-vector fn lcol rcol)
        do (charge ledger :chart n)
        when (non-constant-col-p bcol)
          collect (%make-cls :col bcol :type :bool :size 1d0
                             :term (if idx-first (app op-sym (car idx-lf) tm) (app op-sym tm (car idx-lf))))))

(defun position-coord-classes (p ledger)
  "Root-evaluated *LIBRARY* coordinates and their local position orderings (< V0 RC), (< RC V0),
(= V0 RC) on exploded position problem P, checked at level 2 of CHART-ROUTE without side tables
(docs/coarsening_physics_and_biology.md §4.2 Stage 1)."
  (let* ((idx-lf (if (problem-home p) (local-position-index-leaf p)))
         (n (problem-n p))
         (rels (append (if (and idx-lf (member '< *grammar*)) (list (list '< #'< t) (list '< #'< nil)))
                       (if (and idx-lf (member '= *grammar*)) (list (list '= #'eql t)))))
         (out '()))
    (loop for (tm . col) in (ensure-problem-coords p) do
      (if (non-constant-col-p col)
          (push (%make-cls :col col :type (term-type tm) :size 1d0 :term tm) out))
      (setf out (nconc (nreverse (coord-order-classes tm col idx-lf rels n ledger)) out)))
    (dedup-chart-classes (nreverse out))))

(defun determining-coord-chart (p cheap epartners cclasses ledger)
  (when (or (null cclasses) (problem-held (problem-root p)))
    (return-from determining-coord-chart nil))
  (let* ((cheap1 (remove 1 cheap :key #'cls-size :test #'<))
         (pool (dedup-chart-classes (append cclasses epartners cheap1)))
         (cterms (mapcar #'cls-term cclasses))
         (best nil))
    (dolist (rc cclasses) (setf best (consider-chart-tuple p (list rc) :reading best ledger)))
    (loop for a in cclasses do
      (loop for b in pool unless (col= (cls-col a) (cls-col b))
            do (setf best (consider-chart-tuple p (list a b) :reading best ledger))))
    (loop for tr in (and (null best) (>= (problem-n p) 16) (cddr pool) (chart-triples pool))
          when (intersection (mapcar #'cls-term tr) cterms :test #'eq)
            do (setf best (consider-chart-tuple p tr :reading-triple best ledger)))
    best))

(defun determining-chart-level2 (p bank ledger)
  (let* ((epartners (position-element-partners p ledger))
         (cclasses (position-coord-classes p ledger))
         (cheap (if (problem-home p)
                    (remove-if (lambda (c) (seq-type-p (cls-type c))) (cheap-chart-classes bank 2))
                    (cheap-chart-classes bank 2)))
         (best nil))
    (dolist (c cheap) (setf best (consider-chart-tuple p (list c) :base best ledger)))
    (loop for (a . rest) on cheap do
      (loop for b in (append rest epartners)
            unless (col= (cls-col a) (cls-col b))
              do (setf best (consider-chart-tuple p (list a b) :base best ledger))))
    (or best (determining-coord-chart p cheap epartners cclasses ledger))))

(defun determining-chart (p &optional (level 2))
  "Find the coarsest supported chart (size-<=2 projection + root-evaluated *LIBRARY* coordinate
charts, or scalar bottleneck Z) that determines P's target at LEVEL (§4.2 Stage 1)."
  (let ((bank (ensure-bank p)) (ledger (search-ledger *search*)))
    (if (= level 2)
        (determining-chart-level2 p bank ledger)
        (let ((best nil))
          (loop for c across (bank-all bank)
                when (= (round (cls-size c)) level)
                when (member (type-kind (cls-type c)) '(:int :bool :gf))
                when (non-constant-col-p (cls-col c))
                  do (setf best (consider-chart-tuple p (list c) :bottleneck best ledger)))
          best))))

(defun projected-problem (p classes groups count)
  "P on the space of the COUNT groups of rows that agree on CLASSES, with those classes as the
only leaves. GROUPS gives the group of each row of P."
  (let* ((n (problem-n p))
         (first-row (let ((rows (make-array count :initial-element nil)))
                      (dotimes (r n rows)
                        (unless (svref rows (svref groups r)) (setf (svref rows (svref groups r)) r)))))
         (pick (lambda (column) (map 'simple-vector (lambda (r) (svref column r)) first-row))))
    (make-problem :label (format nil "~a, as a function of ~{~a~^ and ~}" (problem-label p)
                                 (mapcar #'cls-term classes))
                  :space (make-space count :name :groups)
                  :leaves (loop for c in classes collect (cons (cls-term c) (funcall pick (cls-col c))))
                  :type (problem-type p) :depth (problem-depth p)
                  :hole (problem-hole p) :construct (problem-requirement p)
                  :target (funcall pick (problem-target p))
                  :bound (pulled-leaves first-row (context-variables p))
                  :projected t)))

(defun leaf-route-of (p) (find :leaf (problem-routes p) :key #'route-name))

(defun defer-behind-leaf-cost (p &optional (closed-cost most-positive-fixnum))
  (let ((lr (leaf-route-of p)))
    (if (and lr (eq :open (route-status lr)))
        (min most-positive-fixnum (1+ (effective-route-cost p lr)))
        closed-cost)))

(defun chart-route (p)
  "Unified coordinate-chart & sufficient-statistic bottleneck route (:PROJECT). Checks level-2 base
projections (including unconditional (AT XS V0) partners on position spaces), level-4 root-coordinate
charts on position spaces when unary *LIBRARY* coordinates are active, and scalar bottleneck cuts Z
up to *MAX-CHART-SIZE* (docs/coarsening_physics_and_biology.md §4.2 Stage 1)."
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
     :step
     (lambda (budget)
       (block step
         (when sub
           (step-problem sub budget)
           (if (problem-solution sub)
               (offer p (problem-solution sub) :evidence (or (problem-evidence sub) 0)))
           (return-from step (if (or (problem-solution sub) (closed-p sub)) :exhausted :working)))
         (when (or (null levels) (< (bank-done bank) (first levels)))
           (return-from step :exhausted))
         (let ((found (determining-chart p (pop levels))))
           (unless found (return-from step (if levels :working :exhausted)))
           (setf sub (apply #'projected-problem p found))
           (when (eq *use-projection* :alone)
             (setf (problem-held p) nil (problem-alone p) t)
             (loop for other in (problem-routes p) unless (eq :project (route-name other))
                   do (setf (route-status other) :exhausted)))
           :working))))))

;;; --- Stage 2: Exact AST fiber pullbacks for higher-order *LIBRARY* entries (§4.3) ---

(defun term-mentions-var-p (tm v)
  (and (term-p tm) (member v (term-variables tm) :test #'eq) t))

(defun eval-on-space (tm space vcols ledger)
  "Evaluate TM on SPACE using VCOLS = ((SYM . COL) ...), charging LEDGER (:CHART)."
  (multiple-value-bind (col work) (term-column tm space vcols (make-hash-table :test 'eq) t)
    (charge ledger :chart (max 1 work))
    col))

(defun simplify-spine-term (tm)
  "Reduce (LENGTH (TABULATE N _)) -> N and (LENGTH (SCAN _ _ XS)) -> (LENGTH XS) after AST unfolding."
  (case (term-kind tm)
    (:lam (lam (term-head tm) (simplify-spine-term (term-body tm))))
    (:app (let* ((op (term-head tm)) (sargs (mapcar #'simplify-spine-term (term-args tm))) (a0 (first sargs)))
            (case (and (eq 'length (op-name op)) (eq :app (term-kind a0)) (op-name (term-head a0)))
              (tabulate (first (term-args a0)))
              (scan (app 'length (third (term-args a0))))
              (t (app-op op sargs)))))
    (t tm)))

(defvar *law-solvers*)

(defun find-spine-solver (tm f-var)
  "Return (VALUES SOLVER INNER KNOWN-BINDINGS) when an algebraic solver in *SOLVERS* or active
conservation solvers inverts TM along its unique F-VAR-bearing argument."
  (dolist (solver (append *solvers* (effective-law-solvers)))
    (let* ((bindings (match-pattern (solver-term solver) tm nil))
           (uk (solver-unknown solver))
           (inner (unless (eq bindings :fail) (cdr (assoc uk bindings)))))
      (when (and inner (term-mentions-var-p inner f-var)
                 (notany (lambda (vp) (and (not (eq (car vp) uk)) (term-mentions-var-p (cdr vp) f-var)))
                         bindings))
        (return (values solver inner (remove uk bindings :key #'car :test #'eq)))))))

(defun unfold-hof-spine (tm f-var &optional (depth 0))
  "Unfold non-primitive *LIBRARY* entries along F-VAR's spine up to DEPTH 3, alpha-renaming inner
binders via CANONICAL-TERM so nested lambdas never collide (§4.3 Stage 2)."
  (let ((cur (simplify-spine-term tm)))
    (when (or (>= depth 3) (not (eq :app (term-kind cur))) (not (term-mentions-var-p cur f-var)))
      (return-from unfold-hof-spine cur))
    (let* ((op (term-head cur)) (nm (op-name op))
           (args (mapcar (lambda (a) (unfold-hof-spine a f-var depth)) (term-args cur)))
           (rebuilt (app-op op args))
           (sub-e (and (not (member nm '(tabulate at gather where scan call if try) :test #'eq))
                       (not (find-spine-solver rebuilt f-var))
                       (gethash nm (kernel-library-entries *kernel*))))
           (atypes (and sub-e (mapcar #'term-type args)))
           (sub-ast (and sub-e (canonical-term (library-entry-ast nm atypes) (* 10 (1+ depth))))))
      (if sub-ast
          (let ((pvars (loop for (ps nil) in (entry-params sub-e) for at in atypes collect (var ps at))))
            (unfold-hof-spine (substitute-free sub-ast (mapcar #'cons pvars args)) f-var (1+ depth)))
          (simplify-spine-term rebuilt)))))

(defun seq-spine-lengths (tm space vcols f-var ledger)
  "Infer row sequence lengths on SPACE for an F-VAR-bearing sequence spine TM."
  (when (eq :app (term-kind tm))
    (case (op-name (term-head tm))
      (tabulate (eval-on-space (first (term-args tm)) space vcols ledger))
      (scan (let ((sc (eval-on-space (third (term-args tm)) space vcols ledger)))
              (and sc (values-only-p sc) (map 'simple-vector #'length sc))))
      (t (multiple-value-bind (solver inner) (find-spine-solver tm f-var)
           (when solver (seq-spine-lengths inner space vcols f-var ledger)))))))

(defun hof-entry-spec (entry)
  "When ENTRY is an in-scope 1-function-parameter, <=2-data-parameter HOF *LIBRARY* entry,
return (VALUES F-SYM F-TYPE DATA-SPECS F-POS)."
  (let* ((params (entry-params entry))
         (f-specs (remove-if-not (lambda (s) (eq :fn (type-kind (second s)))) params))
         (d-specs (remove-if (lambda (s) (eq :fn (type-kind (second s)))) params)))
    (when (and (= 1 (length f-specs)) (<= 1 (length d-specs) 2)
               ;; this entry's own definition, not another overload of its name: its AST is
               ;; read next, and a stale entry has none (LIBRARY-ENTRY-AST)
               (entry-definition entry) (in-scope-p (entry-definition entry)))
      (values (caar f-specs) (cadar f-specs) d-specs (position (car f-specs) params :test #'eq)))))

(declaim (ftype function pull-hof-node))

(defun hof-det-subspace (cur-sp cur-w cur-cols rmap)
  (let* ((n (space-n cur-sp))
         (mask (map 'simple-vector (lambda (v) (not (none-p v))) cur-w))
         (ndet (count t mask)))
    (when (zerop ndet) (return-from hof-det-subspace nil))
    (if (= ndet n)
        (values cur-sp cur-w cur-cols rmap mask ndet)
        (multiple-value-bind (sp back) (subspace cur-sp mask :name :hof-det)
          (values sp (reindex back cur-w) (pulled-leaves back cur-cols)
                  (and rmap (reindex back rmap)) mask ndet)))))

(defun pull-hof-call (p entry c-params f-sym f-type subst bare-map-p p-cvars cargs cur-sp cur-w cur-cols rmap ledger)
  "Base case of PULLBACK-AST-FIBER at (CALL F A_1 ... A_K): quotient determined rows via GROUP-ROWS
and pose a scalar sub-problem iff DEPENDENCY = 1 (0 banks allocated otherwise; §4.3 Stage 2)."
  (multiple-value-bind (det-sp det-w det-cols det-rmap mask ndet)
      (hof-det-subspace cur-sp cur-w cur-cols rmap)
    (declare (ignore mask))
    (unless det-sp (return-from pull-hof-call nil))
    (let ((acols (loop for a in cargs for c = (eval-on-space a det-sp det-cols ledger)
                       unless (and c (values-only-p c)) return nil collect c)))
      (unless acols (return-from pull-hof-call nil))
      (multiple-value-bind (groups count) (group-rows acols ndet)
        (charge ledger :dependency (* 2 ndet))
        (unless (and (or (not bare-map-p) (cdr cargs) (<= (* 2 count) ndet))
                     (= 1 (nth-value 1 (dependency det-w acols ndet))))
          (return-from pull-hof-call nil))
        (let* ((ret-tp (third f-type))
               (fparams (loop for tp in (second f-type) for k from 0
                              collect (bound-var (+ (problem-depth p) k) tp)))
               (g-cls (loop for pv in fparams for ac in acols
                            collect (%make-cls :col ac :type (term-type pv) :size 1d0 :term pv)))
               (stub (%make-problem :label "hof-body" :space det-sp :leaves (mapcar #'cons fparams acols)
                                    :bound (pulled-leaves det-rmap p-cvars) :type ret-tp
                                    :depth (1+ (problem-depth p)) :hole (hole '?f ret-tp)
                                    :requirement (app '= (hole '?f ret-tp) (wanted ret-tp)) :target det-w))
               (sub (projected-problem stub g-cls groups count)))
          (setf (problem-baseline sub) (max (or (problem-baseline sub) 0) (column-bits det-w ret-tp)))
          (cons (lambda (sol)
                  (let ((lam-arg (lam fparams sol)))
                    (apply #'app (entry-name entry)
                           (loop for (ps pt) in c-params
                                 collect (if (eq ps f-sym)
                                             lam-arg
                                             (cdr (assoc (var ps pt) subst :test #'eq)))))))
                sub))))))

(defun step-hof-exploded (ctx body pos-sp home pbindings ew cur-sp cur-cols stack rmap ledger)
  (let ((pcols (append pbindings (loop for (s . c) in cur-cols collect (cons s (reindex home c))))))
    (pull-hof-node ctx body pos-sp ew pcols
                   (cons (list cur-sp home cur-cols rmap) stack) (reindex home rmap) ledger)))

(defun valid-hof-lengths-p (lcol cur-w check-match-p)
  (when lcol
    (loop for l across lcol for w across cur-w
          always (and (integerp l) (<= 0 l 10000)
                      (or (not check-match-p) (none-p w)
                          (and (simple-vector-p w) (= l (length w))))))))

(defun hof-row-fiber (nm w s l)
  (cond ((none-p w) (make-array l :initial-element *none*))
        ((eq nm 'tabulate) w)
        (t (let ((gp (eq nm 'gather)))
             (and (simple-vector-p w) (notany #'none-p w) (or gp (every #'integerp w))
                  (order-fiber w s (if gp #'cell= #'eql) (and gp *use-determined*)))))))

(defun pull-hof-seq (ctx nm args f-var cur-sp cur-w cur-cols stack rmap ledger)
  (let* ((gather-p (eq 'gather nm)) (tab-p (eq 'tabulate nm))
         (wargs (if gather-p (term-args (second args)) args))
         (len-tm (first wargs)) (lam-tm (second wargs)))
    (unless (and (eq :lam (term-kind lam-tm)) (= 1 (length (term-head lam-tm)))
                 (not (term-mentions-var-p len-tm f-var))
                 (or (not gather-p) (not (term-mentions-var-p (first args) f-var))))
      (return-from pull-hof-seq nil))
    (let* ((lcol (eval-on-space len-tm cur-sp cur-cols ledger))
           (scol (and (valid-hof-lengths-p lcol cur-w tab-p)
                      (cond (tab-p lcol)
                            (gather-p (eval-on-space (first args) cur-sp cur-cols ledger))
                            (t (map 'simple-vector #'iota-vector lcol))))))
      (unless (and scol (or tab-p (every (lambda (s l) (and (simple-vector-p s) (= (length s) l))) scol lcol)))
        (return-from pull-hof-seq nil))
      (let ((per-row (map 'simple-vector (lambda (w s l)
                                           (or (hof-row-fiber nm w s l) (return-from pull-hof-seq nil)))
                          cur-w scol lcol)))
        (multiple-value-bind (pos-sp home idx-col)
            (explode cur-sp lcol :name (if tab-p :positions :input-positions))
          (step-hof-exploded ctx (term-body lam-tm) pos-sp home
                             (list (cons (term-head (first (term-head lam-tm))) idx-col))
                             (map 'simple-vector (lambda (r i) (svref (svref per-row r) i)) home idx-col)
                             cur-sp cur-cols stack rmap ledger))))))

(defun pull-hof-at (ctx args f-var cur-sp cur-w cur-cols stack ledger)
  (let ((inner (first args)) (idx-tm (second args)))
    (unless (and stack (term-mentions-var-p inner f-var) (not (term-mentions-var-p idx-tm f-var)))
      (return-from pull-hof-at nil))
    (destructuring-bind (par-sp home par-cols par-rmap) (first stack)
      (unless (every (lambda (v) (or (eq v f-var) (assoc (term-head v) par-cols :test #'eq)))
                     (term-variables inner))
        (return-from pull-hof-at nil))
      (let ((ilens (seq-spine-lengths inner par-sp par-cols f-var ledger))
            (icol (eval-on-space idx-tm cur-sp cur-cols ledger)))
        (unless (and icol (valid-hof-lengths-p ilens ilens nil))
          (return-from pull-hof-at nil))
        (let ((pre (map 'simple-vector (lambda (l) (make-array l :initial-element *none*)) ilens)))
          (loop for val across cur-w for k across icol for r across home
                for vec = (svref pre r)
                unless (none-p val) do
                  (unless (and (integerp k) (< -1 k (length vec))
                               (or (none-p (svref vec k)) (cell= (svref vec k) val)))
                    (return-from pull-hof-at nil))
                  (setf (svref vec k) val))
          (pull-hof-node ctx inner par-sp pre par-cols (rest stack) par-rmap ledger))))))

(defun pull-hof-scan (ctx args f-var cur-sp cur-w cur-cols stack rmap ledger)
  (let ((init-tm (first args)) (lam-tm (second args)) (seq-tm (third args)))
    (unless (and (eq :lam (term-kind lam-tm)) (= 2 (length (term-head lam-tm)))
                 (not (term-mentions-var-p init-tm f-var)) (not (term-mentions-var-p seq-tm f-var)))
      (return-from pull-hof-scan nil))
    (let* ((icol (eval-on-space init-tm cur-sp cur-cols ledger))
           (scol (eval-on-space seq-tm cur-sp cur-cols ledger))
           (lcol (if (and icol scol (values-only-p icol) (values-only-p scol))
                     (map 'simple-vector #'length scol))))
      (unless (valid-hof-lengths-p lcol cur-w t) (return-from pull-hof-scan nil))
      (multiple-value-bind (pos-sp home idx-col) (explode cur-sp lcol :name :positions)
        (let* ((npos (space-n pos-sp)) (bvars (term-head lam-tm))
               (acol (make-array npos)) (xcol (make-array npos)) (sw (make-array npos)))
          (loop for pos below npos for r across home for i across idx-col
                for w = (svref cur-w r)
                for want = (if (none-p w) *none* (svref w i))
                for acc = (cond ((zerop i) (svref icol r)) ((none-p w) *none*) (t (svref w (1- i))))
                unless (none-p want) when (none-p acc) do (return-from pull-hof-scan nil)
                do (setf (svref xcol pos) (svref (svref scol r) i) (svref acol pos) acc (svref sw pos) want))
          (step-hof-exploded ctx (term-body lam-tm) pos-sp home
                             (list (cons (term-head (first bvars)) acol)
                                   (cons (term-head (second bvars)) xcol))
                             sw cur-sp cur-cols stack rmap ledger))))))

(defun pull-hof-solver (ctx cur-tm f-var cur-sp cur-w cur-cols stack rmap ledger)
  (multiple-value-bind (solver inner knowns) (find-spine-solver cur-tm f-var)
    (unless solver (return-from pull-hof-solver nil))
    (multiple-value-bind (det-sp det-w det-cols det-rmap mask)
        (hof-det-subspace cur-sp cur-w cur-cols rmap)
      (declare (ignore det-rmap))
      (unless det-sp (return-from pull-hof-solver nil))
      (let ((kcols (loop for (kv . ktm) in knowns for kc = (eval-on-space ktm det-sp det-cols ledger)
                         unless (and kc (values-only-p kc)) return :bad
                         collect (cons (term-head kv) kc))))
        (when (eq kcols :bad) (return-from pull-hof-solver nil))
        (let* ((scols (acons (term-head (solver-result solver)) det-w kcols))
               (inv-c (eval-on-space (solver-answer solver) det-sp scols ledger))
               (grd-c (if (and inv-c (values-only-p inv-c))
                          (eval-on-space (solver-guard solver) det-sp scols ledger))))
          (unless (and grd-c (every (lambda (g) (eq g t)) grd-c))
            (return-from pull-hof-solver nil))
          (let ((nw (make-array (space-n cur-sp) :initial-element *none*)) (j 0))
            (loop for m across mask for r from 0
                  when m do (setf (svref nw r) (svref inv-c j)) (incf j))
            (pull-hof-node ctx inner cur-sp nw cur-cols stack rmap ledger)))))))

(defun pull-hof-node (ctx cur-tm cur-sp cur-w cur-cols stack rmap ledger)
  (unless (eq :app (term-kind cur-tm)) (return-from pull-hof-node nil))
  (destructuring-bind (p entry c-params f-var f-sym f-type subst bare-map-p p-cvars) ctx
    (let ((nm (op-name (term-head cur-tm))) (args (term-args cur-tm)))
      (case nm
        (call (if (eq (first args) f-var)
                  (pull-hof-call p entry c-params f-sym f-type subst bare-map-p p-cvars (rest args)
                                 cur-sp cur-w cur-cols rmap ledger)
                  (pull-hof-solver ctx cur-tm f-var cur-sp cur-w cur-cols stack rmap ledger)))
        (at (pull-hof-at ctx args f-var cur-sp cur-w cur-cols stack ledger))
        ((tabulate where) (pull-hof-seq ctx nm args f-var cur-sp cur-w cur-cols stack rmap ledger))
        (gather (if (and (eq :app (term-kind (second args))) (eq 'where (op-name (term-head (second args)))))
                    (pull-hof-seq ctx nm args f-var cur-sp cur-w cur-cols stack rmap ledger)
                    (pull-hof-solver ctx cur-tm f-var cur-sp cur-w cur-cols stack rmap ledger)))
        (scan (pull-hof-scan ctx args f-var cur-sp cur-w cur-cols stack rmap ledger))
        (t (pull-hof-solver ctx cur-tm f-var cur-sp cur-w cur-cols stack rmap ledger))))))

(defun bind-free-hof-type-vars (tvs carriers bindings &optional (cap 4))
  (when (null tvs) (return-from bind-free-hof-type-vars (list bindings)))
  (let* ((v (first tvs))
         (all (if (assoc v bindings)
                  (bind-free-hof-type-vars (rest tvs) carriers bindings cap)
                  (loop for tp in carriers for b = (match-type v tp bindings)
                        unless (eq b :fail)
                          append (bind-free-hof-type-vars (rest tvs) carriers b cap)))))
    (subseq all 0 (min cap (length all)))))

(defun hof-place-instantiations (p entry d-specs p-cvars ret-b &optional (cap 4))
  "Injective (DATA-ALIST . TYPE-BINDINGS) pairs matching D-SPECS against P-CVARS under RET-B,
instantiating any unbound intermediate type variable over P's carrier sub-types (Contraindication B)."
  (let ((carriers '()) (ptvs (type-variables (mapcar #'second (entry-params entry)))) (out '()))
    (dolist (rt (cons (problem-type p) (loop for cv in p-cvars collect (term-type (car cv)))))
      (setf carriers (collect-type-parts rt carriers)))
    (setf carriers (remove-if #'fn-type-p
                              (remove-duplicates (append (nreverse carriers) '(:int :bool))
                                                 :test #'equal :from-end t)))
    (dolist (m (match-typed-leaves (mapcar #'second d-specs) p-cvars ret-b nil nil 0 cap)
             (subseq (nreverse out) 0 (min cap (length out))))
      (let ((d-alist (loop for (nm) in d-specs for item in (car m) collect (cons nm (first item)))))
        (dolist (full-b (bind-free-hof-type-vars ptvs carriers (cdr m) cap))
          (push (cons d-alist full-b) out))))))

(defun pullback-ast-fiber (p entry &optional (ledger (search-ledger *search*)))
  "Pull P's target column backward through higher-order *LIBRARY* ENTRY's execution graph without
host spy closures (docs/coarsening_physics_and_biology.md §4.3 Stage 2; polymorphic §6.5)."
  (multiple-value-bind (f-sym f-type d-specs) (hof-entry-spec entry)
    (let ((ret-b (and f-sym (match-type (entry-returns entry) (problem-type p) nil))))
      (unless (and f-sym (not (eq ret-b :fail))
                   (problem-target p) (values-only-p (problem-target p)))
        (return-from pullback-ast-fiber nil))
      (let* ((p-cvars (context-variables p))
             (p-cols (mapcar (lambda (cv) (cons (term-head (car cv)) (cdr cv))) p-cvars))
             (root-rmap (iota-vector (problem-n p))))
        (mapcan
         (lambda (inst)
           (destructuring-bind (d-alist . b) inst
             (let* ((c-params (mapcar (lambda (sp) (list (first sp) (substitute-type (second sp) b)))
                                      (entry-params entry)))
                    (c-ftype (substitute-type f-type b))
                    (f-var (var f-sym c-ftype))
                    (subst (mapcar (lambda (da) (cons (var (car da) (second (assoc (car da) c-params))) (cdr da)))
                                   d-alist))
                    (raw-ast (library-entry-ast (entry-name entry) (mapcar #'second c-params)))
                    (base-ast (and raw-ast (canonical-term raw-ast 0)))
                    (inst-ast (and base-ast (unfold-hof-spine (substitute-free base-ast subst) f-var)))
                    (bare-map-p (and inst-ast (eq :app (term-kind inst-ast))
                                     (eq 'tabulate (op-name (term-head inst-ast)))
                                     (<= (term-size (first (term-args inst-ast))) 2.1d0)))
                    (ctx (list p entry c-params f-var f-sym c-ftype subst bare-map-p p-cvars))
                    (hit (and inst-ast (pull-hof-node ctx inst-ast (problem-space p) (problem-target p)
                                                      p-cols '() root-rmap ledger))))
               (if hit (list hit)))))
         (hof-place-instantiations p entry d-specs p-cvars ret-b))))))

(defun active-hof-entries (p)
  (let ((admitted '()) (reserve '()))
    (loop for nm in *library* for e = (gethash nm (kernel-library-entries *kernel*))
          when e when (hof-entry-spec e)
          unless (eq :fail (match-type (entry-returns e) (problem-type p) nil)) do
            (if (or (not *use-scope-guards*) (entry-admitted-on-root-p (problem-root p) nm))
                (push e admitted)
                (push e reserve)))
    (values (nreverse admitted) (nreverse reserve))))

(defun has-hof-entries-p (p)
  (multiple-value-bind (adm res) (active-hof-entries p) (or adm res)))

(defun step-one-hof-pick (p active n-hofs budget)
  (let* ((pick (first (sort (copy-list active) #'< :key (lambda (h) (problem-next-cost (cdr h))))))
         (sub (cdr pick)))
    (step-problem sub budget)
    (when (problem-solution sub)
      (let ((ans (funcall (car pick) (problem-solution sub))))
        (if (satisfies-p p ans)
            (offer p ans :alternatives (* n-hofs (max 1 (place sub)))))))
    (if (or (problem-solution sub) (closed-p sub))
        (remove pick active :test #'eq)
        active)))

(defun hof-library-route (p)
  "Top-down search route synthesized automatically from higher-order (:FN ...) *LIBRARY* entries via
PULLBACK-AST-FIBER (retiring LEARNED-SKELETON-ROUTE; docs/coarsening_physics_and_biology.md §4.3)."
  (let ((main-bank (ensure-bank p)) (checked nil) (reserve '()) (active '()) (n-hofs 1))
    (flet ((ready-p (&optional (lv 3))
             (or (>= (bank-done main-bank) lv) (zerop (defer-behind-leaf-cost p 0)))))
      (make-route
       :name :hof
       :cost (lambda ()
               (cond ((not (ready-p)) (defer-behind-leaf-cost p (problem-n p)))
                     ((not checked) (problem-n p))
                     (active (reduce #'min active :key (lambda (h) (problem-next-cost (cdr h)))))
                     ((and reserve (ready-p 6)) (problem-n p))
                     (t most-positive-fixnum)))
       :bound (lambda ()
                (if active (+ 2 (reduce #'min active :key (lambda (h) (problem-lower-bound (cdr h))))) 3))
       :step
       (lambda (budget)
         (block step
           (unless (ready-p) (return-from step :working))
           (unless checked
             (setf checked t)
             (multiple-value-bind (adm res) (active-hof-entries p)
               (setf reserve res n-hofs (max 1 (+ (length adm) (length res)))
                     active (mapcan (lambda (e) (pullback-ast-fiber p e (search-ledger *search*))) adm))))
           (when (and (null active) reserve (ready-p 6))
             (setf active (mapcan (lambda (e) (pullback-ast-fiber p e (search-ledger *search*)))
                                  (shiftf reserve '()))))
           (unless active (return-from step (if reserve :working :exhausted)))
           (setf active (step-one-hof-pick p active n-hofs budget))
           (if (and (active-p p) (or active reserve)) :working :exhausted)))))))

;;; --- Isolated 1-parameter clique banks & quotient joins (claim_c_reflection_plan.md §5 Phase 2.3(ii)) ---

(defun prefix-trunc-col (col lengths)
  (let* ((n (length lengths)) (out (make-array n)))
    (dotimes (r n out)
      (let ((v (svref col r)) (len (svref lengths r)))
        (unless (and (simple-vector-p v) (>= (length v) len))
          (return-from prefix-trunc-col nil))
        (setf (svref out r) (if (= (length v) len) v (subseq v 0 len)))))))

(defun zero-vec-col-p (col)
  (every (lambda (v) (and (simple-vector-p v) (every #'zerop v))) col))

(defun eval-qsolver-col (ans kcol target n ledger)
  "Evaluate quotient solver ANS (over K and C) row by row via EV, stopping at the first fault."
  (let ((out (make-array n)) (*spent* 0) (*fuel* 0))
    (dotimes (r n (progn (charge ledger :inverse *spent*) out))
      (setf *fuel* (+ *spent* *cell-fuel*))
      (let ((v (ev ans (list (cons 'k (svref kcol r)) (cons 'c (svref target r))))))
        (when (or (status-p v) (not (simple-vector-p v)))
          (charge ledger :inverse *spent*)
          (return nil))
        (setf (svref out r) v)))))

(defun verify-clique-pair (op-name pos u-cls k-cls target n ledger)
  (let ((op (find-op op-name (list (seq-of :int) (seq-of :int)) nil))
        (lcls (if (= pos 0) u-cls k-cls))
        (rcls (if (= pos 0) k-cls u-cls)))
    (when op
      (let ((buf (make-array n)))
        (multiple-value-bind (h any ex)
            (apply-op-column op (list (cls-col lcls) (cls-col rcls)) buf n)
          (declare (ignore h))
          (charge ledger :compare (+ n ex))
          (when (and any (col= buf target))
            (cons (app-op op (list (cls-term lcls) (cls-term rcls)))
                  (* (max 1 (cls-id u-cls)) (max 1 (cls-id k-cls))))))))))

(defun term-app-count (tm)
  (if (eq :app (term-kind tm))
      (1+ (reduce #'+ (term-args tm) :key #'term-app-count :initial-value 0))
      0))

(defun make-clique-bank (space leaf skip)
  (let* ((*grammar* '()) (*constants* '())
         (bank (ensure-bank (%make-problem :space space :type (seq-of :int) :leaves (list leaf)))))
    (setf (bank-skip-op bank) skip
          (bank-skip-candidate bank)
          (lambda (op args)
            (declare (ignore op))
            (> (1+ (reduce #'+ args :key (lambda (c) (term-app-count (cls-term c))) :initial-value 0)) 3))
          (bank-on-collision bank)
          (lambda (old op args)
            (let ((new-tm (app-op op (mapcar #'cls-term args))))
              (when (and (= (term-size new-tm) (round (cls-size old)))
                         (< (term-app-count new-tm) (term-app-count (cls-term old))))
                (setf (cls-term old) new-tm)))
            nil))
    bank))

(defun cached-qsolver-col (qs kcls wpre-cache target t-lens n ledger)
  (let ((key (cons qs kcls)))
    (multiple-value-bind (val present) (gethash key wpre-cache)
      (if present
          val
          (setf (gethash key wpre-cache)
                (and (equal (seq-of :int) (cls-type kcls))
                     (or (eq :exact (qsolver-kind qs))
                         (and (not (zero-vec-col-p (cls-col kcls)))
                              (every (lambda (kv tl) (and (simple-vector-p kv) (>= (length kv) tl)))
                                     (cls-col kcls) t-lens)))
                     (let ((wcol (eval-qsolver-col (qsolver-answer qs) (cls-col kcls) target n ledger)))
                       (and wcol (or (eq :exact (qsolver-kind qs)) (not (zero-vec-col-p wcol))) wcol))))))))

(defun try-clique-entry (qs entry wcol kcls new-k-p from-u target n ledger)
  (let ((ucls (cdr entry)))
    (when (and (or new-k-p (>= (cls-id ucls) from-u)) (col= (car entry) wcol))
      (verify-clique-pair (qsolver-op qs) (qsolver-pos qs) ucls kcls target n ledger))))

(defun join-clique-qsolver (qs u-bank u-pre from-u k-bank from-k wpre-cache target t-lens n ledger stop-at hits)
  (loop for j below (bank-size k-bank) while (< (ledger-total ledger) stop-at)
        for kcls = (aref (bank-all k-bank) j)
        for wcol = (cached-qsolver-col qs kcls wpre-cache target t-lens n ledger)
        for entries = (and wcol (if (eq :exact (qsolver-kind qs))
                                    (let ((u (lookup u-bank wcol (seq-of :int)))) (if u (list (cons wcol u))))
                                    (gethash (col-hash wcol) u-pre)))
        do (loop for entry in entries
                 for cand = (try-clique-entry qs entry wcol kcls (>= j from-k) from-u target n ledger)
                 when cand do (push cand hits)))
  hits)

(defun index-clique-prefixes (bank from table t-lens)
  (loop for i from from below (bank-size bank)
        for cls = (aref (bank-all bank) i)
        when (equal (seq-of :int) (cls-type cls)) unless (zero-vec-col-p (cls-col cls))
          do (let ((pre (prefix-trunc-col (cls-col cls) t-lens)))
               (if pre (push (cons pre cls) (gethash (col-hash pre) table)))))
  (bank-size bank))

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

(defun clique-route (p)
  "Cut two sequence parameters into isolated 1-parameter banks B({p0}), B({p1}) and join across
exploded-table quotient solvers once P's coupled bank finishes small sizes."
  (let* ((main-bank (ensure-bank p)) (space (problem-space p)) (n (problem-n p))
         (target (problem-target p)) (t-lens (map 'simple-vector #'length target))
         (leaves (problem-leaves p))
         (b0 nil) (b1 nil) (pre0 (make-hash-table)) (pre1 (make-hash-table))
         (wpre-cache (make-hash-table :test 'equal))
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
                (qsolvers (order-qsolvers-by-analogies
                           (remove-if-not (lambda (qs) (equal (qsolver-res-type qs) (seq-of :int)))
                                          (scope-qsolvers)))))
           (when (or (null qsolvers) (<= budget 0) (> sz max-sz) (not (active-p p))
                     (not (clique-ready-p p main-bank sz)))
             (return-from step :exhausted))
           (unless b0
             (let ((skip (lambda (op size) (and (> size max-sz) (not (equal (op-res op) (seq-of :int)))))))
               (setf b0 (make-clique-bank space (first leaves) skip)
                     b1 (make-clique-bank space (second leaves) skip))))
           (incf sz)
           (let ((ebud (if (< sz 5) budget (max 0 (- budget (min 2000000 (floor budget 8)))))))
             (enumerate b0 sz ledger (floor ebud 2))
             (enumerate b1 sz ledger (- ebud (floor ebud 2))))
           (let ((prev0 idx0) (prev1 idx1) (hits '()))
             (setf idx0 (index-clique-prefixes b0 idx0 pre0 t-lens)
                   idx1 (index-clique-prefixes b1 idx1 pre1 t-lens))
             (loop for qs in qsolvers
                   when (< (ledger-total ledger) stop-at)
                   when (or (zerop (qsolver-pos qs))
                            (not (find (qsolver-op qs) qsolvers
                                       :key (lambda (q) (and (zerop (qsolver-pos q)) (qsolver-op q))))))
                     do (setf hits (join-clique-qsolver qs b0 pre0 prev0 b1 prev1 wpre-cache target t-lens n ledger stop-at hits)
                              hits (join-clique-qsolver qs b1 pre1 prev1 b0 prev0 wpre-cache target t-lens n ledger stop-at hits)))
             (unless hits (return-from step (if (> sz max-sz) :exhausted :working)))
             (offer-best-clique-hit p hits (length qsolvers))
             :exhausted)))))))

;;; --- which routes apply, and the scheduler ---

(defun sequence-leaves (p &optional element-type)
  (remove-if-not (lambda (leaf)
                   (let ((type (term-type (car leaf))))
                     (and (seq-type-p type)
                          (or (null element-type) (equal element-type (second type)))
                          (values-only-p (cdr leaf)))))
                 (problem-leaves p)))

(defun order-qsolvers-by-analogies (qsolvers)
  (if (not *use-symmetry*)
      qsolvers
      (let ((analogies (sym-catalog-analogies (scope-sym-catalog))))
        (if (null analogies)
            qsolvers
            (stable-sort (copy-list qsolvers) #'>
                         :key (lambda (qs) (count (qsolver-op qs) analogies :key (lambda (a) (getf a :op1)))))))))

(defun root-conservation-eligible-p (p)
  (and (null (problem-parent p))
       (let ((ltypes (mapcar (lambda (l) (term-type (car l))) (problem-leaves p))))
         (or (>= (count :int ltypes) 2)
             (some (lambda (s)
                     (and (>= (solver-share s) 9/10)
                          (equal (term-type (solver-unknown s)) (problem-type p))
                          (or *law-solvers* (opdef-library (op-def (term-head (solver-term s)))))
                          (every (lambda (v)
                                   (or (eq v (solver-unknown s))
                                       (member (term-type v) ltypes :test #'equal)))
                                 (term-args (solver-term s)))))
                   (effective-law-solvers))))))

(defun add-root-reorient-routes (p type add-fn)
  (when (and (null (problem-parent p)) *library* (equal type (seq-of :int)))
    (if (and (dual-charts-active-p) (scope-dual-charts) (<= 1 (length (problem-leaves p)) 2)
             (every (lambda (l) (equal (term-type (car l)) (seq-of :int))) (problem-leaves p)))
        (funcall add-fn (dual-chart-route p)))
    (if (and (clique-cuts-active-p) (scope-qsolvers) (= 2 (length (problem-leaves p)))
             (every (lambda (l) (equal (term-type (car l)) (seq-of :int))) (problem-leaves p)))
        (funcall add-fn (clique-route p)))))

(defun dominant-pad-cell (target)
  "Identify the dominant background/padding value across sequence column TARGET when one cell
accounts for >= 1/3 of all elements and >= *MIN-DETERMINED-ROWS* non-padding elements remain."
  (let ((counts (make-hash-table :test 'equal)) (best nil) (best-cnt 0) (total 0))
    (loop for seq across target
          when (simple-vector-p seq)
            do (loop for v across seq
                     unless (status-p v)
                       do (incf total)
                          (let ((c (incf (gethash v counts 0))))
                            (when (> c best-cnt) (setf best v best-cnt c)))))
    (when (and (plusp best-cnt)
               (>= (* 3 best-cnt) total)
               (>= (- total best-cnt) *min-determined-rows*))
      (values best t))))

(defun unique-monotone-witness (target xcol pad)
  "When every row's non-PAD output subsequence embeds into XCOL in a unique strictly increasing way
via ORDER-FIBER (second audit section 5.4, section 10 D3), return a vector of per-row coordinate
vectors holding the unique input index at non-PAD output positions and *NONE* at PAD positions."
  (let* ((n (length target)) (out (make-array n)))
    (dotimes (r n out)
      (let* ((y (svref target r)) (x (svref xcol r)) (ny (length y))
             (opos (coerce (loop for i below ny unless (cell= (svref y i) pad) collect i) 'simple-vector))
             (short (map 'simple-vector (lambda (i) (svref y i)) opos))
             (fvec (kept-positions short x t))
             (w (make-array ny :initial-element *none*)))
        (unless (and fvec (notany #'none-p fvec)) (return-from unique-monotone-witness nil))
        (map nil (lambda (oi j) (setf (svref w oi) j))
             opos (loop for j below (length fvec) when (eq t (svref fvec j)) collect j))
        (setf (svref out r) w)))))

(defun complement-split-term (sub sol)
  "When SOL is (IF G TH EL) synthesized on determined subspace SUB, return the complementary split
(IF NOT-G EL TH) from SUB's bank if one exists, so undetermined parent rows distinguish NOT-G."
  (let ((bank (problem-bank sub)))
    (when (and bank (top-conditional-p sol))
      (destructuring-bind (g th el) (term-args sol)
        (let* ((g-cls (find g (bank-all bank) :key #'cls-term :test #'eq))
               (not-g (and g-cls (lookup bank (map 'simple-vector #'not (cls-col g-cls)) :bool))))
          (and not-g (app 'if (cls-term not-g) el th)))))))

(defun pullback-witness-route (p leaf pad per-row-wanted)
  "(tabulate (length xs) (lambda (i) (try (at xs ?c) pad))) when ORDER-FIBER uniquely determines
the monotone input coordinate ?c at every non-PAD output position (second audit section 10 D3)."
  (destructuring-bind (xs . column) leaf
    (declare (ignore column))
    (let* ((elem-type (second (problem-type p)))
           (pad-tm (const pad elem-type))
           (index (bound-var (problem-depth p) :int))
           (slot (hole '?c :int))
           (lengths (map 'simple-vector #'length (problem-target p)))
           (build (lambda (c)
                    (app 'tabulate (app 'length xs)
                         (lam (list index) (app 'try (app 'at xs c) pad-tm))))))
      (sub-route
       :pullback p (+ (price 'tabulate) (price 'length) (price 'try) (price 'at)
                      (* 2 (term-size xs)) (term-size pad-tm))
       (lambda ()
         (multiple-value-bind (positions home idx-col)
             (explode (problem-space p) lengths :name :witness-positions)
           (let* ((wanted (element-column (reindex home per-row-wanted) idx-col))
                  (sub (determined-problem positions wanted
                                           (cons (cons index idx-col)
                                                 (pulled-leaves home (problem-leaves p)))
                                           (pulled-leaves home (problem-bound p))
                                           :label "pullback-index, determined" :type :int
                                           :depth (1+ (problem-depth p))
                                           :hole slot :construct (pull-back p (funcall build slot))
                                           :home home)))
             (when sub
               (setf (problem-baseline sub) (max (or (problem-baseline sub) 0)
                                                 (or (problem-baseline p) 0)))
               sub))))
       (lambda (sub)
         (let* ((sol (problem-solution sub))
                (comp (complement-split-term sub sol)))
           (dolist (cand (if comp (list sol comp) (list sol)))
             (let ((term (funcall build cand)))
               (when (satisfies-p p term)
                 (offer p term :evidence (or (problem-evidence sub) 0))
                 (return))))
           nil))))))

(defun add-witness-sequence-routes (p elem-type target add-fn)
  (unless (and *use-determined* (subsetp '(tabulate length at try) *grammar*))
    (return-from add-witness-sequence-routes nil))
  (multiple-value-bind (pad ok) (dominant-pad-cell target)
    (loop for leaf in (and ok (sequence-leaves p elem-type))
          for wmap = (and (every (lambda (y s) (= (length y) (length s))) target (cdr leaf))
                          (unique-monotone-witness target (cdr leaf) pad))
          when wmap do (funcall add-fn (pullback-witness-route p leaf pad wmap)))))

(defun make-lazy-unnest (space lengths name)
  (let ((made nil))
    (lambda ()
      (values-list (or made (setf made (multiple-value-list (explode space lengths :name name))))))))

(defun add-sequence-routes (p type target add-fn)
  (funcall add-fn (tabulate-route p))
  (add-witness-sequence-routes p (second type) target add-fn)
  (loop for leaf in (and *use-scan* (some (lambda (y) (> (length y) 1)) target) (sequence-leaves p))
        when (every (lambda (y s) (= (length y) (length s))) target (cdr leaf))
          do (funcall add-fn (scan-route p leaf)))
  ;; selection: guard and determined column from ORDER-FIBER
  (loop for leaf in (sequence-leaves p (second type))
        for kept = (map 'simple-vector (lambda (y s) (kept-positions y s *use-determined*))
                        target (cdr leaf))
        when (every #'identity kept) do
          (let ((unnest (make-lazy-unnest (problem-space p) (map 'simple-vector #'length (cdr leaf))
                                          :input-positions)))
            (if (and *use-alignment* (equal (second type) :int))
                (funcall add-fn (aligned-route p leaf unnest (and *use-determined* kept))))
            (funcall add-fn (select-route p leaf unnest kept))))
  ;; where: guard and exact target from ORDER-FIBER under EQL
  (loop for leaf in (and (equal type (seq-of :int)) (sequence-leaves p))
        for kept = (map 'simple-vector
                        (lambda (y s)
                          (and (every #'integerp y) (order-fiber y (iota-vector (length s)) #'eql nil)))
                        target (cdr leaf))
        when (every #'identity kept) do (funcall add-fn (where-route p leaf kept))))

(defun add-scalar-routes (p type target add-fn)
  (dolist (leaf (sequence-leaves p)) (funcall add-fn (fold-route p leaf)))
  (unless (numeric-type-p type) (return-from add-scalar-routes nil))
  (let* ((unnests (loop for leaf in (sequence-leaves p)
                        for counts = (map 'simple-vector #'length (cdr leaf))
                        collect (list leaf counts (make-lazy-unnest (problem-space p) counts :element-positions))))
         (try-w (and (eq type :int) (>= (problem-n p) 6)
                     (or (zerop (problem-depth p))
                         (and (<= (problem-n p) 64) (problem-parent p)
                              (eq 'at (first (problem-step-tag p)))))))
         (w-entries (loop for (leaf counts unnest) in (and try-w unnests)
                          append (loop for mode in '(:first :last)
                                       when (where-boundary-fallback p (car leaf) target counts mode)
                                         collect (list leaf unnest mode))))
         (agg-specs (loop for name in (aggregate-functions type type)
                          append (loop for (leaf counts unnest) in unnests
                                       for st = (aggregate-preimage-status name type counts target)
                                       unless (eq st :impossible)
                                         collect (list name leaf counts unnest (eq st :defer))))))
    (dolist (e w-entries)
      (funcall add-fn (where-index-route p (first e) (second e) (third e) (length w-entries))))
    (dolist (spec agg-specs)
      (destructuring-bind (name leaf counts unnest defer-p) spec
        (funcall add-fn (aggregate-route p name (app 'length (car leaf)) counts unnest
                                         (max 1 (length agg-specs)) defer-p type))))))

(defun make-routes (p)
  "The routes for P: a short fixed list keyed on the type of the hole, using CONSTRUCT-FIBER and
ORDER-FIBER both to guard constructs and to supply their determined wanted columns
(claim_c_audit.md section 3.1, Step 1b-1d)."
  (let ((type (problem-type p)) (target (problem-target p))
        (tdepth (problem-tree-depth p))
        (routes (list (leaf-route p (search-ledger *search*)))))
    (unless (and target (values-only-p target)) (return-from make-routes routes))
    (flet ((add (route) (push route routes)))
      (if (and *use-projection* (not (problem-projected p)) (< tdepth 5)) (add (chart-route p)))
      (cond ((and (eq *use-laws* t) (< tdepth 5)) (add (law-route p)))
            ((and (eq *use-laws* :auto) *use-symmetry* (root-conservation-eligible-p p))
             (add (law-route p :gated t))))
      (add-root-reorient-routes p type #'add)
      (dolist (leaf (and *use-index* (< tdepth 4) (sequence-leaves p type)))
        (multiple-value-bind (nonempty wanted) (index-fiber (problem-space p) target (cdr leaf))
          (if nonempty (add (index-route p leaf wanted)))))
      (if (and *use-hof-routes* (zerop (problem-depth p)) (has-hof-entries-p p))
          (add (hof-library-route p)))
      (when (and (< (problem-depth p) 2) (< tdepth 5))
        (case (type-kind type)
          (:seq (add-sequence-routes p type target #'add))
          (:tuple (add (tuple-route p)))
          (t (add-scalar-routes p type target #'add)))))
    (nreverse routes)))

(defun open-routes (p) (remove :exhausted (problem-routes p) :key #'route-status))

(declaim (ftype function policy-route-multiplier))

(defun policy-confirm-cap (p r)
  (let* ((lim (problem-confirm-limit p))
         (held (problem-held p))
         (mult (policy-route-multiplier p r (kernel-route-policy *kernel*))))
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
                 (remove-if-not (lambda (r) (< (problem-spent p) (policy-confirm-cap p r))) rivals)))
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

(defun confirming-under-policy-p (p)
  "True while P holds a non-strict fit awaiting confirmation under route deferral or target-less prior."
  (and (or (plusp (hash-table-count (kernel-route-policy *kernel*)))
           (> *targetless-route-prior* 1))
       (problem-held p) (not (fit-strict (problem-held p)))
       (< (problem-spent p) (problem-confirm-limit p))))

(defun lookup-route-policy (policy path rname base-key)
  (and *use-route-policy* (plusp (hash-table-count policy))
       (or (and (consp rname) (gethash (cons path rname) policy))
           (and (or (not (consp rname))
                    (let ((seen (gethash :seen-scope policy)))
                      (or (null seen) (find (second rname) seen :test #'eq))))
                (gethash (cons path base-key) policy)))))

(defun policy-route-multiplier (p r policy)
  "Store-derived Simon-Kadane route multiplier for R on P (claim_c_audit.md §6 Step 2; second audit
§8.1, §10 D4)."
  (let* ((rname (route-name r))
         (base-key (if (consp rname) (first rname) rname))
         (targetless (funcall (route-targetless r))))
    (unless targetless (return-from policy-route-multiplier 1))
    (when (and *use-scope-guards* (consp rname) (eq :aggregate base-key)
               (not (entry-admitted-on-root-p (problem-root p) (second rname))))
      (return-from policy-route-multiplier 24))
    (max (if (eq targetless :preimage-refuted) 16 1)
         (if (and *vocabulary* (plusp (problem-tree-depth p))) (* 4 *targetless-route-prior*) 1)
         (or (lookup-route-policy policy (semantic-path-chain (problem-path-chain p)) rname base-key)
             *targetless-route-prior*))))

(defun effective-route-cost (p r)
  "Predicted step cost of route R on P, scaled by POLICY-ROUTE-MULTIPLIER (Simon & Kadane 1975)."
  (let ((raw (funcall (route-cost r))))
    (when (>= raw (floor most-positive-fixnum 64)) (return-from effective-route-cost raw))
    (let* ((held (problem-held p)) (pol (kernel-route-policy *kernel*))
           (mult (if (and *use-route-policy* held (> (rule-size held) *max-size*)
                          (plusp (hash-table-count pol)))
                     1
                     (policy-route-multiplier p r pol))))
      (* raw (max 1 mult)))))

(defun problem-next-cost (p)
  "The predicted cost of the cheapest next step anywhere under P."
  (when (null (problem-routes p)) (return-from problem-next-cost (problem-n p)))
  (when (closed-p p) (return-from problem-next-cost most-positive-fixnum))
  (let ((live (live-routes p)) (conf-p (confirming-under-policy-p p)))
    (if (null live)
        1
        (reduce #'min live
                :key (lambda (r)
                       (let ((c (effective-route-cost p r)))
                         (if conf-p
                             (min c (max (problem-n p) (- (policy-confirm-cap p r) (problem-spent p))))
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
    (:task *task-problem-memo*)
    (t (kernel-problem-memo *kernel*))))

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
               (subsetp (term-operators base) (append '(if gather tuple) *grammar* *library*)))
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

(defun leaf-target-profile (col target n)
  (let ((ord (canonical-problem-row-order (list col target) n)))
    (cons (reindex ord col) (reindex ord target))))

(defun profile-pair< (pa pb)
  (loop for i below (length (car pa))
        for ca = (svref (car pa) i) and cb = (svref (car pb) i)
        unless (cell= ca cb) return (canonical-cell< ca cb)
        finally (return (loop for i below (length (cdr pa))
                              for ta = (svref (cdr pa) i) and tb = (svref (cdr pb) i)
                              unless (cell= ta tb) return (canonical-cell< ta tb)))))

(defun canonical-memo-leaves (leaves target n)
  "Canonicalize order within equal-(type, size) leaf blocks by row-permutation-invariant (leaf, target)
profiles so symmetric subproblems (f a b) and (f b a) hit one memo entry."
  (let ((specs (mapcar (lambda (lf) (cons (term-type (car lf)) (round (* 100 (term-size (car lf)))))) leaves)))
    (when (or (not *use-symmetry*) (null (cdr leaves))
              (= (length specs) (length (remove-duplicates specs :test #'equal))))
      (return-from canonical-memo-leaves leaves))
    (let ((profs (map 'simple-vector (lambda (lf) (leaf-target-profile (cdr lf) target n)) leaves))
          (svec (coerce specs 'simple-vector))
          (lvec (coerce leaves 'simple-vector))
          (out (coerce leaves 'simple-vector)))
      (dolist (g (remove-duplicates specs :test #'equal) (coerce out 'list))
        (let ((pos (loop for i below (length svec) when (equal g (svref svec i)) collect i)))
          (loop for dst in pos
                for src in (stable-sort (copy-list pos) #'profile-pair< :key (lambda (i) (svref profs i)))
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
                    *max-size* *size-measure* *prices* *constants*
                    (and *search* (search-extra-constants *search*))))
         (h (reduce #'sb-int:mix (mapcar #'col-hash s-cols)
                    :initial-value (sxhash (list n (problem-type p) lspecs)))))
    (charge ledger :memo (* n (length all-cols)))
    (make-memo-key :hash h :sig sig :cols s-cols :lterms (mapcar #'car leaves))))

(defun memo-keys-equal-p (a b)
  (and (equal (memo-key-sig a) (memo-key-sig b))
       (every #'col= (memo-key-cols a) (memo-key-cols b))))

(defun try-problem-memo (p)
  "Check the active problem memo before creating P's routes; returns T when P closed from memo."
  (let ((table (active-problem-memo-table)))
    (unless (and table (memoizable-problem-p p)) (return-from try-problem-memo nil))
    (let* ((key (build-problem-memo-key p (search-ledger *search*)))
           (hit (find-if (lambda (e) (memo-keys-equal-p key (memo-entry-key e)))
                         (gethash (memo-key-hash key) table))))
      (setf (problem-memo-probe p) key)
      (unless hit (return-from try-problem-memo nil))
      (let* ((leaf-terms (or (memo-key-lterms key) (mapcar #'car (problem-leaves p))))
             (inst (instantiate-by-leaves (memo-entry-sexp hit) leaf-terms (problem-type p))))
        (when (and inst (replay-in-its-role-p p inst) (satisfies-p p inst))
          (loop for rsexp in (and (search-alternates *search*) (memo-entry-rivals hit))
                for rinst = (instantiate-by-leaves rsexp leaf-terms (problem-type p))
                when (and rinst (replay-in-its-role-p p rinst)) unless (eq rinst inst)
                  do (pushnew rinst (gethash inst (search-alternates *search*)) :test #'eq))
          (setf (problem-solution p) inst
                (problem-evidence p) (memo-entry-evidence hit)
                (problem-winner p) :memo)
          t)))))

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

(defun execute-route-step (p route budget before classes held sol)
  (let* ((step-budget
           (if (and (confirming-under-policy-p p) (not (funcall (route-own route))))
               (min budget (max (problem-n p) (- (policy-confirm-cap p route) (problem-spent p))))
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
         (spent (- (ledger-total (search-ledger *search*)) before)))
    (if *record*
        (record-step p route raw-predicted spent (- (search-classes *search*) classes) (eq status :exhausted)))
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
    (settle p)))

(defun step-problem (p budget)
  "Take the one step under P that is predicted to be cheapest, within BUDGET. The first step
also makes P's routes, and what that costs is part of the step."
  (let ((before (ledger-total (search-ledger *search*))) (held (problem-held p))
        (sol (problem-solution p)) (classes (search-classes *search*))
        (was-closed (closed-p p)) (memo-hit nil) (*stepping* p))
    (if (and (null (problem-routes p)) (not was-closed) (active-problem-memo-table))
        (setf memo-hit (try-problem-memo p)))
    (unless (or (closed-p p) (problem-routes p))
      (setf (problem-routes p) (make-routes p)))
    (settle p)
    (when (and (closed-p p) (not was-closed) (or memo-hit (> (ledger-total (search-ledger *search*)) before)))
      (let ((spent (- (ledger-total (search-ledger *search*)) before)))
        (if memo-hit (incf (problem-spent p) (max 1 spent)))
        (if *record*
            (record-step p (and memo-hit :memo) (and memo-hit (problem-n p))
                         spent (- (search-classes *search*) classes) t))))
    (unless (closed-p p)
      (let ((route (first (sort (copy-list (live-routes p)) #'<
                                :key (lambda (r) (effective-route-cost p r))))))
        (execute-route-step p route budget before classes held sol)))
    (if (and (not was-closed) (closed-p p) (not memo-hit) (problem-memo-probe p))
        (store-problem-memo p))))

(defun advance (p budget)
  "Spend up to BUDGET on P, one cheapest step at a time, in the search in hand (*SEARCH*).
Returns P's solution, or nil. P can be advanced again in the same search."
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger)))
    (loop
      (when (closed-p p) (return (problem-solution p)))
      (let ((left (- budget (- (ledger-total ledger) start))))
        (when (<= left 0) (return nil))
        (step-problem p left)))))
