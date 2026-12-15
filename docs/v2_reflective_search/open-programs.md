# Solving for missing function arguments

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [Can a learned open computation pay for itself?](#can-a-learned-open-computation-pay-for-itself)
- [What if a learned operation can call several unknown functions?](#what-if-a-learned-operation-can-call-several-unknown-functions)
- [Choosing compatible definitions](#choosing-compatible-definitions)
- [Which part of a failed call must persist?](#which-part-of-a-failed-call-must-persist)
- [Reusing one row when an answer changes](#reusing-one-row-when-an-answer-changes)

## Can a learned open computation pay for itself?

The transition of a fold can be useful without the original starting
value. The starting value can be worth keeping without the transition.
What if the recurring object is simply their **relationship** to the
input and to one another?

This experiment starts from the 762 programs passing both checks on
the earlier 1,184 generated visits. Recheck every stored program in
a fresh kernel. Rename the parameters by position and the binders by
scope. Match pairs of different programs with the same input types
and outer operation. Keep common structure. At a disagreement, keep
the type and the vocabulary of the two fragments. Repeated occurrences
of the same disagreement in the same scope have to receive the same
expression. Check reconstruction of both teachers by simultaneous
substitution. Incompatible patterns are skipped. None of these steps
license a rewrite.

There are 700 distinct normalized programs and
[2,288 open patterns](results/requirements/sketch/checks/ctSecondReplay.tsv).
Support counts programs, so solving a duplicate task cannot raise
it. The score is `fixed nodes × (support − 1)`. Replacing repeated list scans with a support
index gives [identical rankings](results/requirements/sketch/checks/ctFirstReplay.tsv)
and lowers the bill for checking and extraction from 46,163,634 to
17,388,929 cells.

| Signature | First proposal | Distinct contributors |
|---|---|---:|
| List → list | `(scan ?a (lambda (s x) ?b) xs)` | 391 |
| List → integer | `(fold ?a (lambda (s x) ?b) xs)` | 213 |
| List and integer → integer | `(+ ?a ?b)` | 24 |

The [trial](sketch-test.lisp) gives the proposal
at most a quarter of the remaining search budget. It competes with
ordinary search. The failure tree for the whole expression asks for
the missing values on the inputs it actually reaches. An answer to one
hole can change the next question about another. Charge the complete
product up to the successful level, including all the eliminated
expressions, when pricing the fit. Substitute under the original binders
and return to the task's actual names without capture. The resulting
program must pass the live scope, role, evidence, confirmation and
row checks. Learned patterns stay out of the negative memo.

### The cost of a shortcut

On a separate [development draw](results/requirements/sketch/pilot/totals.tsv),
using the first pattern gave 850 checked answers and 104 wrong
versus 727 and 104 without patterns. Opening four in rank order gave
819 and 117. Starting with patterns of three or more slots gave 808
and 120. One-hole search gave 786 and 108. Sharing repeated questions
in the first pattern gave 853 and 104. Backjumping on the first
pattern gave 848 and 104.

Two controls changed the interpretation.

* A [small example](results/requirements/sketch/checks/ctSanityEarlyCheck.tsv)
  makes two variables equal on the given rows. The early code stopped
  reviewing alternatives after 202 cells. It needed 362 to expose the
  other program. [The replacement](results/requirements/sketch/checks/ctSanity6.tsv)
  finishes the review within the existing route allowance or withdraws
  the proposal. This is still a bounded review. Checking each slot in
  turn need not find alternatives that change several slots together.
* On 256 development recurrences, 160 checked answers rose to 248
  with the first pattern. [The prefix control](requirements.md#how-one-more-prefix-can-starve-an-entire-search)
  recovers 81 of those net gains in the existing solver by removing
  the serial dependency. This is the stronger baseline for measuring reuse.

The [revised comparison](results/requirements/sketch/validation/grid.tsv)
below uses that control and the corrected review. The ordinary slot
vocabulary comes from the kernel's bank. An initial attempt to build a
comparison grammar by closing types over every name including tuple
constructors used up all [18 trial budgets](results/requirements/sketch/checks/ctTry7.tsv)
for that route before testing an assignment. The [bank control](results/requirements/sketch/checks/ctTry8.tsv)
can actually try expressions.

| Development, 1,184 visits | Checked / wrong | Gained / lost | Wrong added / removed | Saved M | Saved M on shared successes |
|---|---:|---:|---:|---:|---:|
| Prefix disabled | 808 / 104 | — | — | — | — |
| Replay complete programs | 813 / 109 | 8 / 3 | 8 / 3 | 125.48 | 84.29 |
| First pattern | 849 / 105 | 52 / 11 | 9 / 8 | 26.96 | −34.19 |
| First pattern with sharing | 853 / 104 | 55 / 10 | 9 / 9 | 36.16 | −30.20 |
| First pattern, ordinary vocabulary | 846 / 101 | 41 / 3 | 2 / 5 | 27.21 | −61.49 |

For 361 visits a previous answer, applied in parameter order, already
fits all given and checked rows. On [these repeats](results/requirements/sketch/validation/overlap.tsv)
replay saves 133.43M cells. It costs 7.95M elsewhere and adds eight
wrong answers. With sharing, the first pattern saves 47.52M cells on
the 823 other visits and costs 11.36M on repeats. Of 348 checked
answers credited to that route, [89 are literal, 34 recombine existing
pieces and 225 use a new piece](results/requirements/sketch/validation/sources.tsv)
at the corresponding slot. Novel syntax by itself is weak evidence of
a new function.

The [cost of obtaining these teachers](results/requirements/sketch/validation/cost.tsv)
is 2,109,088,756 cells including misses, wrong fits and judging. When
previously acquired programs are available, a 36.16M service saving
covers the 17.39M extraction bill on this sample. Acquiring the
programs for this purpose would take 59 equally productive panels to
break even. The development result gives no guarantee of such a stream.

### What survived on the four reserved draws?

**More checked answers survived. The saving disappeared.** The
[fixed comparison](results/requirements/sketch/reserved/grid.tsv)
uses the same 1,184 visits per row. On the first line the solver
can already search open requirements. Prefix speculation is off on
every line. “Shared” caches answers to repeated questions within
one pattern search. The two columns at right are savings in millions
of cells relative to the first line.

| Method | Checked / wrong | Gained / lost | Wrong added / removed | All visits | Common successes |
|---|---:|---:|---:|---:|---:|
| Select, no patterns (`grid`) | 738 / 129 | — | — | — | — |
| Joint, no patterns | 728 / 140 | 34 / 44 | 17 / 6 | 2.82 | −11.05 |
| Guarded, no patterns | 704 / 141 | 4 / 38 | 16 / 4 | −96.55 | −11.46 |
| Whole programs | 756 / 125 | 21 / 3 | 8 / 12 | 193.45 | 115.94 |
| First pattern | 777 / 127 | 48 / 9 | 13 / 15 | −14.19 | −45.18 |
| **First pattern, shared (`grid-root`)** | **782 / 127** | **53 / 9** | **13 / 15** | **−11.93** | **−44.27** |
| First pattern, ordinary vocabulary | 779 / 127 | 47 / 6 | 7 / 9 | 7.44 | −70.14 |

The primary comparison costs 2,151.47M against 2,139.54M. Of that,
526.25M goes into the extra route. Of 729 common successes only 119
get cheaper and 597 get dearer. The improvement in answers concentrates
in the last value of extra recurrences (+22, −5), folding over pairs
(+13, −0) and last-value selections (+14, −4). No trace task changes
checked status. Five new wrong selections survive. One of 298 reviews
runs out of room and cannot offer the answer.

[Whole-program overlap](results/requirements/sketch/reserved/overlap.tsv)
distinguishes two quite different kinds of reuse.

* On 370 repeats, direct replay saves 174.96M and gains 21 without a
  loss. On 48 more visits at least one old solution fits the given
  rows but none passes both checks. Replay makes **47 wrong** on those
  48, loses three checked answers and saves 37.81M. On the remaining
  766 it costs 19.32M without changing checked or wrong counts.
* Removing the 370 repeats leaves 814 visits. The primary method moves
  from 395 / 113 to 434 / 112. It gains 48, loses nine, adds 12 wrong
  answers and removes 13 at a cost of 2.62M extra. All 48 gains use a
  pattern. [Fourteen recombine old parts and 34 use a new part](results/requirements/sketch/reserved/sources.tsv).
  On the stricter 766 where no previous answer fits even the given
  rows, the improvement is still 39 net. The ordinary vocabulary
  reaches the same 431 checked there, with one more wrong answer
  and 34.63M less work than the primary method. It also omits the
  sharing optimization. The separate first-pattern row controls
  for that difference.

[Keeping the original prefix order](results/requirements/sketch/reserved/totals.tsv)
gives 629 / 131 without patterns and 790 / 128 with the first shared
one. This saves 575.18M, enough to repay acquisition in four such
panels. The no-prefix control alone saves 443.05M and interacts with
the new route. At the primary operating point the [net balance](results/requirements/sketch/reserved/cost.tsv)
including acquisition is −2,138.41M. Even the ordinary vocabulary
would need 286 equally productive panels. Offline overlap checks
cost another 14.62M for analysis only.

The evidence supports **transfer of a computation with parts left
open**. Much of that computation is already a primitive. It gives
little reason to install a separate permanent pattern index or its
vocabulary as a default. The next question is whether an ordinary
learned definition can express and use that information.

### Trying the same book on unrelated tasks

On [2,974 public visits](results/requirements/sketch/public/totals.tsv)
the primary pattern makes search **worse**. These are 1,487 tasks
with and without the library. All methods here run with prefix
speculation disabled at 3M per visit. A positive saving uses the
first line as the reference.

| Method | Checked / wrong | Gained / lost | Wrong added / removed | Saved M | Saved on common successes M |
|---|---:|---:|---:|---:|---:|
| No patterns | 1,001 / 39 | — | — | — | — |
| Shared first pattern | 992 / 39 | 2 / 11 | 1 / 1 | −88.94 | −78.70 |
| Without sharing | 992 / 39 | 2 / 11 | 1 / 1 | −85.08 | −76.78 |
| Ordinary vocabulary | 989 / 38 | 0 / 12 | 0 / 1 | −94.13 | −82.13 |
| Whole programs | 1,026 / 43 | 52 / 27 | 19 / 15 | 164.35 | −12.14 |

The primary route consumes 614.20M. It contributes 46 checked
answers. Of the [two newly solved tasks](results/requirements/sketch/public/changes.tsv),
one uses this route (`ec067` with the library). The other uses the
ordinary scan on `ec127` without the library. None of the 11 losses
is a pattern win. Competition for the budget and changes of priority
matter even when a proposed method produces no fit. In the 94 visits
with no corresponding input and output signature, no answer changes
and the net price difference is only 1,837 cells. The primary method
loses seven net without a library and two with it.

Replay gains 12 net and removes three net errors without the library.
With the library it gains 13 and adds seven net errors. The latter
makes the same usage policy hard to justify in both scopes. All of
these public measurements are retrospective and charge service
separately from the acquisition bill above.

## What if a learned operation can call several unknown functions?

The [structural inverse](../../v2/synth.lisp) at `hof-entry-spec`
expects exactly one function argument and at least one data
argument. The linear method can recover a relation on several calls
of one function. A learned program may inspect a predicate,
choose which argument to construct, then call a second unknown
function. A single vector of wanted outputs for either function
may be impossible to specify.

In the `openMeasured` experiment I gave the existing trace search a
new source of requirements. Pick a currently visible entry whose
return type agrees. Assign distinct root variables to its data
arguments in type-compatible order, using the ordinary cap of
four placements. Give each first-order functional parameter a
function with the right binders and a fresh hole for its body.
Pull the target test back through the resulting call. A hole can
read its locals and the original task variables, including inputs
with equal values in every demonstration.

The evaluator runs the **actual compiled definition**. A reply to
a question about one body can change the next question, including
which body is consulted. Each failure describes one path in the
product of the body grammars. Price an answer by the number of
placements times the number of joint fillings up through that
level, including untried equivalent programs. As elsewhere, this
is a code for the competition inside this proposal. It does not
prove global minimality across the entire scheduler.

* A local proof checks the primitive overloads, binding structure,
  typed entry text and actual compilation input of every transitive
  dependency. Only first-order functions on data may cross the
  interface. In particular, equality of closures would reveal
  something that the trace omits. Hidden, stale and replay-only
  entries are ineligible. See `callback-proof-p` and
  `callback-definition-p` in the frozen `demand.lisp`.
* Candidate rivals are held separately at each slot. Two callbacks
  can use literally the same local expression in different environments.
  Only an assembled, rechecked parent alternative can reach rival
  testing. The combined allowance on first use is a quarter of
  remaining search. All entries, placements, levels and the review
  share it. An interruption cannot publish a partially reviewed fit.
* These [checks](results/requirements/callback/check.txt)
  include 38 budgets through exact completion on an isolated
  two-function call. The winning joint level contains 3,271
  alternatives after accounting for placements. Removing just
  the last cell produces neither an offer nor an escaped rival.

### A counterexample that reaches a library call

For a mechanism test I supplied a [higher-order entry](callback-check.lisp).
On each input `x` it computes `f(x−1)` if `g(x)` and `f(x)` otherwise.
The 14 demonstrations have list inputs. With no proposed fillings
or intermediate observations the new route tries 15 pairs and
finds the square and positivity test. The solver with the entry
and the old routes uses all 3M cells without an answer. The new
solver withholds its answer in 27,174 search cells. Testing
`x > 1` in place of `x > 0` still fits.

A finite oracle of singleton lists from −8 through 8 resolves
the ambiguity. Asking for disagreement with the candidate or its
rival selects `[1] → [0]`. The saved hypothesis competes again and
passes on round two, after 61,875 cells including the oracle and
review. Asking sequentially consumes 188,964 cells over eight rounds
and still leaves the rival. A separate 96 lists test the returned
program. This is an illustration with a known operation and a
finite domain of questions. Learning the operation is a separate
experiment below.

### A trial on dictionaries that actually exist

Across four one-hour X5 releases (`b` and `t` in the first two
orders), the [proposal archives](results/requirements/callback/inventory.tsv)
contain 288 higher-order entries counted per release. All have
exactly one function argument. Only two reach the deployed
dictionaries. Of the 288, 172 depend on a previous definition.
Checking just a body over primitives accepts 116. Checking the
closure of dependencies accepts all 288. These counts concern
support by the mechanism, before a new task or observation.

Use the full archives for specialization as in the earlier relation
experiments. Always include the linear method. Compare with and
without the new consumer, then repeat with input selection enabled.
The [paired comparisons](results/requirements/callback/paired.tsv)
use 3M per problem per release, with verification added to search.
The last two columns give costs in millions of cells. “New search”
is included in the after cost. Each comparison includes four
decisions on each problem.

| Problems | Input selection | Before, checked / wrong | After | Gained / lost | New search | Extra total |
|---|---|---:|---:|---:|---:|---:|
| 384 | Off | 411 / 25 | 414 / 25 | 3 / 0 | 526.41 | 34.74 |
| 384 | On | 413 / 25 | 413 / 23 | 0 / 0 | 511.53 | 35.37 |
| 300 nested | Off | 120 / 0 | 119 / 0 | 0 / 1 | 477.73 | 7.21 |
| 300 nested | On | 175 / 0 | 172 / 0 | 0 / 3 | 459.93 | 10.40 |

[All three gains](results/requirements/callback/changes.tsv)
are the same problem, `orders-00372`. Two wrong answers returned by
the new method were also wrong in the control. On the nested tasks
the new method never holds a fit. Here turning on the existing
input selector alone gains 55 checked decisions. An expressive
consumer is expensive to run against a large archive. The
distinction between generating, storing and deploying a definition
is consequential.

## Choosing compatible definitions

The dictionary optimizer is a production change. Its largest test
here comes from a separate experimental generator. The most useful
persistent information during this optimization is **which proposed
definitions compete to explain the same solved problems**.

### Turning differences under a binder into parameters

Consider two accepted programs that traverse the same sequence. Their
bodies under the binder disagree. Passing one of these expressions as
a value could move a fault out of a branch, or take a local variable
out of scope. Instead the experimental generator replaces each
disagreement with a call on the enclosing locals. The actual argument
is a function defined by the differing expression. Its body executes
at the original demand point.

For example, one of the [selected entries](results/requirements/bindings/packed/learned.sexp)
has this body, shown with more descriptive variable names.

```lisp
(fold (at xs (call start xs))
      (lambda (state item)
        (if (call change state item) item state))
      xs)
```

Here the index and the decision can be learned together. A wrong
index can fail immediately. A different decision changes the state
passed at a later step. The earlier single-function inverse does
not open this call. Both ordinary VM execution and reloading the
dictionary use the standard entry format. No stored pattern book
is required at service time.

The generator in `packedCalls`, `v2/bindings.lisp`, aligns pairs of
well-typed programs with the same input types and outer overload.
It normalizes input and bound names, identifies a repeated
disagreement in the same scope with one parameter, and gives it
all the enclosing locals. A disagreement outside any binder uses
the first input to make a delayed call. At most three arguments
to each missing function are supported by the existing `call`.
A function can also close over the caller's inputs. The fillings
used in this experiment have a ground expression grammar. Support
is conservative. Only exact occurrences in the pairs count and a
canonical program in a signature gets at most one vote per group.

I reused the 762 solver-produced, checked programs from the pattern
study. All programs are rechecked. Each profitable application is
compiled and evaluated on the source and its checks before credit.
The [learning bill](results/requirements/bindings/packed/learn.log)
is 72,886,166 cells before dictionary selection, including 68,186,384
for instance checks. Of 2,288 aligned contexts, 329 have at least
two profitable applications and gross savings above their definition
cost. A proposal gets credit only when the new call, including its
arguments, costs less under the changed code. This objective can
favor a fixed initial value for a familiar operation. In fact,
three winners are specialized starts for `scan` or `fold`. Seven
winners take several functions. Neither count alone establishes
that the library amortizes search.

### Sharing exclusions during dictionary search

The earlier implementation in `liftOffers` considers a proposed
definition and branches on keeping or skipping it. To bound all
descendants it sums every remaining profit, even when the same
program contributes to many mutually exclusive offers. It
[spends its entire 30M selection limit](results/requirements/bindings/original.log)
and returns no dictionary on this example. The caller discards a
partial optimum at cutoff.

I changed [the search in `abstraction.lisp`](../../v2/abstraction.lisp).
The disjoint-support objective, prices and final tie rule stay the
same. A support site reserves its place even if it stops saving
bits at a larger name width. This retains the existing conservative
convention. It may exclude a profitable combination that would
be possible with just a subset of each offer's support.

1. Invert the support incidence relation. Store a bit set of every
   conflicting definition for each proposal, including itself.
   Taking it subtracts that set from the remaining alternatives.
   The [329 offers](results/requirements/bindings/packed/offers.tsv)
   have 6,451 distinct conflicting pairs.
2. Visit by decreasing potential profit. Partition the remaining
   offers greedily into groups in which every pair conflicts. To
   extend a group, intersect the neighbor sets of **all** its
   members. A mere connected component would be unsound. Each
   group can supply at most one profit, so its largest profit
   bounds all its members together. The maxima occur in decreasing
   order. With room for `k` definitions, the sum through the
   first `k` groups suffices. Even if later groups are never built,
   no later maximum could exceed the last included one.
3. Evaluate selected definitions in the original order of sensitivity
   to name width. Inserting another definition cannot make an
   existing one earlier or reduce a surcharge. A member with
   nonpositive net value rules out taking that entire set. A
   smaller width already tried supplies a lower bound for every
   later comparison. Keep ties within the winning width open for
   the original ordering, which prefers taking the first differing
   offer. A strict prefix cannot have the same value because every
   appended member makes a positive contribution.

A fit in the old dictionary search therefore has the same price
and tie priority. Under a finite cutoff the two searches may finish
on different instances. This is still an exponential problem in
the worst case. The claim is a bound on actual remaining profit
under these exclusions. Caching the set of live alternatives alone
would omit the remaining capacity and the future costs of inserting
definitions among those already selected.

### An independently checkable optimum

The old and new runs produce identical [masks, profits and slopes](results/requirements/bindings/packed/lots.tsv)
for all five possible name widths. With explicit charges for
sorting, incidence, group construction, the subset search and
repricing, the new kernel selects **12 definitions in 974,226
cells**, within the normal 1M ceiling. The two searches also give
[the same result as exhaustive enumeration](results/requirements/bindings/check.txt)
on 40,824 pricing cases for triples and 17,990 for generated
panels, including which tied names win.

The old programs took 38,504 bits. Rewriting 567 applications
leaves 31,727 bits in the programs. Definitions cost 1,511 more.
Thus the joint saving is **5,266 bits**. As a separate audit I
reparsed all programs and their variables together in one kernel,
repriced the full corpus, and checked each rewritten application
again. This took 5,365,546 extra cells for verification.

There is a short [certificate for the upper bound](results/requirements/bindings/proof.tsv).
Assign a nonnegative price to each source and to a dictionary slot.
For every proposal, the sum of prices of the sites it reserves plus
one slot price must cover its possible profit. The
[verifier](packing-proof.py) checks these
inequalities using exact fractions, ignoring future surcharges,
which can only lower the saving. A legal set reserves any source
at most once. Sum the prices once each, add the available slots
times their price, and subtract the cost of widening names across
the original corpus.

| Width | Slots | Cost of widening | Upper bound in bits |
|---:|---:|---:|---:|
| 5 | 12 | 0 | 5,266 |
| 6 | 44 | 2,850 | 3,728 |
| 7 | 108 | 5,700 | 1,723 |
| 8 | 236 | 8,550 | −271.5 |
| 9 | 492 | 11,400 | −2,256 |

At width five the site prices sum to 4,342 and each slot costs
77. This pays exactly 5,266. The [prices](results/requirements/bindings/prices.tsv)
are an independent after-the-fact check on this fixed candidate
list and objective. Only the Lisp search runs in the kernel.

### Does the learned dictionary pay for itself?

**For some users, yes.** Here is the distinction. A kernel with
the programs already in hand recovers the 73.86M cells it spends
extracting and selecting definitions on either draw. A kernel
that first pays 2,109M to obtain those programs still runs a
deficit after serving *both* panels. Even the cheaper service
can return more wrong answers. I would keep this an explicit
choice.

The [service](lift-service.lisp) starts from a
fresh kernel, reloads the saved dictionary, and sees demonstrations
only. No examples of applying the new definitions, operator names
from generators, or lookup table of earlier bodies are available.
Search has 5M cells per task. Costs below include the additional
answer checks. A correct answer must pass both independent 96-row
tests. An error is a claimed solution failing either test. Abstentions,
timeouts and residual fits count as neither. The panels have 1,184
tasks apiece and use the same four generators as the earlier
[open patterns](#can-a-learned-open-computation-pay-for-itself).

| Available definitions and search | Development correct / wrong | Cells, M | Second draw correct / wrong | Cells, M |
|---|---:|---:|---:|---:|
| None | 626 / 121 | 2,783 | 633 / 143 | 2,601 |
| All, usual solver | 636 / 125 | 2,653 | 639 / 145 | 2,496 |
| Five with a single callback, open search | 715 / 138 | 2,100 | 689 / 148 | 2,196 |
| Seven with multiple callbacks, open search | 686 / 137 | 2,538 | 679 / 157 | 2,475 |
| All, open search | 743 / 139 | 2,052 | 717 / 146 | 2,158 |
| None, plus input selection | 808 / 104 | 1,946 | 769 / 117 | 2,004 |
| Usual solver, all, plus input selection | 817 / 108 | 1,836 | 773 / 119 | 1,903 |
| Single, open, plus input selection | 837 / 129 | 1,748 | 807 / 138 | 1,870 |
| Multiple, open, plus input selection | 828 / 126 | 1,860 | 788 / 143 | 1,981 |
| All, open, plus input selection | 852 / 131 | 1,731 | 827 / 135 | 1,853 |

The [development](results/requirements/bindings/development/totals.tsv)
and [second](results/requirements/bindings/fresh/totals.tsv)
contrasts separate three effects.

* **The definitions matter.** Compared with no dictionary, opening
  all 12 on the second draw gains 99 checked answers and loses 15.
  All 99 gains use a learned operation. Adding the seven definitions
  with multiple function parameters to the five with a single one
  gains 29 and loses one, with two fewer errors overall. In 28 of
  those 29 gains the returned term actually calls a multi-function
  definition at the root. Compared with the same 12 available through
  ordinary search, the new route gains 90, loses 12, and saves 339M.
* **A stronger control matters too.** Without input selection, even
  opening all 12 loses by 52 correct answers and costs 154M extra
  against input selection alone. Turn it on in both and the library
  gains 67, loses nine and saves 151M. Of those gains, 16 have a
  multi-function root. Across the 760 common successes the new
  solver costs **60.8M more**. Without selection the 618 common
  successes cost 4.7M more. Finishing other tasks before exhausting
  their allowance pays for the increased cost on common results.
* **The errors move.** On the second draw, opening all 12 without
  selection introduces 36 and removes 33. With selection the change
  is 42 and 24. In the latter comparison [26 new mistakes](results/requirements/bindings/fresh/changes.tsv)
  replace explicit uncertainty, ten replace timeouts or other unsolved
  cases, five replace correct answers and one replaces a residual fit.
  A single learned fold, `lift_293`, accounts for 27 of the 42.
  It starts at the first input and asks the solver for the predicate
  choosing between the accumulator and each input. That is enough
  structure to make even a poor fit cheap.

To check whole-answer transfer, separately replay the earlier
programs. On the 777 second-draw tasks where none passes the
demonstrations and both tests, opening all raises coverage from
299 to 356 and errors from 115 to 127. With input selection the
change is 393 to 439 and 96 to 118. The respective savings are
260M and 130M. Related generators and repeated subexpressions
remain. The [overlap check](results/requirements/bindings/coverage.tsv)
took 14.91M outside the solver.

Two cases surfaced in a harness assertion about provisional
winners. A route can win before the solver has time to review its
offer. The corrected logger records the held offer and leaves
returned program and use empty. All [8,814 completed decisions](results/requirements/bindings/prefixes.tsv)
before the interruption repeat byte for byte. Excluding both tasks
from the second draw gives +83 correct and +3 errors without
selection, +59 and +18 with it. None of the 23,680 decisions across
the two ten-method trials reports an unverified offer.

The [cost calculation](results/requirements/bindings/fresh/cost.tsv)
puts break-even including acquisition at five copies of this second
workload without selection, fifteen with it. These are extrapolations.
The two actual draws saved 1,175.27M and 366.48M respectively. A
policy concerned with errors might decline even work that has already
paid back its cell cost.

### Can different calls support the same output?

Yes, even at minimum cost. In a [small counterexample](lift-disagreement.lisp)
a library function applies an unknown binary operation to corresponding
values from two sequences and squares each answer. On all twelve
demonstrations the absolute values coincide. The first and second
projections disagree inside the operation. Requiring equal internal
traces rules out the very rival we want. The initial solver reports
a solution costing 5,431 cells including review. With another 4,429
cells the extended solver identifies both alternatives and expresses
uncertainty. One new example, `([7,2], [−3,4]) → [9,16]`, resolves
the question in two rounds and 16,255 cells. See the
[actual terms](results/requirements/bindings/disagree.log).

In `traceReview` retain the unexplored products of the successful
search at that price. Within the winning product, split at the first
disagreement with the observed support. Earlier responses in that
product must still agree. The tuple of cheapest bodies already
attains the price bound, so each component can keep its own minimum
as its limit. Explore alternative products with the same failure
checks. Confirm further successes by replaying the requirement,
then recheck the whole application. Review of programs preserving
the same trace still runs. A fit that asks different internal
questions becomes a rival only if the resulting program passes
the examples and ordinary probes actually distinguish it.

| Review of the open definitions | Development correct / wrong | Second draw correct / wrong | Second draw extra cost, M |
|---|---:|---:|---:|
| Same trace | 743 / 139 | 717 / 146 | 0 |
| Try other traces | 739 / 128 | 712 / 135 | 12.37 |
| Withhold on review cutoff | 730 / 128 | 696 / 137 | 59.73 |
| Same trace with selection | 852 / 131 | 827 / 135 | 0 |
| Try others with selection | 838 / 113 | 818 / 121 | 38.60 |
| Withhold on cutoff with selection | 804 / 116 | 779 / 125 | 128.82 |

All 4,736 control decisions on [development](results/requirements/bindings/review-development/summary.tsv)
and the [second panel](results/requirements/bindings/review-fresh/summary.tsv)
match across the two revisions, including program, work and route
counts. The extra search found 66 terms on 49 second-panel tasks,
or 77 on 57 with selection. Each of the [changed outcomes](results/requirements/bindings/review-fresh/differences.tsv)
under best-effort review is an abstention with a fit, displacing
five correct answers and eleven errors, or nine correct and fourteen
errors with selection. When review exhaustion suppresses the offer
(32 and 96 interrupted reviews), other routes can claim an answer.
For example the stricter rule with selection introduces six errors
while removing sixteen. Even uninterrupted review stops at a limit
on sampled alternatives. Neither policy establishes uniqueness.

### When one more example helps

A task can underdetermine the answer even after correctly finding a
compact representation. Try asking a teacher about programs that
survive search. This assumes a generator or a genuine finite oracle.
It does not give ordinary service or grid search any test answers.

**A defect in the interaction with exception handling.** The first
trial stopped on `pairs/call/87`. The teacher had refuted returning
the second input. On a rerun with that counterexample, the noisy
solver returned the same program with the *new* observation counted
as the exception. The wrapper called a repeated answer on a known
input an inconsistency. In a [minimal reproduction](refinement-check.lisp)
take sixteen identity rows for inputs 2 through 17. The teacher
says `21 → 0` and the size limit is two. The [old result](results/requirements/bindings/refinement-before.txt)
reports a conflict in rounds with counterexamples. The
[repaired result](results/requirements/bindings/refinement-after.txt)
reports an unsolved task. Ordinary fitting still reports the
identity with one exception.

[Exact refinement](../../v2/validation.lisp) now keeps all observations
as constraints. Extending the private task ignores duplicate
answers, reports disagreement at the same input, and stops when
there is no new evidence. With the [same 17,760 decisions](results/requirements/bindings/qoSecond/repair.tsv)
the change removed all six false conflict reports (three libraries
or search settings, two modes, one task), gained 25 checked answers,
lost none and saved 196M cells with the same error count. This sum
is over repeated interventions. Earlier X5 measurements used their
recorded revisions and should be interpreted accordingly.

**What an oracle buys.** On the second draw above the
[teacher](lift-oracle.py) generates 32 additional
rows for each of 1,184 tasks. It avoids inputs in the demonstrations
and both 96-row evaluations. One candidate input overflowed the
generator's range, 259 repeated inputs were discarded, 37,888 rows
were retained. Only the oracle can use those additional rows. The
solver can receive up to seven as examples during at most eight
searches. Hold input selection on. Run each teacher treatment under
a total of 5M cells per task, including verification and oracle
queries. Charge ordinary comparisons with the teacher, including
search for a refuting input. Preparing the tables and judging the
result are separate. A veto checks a single attempt. Sequential
adds the next observation when another example is needed. Targeted
adds the first refutation of the candidate or a rival. The last
control supplies seven observations before solving. All four
require agreement with the finite teacher.

| Library and review | Teacher | Correct | Wrong | Added examples | Cells, M |
|---|---|---:|---:|---:|---:|
| None | Veto | 764 | 18 | 0 | 1,988 |
| None | Sequential | 791 | 19 | 527 | 2,250 |
| None | Targeted | 820 | 24 | 188 | 2,279 |
| None | Seven initially | 772 | 16 | 8,288 | 2,284 |
| Open | Veto | 818 | 21 | 0 | 1,843 |
| Open | Sequential | 852 | 23 | 555 | 2,082 |
| Open | Targeted | 887 | 27 | 171 | 2,091 |
| Open | Seven initially | 824 | 23 | 8,288 | 2,142 |
| Open with other traces | Veto | 809 | 20 | 0 | 1,879 |
| Open with other traces | Sequential | 850 | 22 | 605 | 2,121 |
| Open with other traces | Targeted | 887 | 26 | 186 | 2,131 |
| Open with other traces | Seven initially | 821 | 22 | 8,288 | 2,185 |

The [paired comparison](results/requirements/bindings/qoSecond/contrasts.tsv)
separates the value of vetoing an answer from that of choosing
the next constraint. With the dictionary, targeted examples **recover
69 answers and introduce six errors** over veto alone. Against
sequential they recover 35 with no losses, add four errors and
cost another 9.07M. Against seven examples initially they recover
69, lose six, add four errors and save 51.20M. The 171 examples
are additions to the training rows on 126 tasks. More oracle work
is needed to *find* them. The comparison with the teacher consumed
942,871 cells, on top of the demands made on the solver, all included
in the table.

Comparing targeted against targeted, opening the dictionary gains
80 correct answers, loses 13, introduces nine errors, removes six
and saves 188.09M. Common successes cost an additional 19.15M.
Extra trace review prevents just one more error at a cost of 40.27M.
The batch option had identical solve and error decisions to targeted
in each setting, with the same number of new examples and a small
extra cost. See [all interventions](results/requirements/bindings/qoSecond/totals.tsv).

Against the earlier open solver without a teacher (827 correct, 135
wrong), targeted teaching reaches 887 with 27 wrong. The earlier
solver paid review outside the 5M limit and could retain noisy fits.
Use the matched comparisons above for causal attribution. Even after
teaching, 20 of those 27 errors occur on selectors. A finite set can
miss the branch that matters.

## Which part of a failed call must persist?

Suppose a learned operation scans a sequence, and its step calls
two unknown functions. If output number four is wrong, any solution
must still produce the first three required accumulators. That fixes
the incoming accumulator for the fourth step. We can test alternative
replies *at that step* before constructing a single program for the
rest of the branch. The same argument works for prescribed elements
of a tabulation and membership decisions of a list of positions.
It does not follow from knowing only the final value of a reduction.

[The implementation](../../v2/obligations.lisp) recognizes a necessary
observation in a checked definition at the root of an equality. It
requires fixed data and initial state, and preserves control flow and
fault recovery *inside* the step. A surrounding recovery, an unknown
length or source, or an unsupported definition keeps ordinary
execution. The first mismatch ends that execution. The [decision
tree](../../v2/demand.lisp) keeps the preceding replies and places the
step requirement on the last new question of that path. With a
different answer available, replay just the step using the replies
known on that branch. A definite mismatch closes the branch. A new
input to an unknown function, or running out of fuel, proves nothing.
Recheck every proposed solution in the original VM. This is the
default within the optional joint call route.

[Substituting complete programs](results/steps/claims.tsv)
checked 21,392 candidate and example pairs in eleven contexts.
All 951 successes survived. Stopping early shortened 7,753 histories.
Keeping only the failing step shortened a further 2,506. In 748,565
membership checks, 212,660 alternatives matched the short conflict,
including 14,639 that the prefix alone would miss. All failed. A
second test tried 1,609,356 partial replays of 10,781 step claims.
Of 221,771 rejections, 142,522 differed on a recorded answer.
Again every rejected alternative failed when run normally. The
[interruption test](results/steps/callback.txt)
also exercises the rival path. These checks test the implementation.
The restriction to necessary observations is what licenses the cut.

### Shortening an explanation can hurt the next split

The [comparison](results/steps/comparison.tsv)
holds the four admission pilot dictionaries at two work marks each
(4B and 10B). Each row below counts 192 teachers eight times at a
given budget. Use only the dictionaries, without the rest of their
guidance. Each question has 32 demonstrations and 200 checks.
Entries are checked / wrong. A dash denotes an untested condition.

| Validation draw | Cap | Whole execution | Prefix | Failing step alone | Prefix and predicate |
|---|---:|---:|---:|---:|---:|
| Development, 20270301 | 1M | 489 / 51 | 564 / 50 | 563 / 50 | 568 / 50 |
| | 5M | 686 / 64 | 744 / 64 | 746 / 64 | 745 / 64 |
| 20270513 | 1M | 270 / 49 | 325 / 50 | 320 / 50 | – |
| | 5M | 439 / 67 | 511 / 70 | 510 / 71 | – |
| 20270526 | 1M | 235 / 84 | 283 / 83 | – | 285 / 84 |
| | 5M | 423 / 102 | 462 / 104 | – | 463 / 104 |

The first two draws informed the choice to keep earlier replies.
Relative to the prefix, using the shortest of these histories on
20270513 at 5M gained three checked decisions and lost four. A
valid smaller conflict can change which equivalences are tried
next. The development prefix agrees in all 3,072 paired decisions,
costs and common counters across the two prototype revisions.
The last draw uses [one build](versions/compulsory/SHA256SUMS)
for all three modes and excludes earlier expressions and their
successfully reproduced fingerprints. The [VM replay](results/steps/replay.tsv)
checks the generating evaluator on all 222,720 rows across the five
validation draws used here and in the placement experiments.

On 20270526 at 5M, [actual tests of joint substitutions](results/steps/integrated/out/results.tsv)
fell from 471,249 to 164,260 with early stopping, then to 48,319.
The predicate itself cost 113,715 step replays. It closed 107,583
branches, saved a further 7.78M search cells and added one checked
answer. **Most of the gain comes from stopping at the necessary
mismatch.** Fewer full tests alone substantially overstate the
benefit. End to end, search cost fell from 6,042.84M to 5,777.18M.
On 420 shared successes it fell from 844.11M to 668.87M. Counting
checks as well, the overall saving was 264.03M. Decisions ending
wrong contributed 8.09M of the search saving.

The integrated version gained 43 checked decisions on 27 questions,
lost three on two questions, added three errors and removed one.
Tabulation accounted for 22 net gains, membership for 16 and scans
for two. All 384 decisions on reductions had the same cost and
verdict. At 1M the change gained 52 and lost two, adding and
removing two errors. Neither comparison supports unrestricted
error reduction.

[Replaying every changed verdict](results/steps/programs.tsv)
explains the three losses at 5M. On question 54, the search ran out
of allowance. On question 123 at the 10B release, two dictionaries
found rival membership rules that agree on all examples. In order
45247 the proposed rule failed 14 checks and the rival failed none.
In order 50417 the roles were reversed. Both abstentions cost a
previously checked solution. Accepting the first rule indiscriminately
would have converted one of those abstentions into a mistake.

### Does the change help the actual releases?

I repeated [the evaluations at job 1,600](results/step-models/prior.tsv)
in the integrated solver, with guidance, for each input distribution
and after every individual removal. These are the same pilot models
and questions. The training paths are unchanged. Across 62 arms
and 15,872 decisions, the cold and no-joint controls reproduce the
prior decisions and charges on all 2,048 corresponding trials.
The table reports checked / wrong of 256, with 5M per task.
The saving includes the solver's verification. Preparation is the
same on both sides.

| Order and nomination | Earlier service | Integrated | Gained / lost | Saved | Checked via a joint call |
|---|---:|---:|---:|---:|---:|
| 45247 ordinary | 128 / 14 | 128 / 14 | 0 / 0 | 3.57M | 47 |
| 45247 extra | 127 / 14 | 140 / 14 | 14 / 1 | 75.97M | 101 |
| 50417 ordinary | 110 / 13 | 110 / 13 | 0 / 0 | 0 | 0 |
| 50417 extra | 133 / 16 | 136 / 16 | 3 / 0 | 21.32M | 57 |

The [extra vote compared with ordinary nomination](results/step-models/paired.tsv)
now gains 15 and loses three in 45247. In 50417 it gains 26 and
loses none, with four new mistakes and one removed. Search on common
checked answers falls by factors of 2.20 and 2.61 respectively.
With a [training difference](results/unseen/train.tsv)
of 0.828B and 1.689B and a saving of 101.26M and 210.67M per
release including preparation, both orders require nine such uses
to recover that difference on cells alone. Each use here is a whole
batch of 256. This extrapolation assumes the same future workload
and assigns no value to accuracy.

The [individual removals](results/step-models/full.tsv)
explain why the benefit does not establish the utility of learning
a particular missing function. In 45247, 14 checked answers used
the inferred `disc00124`. Removing it gained five, lost none and
saved 12.24M cells. In 50417, removing `disc00160` with its dependent
`disc00228` lost 15, gained three and cost 73.92M. The error count
stayed at 16 with one new and one removed. Removing only the
dependent *gained* four net and saved 36.04M. None of those
membership definitions came from argument learning. In that order
the unguided comparison is 120 / 14 to 136 / 14. The full control
pays again for its guidance. A call count, an earlier admission
vote and a useful omission at a later release answer three different
questions.

## Reusing one row when an answer changes

Suppose the first reply to an open slot changes. That may force
a different branch, introduce a question to another slot or make
the original failure inevitable by a different route. Store the
failed Boolean requirement and its input at the last new question
in a failed execution. When testing another reply, interpret that
**one requirement** using the answers on the path so far. Stop at
the first missing answer. If it finishes with false or an uncaught
fault, every pure completion agreeing with that path will fail.
A caught fault can still lead to a good result. Neither a fuel
limit nor a successful replay closes anything. A program must pass
ordinary evaluation to be accepted. The earlier necessary step test
takes precedence when applicable.

The [comparison](protocol.md#will-failure-of-a-general-requirement-also-survive-a-changed-answer)
keeps the old procedure (`plain`), uses that additional rejection
(`test`), or immediately partitions the branch on a newly needed
answer (`ask`). Each has two implementations. In `late` we first
collect all ways of making each answer. In `early` the partitioner
asks whether the answer is already refuted **at this root** before
saving incoming edges. It still computes every applicable combination.
Never discard a child or filter a shared memo. A value that cannot
solve the problem may be essential to constructing a solution.
In the [cyclic example](results/row-pruning/cyclic.txt),
retaining only three as an answer requires retaining one and two as
children. Reusing the same memo without the filter recovers all 22
derivations. Splitting on a second input separates the 16 derivations
of three into groups of 2, 6, 6 and 2.

[Ordinary construction](results/row-pruning/late-result/proof.tsv)
and [early rejection](results/row-pruning/early-result/proof.tsv)
agree with explicit enumeration on 41,146 single-slot comparisons,
3,998 joint checks and 10,500 comparisons with changing evidence
under each policy. Every tested interruption, including all 250
cutoffs of the early rejection example with replay, passed.
On the single-slot battery early rejection and replay lower charged
work from 719.49M to 461.44M. The whole solver shows a much smaller
effect.

### How much gets through the rest of the solver?

Each row below uses 128 hidden recurrences with and without their
intermediate states, and 96 pairs of expressions in three contexts.
The solver gets 16 examples, five million search cells and no library.
The judge has 96 similar and 96 wider inputs. These are dependent
questions within each draw. The second and third draws were specified
after development on the first. The generator may repeat a function.

| Seeds for the recurrences | Checked / wrong | Original search | Early alone saved | Early with replay saved | Early with more questions saved |
| --- | ---: | ---: | ---: | ---: | ---: |
| 20261230 | 450 / 14 | 521.78M | 1.75M | 3.32M | 3.13M |
| 20270703 | 427 / 22 | 596.57M | 1.05M | 0.73M | 0.41M |
| 20270717 | 413 / 17 | 674.49M | 1.45M | 2.80M | 2.85M |

[All 1,632 verdicts](results/row-pruning/estimate/paired.tsv)
survived all six conditions. Against the original order without
replay, none of the early implementations changed a returned program.
[In one comparison](results/row-pruning/estimate/changes.tsv)
ordinary storage with replay changed the choice between `scan` and
`tabulate`. On the development draw, even without replay, early
filtering avoided saving 2,511,138 edges in 290,754 classes. With
ordinary storage, replay alone cut full candidate tests from 264,386
to 126,751. Only 1.04M cells were saved. Testing a candidate is just
one part of forming its equivalence class. A more efficient partition
can also allow *more* candidates to be tried against the same cutoff.

### Under a deployed dictionary and a finite teacher

Use [the same four releases](counterexamples.md#which-evidence-should-cross-a-counterexample)
and targeted examples, graph retention and reconsideration on
agreement. A separate execution of the ordinary control on the first
draw reproduced every recorded field. Costs here include verification
and oracle queries. The final judge stays separate.

| Storage and replay | First checked / wrong | Next checked / wrong | Saved over first control | Saved over next control |
| --- | ---: | ---: | ---: | ---: |
| Late, no general replay | 240 / 7 | 248 / 4 | — | — |
| Early alone | 241 / 7 | 251 / 4 | 7.69M | 9.78M |
| Early and reject | 243 / 7 | 251 / 4 | 8.91M | 10.33M |
| Early and ask | 241 / 7 | 252 / 4 | 8.93M | 10.52M |

[Early rejection and replay](results/row-teachers/tables/paired.tsv)
gained seven checked decisions and lost one, with no new wrong
answers. The shared successes saved 7.58M on 363.97M and 8.76M on
319.00M. [All eight changed verdicts](results/row-teachers/tables/changes.tsv)
used **zero additional labels** under both policies. The benefit
was already present in the first search. Losing `p50417` question
157 on the second draw to a cutoff matters. A cheaper representation
does not imply a faster solution under a scheduler that reacts to
prices. Asking further questions lost two checks on the first draw.
I kept that last strategy experimental.
