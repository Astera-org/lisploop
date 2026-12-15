# Using a requirement to divide a search

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [The value can move even if the rule examines it](#the-value-can-move-even-if-the-rule-examines-it)
- [How one more prefix can starve an entire search](#how-one-more-prefix-can-starve-an-entire-search)

## The value can move even if the rule examines it

A maximum can inspect numbers, so a proof that its body commutes with
arbitrary relabelling is too strong. There is a weaker property. Every
successful answer can be **one of the supplied elements**. For example,
a comparison of two products could decide which input to return. The
products need no such restriction.

For a fold whose start and update are unknown, ask whether each observed
answer occurs in some variable on its row, at the correct type. A match
proposes a grammar for both expressions. Otherwise retain the earlier
guarded search. Keep the bank open and pay for distinguishing three
alternatives. The observation is fallible. The restriction within the
proposed grammar has a separate justification.

1. Mark the output type as opaque. Match an operation's polymorphic result
   against that demand, then carry the marks back through its argument
   types. Substituting the actual type must give the same concrete instance.
2. A marked variable can supply an answer. A literal cannot. An `if`
   propagates the demand to its two alternatives, `try` to both operands,
   `at` to elements of the sequence. A projection marks just the requested
   field. Arithmetic can occur in an index or a guard, whose types stay
   concrete. A learned read or rearrangement can propagate the mark if
   [the uniform proof](../../v2/uniform.lisp) succeeds for that definition.
3. Induct on a successful execution. Marked parts of a result come from
   marked parts of a child, ending in a variable. The induction also
   applies from an initial state to each subsequent state. A rearrangement
   can carry the origin of elements, without preserving the identity of
   an entire vector. A failed calculation proves nothing about origin.

[An independent parser](selection-check.lisp)
followed value operands in 5,631 small expressions under two prices. It
agreed on each admission and on the count at every bound. Of 987 admitted
terms on four inputs each, 2,919 returned a value of the required origin
and 1,029 faulted. The tests include a learned reader, a learned
rearrangement, an arithmetic library entry and a restriction that misses
a constant even though the unrestricted grammar can return it.
[Detailed counts](results/requirements/selection/check.tsv)

### Which part of the change helped?

[Fresh tasks](make-select.py) use computed comparisons,
both signs and two candidate values at each transition. Thirty-two rules
start at the first item, 32 at the second and 32 can use the length in
the comparison. The last 32 start at zero. On those tasks every supplied
sequence includes zero and an unobserved sequence can omit it. Check each
candidate on 96 more inputs and 96 longer inputs. As above, the two
columns of counts include accepted programs only.

| Hidden final value, 128 tasks at 5M | Checked | Wrong | Paid, M | Ambiguous |
|---|---:|---:|---:|---:|
| Guarded | 11 | 41 | 471.2 | 0 |
| Open a joint search on the observation alone | 10 | 41 | 472.9 | 0 |
| Same, restrict update to local arguments | 10 | 41 | 473.3 | 0 |
| Preserve origins, full environment | 37 | 30 | 294.5 | 48 |
| Preserve origins, local arguments | 34 | 31 | 180.0 | 49 |

Exposing the entire trajectory led to 53 / 16 in **every** arm.
[Breakdown by block and matched changes](results/requirements/selection/totals.tsv)
shows 32 gains and six losses for the full environment. Five losses
are in the shifted block. Both origin restrictions got **zero** checked
answers there. Both solved the previously missed
[maxima](results/requirements/selection/branches.tsv)
with the first element as a start, before buying a counterexample. Their
answers passed all 1,776 signed questions per task. The corresponding
unrestricted joint controls failed with 20M.

### Let the observation be refuted

Give each of the 128 tasks another 64 oracle examples, distinct from both
the demonstrations and scoring samples. Allow 10M cells across at most
eight rounds. Report checked / wrong only for programs accepted by the
solver that also passed the entire oracle. Every acquired answer can
affect the test of origin on the next search. A disagreement with a rival
can be just as useful as one with the proposed answer.

| Solver | Ask once | Sequential | Counterexamples | Extra rows, sequential / counterexamples | Total cost, M, sequential / counterexamples |
|---|---:|---:|---:|---:|---:|
| Guarded | 12 / 2 | 14 / 2 | 17 / 5 | 160 / 56 | 1,076.3 / 1,118.4 |
| Preserve origins, local | 34 / 2 | 38 / 2 | 64 / 4 | 362 / 101 | 616.3 / 641.1 |
| Preserve origins, full | 38 / 2 | 44 / 2 | 67 / 4 | 317 / 93 | 752.7 / 746.4 |

In the shifted block the full search acquired a contradiction to the
observation on 17 of 32 tasks and recovered nine answers. The local
search did so on 18 and recovered eleven. Sequential acquisition recovered
none with either restriction. On
[task 2](results/requirements/selection-feedback/trials/1.tsv)
the local method's first proposal passed 63 oracle questions. Disclosing
the one disagreement led to an answer passing all 192 scoring questions.
The first seven sequential examples failed to resolve this error. Even
after asking for counterexamples, four accepted proposals per selection
policy failed further tests. [All charges and outcomes](results/requirements/selection-feedback/summary.tsv)

### Check what counted as a public success

The [public comparison](results/requirements/selection/service.tsv)
contains 2,974 visits including both library settings. At 3M, full selection
went from 993 / 39 to 1,000 / 39, saving 14.3M cells over all visits and
5.9M on common checked solves. No checked answer was lost. It corrected
`ec116` and introduced a wrong answer on `1d-fill-42`. The local variant
also reached 1,000 / 39 with an error on `1d-mirror-17` instead. Opening
a joint search on every eligible fold gave 992 / 41. All seven gains in
each selection arm were in the cold condition.

There are fewer independent successes than identifiers. The two arms
share six of their seven gains. `c078` and `c104` both ask for a singleton
maximum. They also share an error. Each fitted program seeds the fold
with the enclosing output position, which is zero. Each passes the
original nonnegative checks and fails 62 of 1,302 additional signed
sequences, starting with `(-2)`. Treat this as a failure to extend to
signed inputs. All the other gains passed the
[extra checks](results/requirements/selection-gains.tsv),
including unequal and empty sequences for the two-input minimum.
Several programs have a needless fold whose update returns the state.
The useful expression was found by searching the start. These findings
motivate separating the variables of the original task from those of a
derived subproblem, and making the same search available directly.

### Which variable supplied the element?

Simply seeing a value in scope allows a local position to masquerade as an
element. For a more selective proposal, follow the *variable*, through
renaming, back to the parameters of the original task. An update can return
the incoming state and, when iterating over such a sequence parameter, its
current element. Local positions remain usable for indexing and for tests.
This only restricts paths producing the answer inside the proposed grammar.

On the [same visits](results/requirements/origin/service.tsv)
this change (`root`) found eight more checked answers than the guarded
control, lost none and saved 17.51M cells. It also exchanged the same pair
of errors as `source-full`. The two singleton maxima now start with
`(at x0 v0)`, where `v0` is the output position. The additional
[signed tests](results/requirements/origin-gains.tsv)
all pass for these programs.

The eighth gain, `ec067` with a library, is instructive. A program that
counts ones in this sample actually counts elements below two. It applies
decrement twice before filtering negatives. It fails on `[0]` and got
360/1,361 ordinary and 0/1,302 signed extension rows. The trace route
returned no candidate here. Changing the cost of an unsuccessful route
can change which answer wins elsewhere in the same search.

The same experiment offered the selecting grammar as a separate route
for ordinary expressions too, including determined calls under a binder.
Its best result was 981 / 47, gaining 16 and losing 28 checked answers
relative to 993 / 39. Using only that addition with the previous guarded
folds got 975 / 47. This is a warning about making a new capability
available everywhere. A cheap first fit can curtail rival search and also
change the schedule of its siblings.

### What did a *successful* call fail to distinguish?

A failed execution constrains a product of candidate sets. A successful
one can leave a whole class of programs equally compatible with the calls
it made. Revisit that product, requiring each component to give the same
answer on **every** observed call, including failures inside a recovered
branch. Ask for distinct, equally cheap completions of each component.
Offer a bounded number to the ordinary rival check. The candidate must
still pass full evaluation. Different internal traces leading to the same
answer and simultaneous changes to several components can escape this
check.

An [independent enumeration](results/requirements/positive.tsv)
compared these classes on 14 contexts at two prices. It used 14,185
assignments with 884 distinct outputs summed over the contexts. Of 1,538
component groups, 53 were untouched. Across 10,064 distinct queries the
checker examined 113,810 memberships and retained 2,458. There were 460
ambiguous classes. In the solver the extra search is subject to the
confirmation ratio, the remaining half-step allowance and the enclosing
budget. An interrupted review cannot certify uniqueness.

To make the failure mode visible, use the same 32 arithmetic tests to
choose between the tested values, two other scalars, two sequences,
two sequence elements or two shifted values. Only the last block can
require new numbers. Each task has 16 examples and two independent
96-row checks. Each search gets 1.25M cells. These are
[160 new tasks](results/requirements/rival-direct/totals.tsv)
for the direct-search prototype. They were used in developing the review
step.

| Search | Checked | Wrong | Underdetermined | Paid M |
|---|---:|---:|---:|---:|
| Guarded | 79 | 26 | 48 | 50.61 |
| Root origin in folds | 79 | 26 | 48 | 50.09 |
| Also offer direct selection | 92 | 53 | 11 | 22.61 |
| Direct with rival review | 77 | 32 | 47 | 22.64 |
| Relax confirmation ratio | 76 | 32 | 48 | 22.65 |

Review prevented 21 accepted mistakes but withheld 15 checked answers
from direct selection. In 111 reviews it retained 51 alternatives, used
295,162 cells and was interrupted 12 times. Relaxing the ratio took the
interruption count to zero. Ambiguity remained. Counting every reduction
in abstention as progress would reward the least reliable search.

On the [2,974 earlier visits](results/requirements/rivals/service.tsv)
review without direct selection (`review`) got 999 / 39 and cost
6,060.9M. Compared with `root` the cold count in `ec066` was withheld
as ambiguous. The library fit on `ec067` disappeared when the budget
ran out. Only the first change involved a returned trace candidate.
With direct selection, review improved errors from 47 to 40 at the
cost of three checked solves, ending at 978 / 40.

### Is ambiguity useful with a finite oracle?

Repeat the 160 tasks with a separately generated, interleaved pool of
64 ordinary and wide examples per task. Require complete consistency
with this pool and a solved outcome before judging. Allow at most
seven added examples and eight rounds within the **same** 1.25M total
per task, including oracle work. The earlier one-shot table had no
such pool requirement. The [new trials](results/requirements/direct-feedback/summary.tsv)
use the same independent final checks in every column.

| Search | Single checked / wrong | Sequential | Counterexamples | Added rows, counterexamples | Paid M, counterexamples |
|---|---:|---:|---:|---:|---:|
| Guarded | 71 / 14 | 80 / 14 | 89 / 14 | 58 | 81.84 |
| Direct | 91 / 15 | 99 / 15 | 121 / 15 | 64 | 46.49 |
| Direct with review | 76 / 14 | 93 / 14 | 118 / 14 | 83 | 46.75 |

Direct search with review regained much of what it gave up, using 83
added examples across all tasks against 321 for sequential acquisition.
Three tasks exhausted the budget, down from four with sequential
acquisition. The largest absolute result here still comes from direct
search **without** the new review. A finite oracle does not ensure
correct generalization. The same search accepted 15 mistakes in each
acquisition mode. This is a useful experimental setting for direct
selection. I kept that additional route out of the integrated policy.

### What the integrated policy does

The [solver](../../v2/synth.lisp) now has one optional route using
[requirements](../../v2/demand.lisp). Disabled by default, it can operate
with strict terms, guarded terms, two unknowns (`:joint`), or conditional
selection (`:select`). This last policy keeps the guarded route on
ordinary requirements. For an eligible fold it tests whether all the
answers occur in the original inputs and can then look for two cooperating
expressions with constrained result paths. It pays for the choice of
grammar. The bank remains in competition. No policy gets an indication
of whether the target really has the property.

The bound also applies to type expansion. For example, a tuple constructor
could previously expand its own input type without limit before a term was
even proposed. Count at least one node per leaf and operator and reopen
a type at a shorter derivation. The memo key includes input roles and
review settings. If every unit start has been ruled out, a single update
would leave a hole in its caller. Only the joint grammar can proceed then.
Tests include that case, a non-unit start, nested variables and a changed
role with identical columns. Distinct alternate programs count once.

This is a replay of development data with one implementation. For the
[2,974 visits](results/requirements/typed/service.tsv)
the comparisons at 3M are against the same build with the route off.
Every enabled mode includes the successful-trace check where applicable.

| Mode | Checked | Wrong | Gained / lost | Paid M | Within trace M |
|---|---:|---:|---:|---:|---:|
| Off | 976 | 37 | 0 / 0 | 6,120.18 | 0 |
| Strict | 989 | 38 | 24 / 11 | 6,084.29 | 612.35 |
| Guarded | 992 | 39 | 27 / 11 | 6,078.05 | 616.46 |
| Joint | 992 | 41 | 28 / 12 | 6,098.24 | 763.37 |
| Select | 999 | 39 | 33 / 10 | 6,061.61 | 876.17 |

The select policy saved 58.57M overall, including 30.25M in search on
the 966 common successes. It gained 33 answers but lost ten. It exchanged
six new errors for four corrections. **Only 20 of the 33 gains and none
of the ten losses** had a subproblem return from the new route. A return
does not show that the final answer used it. The
[changed decisions](results/requirements/typed/service-decisions.tsv)
include the old programs. The same build with selection and the
`review` prototype differ on two returned programs, both still checked.
The public work comparison charges for search and candidate verification.
The trace column is a subset of those charges.

In [1,184 generated visits](results/requirements/typed/totals.tsv)
at 5M, the advantage depends on what is hidden. Each pair below uses the
same control and treatment throughout.

| What search observes | Off checked / wrong | Select checked / wrong | Paid M, off → select |
|---|---:|---:|---:|
| Recurrence, last value | 88 / 2 | 105 / 2 | 450.63 → 157.83 |
| Same, intermediate values | 123 / 0 | 123 / 0 | 70.26 → 79.90 |
| Guarded recurrence, last | 14 / 37 | 65 / 38 | 808.89 → 581.37 |
| Same, intermediate | 183 / 1 | 183 / 1 | 114.06 → 128.25 |
| Two expressions, single call | 84 / 9 | 84 / 9 | 5.27 → 14.02 |
| Same, applied independently | 82 / 0 | 82 / 0 | 104.14 → 109.83 |
| Same, fold | 11 / 16 | 30 / 13 | 354.12 → 275.39 |
| Selecting folds, last | 4 / 32 | 37 / 30 | 490.28 → 297.20 |
| Same, intermediate | 53 / 16 | 53 / 16 | 416.28 → 461.33 |

All nine groups retained the prototype's checked and wrong counts.
With the [independent oracle](results/requirements/typed-feedback/summary.tsv)
on the last-value selectors at 10M, selection got 38 / 2 from one
attempt, 44 / 2 from sequential examples and **67 / 4** with
counterexamples, using 93 additional rows against 315 sequentially.
Guarded and joint search with counterexamples reached 17 / 5 and
16 / 5. None of these results justifies treating a finite pool as a
complete specification. The factor most strongly separating the useful
contexts here is whether the examples reveal the intermediate states.

### Can a failure escape the branch in which it occurred?

An unanswered question about the first term can be irrelevant to a
failure in the second. There are two distinct ways to exploit this.

* **Share a question.** In one immutable grammar, asking the same slot
  about the same arguments can reuse earlier work splitting a node at
  the same allowance. Compare the complete tuple after lookup. Reuse
  either the recursive splits alone or the root split too. Never share
  the answer across slots. Mutable, still growing grammars would need
  a new key.
* **Return a reason.** At a failed leaf, record which slots the failed
  row actually read, including previously fixed answers. A search node
  represents a product of term sets under one price bound. The reason
  asserts that this set of slots alone is impossible even if **every
  slot outside the reason takes its cheapest available value**.

To see the second rule, split slot `i`. If a child's reason excludes
`i` and the minimum cost of `i` is unchanged, every sibling has at most
the same available money for the reason. The other term sets have not
changed. The parent can fail immediately and return the same reason.
Otherwise exhaust the children. Take the union of their reasons and
include `i`. Even with everything outside that union at minimum cost,
every possible assignment within the bound belongs to one of the
failed children. This proves the rule by induction. Only the terminal
observations survive an increase of the price bound. A failure under
that bound may disappear when the limit grows.

[Two slots suffice to break the rule](jump-scale.lisp)
if the price condition is removed. Both see the literal 1. Require the
first to produce something other than 1 and the second to produce 2.
The first has addition and subtraction. The second has addition. Price
subtraction at two, addition at one, and allow six units across the pair.
Starting with `(- 1 1)` leaves two units, too little for the second
expression. Starting with `(+ 1 1)` leaves three. An [isolated build
without the check](results/requirements/backjump/negative.tsv)
misses the fit in one order. The priced rule succeeds in both.

[Exhaustive comparison](results/requirements/backjump/jumpExact.tsv)
covered 697 feasible and 1,302 infeasible questions about up to three
expressions. All six searches agreed on the complete chosen assignment
and its minimum price or the absence of a fit. The ordinary tree took
7.532M cells. Sharing just recursive splits took 7.541M, sharing whole
splits 7.283M. The jump reduced executions from 55,235 to 53,692 but
**raised** work to 7.777M. Combining it with whole-split sharing took
7.523M. The [one-slot check](results/requirements/backjump/jumpSingle.tsv)
covers 2,960 questions under the two prices, with and without retained
state.

There is a large effect on a [deliberately constructed
product](results/requirements/backjump/jumpScaleRun.tsv).
The first slots return 0, 1 or a supplied parameter with value 2. Require
a positive value at each slot, or a positive sum with its neighbor. The
last slot has 0, 1 and addition. Ask it to return either 1 or 2 and
vary the bound. For ten linked slots, returning 2 requires another two
units beyond the minimum. With this constraint last, the tree tested
19,686 assignments and the jump tested nine. Work fell from 7,622,491
to 4,358 cells. **Place that constraint first** and both test nine,
paying 2,888 and 2,914 cells respectively. Cheap examples, both orders
and failures are included. A measurable advantage here depends on the
incidence of calls, the size of the product and the order in which
constraints become available. It gives no universal logarithmic rate.

### A successful refutation can make another answer more likely

Run the same interventions inside the solver, at 5M search cells per
generated problem and 3M per public visit. Each public problem appears
with and without a library. The tree is exactly the earlier `:select`
control, down to the per-visit work. Savings below are for the whole
service including verification, in millions of cells relative to that
control.

| Method | [Generated](results/requirements/jump-service/totals.tsv) checked / wrong of 1,184 | Saved M | [Public](results/requirements/jump-service/service.tsv) checked / wrong of 2,974 | Saved M |
|---|---:|---:|---:|---:|
| Tree | 762 / 109 | 0 | 999 / 39 | 0 |
| Share recursive questions | 761 / 109 | −3.04 | 1,000 / 39 | 2.15 |
| Also share the whole question | 761 / 109 | 1.44 | 1,001 / 39 | 2.75 |
| Jump | 760 / 110 | −2.71 | 999 / 39 | 0.17 |
| Recursive sharing and jump | 761 / 109 | −5.47 | 1,000 / 41 | 1.66 |
| Whole question and jump | 761 / 109 | −2.18 | 1,000 / 41 | 2.03 |

[Selector 3](results/requirements/jump-service/decisions.tsv)
is instructive. The fold carries a negative value forward once it finds
one. The index expression takes the first negative position. They
agree on all given inputs. Only the fold handles the case with no
negative element. Changing the work of refining the fold changes
which expression wins. Whole-question sharing also removes a wrong
answer elsewhere, leaving the wrong **count** unchanged.

The two [public gains](results/requirements/jump-service/service-decisions.tsv)
from whole-question sharing are visits 409 of 1D-ARC and 176 of LF250,
both without a library. They come through pullback and tabulation.
Adding the jump loses the latter and introduces two wrong fits of the
same movement rule. Even the cases with no change in verdict can get
more expensive. Whole-question sharing spends **9.36M more** inside
refinement on these public problems. The downstream work makes the
difference. I kept both interventions out of the default kernel.

## How one more prefix can starve an entire search

A fold on `(a b)` goes through some hidden accumulator after the
first item. Should the answer for `(a)` be that accumulator? It can
be. It need not be. For example, start at 0 and add the current item
minus the **length of the full input**. On `(1)` the answer is 0.
On `(1 2)` the first step yields −1. The second step leaves it at
−1. Using 0 for that intermediate value would reject the true step.

This matters in the actual solver. It matches each row with a shorter
row if the latter contains all but the final item and agrees on the
other inputs. Two such links were enough to make it try to explain
the inferred transitions first. A step can also read the list. A
candidate may fit the suggested intermediate labels and have no useful
initial expression. Until either subsearch closed, the solver did not
even attempt the general search over the fold. Final evaluation
protected the given examples from an invalid answer. It could do
nothing about a missed answer.

The effect surfaced in a test of learning from earlier programs. On
128 functions returning only the last accumulator, the existing
`:select` control fell from 105 checked answers on the teaching sample
to 45 on a development draw. A learned pattern recovered most of the
loss. Replaying that draw with no training and no pattern book gave
the same 45. The [row census](results/requirements/prefix/links/frames.tsv)
shows that the teaching inputs have **one** link and the development
inputs **two**. Every function within each of these panels uses the
same set of input sequences. The threshold is crossed for the whole
panel. Of the 70 development functions whose body mentions the list,
49 would violate at least one of those two suggested transitions.
None of the 58 remaining functions do.

### Separate the two sources of evidence

The [solver](../../v2/synth.lisp) now leaves two routes available when
links exist. Each has a cost estimate and a lower bound. Neither has
to finish before the other can run. The step inferred from prefixes
must still work with a real initial expression on **every** row.
Both searches must account for the choice of route. The initial and
transition searches draw on the same output column, so the solver
compares their combined price with the parent allowance once.
Previously it could give the same output bits credit twice.

Keep the 192 checks per function fixed. For a second comparison
replace the given rows by the empty input and three chains of five
prefixes each. On those 15 links the true transition contradicts 493
of 1,050 inferred values for the 70 list-dependent bodies. This is a
direct check of the transition with the alleged previous answer as
input. No solver verdict is needed to decide it.

| [128 functions per condition](results/requirements/prefix/links/totals.tsv) | Prefix first, checked / wrong | Concurrent | No prefix | Paid M, in the same order |
|---|---:|---:|---:|---:|
| Two links, ordinary | 40 / 0 | 79 / 0 | 74 / 0 | 449.27 / 400.45 / 472.04 |
| Two links, `:select` | 45 / 0 | 126 / 0 | 126 / 0 | 422.94 / 55.88 / 54.87 |
| Three chains, ordinary | 64 / 3 | 64 / 3 | 73 / 2 | 319.18 / 319.84 / 420.98 |
| Three chains, `:select` | 64 / 3 | 126 / 0 | 128 / 0 | 319.18 / 53.70 / 35.46 |

The schedule accounts for the gains here. Repricing alone changes
none of these counts. Removing prefix proposals costs five checked
answers relative to concurrent search on the ordinary two-link
sample. It gains two on the three chains with `:select`. Across
these tests one cannot assign a positive value to a link from its
mere existence.

The [record](../../v2/record.lisp) now separates `:prefix-fold` from
`:fold`. Training the multiplier for a search without a known target
used to include wins by the route given a column of suggested
intermediate targets. That was a mismatch between the data used for
learning and the decision made by the consumer. On the [chain replay](results/requirements/prefix/registered.tsv)
the distinct label identifies 62 winners for ordinary search and 36
for `:select`. Recoding the label to `:fold` reproduces all 256 rows
of the concurrent experiment, including cell counts and programs.
This checks attribution. An improvement from a policy trained with
the corrected labels needs a separate test.

### Away from the prefix tests

I repeated the two changes separately and together on [4,158 visits
per method](results/requirements/prefix/general/totals.tsv).
These include 1,184 generated tasks at 5M and 1,487 public problems
at 3M both with and without a library. The earlier serial comparison
uses the saved visits from the input-selection study.

| Solver | First prefix, checked / wrong | Concurrent with full price | No prefix | Concurrent saving M | On common successes M |
|---|---:|---:|---:|---:|---:|
| Ordinary | 1,618 / 150 | 1,618 / 150 | 1,615 / 150 | −24.73 | −17.52 |
| With `:select` | 1,761 / 148 | 1,762 / 148 | 1,763 / 148 | 0.12 | −0.85 |

Repricing alone has no measured effect here. Concurrent scheduling
changes one verdict. It [recovers the sum of positive elements](results/requirements/prefix/general/changes.tsv)
without a library. The extra work on the original ordinary search
is 0.28%, of which 21.64M cells come from the generated set. Dropping
prefix proposals gains two and loses five on ordinary search and
gains three and loses one with `:select`. Neither method gains a new
wrong answer in these comparisons. The reason to keep separate
proposals is the specific starvation failure on samples with links.
The unselected workload shows no broad cost reduction.
