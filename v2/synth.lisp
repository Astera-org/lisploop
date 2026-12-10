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
(defvar *use-laws* nil
  "When true, a problem with a target has the law route (law.lisp).")
(declaim (ftype function law-route))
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
(defvar *max-chart-size* 4
  "Largest single-column scalar bottleneck size tested passively by CHART-ROUTE (2 when nil).")
(defvar *use-endomaps* t
  "When true, TABULATE-ROUTE tests cross-space AT pullbacks and well-founded (:row positions) endomaps.")
(defvar *use-clique-cuts* t
  "When true, 2-parameter sequence problems join isolated 1-parameter clique banks across quotient solvers.")
(defvar *use-dual-charts* t
  "When true, root matching-length sequence problems test invertible non-local dual charts (Phi, Psi).")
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
  (alternates nil))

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
         (how (cond ((eq :hole (term-kind inner)) :same-hole)
                    ((not (eq :app (term-kind inner))) (term-kind inner))
                    ((library-op-p (term-head inner)) :aggregate)
                    (t (op-name (term-head inner))))))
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

(defun problem-root-n (p)
  "Number of independent training rows at P's root ancestor."
  (problem-n (problem-root p)))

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
  (own 0))                  ; the work still allowed for comparing the level of its own size

(defstruct route
  name step
  cost                      ; function: the predicted cost of this route's next step
  bound                     ; function: a lower bound on the size of anything it may still find
  (own (constantly nil))    ; function: is a part of the held term's own level still to be
                            ; compared by this route? (*COMPARE-OWN-LEVEL*)
  (status :open))

(defun log2 (x) (/ (log (max 1 x)) (log 2)))

(defun column-bits (column type)
  "The bits to write COLUMN out cell by cell: what an underived column costs."
  (let ((bits 0))
    (loop for value across column
          do (emit-value value type (lambda (width v) (declare (ignore v)) (incf bits width))))
    bits))

(defun elias-delta-bits (positive-int)
  (let ((bits 0))
    (emit-positive positive-int (lambda (w v) (declare (ignore v)) (incf bits w)))
    bits))

(defun raw-value-bits (value type)
  (let ((bits 0))
    (emit-value value type (lambda (w v) (declare (ignore v)) (incf bits w)))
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
  (if (and (not known-diff) (col= target column))
      1
      (let ((n (length target)) (exceptions 0) (sparse-payload 0) (dense 0))
        (dotimes (r n (+ (if known-diff 1 2)
                         (min (+ (elias-delta-bits (max 1 exceptions)) sparse-payload) dense)))
          (let ((want (svref target r)) (have (svref column r)))
            (incf dense (value-delta-bits want have type nil))
            (unless (cell= want have)
              (incf exceptions)
              (incf sparse-payload (+ (index-width n) (value-delta-bits want have type t)))))))))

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

(defun wanted (type) "The variable that names the wanted value in a requirement." (var 'wanted type))

(defun cell-of-class (class r) "The reader for a hole on the class's own space." (svref (cls-col class) r))

(defun make-problem (&rest keys)
  (let ((p (apply #'%make-problem :parent *stepping* keys)))
    (cond ((problem-target p)
           ;; the hole is the one the construct left open, where the caller names it
           (unless (problem-hole p) (setf (problem-hole p) (hole '?h (problem-type p))))
           (setf (problem-requirement p) (app '= (problem-hole p) (wanted (problem-type p)))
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

(defun ensure-bank (p)
  "The bank of P: the one bank for P's space and leaves. A bank that the look-ahead has pruned
toward the targets of its present problems is not given to a new one."
  (unless (problem-shared p)
    (let* ((terms (mapcar #'car (problem-leaves p)))
           (found (find-if (lambda (shared)
                             (and (eq (shared-space shared) (problem-space p))
                                  (not (shared-pruned shared))
                                  (= (length terms) (length (shared-terms shared)))
                                  (every #'eq terms (shared-terms shared))))
                           (search-banks *search*))))
      (setf (problem-shared p) (or found (new-shared-bank p terms)))))
  (shared-bank (problem-shared p)))

(defun new-shared-bank (p terms)
  (let* ((bank (make-bank (problem-space p) (append *grammar* *library*)
                          :types (list (problem-type p) :int :bool)))
         (shared (make-shared :bank bank :space (problem-space p) :terms terms)))
    (setf (bank-costs bank) (search-costs *search*))
    (loop for (term . column) in (problem-leaves p)
          do (let ((class (add-leaf bank term column)))
               ;; a leaf whose column another leaf already has joins that class; it is a
               ;; rival of the class's term that the rows cannot tell from it
               (when (and (search-alternates *search*) (not (eq term (cls-term class))))
                 (pushnew term (gethash (cls-term class) (search-alternates *search*))))))
    (loop for (type . entries) in *constants*
          do (dolist (entry entries) (add-constant bank (constant-entry-value entry) type)))
    ;; every problem here is told of each new class; any of them may ask the enumeration to pause
    (setf (bank-on-new bank)
          (lambda (class)
            (incf (search-classes *search*))
            (let ((pause nil))
              (dolist (goal (shared-goals shared) pause)
                (when (funcall goal class) (setf pause t))))))
    ;; a term of a class's own size that falls into it is kept as an alternate of its smallest term
    (setf (bank-on-collision bank)
          (lambda (class op args)
            (when (and (search-alternates *search*) (bank-cursor bank)
                       (= (cls-size class) (cursor-size (bank-cursor bank)))
                       (< (length (gethash (cls-term class) (search-alternates *search*))) *alternates-kept*))
              (push (app-op op (mapcar #'cls-term args)) (gethash (cls-term class) (search-alternates *search*))))
            nil))
    (push shared (search-banks *search*))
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
            (loop for env in (row-environments p) for y across (problem-target p)
                  collect (acons 'wanted y env)))))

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
            (if (and (integerp i) (<= 0 i) (< (+ start i) end))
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
  "True when the requirement of P comes out true on every row with CLASS in P's hole. Where the
requirement has a second hole, each of its variants is tried, and the one that holds is kept as
the witness."
  (let ((name (term-head (problem-hole p))) (reader (problem-reader p)))
    (dolist (variant (or (problem-variants p) (list (cons nil (problem-requirement p)))) nil)
      (count-try p)
      (unless (active-p p) (return nil))
      (when (let ((r -1))
              (dolist (env (requirement-rows p) t)
                (multiple-value-bind (value work)
                    (run-term (cdr variant) (acons name (funcall reader class (incf r)) env) :fuel 100000)
                  (charge (ledger-in-hand) :check (max 1 work))
                  (unless (eq value t) (return nil)))))
        (setf (problem-witness p) (car variant))
        (return t)))))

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
never used has a price, and the prices are the lengths of a complete prefix code."
  (let* ((names (scope-names)) (table (make-hash-table :test 'eq))
         (uses (mapcar (lambda (name) (1+ (or (cdr (assoc name *name-counts*)) 0))) names))
         (total (float (reduce #'+ uses) 1d0)))
    (loop for name in names for use in uses
          do (setf (gethash name table) (log (/ total use) 2)))
    (setf (gethash t table) (loop for name in names minimize (gethash name table))
          (gethash :unused table) (log total 2))
    table))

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
the best description found without one. A problem that serves another has no target of its own.
It is measured against the description of the problem it serves, and it is the one that is
closed: the routes of that problem which count their own candidates go on. (Until the owner's
ruling of 2 December 2026 the candidates of every such problem counted toward the problem it
serves, so the aggregate routes of a large library closed that problem early.)"
  (let ((owner (evidence-owner p)))
    (when (and *use-evidence* (not *price-by-names*)
               (problem-baseline owner) (not (problem-held owner))
               (not (problem-solution owner)) (not (problem-undetermined owner))
               (not (problem-undetermined p))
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

(defun component-overhead (expanded-nodes &optional (prior 1d0))
  "Amortized component cost 1 + (-log2(P)/4 + expanded-nodes/64) on ops.lisp's 2^-20 binary grid."
  (+ 1d0 (as-cost (+ (/ (- (log (max (float prior 1d0) 1.52587890625d-5) 2d0)) 4d0)
                     (/ (float expanded-nodes 1d0) 64d0)))))

(defun component-fit-size (expanded-nodes hole-sizes &key (prior 1d0))
  "Amortized confirmation FIT-SIZE of a construct, reading, or skeleton R[h_1..h_m]
(claim_c_reflection_plan.md section 5 Phase 1.2)."
  (reduce #'+ hole-sizes :initial-value (component-overhead expanded-nodes prior)))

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
    (when (and (plusp max-ex) target (values-only-p col))
      (let ((rdiffs 0) (cdiffs 0))
        (loop for y across target for h across col
              unless (cell= y h) do (incf rdiffs) (incf cdiffs (row-cell-diffs y h)))
        (when (and (<= 1 rdiffs max-ex) (<= cdiffs max-ex))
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
                   (pushnew term (res-cand-rivals cur))))))))))

(defun compare-problem-candidate (p op args target n)
  (let ((max-ex (max-row-exceptions p)))
    (if (zerop max-ex)
        (candidate-matches-p op args target n)
        (let ((cols (mapcar #'cls-col args)) (buf (make-array n)) (diffs 0) (*spent* 0) (*fuel* 0))
          (dotimes (r n (progn (record-residual-candidate p (app-op op (mapcar #'cls-term args)) buf)
                               (values (zerop diffs) n *spent*)))
            (setf *fuel* (+ *spent* *cell-fuel*))
            (let* ((cells (mapcar (lambda (c) (svref c r)) cols))
                   (v (or (and (op-strict op) (find-if #'status-p cells)) (apply (op-fn op) cells))))
              (setf (svref buf r) v)
              (when (and (not (cell= v (svref target r))) (or (status-p v) (> (incf diffs) max-ex)))
                (return (values nil (1+ r) *spent*)))))))))

(defun note-near-miss (p class)
  "A small class that does not denote the target of P may still be the best description of it
so far: its place in the search, and the corrections that turn its column into the target."
  (record-residual-candidate p (cls-term class) (cls-col class))
  (when (and *use-evidence* (<= (cls-size class) 3))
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
    (setf (fit-own (problem-held p)) again
          (problem-confirm-limit p) (+ (problem-spent p) again))))

(defun problem-term-size (p term)
  "Size of TERM in P's own leaf basis: 1 per leaf of P on projected quotient problems (matching
ADD-LEAF in store.lisp), and full TERM-SIZE otherwise (docs/claim_c_phase3_4_audit.md section 1.2 M1)."
  (if (not (problem-projected p))
      (term-size term)
      (let ((leaves (mapcar #'car (problem-leaves p))))
        (labels ((sz (tm)
                   (cond ((member tm leaves :test #'eq) 1d0)
                         ((eq :const (term-kind tm)) (term-size tm))
                         ((not (consp (term-args tm))) 1d0)
                         (t (+ (if (eq :app (term-kind tm)) (price (op-name (term-head tm))) 1d0)
                               (reduce #'+ (term-args tm) :key #'sz :initial-value 0d0))))))
          (sz term)))))

(defun offer (p term &key (alternatives 1) strict evidence place size)
  "Offer TERM, which fits P's requirement, as P's solution. It is held if naming it beats the
baseline and it is smaller than what is held already. A term found by one comparison is described
by the count of comparisons before it. ALTERNATIVES is given for a term that was put together
instead: the number of alternatives that naming it chooses among, such as the product of the
places of a conditional's three parts in the order of search. PLACE is given for a term found on a
problem that serves P and counts its own candidates: its place there (see PLACE). EVIDENCE, when
given, is the evidence already established for the parts of a composite term. Returns true when
TERM is now held."
  ;; Enforce conditional strictness on unprojected <16-row problems and on projected quotient
  ;; subproblems whose conditional combiner exceeds *MAX-SIZE*, while preserving non-strict
  ;; confirmation on 8-row passive projections (TEST-PROJECTION-OF-A-REQUIREMENT;
  ;; docs/claim_c_phase3_4_audit.md section 1.2 Defect M1, Directive D1.1).
  (let* ((local-size (problem-term-size p term))
         (proj-strict-p (and (problem-projected p) (< (problem-root-n p) 5)
                             (> local-size *max-size*)))
         (size-override (or size (and proj-strict-p local-size)))
         (candidate-size (effective-fit-size term size-override)))
    (unless (or *use-size-order*
                (and *strict-conditionals-only* (top-conditional-p term)
                     (if (problem-projected p)
                         proj-strict-p
                         (or (< (problem-n p) 16)
                             (and (< (problem-root-n p) 8) (> local-size *max-size*))))))
      (setf strict nil))
    (when (and (problem-held p) (>= (term-size term) (term-size (held-term p))))
      (return-from offer nil))
    (unless (satisfies-p p term)
      (incf (kernel-offers-refused *kernel*))
      (push (format nil "~a: DEFECT: ~a was offered and does not meet the requirement ~a"
                    (problem-label p) term (problem-requirement p))
            (search-notes *search*))
      (return-from offer nil))
    (let* ((bits (if *price-by-names*
                     (name-bits p term)
                     (+ 1 (log2 (cond (place place)
                                      ((> alternatives 1) alternatives)
                                      (t (max 1 (problem-tries p))))))))
           (evidence (if *price-by-names*
                         (and (problem-baseline p) (- (problem-baseline p) bits))
                         (or evidence (and (problem-baseline p) (- (problem-baseline p) bits))))))
      (cond ((and *use-evidence* evidence (<= evidence 0))
             ;; A term found by one comparison closes the problem: every later one will have been
             ;; compared after it. A term that is one of many pairings is only passed over, and so
             ;; is one that another problem found at a place of its own. When names are priced a
             ;; dear term is passed over too: a later one may be cheaper.
             (unless (or (problem-held p) strict (> alternatives 1) place *price-by-names*)
               (push (format nil "~a: ~a fits, but it is one of ~:d candidates (~,1f bits) and the best description without it takes ~,1f bits"
                             (problem-label p) term (max 1 (problem-tries p)) bits
                             (problem-baseline p))
                     (search-notes *search*))
               (setf (problem-undetermined p) t))
             nil)
            ((and (problem-held p) (>= (term-size term) (term-size (held-term p)))) nil)
            (t ;; Each term that comes to be held is confirmed for as long again as it took to
               ;; find. The limit set here counts the work up to the step in hand. STEP-PROBLEM
               ;; sets it again once the cost of that step, which found the term, is known.
               (setf (problem-held p) (make-fit :term term :evidence evidence :strict strict
                                                :size (and size-override candidate-size))
                     (problem-winner p) :leaf)
               (set-confirm-limit p)
               (when strict
                 (push (format nil "~a: at ~:d cells, ~a (~d nodes) fits and is held under the size-order rule"
                               (problem-label p) (ledger-total (search-ledger *search*)) term (nodes candidate-size))
                       (search-notes *search*)))
               (install-lookahead p)
               t)))))

(defun finalize (p)
  (let ((fit (problem-held p)))
    (when (fit-strict fit)
      (push (format nil "~a: at ~:d cells, every smaller term without a conditional is ruled out, and ~a is accepted"
                    (problem-label p) (ledger-total (search-ledger *search*)) (fit-term fit))
            (search-notes *search*)))
    (setf (problem-evidence p) (fit-evidence fit)
          (problem-solution p) (fit-term fit))))

;;; --- the look-ahead, types only ---

(defun type-reach (bank goal &optional floor)
  "For each type, the least further cost that turns a term of that type into a term of type
GOAL, using the bank's operators and a conditional, each at its price. Returns an alist; a type
that is absent cannot reach GOAL. The other arguments of an operator on the way are counted at
the size of the smallest class of their type. FLOOR, when given, is the level being enumerated:
a type that no class has yet and that some operator of the bank gives is counted at FLOOR, since
its first term is still to come and cannot be smaller. Without that, a path through such a type
was taken not to exist, and the operators that lead to it were skipped for good."
  (let ((smallest '()) (reach (list (cons goal 0))) (changed t))
    (loop for c across (bank-all bank)
          do (let ((entry (assoc (cls-type c) smallest :test #'equal)))
               (cond ((null entry) (push (cons (cls-type c) (cls-size c)) smallest))
                     ((< (cls-size c) (cdr entry)) (setf (cdr entry) (cls-size c))))))
    (when floor
      (dolist (op (fix-operators bank))
        (unless (assoc (op-res op) smallest :test #'equal)
          (push (cons (op-res op) (float floor 1d0)) smallest))))
    (flet ((smallest (type) (cdr (assoc type smallest :test #'equal)))
           (reach (type) (cdr (assoc type reach :test #'equal)))
           (improve (type cost)
             (let ((entry (assoc type reach :test #'equal)))
               (cond ((null entry) (push (cons type cost) reach) (setf changed t))
                     ((< cost (cdr entry)) (setf (cdr entry) cost changed t))))))
      (loop while changed do
        (setf changed nil)
        ;; a conditional turns a Boolean into the goal type, given two terms of that type
        (when (smallest goal) (improve :bool (+ (price 'if) (* 2 (smallest goal)))))
        (dolist (op (fix-operators bank))
          (let ((onward (reach (op-res op))))
            (when onward
              (loop for type in (op-args op) for k from 0
                    do (let ((others (loop for other in (op-args op) for j from 0
                                           unless (= j k) collect (smallest other))))
                         (unless (member nil others)
                           (improve type (+ (price (op-name op)) onward (reduce #'+ others)))))))))))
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
  "Bound the rest of the enumeration of P's bank by the sizes of the terms held: an operator is
skipped at the size being enumerated when, for every problem that still wants classes from this
bank, a term is held and the operator's result type cannot reach that problem's type within the
size of its held term. A problem with nothing held, or with a requirement that is a check,
needs every class, so nothing is skipped while one is active."
  (let ((shared (problem-shared p)))
    (when (and *use-lookahead* shared)
      (let ((bank (shared-bank shared)) (reaches '()) (level nil))
        (flet ((reach (q size)
                 ;; worked out again at each level: the smallest class of a type, and the types
                 ;; that have a class at all, change as the bank grows
                 (unless (eql level size) (setf reaches '() level size))
                 (cdr (or (assoc q reaches)
                          (first (push (cons q (type-reach bank (problem-type q) size)) reaches))))))
          (setf (bank-skip-op bank)
                (lambda (op size)
                  (let ((active (remove-if-not #'active-p (shared-problems shared))))
                    (and active
                         (every (lambda (q)
                                  (and (problem-target q) (problem-held q)
                                       (let ((onward (cdr (assoc (op-res op) (reach q size) :test #'equal))))
                                         (or (null onward)
                                             (> (+ size onward) (1- (term-size (held-term q))))))))
                                active)
                         (setf (shared-pruned shared) t))))))))))

;;; --- the conditional row: (if ?g ?a ?b), from classes already in the bank ---

(defun small-bool-masks (bank n)
  "Bitmasks (GM . CLS) for size-<=4 Boolean classes on row-sufficient (>=16-row) problems."
  (when (>= n 16)
    (loop for c across (bank-all bank)
          when (and (eq :bool (cls-type c)) (<= (cls-size c) 4)
                    (every (lambda (v) (or (null v) (eq v t))) (cls-col c)))
            collect (let ((gm 0) (col (cls-col c)))
                      (dotimes (r n (cons gm c))
                        (when (svref col r) (setf gm (logior gm (ash 1 r)))))))))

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
    (dolist (other masks work)
      (incf work)
      (when (and (< mask other) (= full (logior mask other)) (plusp (logand mask other)))
        (let ((b (gethash other by-mask)))
          (when (and (<= (cls-size b) 4)
                     (or (null best-size) (< (+ (price 'if) 1 (cls-size a) (cls-size b)) best-size)))
            (multiple-value-bind (gc swap-p k)
                (find-overlap-guard small-bools not-a (logxor full other))
              (incf work k)
              (when gc
                (if swap-p (funcall on-hit gc b a) (funcall on-hit gc a b))
                (setf best-size (min (or best-size most-positive-fixnum)
                                     (+ (price 'if) (cls-size gc) (cls-size a) (cls-size b))))))))))))

(defun find-split (p ledger)
  "The smallest conditional (if g a b) that denotes the target of P, with g, a and b classes of
P's bank: a is a class that matches the target where the Boolean class g is true, and b one that
matches on the rest. Returns the term, or nil, and the number of alternatives that naming it
chooses among: the product of the places of g, a and b in the order in which the bank made its classes.

Each class of the hole's type is reduced to the set of rows on which it matches the target, as
a bit mask, and only the smallest class of each distinct mask is kept. A guard for a mask is
found by one hash probe, falling back on >=16-row tasks to small Boolean masks when branches overlap."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (type (problem-type p))
         (n (problem-n p)) (full (1- (ash 1 n)))
         (by-mask (make-hash-table)) (masks '()) (best nil) (best-alternatives 1)
         (small-bools (small-bool-masks bank n))
         (work (* n (length small-bools)))
         (least-rest (+ (price 'if)
                        (loop for c across (bank-all bank)
                              when (eq :bool (cls-type c)) minimize (cls-size c) into guard
                              when (equal type (cls-type c)) minimize (cls-size c) into branch
                              finally (return (+ (or guard 0) (or branch 0)))))))
    (loop for c across (bank-all bank)
          when (equal type (cls-type c))
            do (let ((mask 0) (column (cls-col c)))
                 (dotimes (r n)
                   (when (cell= (svref column r) (svref target r))
                     (setf mask (logior mask (ash 1 r)))))
                 (incf work n)
                 (unless (or (zerop mask) (= mask full) (gethash mask by-mask))
                   (setf (gethash mask by-mask) c)
                   (push mask masks))))
    (setf masks (nreverse masks))
    (flet ((guard-for (mask)
             (let ((column (make-array n)))
               (dotimes (r n) (setf (svref column r) (logbitp r mask)))
               (incf work n)
               (lookup bank column :bool)))
           (record-split (guard th el)
             (let ((form (app 'if (cls-term guard) (cls-term th) (cls-term el))))
               (when (or (null best) (< (term-size form) (term-size best)))
                 (setf best form
                       best-alternatives (* (1+ (cls-id guard)) (1+ (cls-id th)) (1+ (cls-id el))))))))
      (dolist (mask masks)
        (let ((a (gethash mask by-mask)) (not-a (logxor full mask)))
          (when (or (null best) (< (+ least-rest (cls-size a)) (term-size best)))
            (let ((g (guard-for mask)) (not-g (guard-for not-a)))
              (cond ((or g not-g)
                     (let ((b (loop for other in masks
                                    do (incf work)
                                    when (= full (logior mask other))
                                      return (gethash other by-mask))))
                       (when b
                         (when g (record-split g a b))
                         (when not-g (record-split not-g b a)))))
                    ((and small-bools (<= (cls-size a) 4))
                     (incf work (try-overlap-splits mask a not-a masks by-mask full small-bools
                                                    (and best (term-size best)) #'record-split)))))))))
    (charge ledger :split work)
    (values best best-alternatives)))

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

(defun try-inverses (p class ledger)
  "For the new CLASS k of P's bank and each solver of an operator f: the column that the other
argument of f must have for f to give the target, read off the solver's answer. If that column
is a class of the bank and the replay guard holds on every row, f applied to the two classes is
a solution. The probe comes first, because it is cheap and nearly always fails; the guard is
evaluated only when it succeeds. A solver with a reading asks less of the other argument: that it
read as the answer does, and that f applied to the two classes give the target (READ-CLASS).
Returns the term with the number of alternatives that naming it chooses among: the places of the
two classes in the bank's order, and the solver."
  (let* ((bank (problem-bank p)) (target (problem-target p)) (space (problem-space p)))
    (dolist (solver *solvers*)
      (let* ((term (solver-term solver)) (unknown (solver-unknown solver))
             (variables (term-variables term))
             (knowns (remove unknown variables)))
        (when (and (= 1 (length knowns))
                   (equal (term-type term) (problem-type p))
                   (equal (term-type (first knowns)) (cls-type class)))
          (let* ((leaves (list (cons (term-head (first knowns)) (cls-col class))
                               (cons (term-head (solver-result solver)) target)))
                 (memo (make-hash-table :test 'eq)))
            (multiple-value-bind (wanted work) (term-column (solver-answer solver) space leaves memo)
              (charge ledger :inverse work)
              (let ((other (if (solver-reading solver)
                               (read-class p solver wanted leaves ledger)
                               (let ((exact (lookup bank wanted (term-type unknown))))
                                 (when exact
                                   (multiple-value-bind (guard guard-work)
                                       (term-column (solver-guard solver) space leaves memo)
                                     (charge ledger :inverse guard-work)
                                     (and (every (lambda (g) (eq g t)) guard) exact)))))))
                (when other
                  (return (cons (substitute-term term (list (cons unknown (cls-term other))
                                                            (cons (first knowns) (cls-term class))))
                                (* (1+ (cls-id other)) (1+ (cls-id class))
                                   (length *solvers*)))))))))))))

;;; --- the decode row: a near miss m, and the residual r that corrects it ---

(defun constant-offset (target column)
  "The integer d with TARGET = COLUMN + d in every cell, for columns of integers or of integer
sequences of matching lengths. Nil when there is none, or when no cell shows it."
  (let ((d nil))
    (dotimes (r (length target) d)
      (let ((want (svref target r)) (have (svref column r)))
        (cond ((and (integerp want) (integerp have))
               (if d
                   (unless (= d (- want have)) (return nil))
                   (setf d (- want have))))
              ((and (simple-vector-p want) (simple-vector-p have) (= (length want) (length have)))
               (dotimes (k (length want))
                 (let ((a (svref want k)) (b (svref have k)))
                   (unless (and (integerp a) (integerp b)) (return-from constant-offset nil))
                   (if d
                       (unless (= d (- a b)) (return-from constant-offset nil))
                       (setf d (- a b))))))
              (t (return nil)))))))

(defun constant-scale (target column)
  "The integer k with TARGET = COLUMN * k in every cell of two columns of integers, or nil."
  (let ((k nil))
    (dotimes (r (length target) k)
      (let ((want (svref target r)) (have (svref column r)))
        (cond ((not (and (integerp want) (integerp have))) (return nil))
              ((zerop have) (unless (zerop want) (return nil)))
              ((not (zerop (rem want have))) (return nil))
              (k (unless (= k (/ want have)) (return nil)))
              (t (setf k (/ want have))))))))

(defun elementwise-difference (target column)
  "The column of sequences TARGET - COLUMN, element by element, or nil where lengths differ."
  (let ((out (make-array (length target))))
    (dotimes (r (length target) out)
      (let ((want (svref target r)) (have (svref column r)))
        (unless (and (simple-vector-p want) (simple-vector-p have) (= (length want) (length have))
                     (every #'integerp want) (every #'integerp have))
          (return nil))
        (setf (svref out r) (map 'simple-vector #'- want have))))))

(defun literal-bits (value)
  (let ((bits 0))
    (emit-value value :int (lambda (width v) (declare (ignore v)) (incf bits width)))
    bits))

(defun residual-proposals (p class)
  "The decode row for the new CLASS m, a candidate that does not denote P's target. The residual
that would correct it is read off the two columns and is not searched for. The corrected term is
written with the constructs of the search, at the size those have: (+ m r) for integers, and
(tabulate (length m) (lambda (i) (+ (at m i) r))) for sequences, where r is added to each element
and is (at r i) when the residual is itself a sequence. So the row finds a term ahead of its size
and does not make it any smaller. If the residual is one integer on every row, r is that integer
as a literal: this is how a constant that is not among the leaves enters a program. For integers a
constant factor gives (* m c) likewise. For sequences a residual that is itself a class of the
bank is named by that class's term. Nothing is proposed that the operators of the search cannot
write.
Returns a list of proposals, each a term with the number of alternatives that naming it chooses
among: the place of m in the bank's order, and the code of the literal or the place of r."
  (let ((type (problem-type p)) (proposals '()))
    (when (or (eq type :int) (equal type (seq-of :int)))
      (let* ((target (problem-target p)) (column (cls-col class)) (term (cls-term class))
             (place (1+ (cls-id class)))
             (offset (constant-offset target column))
             ;; can the corrected term be written, and does M sit under a new binder safely?
             (writable (and (member '+ *grammar*)
                            (or (eq type :int)
                                (and (subsetp '(tabulate length at) *grammar*) (binder-free-p term))))))
        (flet ((corrected (model residual)
                 (if (eq type :int)
                     (app '+ model residual)
                     (let ((i (bound-var (problem-depth p) :int)))
                       (app 'tabulate (app 'length model)
                            (lam (list i)
                                 (app '+ (app 'at model i)
                                      (if (eq :int (term-type residual)) residual (app 'at residual i)))))))))
          (charge (search-ledger *search*) :decode (problem-n p))
          (when (and offset (/= offset 0) writable)
            (push (cons (corrected term (const offset :int))
                        (* place (expt 2 (literal-bits offset))))
                  proposals))
          (when (eq type :int)
            (let ((scale (constant-scale target column)))
              (when (and scale (/= scale 0) (/= scale 1) (member '* *grammar*))
                (push (cons (app '* term (const scale :int)) (* place (expt 2 (literal-bits scale))))
                      proposals))))
          (when (and (null offset) (equal type (seq-of :int)) writable)
            (let ((residual (elementwise-difference target column)))
              (when residual
                ;; the residual as a sequence may be a class of the bank
                (let ((other (lookup (problem-bank p) residual type)))
                  (when (and other (binder-free-p (cls-term other)))
                    (push (cons (corrected term (cls-term other)) (* place (1+ (cls-id other))))
                          proposals)))
                ;; or it may be one integer on each row, and that integer a small class of the
                ;; bank. Rows with an empty sequence show no integer, so this is a scan and not a
                ;; probe; it is kept to classes of at most three nodes, and it is paid for.
                (let ((per-row (row-offsets residual)))
                  (when per-row
                    (let ((other (loop for c across (bank-all (problem-bank p))
                                       while (<= (cls-size c) 3)
                                       do (charge (search-ledger *search*) :decode (problem-n p))
                                       when (and (eq :int (cls-type c))
                                                 (every (lambda (want have) (or (null want) (eql want have)))
                                                        per-row (cls-col c)))
                                         return c)))
                      (when (and other (binder-free-p (cls-term other)))
                        (push (cons (corrected term (cls-term other)) (* place (1+ (cls-id other))))
                              proposals)))))))))))
    proposals))

(defun binder-free-p (term)
  "True when TERM holds no lambda. Bound variables are named by their depth, so only such a term
can be put under a new binder as it stands."
  (case (term-kind term)
    (:lam nil)
    (:app (every #'binder-free-p (term-args term)))
    (t t)))

(defun row-offsets (residual)
  "For a column of integer sequences each of whose rows repeats one integer: the column of those
integers, with nil on a row whose sequence is empty and so shows none. Nil when some row has two
different integers, or when no row shows one."
  (let ((out (make-array (length residual) :initial-element nil)) (any nil))
    (dotimes (r (length residual) (and any out))
      (let ((s (svref residual r)))
        (when (plusp (length s))
          (unless (every (lambda (e) (= e (svref s 0))) s) (return nil))
          (setf (svref out r) (svref s 0) any t))))))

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
    (cond ((null next) most-positive-fixnum)
          (t (unless (and (shared-costs shared) (= next (car (shared-costs shared))))
               (setf (shared-costs shared)
                     (cons next (multiple-value-call #'cons (level-candidates bank next)))))
             (destructuring-bind (count . cells) (cdr (shared-costs shared))
               (if waiting
                   (* n (max 1 (ceiling (* waiting cells) (max 1 count))))
                   (* n (max 1 cells))))))))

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
         (cleared nil)       ; the level up to which every candidate was compared and none fitted
         (comparing nil)     ; the cursor of a comparison in progress
         (in-hand nil)       ; that comparison: (level . which part of it)
         (own nil)           ; true in a step that compares the held term's own level for rivals
         (pass 1)            ; 1: the candidates the verb tables admit; 2: the others
         ;; labels: of the target, of each class once it is an argument, and what was decided
         (target-labels nil) (signatures (make-hash-table :test 'eq))
         (signature-ids (make-hash-table :test 'equalp)) (signature-labels (make-hash-table))
         (decided (make-hash-table :test 'equal))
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
         (labelled (make-array 256 :initial-element nil))   ; class id -> its labels under each word
         (reads 0)           ; table reads and labelling work not yet charged
         (producible :unknown))   ; can any term of the bank have P's type? Asked at the first step
    (labels ((examine (c)
               ;; compare the class C with P's requirement; true to pause the enumeration
               (cond ((not (active-p p)) nil)
                     ;; work charged by the comparisons below counts against the step's budget
                     ((and step-limit (>= (ledger-total ledger) step-limit)) t)
                     ((not (equal type (cls-type c))) nil)
                     (target
                      ;; a class of a level that was compared ahead has been counted already
                      (unless (and compared (= compared (cls-size c))) (count-try p))
                      (cond ((col= (cls-col c) target)
                             ;; an answer at a level that was compared ahead: the tables excluded
                             ;; it, unless the comparison found it and P holds it for confirmation
                             (when (and compared (= compared (cls-size c)) *vocabulary* (eq *label-mode* :filter)
                                        (not (eq (held-term p) (cls-term c))))
                               (incf (third (kernel-label-counts *kernel*))))
                             (offer p (cls-term c)) t)
                            (t (note-near-miss p c)
                               ;; a term put together from this class is found ahead of its
                               ;; size, as a conditional is, so it is held under the size-order rule
                               (when (and *use-decode* (active-p p))
                                 (loop for (term . alternatives) in (residual-proposals p c)
                                       do (offer p term :alternatives alternatives :strict t)))
                               (when (and *use-inverses* *solvers* (active-p p))
                                 (let ((found (try-inverses p c ledger)))
                                   (when found
                                     (offer p (car found) :alternatives (cdr found) :strict t))))
                               (not (active-p p)))))
                     ((meets-requirement-p p c)
                      (setf (problem-solution p) (cls-term c)
                            (problem-winner p) :leaf)
                      t)
                     (t (not (active-p p)))))
             (signature (c)
               ;; the labels of the class C under each word, as a number that stands for them
               (or (gethash c signatures)
                   (let ((labels (column-labels *vocabulary* (cls-col c))))
                     (charge ledger :label (* (problem-n p) (length labels)))
                     (setf (gethash c signatures)
                           (or (gethash labels signature-ids)
                               (let ((id (hash-table-count signature-ids)))
                                 (setf (gethash id signature-labels) labels)
                                 (setf (gethash labels signature-ids) id)))))))
             (admitted-p (op args)
               ;; do the verb tables allow OP on ARGS to give the target? Decided once for each
               ;; operator and combination of argument labels.
               (let ((key (cons (op-name op) (mapcar #'signature args))))
                 (charge ledger :label 1)
                 (multiple-value-bind (answer known) (gethash key decided)
                   (if known
                       answer
                       (setf (gethash key decided)
                             (labels-admit-p *vocabulary* (op-name op)
                                             (mapcar (lambda (id) (gethash id signature-labels)) (rest key))
                                             target-labels))))))
             (deferring-p () (and *defer-mode* *use-early-comparison* target t))
             (labels-of (c)
               ;; the labels of the class C under each word, read by index (COLUMN-SIGNATURE)
               (let ((id (cls-id c)))
                 (when (>= id (length labelled))
                   (setf labelled (replace (make-array (* 2 (1+ id)) :initial-element nil) labelled)))
                 (or (svref labelled id)
                     (multiple-value-bind (signature work)
                         (column-signature *vocabulary* (cls-col c) (cls-type c))
                       (incf reads work)
                       (setf (svref labelled id) signature)))))
             (defer-function (level)
               ;; the DEFER function for LEVEL: the rank of a candidate. 0 when some operator
               ;; could take it on to the target in one more step. Otherwise, in the mode
               ;; :TYPES, 1. In the mode :LABELS, 1 when its type allows that step and the verb
               ;; tables foretell labels that no operator was seen to take there, and 2 when
               ;; its type does not allow it: the first may be a mistake of the tables, and the
               ;; second cannot be the argument of the last operator, so the first comes first
               (unless (and hook (= level (car hook)))
                 (let* ((vocabulary (and (eq *defer-mode* :labels) *vocabulary*))
                        (aim (multiple-value-bind (aim work)
                                 (aim-at (consumers bank level type) vocabulary target type)
                               (incf reads work)
                               aim))
                        (n (problem-n p)) (last nil) (view nil))
                   (setf hook
                         (cons level
                               (lambda (op args)
                                 (unless (eq op last) (setf last op view (aim-view aim vocabulary op)))
                                 (let ((rank (cond ((eq view :keep) 0)
                                                   ((eq view :put-off) (if vocabulary 2 1))
                                                   (t (multiple-value-bind (reach count)
                                                          (labels-reach-p view (mapcar #'labels-of args) n)
                                                        (incf reads count)
                                                        (if reach 0 1))))))
                                   (when (plusp rank) (incf (first (kernel-defer-counts *kernel*))))
                                   ;; charged while the level is enumerated, so that the reads
                                   ;; count against the budget of the step that makes them
                                   (charge-reads 1024)
                                   rank))))))
               (cdr hook))
             (charge-reads (&optional (least 1))
               (when (>= reads least) (charge ledger :label reads) (setf reads 0)))
             (compare-level (level start budget part &optional below)
               ;; The early comparison: the candidates of LEVEL, of P's type, against the target.
               ;; PART says which of them, and BELOW is the level below LEVEL.
               ;;   :ALL      every one.
               ;;   :WITHOUT  those that take no argument from BELOW. They can be compared
               ;;             before BELOW is enumerated.
               ;;   :WITH     those that take one, once BELOW is complete.
               ;;   :PASSES   while the level below is between two of its passes: those whose
               ;;             newest class from it was stored by the passes that are over and
               ;;             have not been compared on. Given no BELOW, those that take
               ;;             nothing from that level are among them.
               ;;   :REST     once that level is complete: those that take a class from the
               ;;             passes that had not been compared on.
               ;; For the last two, SPLIT names the level below and WINDOW the ids in question.
               (let* ((mode (and (eq part :all) *vocabulary* *label-mode*))
                      ;; the first candidate of this call that fitted. In a comparison of the
                      ;; held term's own level the held term stands for it from the start, so
                      ;; that every candidate that fits is kept as its rival.
                      (first (and own (held-term p))))
                 (when (and mode (null target-labels))
                   (setf target-labels (column-labels *vocabulary* target)))
                 ;; Such a comparison has the work still allowed for it, or what is left of the
                 ;; budget if that is less. It ends with either.
                 (when own
                   (setf budget (setf (fit-own (problem-held p)) (min budget (fit-own (problem-held p))))))
                 (setf in-hand (list level part below))
                 (flet ((finish (fitted)
                          (when own
                            (decf (fit-own (problem-held p)) (- (ledger-total ledger) start))
                            ;; the held term is met in its own level, and is not its own rival
                            (setf (gethash first (search-alternates *search*))
                                  (remove first (gethash first (search-alternates *search*))))
                            (push (format nil "~a: at ~:d cells, the level of the held term's own size (~d nodes) was compared~:[~; without the candidates that take a term of the level below~]~:[~;, until the work allowed ran out~]: ~[no rival is~;a rival is~:;~:*~d rivals are~] on record"
                                          (problem-label p) (ledger-total ledger) (nodes level)
                                          (eq part :without) (eq fitted :cut)
                                          (length (gethash first (search-alternates *search*))))
                                  (search-notes *search*)))
                          (setf comparing nil pass 1 in-hand nil)
                          (case part
                            (:without (setf zeroed (cons level below)))
                            (:passes (setf tentative (cons level window-passes)))
                            (t (setf compared level)
                               ;; the filter leaves candidates uncompared, so it clears nothing
                               (unless (or fitted (eq mode :filter)) (setf cleared level))))))
                   (loop
                     ;; once a candidate has fitted, what is left of the pass is compared for
                     ;; its rivals, whether or not P still wants a term. The budget still holds.
                     (when (>= (- (ledger-total ledger) start) budget)
                       (when first (finish :cut))
                       (return :working))
                     (unless (or first (active-p p)) (return :working))
                     (unless comparing
                       (setf comparing
                             (make-cursor :size level
                                          ;; the look-ahead skips every operator at the size of
                                          ;; the held term, and its rivals are among them
                                          :every own
                                          :need (and (member part '(:with :passes :rest)) below)
                                          :without (and (eq part :without) below)
                                          :window (and (member part '(:passes :rest))
                                                       (list (car split) (car window) (cdr window)))
                                          :ops (remove-if-not (lambda (op) (equal type (op-res op)))
                                                              (fix-operators bank)))))
                     (multiple-value-bind (op args) (next-candidate bank comparing)
                       (cond ((null op)
                              (cond ((and (eq mode :order) (= pass 1)) (setf comparing nil pass 2))
                                    (t (finish first) (return :working))))
                             ;; in the first pass the excluded are passed over; in the second,
                             ;; which only the ordering mode has, the admitted are
                             ((and mode (not (eq (= pass 1) (and (admitted-p op args) t))))
                              (when (and (= pass 1) (null first)) (incf (first (kernel-label-counts *kernel*)))))
                             ;; after a fit: a candidate that fits as well is a rival of it
                             (first
                              (multiple-value-bind (fits rows extra)
                                  (candidate-matches-p op args target (problem-n p))
                                (charge ledger :compare (+ rows extra))
                                (when fits
                                  (push (app-op op (mapcar #'cls-term args)) (gethash first (search-alternates *search*))))))
                             (t
                              (count-try p)
                              (incf (second (kernel-label-counts *kernel*)))
                              (multiple-value-bind (fits rows extra)
                                  (compare-problem-candidate p op args target (problem-n p))
                                (charge ledger :compare (+ rows extra))
                                (when fits
                                  (case part
                                    (:passes (incf (second (kernel-defer-counts *kernel*))))
                                    (:without (incf (third (kernel-defer-counts *kernel*)))))
                                  ;; a term that is now held has the rest of the pass compared
                                  ;; for its rivals; one that was passed over has not
                                  (let ((term (app-op op (mapcar #'cls-term args))))
                                    (unless (and (offer p term) *finish-the-level* (search-alternates *search*))
                                      (finish t)
                                      (return :working))
                                    ;; the term is held, so the look-ahead would now skip every
                                    ;; operator that is left at this level: none can give a
                                    ;; smaller term. The rivals are among them.
                                    (setf first term (cursor-every comparing) t)))))))))))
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
                 (and (if (eq *compare-own-level* :with-laws) *use-laws* *compare-own-level*)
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
               ;; What comparing LEVEL will cost. A comparison stops at the first row that
               ;; differs, which is nearly always the first, and reads only the candidates of
               ;; P's type: one row of each of them, at the mean cost of its operator.
               (cond ((>= level most-positive-fixnum) most-positive-fixnum)
                     (t (unless (and ahead (= level (car ahead)) (= (bank-size bank) (cadr ahead)))
                          (setf ahead (list* level (bank-size bank)
                                             (nth-value 1 (level-candidates bank level type)))))
                        (max 1 (cddr ahead)))))
             (bound ()
               ;; The least cost of anything this route may still find. A level that the early
               ;; comparison has cleared holds no answer, and what the route puts together from
               ;; the classes of a level (a conditional, a decode, an inverse) costs more than it.
               (let ((next (funcall next-cost)))
                 (if (and cleared (>= cleared next))
                     (or (level-above bank cleared) most-positive-fixnum)
                     next)))
             (after-level ()
               ;; when names are priced: no term of a larger size can be cheap enough any more
               (when (and *price-by-names* *use-evidence* target (active-p p) (not (problem-held p))
                          (>= (least-bits (funcall next-cost)) (problem-baseline p)))
                 (push (format nil "~a: a term of ~d nodes costs at least ~,1f bits to name, and the best description without one takes ~,1f bits"
                               (problem-label p) (nodes (funcall next-cost))
                               (least-bits (funcall next-cost)) (problem-baseline p))
                       (search-notes *search*))
                 (setf (problem-undetermined p) t))
               ;; a size is complete: look for a conditional among the classes so far
               (when (and target (active-p p))
                 (multiple-value-bind (split alternatives) (find-split p ledger)
                   (when split (offer p split :alternatives alternatives :strict t))))))
      (push #'examine (shared-goals shared))
      (push p (shared-problems shared))
      (setf next-cost
            (lambda ()
              ;; the least cost of a term this route has not yet taken account of
              (if (< my-done (bank-done bank))
                  (or (level-after bank my-done) (bank-done bank))
                  (or (next-level bank) most-positive-fixnum))))
      ;; the classes the bank already holds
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
         (let ((start (ledger-total ledger)) (next (funcall next-cost)))
           (when (eq producible :unknown) (setf producible (producible-p bank type)))
           (setf own (own-level-p next))
           (cond ((not (active-p p)) :exhausted)
                 ;; No term of this bank can have P's type, so no size of it holds a candidate.
                 ;; A pair of integers is such a type when nothing in scope returns a pair: the
                 ;; tuple route builds one, and this route would enumerate to no purpose.
                 ((not producible) (mark-problem-reason p :empty-fiber) :exhausted)
                 ;; nothing is left below the largest cost enumerated, or below the held term
                 ((> next *max-size*) :exhausted)
                 ;; unless a part of the held term's own level is to be compared: one of the three
                 ;; comparisons below then does it, and nothing is enumerated
                 ((and (problem-held p) (not own) (>= (bound) (rule-size (problem-held p)))) :exhausted)
                 ((and (not own) (< my-done (bank-done bank)))
                  ;; another problem on this bank has enumerated this level already
                  (setf my-done (min next (bank-done bank)))
                  (after-level)
                  :working)
                 ((> (search-classes *search*) *max-classes*)
                  (pushnew (format nil "the task's banks reached ~:d classes, the most a task may store" *max-classes*)
                           (search-notes *search*) :test #'string=)
                  :exhausted)
                 ;; a comparison that the budget cut short goes on
                 (in-hand (compare-level (first in-hand) start budget (second in-hand) (third in-hand)))
                 ((and *use-early-comparison* target (not (and compared (= compared next))))
                  ;; the parts of this level that were compared ahead need not be again
                  (let ((below (and zeroed (= (car zeroed) next) (cdr zeroed)))
                        (passes (passes-compared next)))
                    ;; what is left are the classes from the pass after the last one compared on
                    (when (plusp passes)
                      (setf window (cons (nth (1- passes) (cdr split)) nil)))
                    (compare-level next start budget
                                   (cond ((plusp passes) :rest)
                                         ((null below) :all)
                                         (t :with))
                                   below)))
                 ;; every term up to the next level has been compared. Before that level is
                 ;; enumerated: the candidates of the level after it that take nothing from it
                 ((ahead-p next) (compare-level (level-above bank next) start budget :without next))
                 ;; a pass of the next level is over and candidates of it wait: the level
                 ;; after it is compared on the classes that the pass added
                 ((and (deferring-p) (between-passes-p bank next)
                       (let ((above (level-above bank next)) (over (passes-over bank next)))
                         (and above (<= above *max-size*)
                              (< (passes-compared above) over)
                              (let ((done (passes-compared above))
                                    (starts (cdr (bank-pass-starts bank))))
                                (setf split (cons next (copy-list starts))
                                      window (cons (and (plusp done) (nth (1- done) starts))
                                                   (nth (1- over) starts))
                                      window-passes over)
                                (compare-level above start budget :passes
                                               (and zeroed (= (car zeroed) above) next)))))))
                 (t
                  (setf step-limit (+ start budget)
                        (bank-defer bank) (and (deferring-p) (defer-function next)))
                  (let ((result (unwind-protect (enumerate bank next ledger budget)
                                  ;; the function is this problem's: another that shares the
                                  ;; bank must not inherit it
                                  (setf step-limit nil (bank-defer bank) nil))))
                    (charge-reads)
                    (when (eq result :done)
                      (setf my-done (bank-done bank))
                      (after-level))
                    :working)))))))))

(defun problem-lower-bound (p)
  "A lower bound on the size of P's solution: its size when P is solved, and otherwise the least
that any open route may still find."
  (cond ((problem-solution p) (term-size (problem-solution p)))
        ((null (problem-routes p)) 1)
        (t (let ((open (open-routes p)))
             (if open
                 (reduce #'min (mapcar (lambda (r) (funcall (route-bound r))) open))
                 most-positive-fixnum)))))

(defun sub-route (name p overhead make-sub finish &optional max-spent)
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
     :step
     (lambda (budget)
       (unless (or sub dead)
         (setf sub (funcall make-sub))
         (unless sub (setf dead t)))
       (cond (dead :exhausted)
             ((and max-spent (>= (problem-spent sub) max-spent)) :exhausted)
             (t (step-problem sub (if max-spent (min budget (- max-spent (problem-spent sub))) budget))
                (cond ((problem-solution sub)
                       (let ((next (funcall finish sub)))
                         (cond ((problem-p next) (setf sub next) :working)
                               (t :exhausted))))
                      ((or (closed-p sub) (and max-spent (>= (problem-spent sub) max-spent)))
                       :exhausted)
                      (t :working))))))))

(defun bound-var (depth type) (var (bound-name depth) type))
(defun values-only-p (column) (notany #'status-p column))

(defun min-group-size>=2-p (groups count)
  (let ((sizes (make-array count :initial-element 0)))
    (loop for g across groups do (incf (svref sizes g)))
    (every (lambda (s) (>= s 2)) sizes)))

;;; --- Tabulate, cross-space pullbacks & (:row positions) endomaps (claim_c_reflection_plan.md §5 Phase 2.2) ---

(defun solve-map-subproblem (space leaves bound type target budget)
  (when (> budget 0)
    (let ((sub (make-problem :label "map-sub" :space space :leaves leaves :bound bound
                             :type type :target target :depth 1)))
      (advance sub budget)
      (when (and (null (problem-solution sub)) (problem-held sub) (not (fit-strict (problem-held sub))))
        (finalize sub))
      (values (problem-solution sub) (or (problem-evidence sub) 0)))))

(defun infer-oob-fill-constant (ccol xs-pos target-elem)
  "Infer a small in-language integer fallback constant (in {-1, 0, 1}, default 0) from TARGET-ELEM
on positions where CCOL falls outside XS-POS (docs/claim_c_phase3_4_audit.md section 2.2 S4)."
  (let ((c0 0) (c1 0) (cm1 0))
    (loop for j across ccol for s across xs-pos for y across target-elem
          unless (and (<= 0 j) (< j (length s)))
            do (cond ((eql y 0) (incf c0))
                     ((eql y 1) (incf c1))
                     ((eql y -1) (incf cm1))))
    (cond ((and (> cm1 c0) (>= cm1 c1)) -1)
          ((and (> c1 c0) (> c1 cm1)) 1)
          (t 0))))

(defun pullback-column-for (ccol xs-pos allow-oob-p &optional target-elem)
  "Pull XS-POS along index column CCOL: returns (VALUES PULLED-COL EXACT-P OOB-FILL), using exact
(AT xs c) when every index is in-bounds, or (TRY (AT xs c) fill) when ALLOW-OOB-P holds on >= 1/3 rows."
  (when (every #'integerp ccol)
    (let ((in-b (loop for j across ccol for s across xs-pos count (and (<= 0 j) (< j (length s)))))
          (npos (length ccol)))
      (cond ((= in-b npos) (values (map 'simple-vector #'svref xs-pos ccol) t 0))
            ((and allow-oob-p (>= in-b (max 3 (floor npos 3))))
             (let ((fill (if target-elem (infer-oob-fill-constant ccol xs-pos target-elem) 0)))
               (values (map 'simple-vector
                            (lambda (s j) (if (and (<= 0 j) (< j (length s))) (svref s j) fill))
                            xs-pos ccol)
                       nil fill)))))))

(defun try-one-pullback (p len-prob positions idx idx-col target-elem pulled-bound xs-term xs-pos cls left-fn)
  (let* ((npos (space-n positions)) (ccol (cls-col cls)) (ledger (search-ledger *search*))
         ;; Decouple OOB TRY pullback from :LANDMARKS table presence so cold and reflected searches
         ;; obey identical construct rules (docs/claim_c_phase3_4_audit.md section 2.2 S4, D2.3).
         (allow-oob (and (member 'try *grammar*) (eq :int (second (problem-type p))) (>= npos 24))))
    (when (and (eq :int (cls-type cls)) (> (cls-size cls) 1))
      (multiple-value-bind (pulled-x exact-p fill-c) (pullback-column-for ccol xs-pos allow-oob target-elem)
        (when (and pulled-x (or exact-p (non-constant-col-p pulled-x)))
          (multiple-value-bind (groups ngroups) (group-rows (list pulled-x) npos)
            (charge ledger :dependency (* 2 npos))
            (when (and (< ngroups npos)
                       (or (min-group-size>=2-p groups ngroups) (<= ngroups (floor (* 2 npos) 3)))
                       (= 1 (nth-value 1 (dependency target-elem (list pulled-x) npos))))
              (let ((pull-tm (if exact-p
                                 (app 'at xs-term (cls-term cls))
                                 (app 'try (app 'at xs-term (cls-term cls)) (const fill-c :int)))))
                (multiple-value-bind (msol mev)
                    (solve-map-subproblem positions (list (cons pull-tm pulled-x))
                                          (cons (cons idx idx-col) pulled-bound)
                                          (second (problem-type p)) target-elem (min (funcall left-fn) 250000))
                  (when msol
                    (let* ((lterm (problem-solution len-prob))
                           (cond-p (conditional-term-p msol))
                           (full (app 'tabulate lterm (lam (list idx) msol))))
                      (offer p full
                             :evidence (+ (or (problem-evidence len-prob) 0) mev)
                             :size (and (not cond-p)
                                        (max 5d0 (component-fit-size (nodes (term-size msol))
                                                                     (list (term-size lterm))
                                                                     :prior 0.5d0)))))))))))))))

(defun try-cross-space-pullbacks (p len-prob positions home idx idx-col target-elem pulled-bound coord-bank left-fn)
  (dolist (slf (sequence-leaves p (second (problem-type p))))
    (let ((xs-term (car slf)) (xs-pos (reindex home (cdr slf))))
      (loop for cls across (bank-all coord-bank)
            while (and (active-p p) (> (funcall left-fn) 1000))
            do (try-one-pullback p len-prob positions idx idx-col target-elem pulled-bound
                                 xs-term xs-pos cls left-fn)))))

(defun find-endomap-stride (coord-bank idx m-back idx-col ccol)
  (let ((deltas (map 'simple-vector #'- (reindex m-back idx-col) (reindex m-back ccol))))
    (loop for cand across (bank-all coord-bank)
          when (and (eq :int (cls-type cand)) (binder-free-p (cls-term cand))
                    (not (member idx (term-variables (cls-term cand))))
                    (every (lambda (x) (and (integerp x) (plusp x))) (cls-col cand))
                    (every #'eql deltas (reindex m-back (cls-col cand))))
            return (cls-term cand))))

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
    (let* ((m-mask (map 'simple-vector (lambda (c i) (and (<= 0 c) (< c i) t)) ccol idx-col))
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
                 (stride (or one-step-p (find-endomap-stride coord-bank idx m-back idx-col ccol))))
            (unless stride (return-from try-one-endomap nil))
            (charge (search-ledger *search*) :dependency (space-n m-space))
            (unless (= 1 (nth-value 1 (dependency targ-m (cons prev-m (mapcar #'cdr scalars)) (space-n m-space))))
              (return-from try-one-endomap nil))
            (multiple-value-bind (b-space b-back) (subspace positions (map 'simple-vector #'not m-mask) :name :base-pos)
              (multiple-value-bind (bsol bev)
                  (solve-map-subproblem b-space (cons (cons idx (reindex b-back idx-col)) (pulled-leaves b-back pulled-leaves))
                                        (pulled-leaves b-back pulled-bound) elem-type (reindex b-back target-elem)
                                        (min (floor (funcall left-fn) 2) 300000))
                (when bsol
                  (let ((pvar (bound-var (1+ (problem-depth p)) elem-type)))
                    (multiple-value-bind (ssol sev)
                        (solve-map-subproblem m-space (cons (cons pvar prev-m) scalars)
                                              (pulled-leaves m-back pulled-bound) elem-type targ-m
                                              (min (funcall left-fn) 300000))
                      (when ssol
                        (let* ((elem (build-endomap-elem p idx (cls-term cls) ccol one-step-p stride pvar bsol ssol))
                               (cond-p (or (conditional-term-p bsol) (conditional-term-p ssol)))
                               (lterm (problem-solution len-prob)))
                          (offer p (app 'tabulate lterm (lam (list idx) elem))
                                 :evidence (+ (or (problem-evidence len-prob) 0) bev sev)
                                 :size (and (not cond-p)
                                            (component-fit-size (nodes (term-size elem))
                                                                (list (term-size lterm) (term-size bsol) (term-size ssol))
                                                                :prior 0.25d0))))))))))))))))

(defun try-position-endomaps (p len-prob positions home idx idx-col lengths target-elem pulled-leaves pulled-bound coord-bank left-fn)
  (let ((starts (position-starts lengths)))
    (loop for cls across (bank-all coord-bank)
          while (and (active-p p) (> (funcall left-fn) 2000))
          do (try-one-endomap p len-prob positions home idx idx-col starts target-elem
                              pulled-leaves pulled-bound coord-bank cls left-fn))))

(declaim (ftype function eval-readings-on))

(defun try-tabulate-maps (p len-prob positions home idx idx-col lengths target-elem budget)
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger))
         (cap (min (floor budget 3) 1000000))
         (pulled-p (pulled-leaves home (problem-leaves p)))
         (pulled-b (pulled-leaves home (context-variables p)))
         (cbank (make-bank positions '(+ - * / mod) :types '(:int))))
    (flet ((left () (max 0 (- cap (- (ledger-total ledger) start)))))
      (add-leaf cbank idx idx-col)
      (add-leaf cbank (problem-solution len-prob) (reindex home lengths))
      (dolist (lf pulled-p)
        (cond ((eq :int (term-type (car lf))) (add-leaf cbank (car lf) (cdr lf)))
              ((seq-type-p (term-type (car lf)))
               (add-leaf cbank (app 'length (car lf)) (map 'simple-vector #'length (cdr lf))))))
      ;; Include up to 4 reflected :LANDMARKS coordinates (Phase 3 Suite C2, claim_c_phase3/README.md §4.3)
      (let ((lms (gethash :landmarks (kernel-chart-readings *kernel*))))
        (when lms
          (loop for lm in (eval-readings-on p lms ledger)
                with added = 0
                when (and (< added 4) (eq :int (cls-type lm)) (values-only-p (cls-col lm)))
                  do (incf added)
                     (add-leaf cbank (cls-term lm) (reindex home (cls-col lm))))))
      (add-constant cbank 0 :int) (add-constant cbank 1 :int)
      (enumerate cbank 5 ledger (min (left) 200000))
      (try-cross-space-pullbacks p len-prob positions home idx idx-col target-elem pulled-b cbank #'left)
      (when (and (active-p p) (>= (problem-n p) 6))
        (try-position-endomaps p len-prob positions home idx idx-col lengths target-elem pulled-p pulled-b cbank #'left)))))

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
    (flet ((maps-ready-p ()
             (and *use-endomaps* (not maps-tried) (>= (problem-n p) 6)
                  element-problem (active-p p)
                  (not (problem-solution element-problem))
                  (notany (lambda (lf) (eq :fn (type-kind (term-type (car lf))))) (problem-leaves p))
                  (cond ((null (sequence-leaves p)) t)
                        ((null *library*) (>= (bank-done (ensure-bank element-problem)) 3))
                        (t (>= (problem-spent element-problem) 12000000))))))
      (make-route
       :name :tabulate
       :cost (lambda ()
               (cond ((maps-ready-p) (max 50000 (problem-next-cost element-problem)))
                     (element-problem (problem-next-cost element-problem))
                     ((problem-solution length-problem) (problem-n p))
                     (t (problem-next-cost length-problem))))
       :bound (lambda () (+ (price 'tabulate) (problem-lower-bound length-problem)
                            (if element-problem (problem-lower-bound element-problem) 1)))
       :step
       (lambda (budget)
         (cond ((zerop (reduce #'+ lengths)) (mark-problem-reason p :empty-fiber) :exhausted)
               ((not (problem-solution length-problem))
                (step-problem length-problem budget)
                (if (and (closed-p length-problem) (not (problem-solution length-problem)))
                    :exhausted :working))
               (t
                (unless element-problem
                  (multiple-value-bind (positions home index-column) (explode space lengths :name :positions)
                    (setf pos-space positions home-map home idx-col index-column
                          element-problem
                          (make-problem :label "element" :space positions
                                        :leaves (cons (cons index index-column)
                                                      (pulled-leaves home (problem-leaves p)))
                                        :bound (pulled-leaves home (problem-bound p))
                                        :type (second (problem-type p))
                                        :target (element-column (reindex home target) index-column)
                                        :depth (1+ (problem-depth p))
                                        :hole element
                                        :construct (pull-back p (app 'tabulate (problem-solution length-problem)
                                                                     (lam (list index) element)))
                                        :home home))))
                (if (and (maps-ready-p) (>= budget 60000))
                    (progn
                      (setf maps-tried t)
                      (try-tabulate-maps p length-problem pos-space home-map index idx-col
                                         lengths (problem-target element-problem) budget))
                    (step-problem element-problem budget))
                (cond ((problem-solution element-problem)
                       (offer p (app 'tabulate (problem-solution length-problem)
                                     (lam (list index) (problem-solution element-problem)))
                              :evidence (+ (or (problem-evidence length-problem) 0)
                                           (or (problem-evidence element-problem) 0)))
                       :exhausted)
                      ((not (active-p p)) :exhausted)
                      ((closed-p element-problem) :exhausted)
                      (t :working)))))))))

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
  (let ((n (space-n space))
        (counts (map 'simple-vector #'length column)))
    (if (some #'zerop counts)
        (values nil nil)
        (multiple-value-bind (positions home idx) (explode space counts :name :index-fiber)
          (declare (ignore positions))
          (construct-fiber n home idx (element-column (reindex home column) idx) target)))))

(defun order-fiber (short long &optional (match #'cell=) (every-way t))
  "Propagate monotone order bounds [L[s], R[s]] for matching SHORT across positions 0..|LONG|-1
under (FUNCALL MATCH SHORT[s] LONG[j]) (claim_c_audit.md section 3.1, Step 1d). Returns NIL when
the fibre is empty (the construct guard for selection and WHERE), or a vector over LONG's positions
with T where every valid increasing choice keeps j, NIL where none does, and *NONE* otherwise."
  (let* ((k (length short)) (m (length long))
         (left (make-array k :initial-element 0))
         (s 0))
    (dotimes (j m)
      (when (and (< s k) (funcall match (svref short s) (svref long j)))
        (setf (svref left s) j)
        (incf s)))
    (when (= s k)
      (let ((right (if (not every-way)
                       left
                       (let ((rvec (make-array k :initial-element 0)) (rs (1- k)))
                         (loop for j downfrom (1- m) to 0
                               when (and (>= rs 0) (funcall match (svref short rs) (svref long j)))
                                 do (setf (svref rvec rs) j) (decf rs))
                         rvec)))
            (out (make-array m :initial-element nil)))
        (dotimes (j m out)
          (let ((x (svref long j)))
            (dotimes (i k)
              (let ((l (svref left i)) (r (svref right i)))
                (cond ((= l j r) (setf (svref out j) t) (return))
                      ((and (<= l j r) (funcall match (svref short i) x))
                       (setf (svref out j) *none*)))))))))))

(defun kept-positions (short long &optional (every-way t))
  "Fibre of (GATHER long (WHERE (LENGTH long) ...)) for SHORT: NIL when empty, or T/NIL/*NONE* per position."
  (order-fiber short long #'cell= every-way))

(defun iota-vector (n)
  (let ((v (make-array n))) (dotimes (i n v) (setf (svref v i) i))))

(defun select-route (p leaf &optional unnest)
  "(gather xs (where (length xs) (lambda (j) ?keep))) for the sequence leaf XS: ?keep on the
space of the positions of xs, checked forward without alignment."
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
           (let ((slot (hole '?keep :bool)))
             (make-problem
              :label "keep" :space positions :type :bool :owner p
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
                :place (place sub)))))))

(defun determined-problem (space wanted leaves bound &rest keys)
  "The problem for a hole that its requirement determines on some rows of SPACE. WANTED holds the
hole's value on those rows and NONE on the others; LEAVES and BOUND are the context on SPACE."
  (let ((known (map 'simple-vector (lambda (value) (not (none-p value))) wanted)))
    (cond ((notany #'identity known) nil)
          ((every #'identity known)
           (apply #'make-problem :space space :leaves leaves :bound bound :target wanted keys))
          (t (multiple-value-bind (rows back) (subspace space known :name :determined)
               (apply #'make-problem :space rows :leaves (pulled-leaves back leaves)
                      :bound (pulled-leaves back bound) :target (reindex back wanted) keys))))))

(defun probe-determined-alternates (space wanted leaves type)
  "When a determined fibre has >= *MIN-DETERMINED-ROWS* rows (< *MIN-DETERMINED-SHARE* of SPACE),
enumerate size-<=3 collapses on that fibre unless level-1/2 classes or CONSTANT-OFFSET already fit
its target, so FIND-RIVAL still sees local subterm equivalences without posing a full subspace."
  (when (and *search* (search-alternates *search*))
    (let ((known (map 'simple-vector (lambda (value) (not (none-p value))) wanted)))
      (multiple-value-bind (rows back) (subspace space known :name :determined-probe)
        (let* ((sub-target (reindex back wanted))
               (bank (ensure-bank (%make-problem :space rows :type type
                                                 :leaves (pulled-leaves back leaves))))
               (ledger (search-ledger *search*)))
          (enumerate bank 2 ledger 300)
          (unless (or (lookup bank sub-target type)
                      (and *use-decode* (eq type :int)
                           (loop for c across (bank-all bank)
                                 thereis (and (<= (cls-size c) 1) (eq :int (cls-type c))
                                              (constant-offset sub-target (cls-col c))))))
            (enumerate bank 3 ledger 1000)))))))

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
                                       :hole slot :construct (pull-back p (funcall build slot)))))))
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
  (when (and (every #'integerp target)
             (if (eq mode :first)
                 (member 'at *grammar*)
                 (or (member 'fold *grammar*)
                     (and (member 'try *grammar*) (member 'at *grammar*)
                          (member '- *grammar*) (member 'length *grammar*)))))
    (let ((inb-rows '()) (oob-rows '()))
      (dotimes (r (length target))
        (let ((y (svref target r)) (n (svref counts r)))
          (if (and (<= 0 y) (< y n))
              (push r inb-rows)
              (push r oob-rows))))
      (when (and inb-rows
                 (ecase mode
                   (:first (some (lambda (r) (plusp (svref target r))) inb-rows))
                   (:last (some (lambda (r) (< (svref target r) (1- (svref counts r)))) inb-rows))))
        (if (null oob-rows)
            (values t nil)
            (let ((fb (where-empty-fallback-term p xs target counts (nreverse oob-rows))))
              (when (and fb (or (not (eq mode :first)) (member 'try *grammar*)))
                (values t fb))))))))

(defun where-boundary-valid-p (p leaf target counts mode)
  "True when TARGET is a non-trivial :FIRST or :LAST index of (WHERE (LENGTH xs) ...) on P."
  (nth-value 0 (where-boundary-fallback p (car leaf) target counts mode)))

(defun where-index-route (p leaf unnest mode &optional (ways 1))
  "Synthesize first or last matching index of (WHERE (LENGTH xs) (lambda (j) ?keep)) via its
determined prefix/suffix position fibre, deriving any empty-match fallback directly from empty-fibre
rows rather than hardcoding benchmark sentinels (claim_c_audit.md §3.1; claim_c_phase3_4_audit.md S2)."
  (destructuring-bind (xs . column) leaf
    (let* ((target (problem-target p))
           (counts (map 'simple-vector #'length column))
           (depth (problem-depth p))
           (index (bound-var depth :int))
           (slot (hole '?keep :bool))
           (fallback (nth-value 1 (where-boundary-fallback p xs target counts mode)))
           (fb-size (if fallback (term-size fallback) 1))
           (overhead (+ (price 'where) (price 'length) (term-size xs)
                        (if (eq mode :first)
                            (if fallback
                                (+ (price 'try) (price 'at) 1 fb-size)
                                (+ (price 'at) 1))
                            (if (member 'fold *grammar*)
                                (+ (price 'fold) 2 fb-size)
                                (+ (price 'try) (price 'at) (price '-) (price 'length) 2 fb-size))))))
      (flet ((build (keep)
               (let ((w (app 'where (app 'length xs) (lam (list index) keep))))
                 (if (eq mode :first)
                     (if fallback
                         (app 'try (app 'at w (const 0 :int)) fallback)
                         (app 'at w (const 0 :int)))
                     (if (member 'fold *grammar*)
                         (let ((acc (bound-var depth :int))
                               (jv (bound-var (1+ depth) :int)))
                           (app 'fold (or fallback (const 0 :int)) (lam (list acc jv) jv) w))
                         (app 'try (app 'at w (app '- (app 'length w) (const 1 :int)))
                              (or fallback (const -1 :int))))))))
        (sub-route
         :where p overhead
         (lambda ()
           (multiple-value-bind (positions home idx-col) (funcall unnest)
             (let ((wanted (map 'simple-vector
                                (lambda (y n j)
                                  (cond ((or (< y 0) (>= y n)) nil)
                                        ((eq mode :first)
                                         (cond ((< j y) nil) ((= j y) t) (t *none*)))
                                        (t (cond ((> j y) nil) ((= j y) t) (t *none*)))))
                                (reindex home target) (reindex home counts) idx-col)))
               (and (position t wanted) (position nil wanted)
                    (supported-determined-problem
                     positions wanted
                     (cons (cons index idx-col) (pulled-leaves home (problem-leaves p)))
                     (pulled-leaves home (problem-bound p))
                     :label (if (eq mode :first) "where-first, determined" "where-last, determined")
                     :type :bool :depth (1+ depth)
                     :hole slot :construct (pull-back p (build slot)))))))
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

(defun scan-route (p leaf)
  "(scan ?init (lambda (acc x) ?step) xs) for the sequence leaf XS, which is as long as the output
on every row. From its second position on, the accumulator that the step received is observed:
it is the output one position back. So ?step has an exact target on the space of those
positions, with the previous output and the element of xs as two of its leaves. ?init is then
any term of the context that, given to the step with the first element, yields the first output."
  (destructuring-bind (xs . column) leaf
    (let* ((target (problem-target p)) (space (problem-space p)) (n (problem-n p))
           (depth (problem-depth p))
           (acc (bound-var depth (second (problem-type p))))
           (x (bound-var (1+ depth) (second (term-type xs))))
           (step nil) (start nil) (dead nil))
      (labels ((make-step ()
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
                         ;; Empty-fibre guard (claim_c_audit.md §9.4): if two positions share
                         ;; (acc, x) and all outer context variables yet demand distinct outputs,
                         ;; no deterministic scan step exists.
                         (charge (search-ledger *search*) :dependency (* 2 (space-n later)))
                         (when (= 1 (nth-value 1 (dependency step-target
                                                             (mapcar #'cdr (append step-leaves step-bound))
                                                             (space-n later))))
                           (make-problem
                            :label "step" :space later :type (term-type acc) :depth (+ 2 depth)
                            :hole (hole '?step (term-type acc))
                            :construct (pull-back p (app 'scan (hole '?start (term-type acc))
                                                         (lam (list acc x) (hole '?step (term-type acc)))
                                                         xs))
                            :leaves step-leaves
                            :bound step-bound
                            :target step-target)))))))
               (make-start (step-term)
                 ;; on each row with an output, the step applied to the start and the first
                 ;; element must give the first output
                 ;; The requirement on the start is P's requirement with the scan in its hole and
                 ;; the step already filled in. SCAN is strict, so a start with no value on some
                 ;; row gives no sequence there, even on a row whose output is empty.
                 (let ((rows (loop for r below n when (plusp (length (svref target r))) collect r))
                       (slot (hole '?start (term-type acc))))
                   (make-problem
                    :label "start" :space space :leaves (problem-leaves p)
                    :type (term-type acc) :depth depth
                    :bound (problem-bound p)
                    :baseline (column-bits (map 'simple-vector
                                                (lambda (r) (svref (svref target r) 0)) rows)
                                           (term-type acc))
                    :hole slot :rows (requirement-rows p)
                    :requirement (pull-back p (app 'scan slot (lam (list acc x) step-term) xs))))))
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
           (cond (dead :exhausted)
                 ((null step)
                  (setf step (make-step))
                  (cond (step :working) (t (setf dead t) :exhausted)))
                 ((not (problem-solution step))
                  (step-problem step budget)
                  (cond ((and (closed-p step) (not (problem-solution step))) (setf dead t) :exhausted)
                        (t :working)))
                 (t
                  (unless start (setf start (make-start (problem-solution step))))
                  (step-problem start budget)
                  (cond ((problem-solution start)
                         (offer p (app 'scan (problem-solution start)
                                       (lam (list acc x) (problem-solution step)) xs)
                                :evidence (+ (or (problem-evidence step) 0)
                                             (- (problem-baseline start)
                                                (+ 1 (log2 (problem-tries start))))))
                         (setf dead t)
                         :exhausted)
                        ((closed-p start) (setf dead t) :exhausted)
                        (t :working))))))))))

;;; --- the fold row ---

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

(defun fold-route (p leaf)
  "(fold ?init (lambda (acc x) ?step) xs) for the sequence leaf XS. The accumulator is not
observed, so the requirement does not split. Step functions are enumerated by class on a probe
space, with one row for each position of xs and each of a few values of the accumulator, and
each class is run through the fold from each candidate start and compared. The classes are
tested knowledge: two steps that agree on the probe rows are tried once."
  (destructuring-bind (xs . column) leaf
    (let* ((target (problem-target p)) (space (problem-space p)) (n (problem-n p))
           (type (problem-type p)) (depth (problem-depth p))
           (acc (bound-var depth type))
           (x (bound-var (1+ depth) (second (term-type xs)))))
      (sub-route
       :fold p (+ (price 'fold) (term-size xs) 1)   ; and a start, which is one node at least
       (lambda ()
         (let* ((probes (let ((v (make-array n)))
                          (dotimes (r n v)
                            (setf (svref v r)
                                  (coerce (probe-values type (svref target r)
                                                        (loop for (nil . col) in (problem-leaves p)
                                                              collect (svref col r)))
                                          'simple-vector)))))
                (starts (loop for c across (bank-all (ensure-bank p))
                              when (and (= 1 (cls-size c)) (equal type (cls-type c)))
                                collect (cls-term c))))
           (unless (or (null starts) (zerop n) (zerop (length (svref probes 0))))
             (multiple-value-bind (positions home index-column)
                 (explode space (map 'simple-vector #'length column))
               (let ((elements (element-column (reindex home column) index-column))
                     (probes-at-position (reindex home probes)))
                 (multiple-value-bind (grid position probe-index)
                     (explode positions (map 'simple-vector #'length probes-at-position) :name :probe)
                   ;; The requirement has two holes, the start and the step. The step is this
                   ;; problem's hole, filled by a class's term, since the accumulator takes
                   ;; values in a fold that the probe rows do not hold. The start is tried at
                   ;; each term in STARTS: one variant of the requirement for each.
                   (and (plusp (space-n grid))
                        (let* ((slot (hole '?step type)) (init (hole '?init type))
                               (requirement (pull-back p (app 'fold init (lam (list acc x) slot) xs))))
                          (make-problem
                           :label "step" :space grid :type type :depth (+ 2 depth) :owner p
                           :leaves (list* (cons acc (map 'simple-vector #'svref
                                                         (reindex position probes-at-position) probe-index))
                                          (cons x (reindex position elements))
                                          (pulled-leaves position (pulled-leaves home (problem-leaves p))))
                           :hole slot :rows (requirement-rows p) :reader #'reader-by-term
                           :requirement requirement
                           :variants (loop for start in starts
                                           collect (cons start (substitute-term
                                                                requirement (list (cons init start))))))))))))))
       (lambda (sub)
         (offer p (app 'fold (problem-witness sub) (lam (list acc x) (problem-solution sub)) xs)
                :place (place sub)))))))

;;; --- the aggregate row ---

(defun aggregate-functions (element-type result-type)
  "The library functions in scope that take one sequence of ELEMENT-TYPE to RESULT-TYPE."
  (loop for name in *library*
        for op = (find-op name (list (seq-of element-type)) nil)
        when (and op (equal result-type (op-res op)))
          collect name))

(defun aggregate-route (p name count-term count-column &optional unnest (ways 1))
  "(NAME (tabulate COUNT (lambda (i) ?e))): ?e is not observed, so each element class on the
space of COUNT positions is collected, given to the library function NAME, and compared. UNNEST,
when given, is a function that returns that space, its map back and its index column: the routes
for every NAME over one count share one space, and so one bank of element classes (section 7.2,
control). WAYS is how many aggregate routes P has. Each counts the elements it tries, and a fit
is one of WAYS times its place among them."
  (let* ((space (problem-space p))
         (index (bound-var (problem-depth p) :int)))
    (sub-route
     (list :aggregate name) p (+ (price name) (price 'tabulate) (term-size count-term))
     (lambda ()
       (when (and (every #'integerp count-column) (notany #'minusp count-column)
                  (plusp (reduce #'+ count-column)))
         (multiple-value-bind (positions home index-column)
             (if unnest (funcall unnest) (explode space count-column))
           (let ((slot (hole '?e :int)))
             (make-problem
              :label "element" :space positions :type :int :owner p :ways ways
              :leaves (cons (cons index index-column) (pulled-leaves home (problem-leaves p)))
              :depth (1+ (problem-depth p))
              :hole slot :rows (requirement-rows p)
              :reader (reader-under index (position-starts count-column))
              :requirement (pull-back p (app name (app 'tabulate count-term
                                                       (lam (list index) slot)))))))))
     (lambda (sub)
       (offer p (app name (app 'tabulate count-term (lam (list index) (problem-solution sub))))
              :place (place sub))))))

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

(defun injective-place-bindings (places root-vars &optional (cap 4))
  "Injective type-compatible substitutions mapping PLACES ($0, $1, ...) into ROOT-VARS."
  (let ((results '()))
    (labels ((choose (rem chosen acc)
               (when (< (length results) cap)
                 (if (null rem)
                     (push (reverse acc) results)
                     (let ((pl (first rem)))
                       (dolist (rv root-vars)
                         (when (and (not (member rv chosen :test #'eq))
                                    (equal (term-type pl) (term-type rv)))
                           (choose (rest rem) (cons rv chosen) (acons pl rv acc)))))))))
      (choose places '() '())
      (nreverse results))))

(defun parse-reading-entry (entry env-types)
  "Parse ENTRY (term, sexp, (sexp . prior), or (:sexp ... :places ... :type ...)) into a TERM or NIL."
  (cond ((term-p entry) entry)
        ((and (consp entry) (eq :sexp (first entry)))
         (let ((penv (loop for (nm tp) in (getf entry :places) collect (cons nm tp))))
           (ignore-errors (parse-term (getf entry :sexp) (append penv env-types) (getf entry :type)))))
        ((and (consp entry) (realp (cdr entry)))
         (if (term-p (car entry)) (car entry) (ignore-errors (parse-term (car entry) env-types))))
        (t (ignore-errors (parse-term entry env-types)))))

(defun eval-term-on-problem (p term var-cols envs memo ledger)
  "Evaluate TERM on P's space: column-wise via TERM-COLUMN when binder-free, else row-by-row."
  (if (binder-free-p term)
      (multiple-value-bind (col work) (term-column term (problem-space p) var-cols memo)
        (charge ledger :chart (max 1 work))
        col)
      (let ((col (make-array (problem-n p))))
        (loop for env in (or envs (row-environments p)) for r from 0
              do (multiple-value-bind (v w) (run-term term env :fuel 50000)
                   (charge ledger :chart (max 1 w))
                   (setf (svref col r) v)))
        col)))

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

(defun reading-col-ok-p (p term col keep-exact-target)
  (or (non-constant-col-p col)
      (and keep-exact-target (problem-target p) (values-only-p col)
           (equal (term-type term) (problem-type p))
           (col= col (problem-target p)))))

(defun eval-entry-classes (p entry p-vars var-cols env-types root-vars memo envs-box ledger keep-exact)
  (let ((base-tm (parse-reading-entry entry env-types)))
    (unless base-tm (return-from eval-entry-classes nil))
    (let* ((fvars (term-variables base-tm))
           (places (sort (copy-list (remove-if-not #'place-var-p fvars))
                         #'string< :key (lambda (v) (symbol-name (term-head v))))))
      (unless (subsetp (remove-if #'place-var-p fvars) p-vars :test #'eq)
        (return-from eval-entry-classes nil))
      (loop for subst in (injective-place-bindings places root-vars)
            for inst = (if subst (substitute-term base-tm subst) base-tm)
            for envs = (if (binder-free-p inst)
                           nil
                           (or (car envs-box) (setf (car envs-box) (row-environments p))))
            for col = (eval-term-on-problem p inst var-cols envs memo ledger)
            when (reading-col-ok-p p inst col keep-exact)
              collect (%make-cls :col col :type (term-type inst) :size 1d0 :term inst)))))

(defun eval-readings-on (p entries ledger &key keep-exact-target)
  (when entries
    (let* ((cvars (context-variables p))
           (p-vars (mapcar #'car cvars))
           (var-cols (loop for (tm . col) in cvars collect (cons (term-head tm) col)))
           (env-types (loop for (tm) in cvars collect (cons (term-head tm) (term-type tm))))
           (root-vars (mapcar #'car (context-variables (problem-root p))))
           (memo (make-hash-table :test 'eq))
           (envs-box (list nil)))
      (dedup-chart-classes
       (loop for entry in entries
             append (eval-entry-classes p entry p-vars var-cols env-types root-vars
                                        memo envs-box ledger keep-exact-target))))))

(defun expanded-landmark-classes (p home parent-lms ledger)
  "Pull PARENT-LMS back along HOME onto exploded position problem P and enumerate size-3 (< = at)
interactions between P's local position index, sequence leaves, and pulled-back landmarks."
  (let* ((pulled (loop for lm in parent-lms
                       collect (%make-cls :col (reindex home (cls-col lm))
                                          :type (cls-type lm) :size 1d0 :term (cls-term lm))))
         (root-vars (mapcar #'car (context-variables (problem-root p))))
         (idx-lf (find-if (lambda (lf) (and (eq :var (term-kind (car lf)))
                                            (eq :int (term-type (car lf)))
                                            (not (member (car lf) root-vars :test #'eq))))
                          (problem-leaves p)))
         (ops (intersection '(< = at) *grammar*))
         (int-lms (subseq (remove :int pulled :test-not #'eq :key #'cls-type)
                          0 (min 4 (count :int pulled :key #'cls-type)))))
    (unless (and idx-lf ops int-lms) (return-from expanded-landmark-classes pulled))
    (let ((lbank (make-bank (problem-space p) ops :types '(:int :bool))))
      (add-leaf lbank (car idx-lf) (cdr idx-lf))
      (dolist (slf (sequence-leaves p)) (add-leaf lbank (car slf) (cdr slf)))
      (dolist (lm int-lms) (add-leaf lbank (cls-term lm) (cls-col lm)))
      (enumerate lbank 3 ledger (min 50000 (* 40 (max 1 (problem-n p)))))
      (append pulled
              (loop for c across (bank-all lbank)
                    ;; Keep :INT landmark reads such as (AT XS L) for interval fill, while requiring
                    ;; :BOOL predicates on exploded positions to depend on IDX-LF (preventing
                    ;; row-constant landmark-vs-landmark booleans from memorizing <5 training rows).
                    when (and (> (cls-size c) 1)
                              (or (not (eq :bool (cls-type c)))
                                  (member (car idx-lf) (term-variables (cls-term c)) :test #'eq))
                              (non-constant-col-p (cls-col c)))
                      collect (%make-cls :col (cls-col c) :type (cls-type c) :size 1d0 :term (cls-term c)))))))

(defun scalar-landmark-classes (p lms ledger)
  "Evaluate LMS on scalar sequence-bearing problem P and add size-3 (+ -) landmark spans."
  (let* ((base (eval-readings-on p lms ledger :keep-exact-target t))
         (ops (and (eq :int (problem-type p)) (intersection '(+ -) *grammar*)))
         (int-lms (subseq (remove :int base :test-not #'eq :key #'cls-type)
                          0 (min 4 (count :int base :key #'cls-type)))))
    (unless (and ops (cdr int-lms)) (return-from scalar-landmark-classes base))
    (let ((lbank (make-bank (problem-space p) ops :types '(:int))))
      (dolist (lm int-lms) (add-leaf lbank (cls-term lm) (cls-col lm)))
      (enumerate lbank 3 ledger (min 10000 (* 30 (max 1 (problem-n p)))))
      (append base (loop for c across (bank-all lbank)
                         when (and (> (cls-size c) 1) (reading-col-ok-p p (cls-term c) (cls-col c) t))
                           collect (%make-cls :col (cls-col c) :type :int :size 1d0 :term (cls-term c)))))))

(defun reflected-chart-classes (p ledger)
  (let ((table (kernel-chart-readings *kernel*)))
    (when (plusp (hash-table-count table))
      (let ((lms (gethash :landmarks table))
            (local (eval-readings-on p (gethash (semantic-path-chain (problem-path-chain p)) table)
                                     ledger :keep-exact-target t)))
        (dedup-chart-classes
         (append (cond ((and lms (problem-home p) (problem-parent p))
                        (let ((plms (eval-readings-on (problem-parent p) lms ledger)))
                          (and plms (expanded-landmark-classes p (problem-home p) plms ledger))))
                       ((and lms (null (problem-home p)) (sequence-leaves p))
                        (scalar-landmark-classes p lms ledger)))
                 local))))))

(defun chart-triples (items)
  (let ((top (subseq items 0 (min 15 (length items)))) (out '()))
    (loop for (a . r1) on top
          do (loop for (b . r2) on r1
                   do (dolist (c r2) (push (list a b c) out))))
    (nreverse out)))

(defun cheap-chart-classes (bank max-sz)
  (loop for c across (bank-all bank)
        when (and (<= (cls-size c) max-sz) (non-constant-col-p (cls-col c)))
          collect c))

(defun consider-chart-tuple (p classes mode best ledger)
  (let ((cols (mapcar #'cls-col classes)) (n (problem-n p)))
    (multiple-value-bind (groups count) (group-rows cols n)
      (charge ledger :dependency (* 2 n))
      (if (and (or (null best) (< count (third best)))
               (valid-chart-groups-p (problem-target p) cols groups count n mode))
          (list classes groups count)
          best))))

(defun position-element-partners (p ledger)
  "Direct current-index sequence accesses (AT XS V0) on exploded position problem P, offered as
pair/triple partners alongside reflected READINGS (never projected onto alone)."
  (when (and (problem-home p) (member 'at *grammar*))
    (let* ((root-vars (mapcar #'car (context-variables (problem-root p))))
           (idx-lf (find-if (lambda (lf) (and (eq :var (term-kind (car lf)))
                                              (eq :int (term-type (car lf)))
                                              (not (member (car lf) root-vars :test #'eq))))
                            (problem-leaves p))))
      (when idx-lf
        (loop for (xs . xs-pos) in (sequence-leaves p :int)
              for pcol = (pullback-column-for (cdr idx-lf) xs-pos nil)
              when (and pcol (progn (charge ledger :chart (problem-n p)) (non-constant-col-p pcol)))
                collect (%make-cls :col pcol :type :int :size 1d0 :term (app 'at xs (car idx-lf))))))))

(defun non-partner-readings (raw-readings epartners)
  (remove-if (lambda (rc)
               (some (lambda (ep) (and (equal (cls-type rc) (cls-type ep)) (col= (cls-col rc) (cls-col ep))))
                     epartners))
             raw-readings))

(defun determining-chart-level1 (p bank ledger)
  (let* ((raw-readings (reflected-chart-classes p ledger))
         (exact (find-if (lambda (rc) (and (equal (cls-type rc) (problem-type p))
                                           (col= (cls-col rc) (problem-target p))))
                         raw-readings)))
    (when exact (return-from determining-chart-level1 (list :replay exact (max 2 (length raw-readings)))))
    (when raw-readings
      (let* ((epartners (position-element-partners p ledger))
             (readings (non-partner-readings raw-readings epartners))
             (base-cheap1 (if (problem-home p)
                              (remove-if (lambda (c) (seq-type-p (cls-type c))) (cheap-chart-classes bank 1))
                              (cheap-chart-classes bank 1)))
             (cheap1 (append base-cheap1 epartners))
             (tri-pool (dedup-chart-classes (append readings epartners)))
             (best nil))
        (when readings
          (dolist (rc readings) (setf best (consider-chart-tuple p (list rc) :reading best ledger)))
          (loop for (a . rest) on readings
                do (dolist (b (append rest cheap1))
                     (unless (col= (cls-col a) (cls-col b))
                       (setf best (consider-chart-tuple p (list a b) :reading best ledger)))))
          (when (and (null best) (problem-home p) (>= (problem-n p) 16) (cddr tri-pool))
            (dolist (tr (chart-triples tri-pool))
              (setf best (consider-chart-tuple p tr :reading-triple best ledger))))
          best)))))

(defun determining-chart-level2 (p bank ledger)
  (let* ((epartners (position-element-partners p ledger))
         (readings (non-partner-readings (reflected-chart-classes p ledger) epartners))
         (cheap (cheap-chart-classes bank 2))
         (best nil))
    (dolist (a readings)
      (dolist (b cheap)
        (when (and (> (cls-size b) 1) (not (and (problem-home p) (seq-type-p (cls-type b)))))
          (setf best (consider-chart-tuple p (list a b) :reading best ledger)))))
    (dolist (c cheap) (setf best (consider-chart-tuple p (list c) :base best ledger)))
    (loop for (a . rest) on cheap
          do (dolist (b rest) (setf best (consider-chart-tuple p (list a b) :base best ledger))))
    best))

(defun determining-chart (p &optional (level 2))
  "Find the coarsest supported chart (exact reading replay, reflected readings, size-<=2 projection,
or scalar bottleneck Z) that determines P's target at LEVEL."
  (let ((bank (ensure-bank p)) (ledger (search-ledger *search*)))
    (cond ((= level 1) (determining-chart-level1 p bank ledger))
          ((= level 2) (determining-chart-level2 p bank ledger))
          (t (let ((best nil))
               (loop for c across (bank-all bank)
                     when (and (= (round (cls-size c)) level)
                               (member (type-kind (cls-type c)) '(:int :bool :gf))
                               (non-constant-col-p (cls-col c)))
                       do (setf best (consider-chart-tuple p (list c) :bottleneck best ledger)))
               best)))))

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

(defun problem-has-readings-p (p)
  (let ((table (kernel-chart-readings *kernel*)))
    (and (plusp (hash-table-count table))
         (or (gethash (semantic-path-chain (problem-path-chain p)) table)
             (and (gethash :landmarks table)
                  (or (problem-home p) (sequence-leaves p)))))))

(defun chart-route (p)
  "Unified coordinate-chart & sufficient-statistic bottleneck route (:PROJECT). Checks reflected
(KERNEL-CHART-READINGS *KERNEL*) at level 1 without skipping level-2 :BASE projections, and passively
checks scalar bottleneck cuts Z up to *MAX-CHART-SIZE* whenever >= 2:1 & >= 4-row compression holds."
  (let* ((bank (ensure-bank p)) (sub nil)
         (has-readings (problem-has-readings-p p))
         (checked (if has-readings 0 1))
         (lvl1-need (if (and (null (problem-parent p)) *library*) 2 1))
         (max-lvl (if (and *max-chart-size* (> *max-chart-size* 2)
                           (null (problem-parent p)) (>= (problem-n p) 6))
                      *max-chart-size*
                      2)))
    (flet ((leaf-route-of-p () (find :leaf (problem-routes p) :key #'route-name))
           (next-needed () (if (zerop checked) lvl1-need (1+ checked))))
      (make-route
       :name :project
       :cost (lambda ()
               (cond (sub (problem-next-cost sub))
                     ((>= checked max-lvl) most-positive-fixnum)
                     ((>= (bank-done bank) (next-needed)) (problem-n p))
                     (t (let ((leaf (leaf-route-of-p)))
                          (if (and leaf (eq :open (route-status leaf)))
                              (1+ (funcall (route-cost leaf)))
                              (if (<= checked 1) (problem-n p) most-positive-fixnum))))))
       :bound (lambda () (if sub (problem-lower-bound sub) 1))
       :step
       (lambda (budget)
         (cond (sub
                (step-problem sub budget)
                (cond ((problem-solution sub)
                       (offer p (problem-solution sub) :evidence (or (problem-evidence sub) 0))
                       :exhausted)
                      ((closed-p sub) :exhausted)
                      (t :working)))
               ((>= checked max-lvl) :exhausted)
               ((< (bank-done bank) (next-needed)) :exhausted)
               (t
                (incf checked)
                (let ((found (determining-chart p checked)))
                  (cond ((and found (eq :replay (first found)))
                         (offer p (cls-term (second found)) :alternatives (third found))
                         :exhausted)
                        (found
                         (setf sub (apply #'projected-problem p found))
                         (when (eq *use-projection* :alone)
                           (setf (problem-held p) nil (problem-alone p) t)
                           (dolist (other (problem-routes p))
                             (unless (eq :project (route-name other))
                               (setf (route-status other) :exhausted))))
                         :working)
                        ((>= checked max-lvl) :exhausted)
                        (t :working))))))))))

;;; --- Two-boundary leaf-restricted skeletons (claim_c_reflection_plan.md §A.1 #3; claim_c_audit.md §4) ---

(defun check-skeleton-binding (p base-l base-gs subst lengths positions home idx idx-col target-elem
                               p-cols p-memo e-cols e-memo ledger)
  (let* ((l-inst (if subst (substitute-term base-l subst) base-l))
         (l-col (eval-term-on-problem p l-inst p-cols nil p-memo ledger)))
    ;; Guard 1: outer length expression matches target sequence lengths on every row
    (unless (every #'eql l-col lengths) (return-from check-skeleton-binding nil))
    (let* ((npos (space-n positions))
           (elem-type (second (problem-type p)))
           (pos-stub (%make-problem :space positions))
           (g-insts (loop for g in base-gs collect (if subst (substitute-term g subst) g)))
           (g-cols (loop for gi in g-insts
                         collect (eval-term-on-problem pos-stub gi e-cols nil e-memo ledger))))
      (unless (every #'values-only-p g-cols) (return-from check-skeleton-binding nil))
      (multiple-value-bind (groups count) (group-rows g-cols npos)
        (charge ledger :dependency (* 2 npos))
        ;; Guard 2: Audit §4 Rule — pose restricted child problem iff DEPENDENCY = 1 (and >= 2:1
        ;; group compression holds when L is matching-length; claim_c_audit.md §4).
        (unless (and (or (> (term-size base-l) 2.1d0) (<= (* 2 count) npos))
                     (= 1 (nth-value 1 (dependency target-elem g-cols npos))))
          (return-from check-skeleton-binding nil))
        (let* ((g-cls (loop for gi in g-insts for gc in g-cols
                            collect (%make-cls :col gc :type (term-type gi) :size 1d0 :term gi)))
               (stub (%make-problem :label "skeleton-elem" :space positions
                                    :leaves (cons (cons idx idx-col) (pulled-leaves home (problem-leaves p)))
                                    :bound (pulled-leaves home (problem-bound p))
                                    :type elem-type :depth (1+ (problem-depth p))
                                    :hole (hole '?e elem-type)
                                    :requirement (app '= (hole '?e elem-type) (wanted elem-type))
                                    :target target-elem))
               (sub (projected-problem stub g-cls groups count)))
          (setf (problem-baseline sub) (max (problem-baseline sub) (column-bits target-elem elem-type)))
          (cons l-inst sub))))))

(defun instantiate-skeleton-on (p skel lengths positions home idx idx-col target-elem ledger)
  "Check Guard 1 (outer length match) and Guard 2 (inner basis DEPENDENCY = 1) for SKEL on P.
Returns a list of (L-TERM . SUBPROBLEM) entries that pass both guards; allocates 0 banks otherwise."
  (let* ((p-cvars (context-variables p))
         (p-env (loop for (tm) in p-cvars collect (cons (term-head tm) (term-type tm))))
         (p-cols (loop for (tm . col) in p-cvars collect (cons (term-head tm) col)))
         (place-specs (getf skel :places))
         (full-env (append (loop for (nm tp) in place-specs collect (cons nm tp)) p-env))
         (place-vars (loop for (nm tp) in place-specs collect (var nm tp)))
         (base-l (ignore-errors (parse-term (getf skel :len) full-env :int)))
         (e-env (acons (term-head idx) :int full-env))
         (base-gs (and base-l
                       (loop for gsexp in (getf skel :leaves) for gtp in (getf skel :leaf-types)
                             for gtm = (ignore-errors (parse-term gsexp e-env gtp))
                             unless gtm return nil collect gtm))))
    (unless (and base-l base-gs) (return-from instantiate-skeleton-on nil))
    (let ((p-memo (make-hash-table :test 'eq))
          (e-cols (acons (term-head idx) idx-col
                         (loop for (tm . col) in p-cvars collect (cons (term-head tm) (reindex home col)))))
          (e-memo (make-hash-table :test 'eq)))
      (loop for subst in (injective-place-bindings place-vars (mapcar #'car p-cvars))
            for hit = (check-skeleton-binding p base-l base-gs subst lengths positions home idx idx-col
                                              target-elem p-cols p-memo e-cols e-memo ledger)
            when hit collect hit))))

(defun learned-skeleton-route (p)
  "Guarded two-boundary (L(X), G(X)) route for root sequence problems (Suite C1, Phase 3 Module 3C)."
  (let* ((main-bank (ensure-bank p)) (target (problem-target p)) (space (problem-space p))
         (lengths (map 'simple-vector #'length target))
         (idx (bound-var (problem-depth p) :int))
         (checked nil) (active '()))
    (flet ((leaf-r () (find :leaf (problem-routes p) :key #'route-name))
           (ready-p () (or (null *library*) (>= (bank-done main-bank) 4))))
      (make-route
       :name :skeleton
       :cost (lambda ()
               (cond ((not (ready-p))
                      (let ((lr (leaf-r)))
                        (if (and lr (eq :open (route-status lr)))
                            (1+ (funcall (route-cost lr)))
                            (problem-n p))))
                     ((not checked) (problem-n p))
                     (active (reduce #'min active :key (lambda (pair) (problem-next-cost (cdr pair)))))
                     (t most-positive-fixnum)))
       :bound (lambda ()
                (if active
                    (+ (price 'tabulate) 1
                       (reduce #'min active :key (lambda (pair)
                                                   (+ (term-size (car pair))
                                                      (problem-lower-bound (cdr pair))))))
                    (+ (price 'tabulate) 2)))
       :step
       (lambda (budget)
         (cond ((zerop (reduce #'+ lengths)) :exhausted)
               ((not (ready-p)) :working)
               (t
                (unless checked
                  (setf checked t)
                  (multiple-value-bind (positions home idx-col) (explode space lengths :name :positions)
                    (let ((telem (element-column (reindex home target) idx-col))
                          (ledger (search-ledger *search*)))
                      (dolist (skel (kernel-learned-skeletons *kernel*))
                        (when (equal (second (problem-type p)) (or (getf skel :elem-type) :int))
                          (setf active (append active (instantiate-skeleton-on
                                                       p skel lengths positions home idx idx-col telem ledger))))))))
                (if (null active)
                    :exhausted
                    (let* ((pick (first (sort (copy-list active) #'<
                                              :key (lambda (pair) (problem-next-cost (cdr pair))))))
                           (sub (cdr pick)))
                      (step-problem sub budget)
                      (cond ((problem-solution sub)
                             (offer p (app 'tabulate (car pick) (lam (list idx) (problem-solution sub)))
                                    :alternatives (* (max 1 (length (kernel-learned-skeletons *kernel*)))
                                                     (max 1 (place sub))))
                             (setf active (remove pick active :test #'eq))
                             (if (and active (active-p p)) :working :exhausted))
                            ((closed-p sub)
                             (setf active (remove pick active :test #'eq))
                             (if active :working :exhausted))
                            (t :working)))))))))))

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

(defun match-prefix-entries (qs wpre u-pre from-u kcls new-k-p target n ledger hits)
  (dolist (entry (gethash (col-hash wpre) u-pre) hits)
    (let ((ucls (cdr entry)))
      (when (and (or new-k-p (>= (cls-id ucls) from-u)) (col= (car entry) wpre))
        (let ((cand (verify-clique-pair (qsolver-op qs) (qsolver-pos qs) ucls kcls target n ledger)))
          (when cand (push cand hits)))))))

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
                       (and wcol
                            (or (eq :exact (qsolver-kind qs)) (not (zero-vec-col-p wcol)))
                            wcol))))))))

(defun join-clique-qsolver (qs u-bank u-pre from-u k-bank from-k wpre-cache target t-lens n ledger stop-at hits)
  (dotimes (j (bank-size k-bank) hits)
    (when (>= (ledger-total ledger) stop-at) (return hits))
    (let* ((kcls (aref (bank-all k-bank) j))
           (new-k-p (>= j from-k))
           (wcol (cached-qsolver-col qs kcls wpre-cache target t-lens n ledger)))
      (when wcol
        (if (eq :exact (qsolver-kind qs))
            (let ((ucls (lookup u-bank wcol (seq-of :int))))
              (when (and ucls (or new-k-p (>= (cls-id ucls) from-u)))
                (let ((cand (verify-clique-pair (qsolver-op qs) (qsolver-pos qs) ucls kcls target n ledger)))
                  (when cand (push cand hits)))))
            (setf hits (match-prefix-entries qs wcol u-pre from-u kcls new-k-p target n ledger hits)))))))

(defun clique-route (p)
  "Cut two sequence parameters into isolated 1-parameter banks B({p0}), B({p1}) and join across
exploded-table quotient solvers once P's coupled bank finishes small sizes."
  (let* ((main-bank (ensure-bank p)) (space (problem-space p)) (n (problem-n p))
         (target (problem-target p)) (t-lens (map 'simple-vector #'length target))
         (leaves (problem-leaves p))
         (b0 nil) (b1 nil) (pre0 (make-hash-table)) (pre1 (make-hash-table))
         (wpre-cache (make-hash-table :test 'equal))
         (idx0 0) (idx1 0) (sz 1) (max-sz 5))
    (labels ((leaf-r () (find :leaf (problem-routes p) :key #'route-name))
             (ready-p ()
               (let ((lr (leaf-r)))
                 (or (null lr) (eq :exhausted (route-status lr))
                     (and (or (>= (bank-done main-bank) 4)
                              (and (>= (bank-done main-bank) 3) (> (problem-spent p) 6000000)))
                          (> (funcall (route-cost lr)) 2000000)
                          (or (< sz 4) (> (problem-spent p) 15000000))))))
             (index-pre (bank from table)
               (loop for i from from below (bank-size bank)
                     for cls = (aref (bank-all bank) i)
                     when (and (equal (seq-of :int) (cls-type cls)) (not (zero-vec-col-p (cls-col cls))))
                       do (let ((pre (prefix-trunc-col (cls-col cls) t-lens)))
                            (when pre (push (cons pre cls) (gethash (col-hash pre) table)))))
               (bank-size bank)))
      (make-route
       :name :law
       :cost (lambda ()
               (cond ((> sz max-sz) most-positive-fixnum)
                     ((ready-p) (* n (expt 15 (min 4 sz))))
                     (t (1+ (funcall (route-cost (leaf-r)))))))
       :bound (lambda () (if (> sz max-sz) most-positive-fixnum (+ 1 (* 2 (max 2 sz)))))
       :step
       (lambda (budget)
         (let* ((ledger (search-ledger *search*))
                (start (ledger-total ledger))
                (stop-at (+ start budget))
                (qsolvers (remove-if-not (lambda (qs) (equal (qsolver-res-type qs) (seq-of :int)))
                                         (scope-qsolvers))))
           (cond ((or (null qsolvers) (<= budget 0) (> sz max-sz) (not (active-p p))) :exhausted)
                 ((not (ready-p)) :working)
                 (t
                  (unless b0
                    (let ((skip (lambda (op size)
                                  (and (> size max-sz) (not (equal (op-res op) (seq-of :int)))))))
                      (setf b0 (make-clique-bank space (first leaves) skip)
                            b1 (make-clique-bank space (second leaves) skip))))
                  (incf sz)
                  (let ((ebud (if (< sz 5) budget (max 0 (- budget (min 2000000 (floor budget 8)))))))
                    (enumerate b0 sz ledger (floor ebud 2))
                    (enumerate b1 sz ledger (- ebud (floor ebud 2))))
                  (let ((prev0 idx0) (prev1 idx1) (hits '()))
                    (setf idx0 (index-pre b0 idx0 pre0)
                          idx1 (index-pre b1 idx1 pre1))
                    (dolist (qs qsolvers)
                      (when (and (< (ledger-total ledger) stop-at)
                                 (or (zerop (qsolver-pos qs))
                                     (not (find (qsolver-op qs) qsolvers
                                                :key (lambda (q) (and (zerop (qsolver-pos q)) (qsolver-op q)))))))
                        (setf hits (join-clique-qsolver qs b0 pre0 prev0 b1 prev1 wpre-cache target t-lens n ledger stop-at hits)
                              hits (join-clique-qsolver qs b1 pre1 prev1 b0 prev0 wpre-cache target t-lens n ledger stop-at hits))))
                    (cond (hits
                           (setf hits (sort (remove-duplicates hits :test #'eq :key #'car)
                                            (lambda (a b)
                                              (let ((sa (term-size (car a))) (sb (term-size (car b))))
                                                (if (= sa sb) (< (cdr a) (cdr b)) (< sa sb))))))
                           (let* ((best-hit (first hits))
                                  (best (car best-hit)) (min-s (term-size best))
                                  (lr (leaf-r))
                                  (fit-s (if lr (max 5d0 (float (funcall (route-bound lr)) 1d0)) 5d0)))
                             (when (search-alternates *search*)
                               (dolist (alt-hit (rest hits))
                                 (when (= (term-size (car alt-hit)) min-s)
                                   (pushnew (car alt-hit) (gethash best (search-alternates *search*))))))
                             (offer p best :alternatives (* (max 1 (length qsolvers)) (cdr best-hit))
                                           :size fit-s)
                             :exhausted))
                          ((> sz max-sz) :exhausted)
                          (t :working)))))))))))

;;; --- which routes apply, and the scheduler ---

(defun sequence-leaves (p &optional element-type)
  (remove-if-not (lambda (leaf)
                   (let ((type (term-type (car leaf))))
                     (and (seq-type-p type)
                          (or (null element-type) (equal element-type (second type)))
                          (values-only-p (cdr leaf)))))
                 (problem-leaves p)))

(defun add-root-reorient-routes (p type target add-fn)
  (when (and target (values-only-p target) (null (problem-parent p)) *library* (equal type (seq-of :int)))
    (when *use-dual-charts* (funcall add-fn (dual-chart-route p)))
    (when (and *use-clique-cuts* (= 2 (length (problem-leaves p)))
               (every (lambda (l) (equal (term-type (car l)) (seq-of :int))) (problem-leaves p)))
      (funcall add-fn (clique-route p)))))

(defun add-sequence-routes (p type target add-fn)
  (when (and (kernel-learned-skeletons *kernel*) (zerop (problem-depth p)) (member 'tabulate *grammar*))
    (funcall add-fn (learned-skeleton-route p)))
  (funcall add-fn (tabulate-route p))
  (when *use-scan*
    (dolist (leaf (sequence-leaves p))
      (when (and (every (lambda (y s) (= (length y) (length s))) target (cdr leaf))
                 (some (lambda (y) (> (length y) 1)) target))
        (funcall add-fn (scan-route p leaf)))))
  ;; selection: guard and determined column from ORDER-FIBER
  (dolist (leaf (sequence-leaves p (second type)))
    (let ((kept (map 'simple-vector (lambda (y s) (kept-positions y s *use-determined*))
                     target (cdr leaf))))
      (when (every #'identity kept)
        (let* ((made nil)
               (lengths (map 'simple-vector #'length (cdr leaf)))
               (unnest (lambda ()
                         (values-list
                          (or made
                              (setf made (multiple-value-list
                                          (explode (problem-space p) lengths
                                                   :name :input-positions))))))))
          (when (and *use-alignment* (equal (second type) :int))
            (funcall add-fn (aligned-route p leaf unnest (and *use-determined* kept))))
          (funcall add-fn (select-route p leaf unnest))))))
  ;; where: guard and exact target from ORDER-FIBER under EQL
  (when (equal type (seq-of :int))
    (dolist (leaf (sequence-leaves p))
      (let ((kept (map 'simple-vector
                       (lambda (y s)
                         (and (every #'integerp y)
                              (order-fiber y (iota-vector (length s)) #'eql nil)))
                       target (cdr leaf))))
        (when (every #'identity kept)
          (funcall add-fn (where-route p leaf kept)))))))

(defun add-scalar-routes (p type target add-fn)
  (dolist (leaf (sequence-leaves p))
    (funcall add-fn (fold-route p leaf)))
  (when (eq type :int)
    ;; one space of positions for each sequence leaf, shared across aggregate & where-index
    (let ((unnests
            (loop for leaf in (sequence-leaves p)
                  collect (let ((counts (map 'simple-vector #'length (cdr leaf))) (made nil))
                            (list leaf counts
                                  (lambda ()
                                    (values-list
                                     (or made
                                         (setf made (multiple-value-list
                                                     (explode (problem-space p) counts
                                                              :name :element-positions)))))))))))
      (when (and (>= (problem-n p) 6)
                 (or (zerop (problem-depth p))
                     (and (<= (problem-n p) 64) (problem-parent p)
                          (eq 'at (first (problem-step-tag p))))))
        (let ((w-entries
                (loop for (leaf counts unnest) in unnests
                      append (loop for mode in '(:first :last)
                                   when (where-boundary-valid-p p leaf target counts mode)
                                     collect (list leaf unnest mode)))))
          (dolist (entry w-entries)
            (funcall add-fn (where-index-route p (first entry) (second entry) (third entry)
                                               (length w-entries))))))
      (let ((names (aggregate-functions :int type)))
        (dolist (name names)
          (loop for (leaf counts unnest) in unnests
                do (funcall add-fn (aggregate-route p name (app 'length (car leaf)) counts unnest
                                                    (* (length names) (length unnests))))))))))

(defun make-routes (p)
  "The routes for P: a short fixed list keyed on the type of the hole, using CONSTRUCT-FIBER and
ORDER-FIBER both to guard constructs and to supply their determined wanted columns
(claim_c_audit.md section 3.1, Step 1b-1d)."
  (let ((type (problem-type p)) (target (problem-target p))
        (tdepth (problem-tree-depth p))
        (routes (list (leaf-route p (search-ledger *search*)))))
    (flet ((add (route) (setf routes (append routes (list route)))))
      (when (and *use-projection* target (not (problem-projected p)) (< tdepth 5) (values-only-p target))
        (add (chart-route p)))
      (when (and *use-laws* target (< tdepth 5) (values-only-p target))
        (add (law-route p)))
      (add-root-reorient-routes p type target #'add)
      (when (and *use-index* target (< tdepth 4) (values-only-p target))
        (dolist (leaf (sequence-leaves p type))
          (multiple-value-bind (nonempty wanted) (index-fiber (problem-space p) target (cdr leaf))
            (when nonempty (add (index-route p leaf wanted))))))
      (when (and target (values-only-p target) (< (problem-depth p) 2) (< tdepth 5))
        (cond ((seq-type-p type) (add-sequence-routes p type target #'add))
              ((eq :tuple (type-kind type)) (add (tuple-route p)))
              (t (add-scalar-routes p type target #'add)))))
    routes))

(defun open-routes (p) (remove :exhausted (problem-routes p) :key #'route-status))

(defun live-routes (p)
  "The routes of P that may be stepped next. With nothing held: every open route. While a term
is held: the open routes that could still find a smaller one. They stay live until confirming
the held term has cost as much as finding it. For a term held under the size-order rule there is
one more condition, and it has no such limit: the leaf route must have ruled out every smaller
term. While it has not, all the routes that could find a smaller term stay live, so that the
cheapest of them is still tried first. When none of those is left, a route that has a part of the
held term's own level to compare is live (*COMPARE-OWN-LEVEL*)."
  (let ((open (open-routes p)) (held (problem-held p)))
    (if (null held)
        open
        (let ((rivals (remove-if-not (lambda (r) (< (funcall (route-bound r)) (rule-size held)))
                                     open)))
          (or (cond ((< (problem-spent p) (problem-confirm-limit p)) rivals)
                    ((and (fit-strict held) (find :leaf rivals :key #'route-name)) rivals)
                    (t '()))
              (remove-if-not #'funcall open :key #'route-own))))))

(defun smaller-terms-ruled-out-p (p held)
  "True when P's leaf route has enumerated every size below that of the term HELD. It has not
when it stopped first at the largest size a bank enumerates, or at the bound on stored classes."
  (let ((leaf (find :leaf (problem-routes p) :key #'route-name)))
    (or (null leaf) (>= (funcall (route-bound leaf)) (rule-size held)))))

(defun settle (p)
  "Close P if no route is left that could change its answer: accept the held term, or mark P
exhausted. A term held under the size-order rule is accepted only if every smaller term was in
fact ruled out. If the leaf route stopped short of that, the term stays held and P ends without
an answer: a conditional of 22 nodes was once accepted here after terms up to 12 nodes had been
ruled out, and it was wrong on 92 of 200 held-out inputs."
  (when (and (problem-routes p) (not (closed-p p)) (null (live-routes p)))
    (let ((held (problem-held p)))
      (cond ((null held) (setf (problem-exhausted p) t))
            ((and (fit-strict held) (not (smaller-terms-ruled-out-p p held)))
             (setf (problem-exhausted p) t))
            (t (let ((cut (remove-if-not (lambda (r) (< (funcall (route-bound r)) (rule-size held)))
                                         (open-routes p))))
                 (when cut
                   (push (format nil "~a: ~a was accepted before every smaller term was ruled out (~{~a~^, ~})"
                                 (problem-label p) (fit-term held)
                                 (mapcar (lambda (r) (format nil "~(~a~) reached size ~d" (route-name r)
                                                             (nodes (1- (funcall (route-bound r))))))
                                         cut))
                         (search-notes *search*))))
               (finalize p))))))

(defun confirming-under-policy-p (p)
  "True while P holds a non-strict fit awaiting confirmation under an active route policy."
  (and (plusp (hash-table-count (kernel-route-policy *kernel*)))
       (problem-held p) (not (fit-strict (problem-held p)))
       (< (problem-spent p) (problem-confirm-limit p))))

(defun effective-route-cost (p r)
  "Predicted step cost of route R on P, scaled by (KERNEL-ROUTE-POLICY *KERNEL*) deferral multipliers
during open search and relaxed to at most 2x during confirmation so genuine :FOLD/:SELECT tasks are
never locked out behind large spurious fits (docs/claim_c_audit.md section 6 Steps 2 & 4)."
  (let ((raw (funcall (route-cost r)))
        (policy (kernel-route-policy *kernel*)))
    (if (or (zerop (hash-table-count policy)) (>= raw (floor most-positive-fixnum 64)))
        raw
        (let* ((rkey (if (consp (route-name r)) (first (route-name r)) (route-name r)))
               (mult (gethash (cons (semantic-path-chain (problem-path-chain p)) rkey) policy)))
          (if (null mult)
              raw
              (* raw (if (confirming-under-policy-p p) (min 2 mult) mult)))))))

(defun problem-next-cost (p)
  "The predicted cost of the cheapest next step anywhere under P."
  (cond ((null (problem-routes p)) (problem-n p))
        ((closed-p p) most-positive-fixnum)
        (t (let ((live (live-routes p)))
             (cond ((null live) 1)
                   ((confirming-under-policy-p p)
                    (min (reduce #'min (mapcar (lambda (r) (effective-route-cost p r)) live))
                         (max (problem-n p) (- (problem-confirm-limit p) (problem-spent p)))))
                   (t (reduce #'min (mapcar (lambda (r) (effective-route-cost p r)) live))))))))

(defun step-problem (p budget)
  "Take the one step under P that is predicted to be cheapest, within BUDGET. The first step
also makes P's routes, and what that costs is part of the step."
  (let ((before (ledger-total (search-ledger *search*))) (held (problem-held p))
        (sol (problem-solution p)) (classes (search-classes *search*)) (*stepping* p))
    (unless (problem-routes p) (setf (problem-routes p) (make-routes p)))
    (settle p)
    ;; a problem that the making of its routes closed has no step: its work is a row all the same
    (when (and *record* (closed-p p) (> (ledger-total (search-ledger *search*)) before))
      (record-step p nil nil (- (ledger-total (search-ledger *search*)) before) (- (search-classes *search*) classes) t))
    (unless (closed-p p)
      (let* ((route (first (sort (copy-list (live-routes p)) #'<
                                 :key (lambda (r) (effective-route-cost p r)))))
             (step-budget
               (if (and (confirming-under-policy-p p) (not (funcall (route-own route))))
                   (min budget (max (problem-n p) (- (problem-confirm-limit p) (problem-spent p))))
                   budget))
             ;; Record the route's intrinsic unscaled prediction in *RECORD* so multi-pass
             ;; REFLECT-POLICY calibration never compounds its own multipliers (Defect M5).
             (raw-predicted (and *record* (funcall (route-cost route))))
             (predicted (and *trace-steps* (effective-route-cost p route)))
             (status (funcall (route-step route) step-budget)))
        (when *record*
          (record-step p route raw-predicted (- (ledger-total (search-ledger *search*)) before)
                       (- (search-classes *search*) classes) (eq status :exhausted)))
        (when *trace-steps*
          (format t "~&step ~a/~(~a~): predicted ~:d, spent ~:d, total ~:d~@[, holds ~a~]~%"
                  (problem-label p) (route-name route) predicted (- (ledger-total (search-ledger *search*)) before)
                  (ledger-total (search-ledger *search*)) (held-term p)))
        (incf (problem-spent p) (max 1 (- (ledger-total (search-ledger *search*)) before)))
        ;; A term that came to be held in this step was found by the work of this step too. The
        ;; limit that OFFER set did not count it, so a step that cost more than all the steps
        ;; before it left no confirmation at all: the term was accepted at once, with routes
        ;; that could still find a smaller one cut off.
        (when (and (problem-held p) (not (eq held (problem-held p))))
          (setf (problem-winner p) route)
          (set-confirm-limit p))
        (when (and (problem-solution p) (not (eq sol (problem-solution p))))
          (setf (problem-winner p) route))
        (when (eq status :exhausted) (setf (route-status route) :exhausted))
        (settle p)))))

(defun advance (p budget)
  "Spend up to BUDGET on P, one cheapest step at a time, in the search in hand (*SEARCH*).
Returns P's solution, or nil. P can be advanced again in the same search."
  (let* ((ledger (search-ledger *search*)) (start (ledger-total ledger)))
    (loop
      (when (closed-p p) (return (problem-solution p)))
      (let ((left (- budget (- (ledger-total ledger) start))))
        (when (<= left 0) (return nil))
        (step-problem p left)))))
