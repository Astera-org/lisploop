# Can a learned equation suggest a program with missing arguments?

[Main report](depth-and-store.md#x6-passes-the-stated-depth-two-test) · [Protocol](protocol.md#opening-a-learned-equation-on-a-ground-task) · [Reproduction](README.md#learned-equations-on-tasks-with-missing-functions)

## Turning a side into a search

A later task can have a sequence and an integer as inputs even
when the useful equation takes two functions as well. A direct
lookup of an instance cannot help here. There is another use
for what X6 learned. Keep an expression from a side of the
equation, place the data parameters by type and put a grammar
at each remaining function variable. Every occurrence of the
same variable must share a body. A body may use its arguments
and whatever task inputs it is allowed to capture. The result
still has to solve the actual task. An equation false on the
new inputs can suggest a good program. It has no authority
to suppress a different one.

For example, one of the [shorter sides](results/latent/second/raw/short/contexts.sexp)
is `(call q (fold i p xs))`. On question 52 of the second
draw, synthesis supplies multiplication for `p` and squaring
for `q`. On question 27, it reverses the arguments of
subtraction and adds two after the fold. These are [the actual
expressions](results/latent/second/raw/short/table.tsv). The
solver had eight examples of each problem, with no indication
of the two functions or even the decomposition.

The implementation treats these as additional placements
within the existing budget for joint search. It uses the
ordinary class splitter, checks the price of the result,
looks for rival solutions and replays any accepted answer.
An observer records whether a program offered by a context at
the root is also the final answer. This is evidence of use.
The comparison with the route disabled measures effect.

## A change in the reserve can look like a change in knowledge

[Early results](results/latent-early/tables/arms.tsv) exposed a
problem on the first task of the first draw. Adding the equations
to the joint solver cost a correct solution. The earlier
solver spent 7,481,553 cells, including verification. Turning on
a route that could instantiate **none** of the equations took
it to a miss at 10M search cells. [Removing the empty
route](results/latent-early/direct/passive/table.tsv) still
lost the answer. The primary search had already surrendered
part of its allowance for a second attempt. A separate defect
left explicitly sampled expressions available in this second
pass even though suggestions from equations were cleared.

In `liveSides`, the kernel screens the direct and open
possibilities by type before allocating the reserve. On task
zero the [direct screen](results/latent/first/raw/passive/table.tsv)
costs 14 cells and the previous answer returns. Both sources
of advice are withheld on fallback. A *possible* placement
can still cost an answer. Indeed, offering the shorter sides
makes this same task fail, now with three actual placements
and 1,874,958 cells of search on them. Keep the early run as
a diagnostic. All following comparisons use the corrected run.

## Two draws with the functions hidden

The [generator](make-latent.py) specializes the grammar used
in the X6 transfer study. Each 96-task draw contains 16 of
each combination of two or three operations and three result
families. These are unary operations on sequences, mixed
operations on sequences, and mixed operations yielding a
scalar. Screening removes trivial aliases and requires both
unknown operators to matter under simple substitutions on a
disposable frame. A fingerprint on that frame distinguishes
a task from earlier draws, including the pilot. It cannot
prove functional independence. A [separate judge](latent.lisp)
reopens the definitions, checks the emitted expression against
the demonstrations and then tests 65 disjoint inputs, including
the empty sequence and inputs outside the demonstration range.
The solver gets 10M cells per question. The three hand probes
that suggested this budget and the 24 pilot questions are
excluded below.

| Available computation | Draw 1 checked / wrong | Draw 2 checked / wrong | Search M | Verification M |
|---|---:|---:|---:|---:|
| Primitives | 48 / 5 | 45 / 6 | 965.72 | 1.55 |
| Learned definitions | 51 / 5 | 46 / 6 | 943.18 | 1.80 |
| Also infer function arguments | 49 / 5 | 45 / 6 | 967.48 | 1.67 |
| Also supply ordinary equations (passive) | 49 / 5 | 45 / 6 | 967.48 | 1.67 |
| Open shorter sides | 48 / 5 | 49 / 6 | 951.13 | 1.68 |
| Open longer sides | 48 / 5 | 48 / 6 | 954.83 | 1.69 |
| Open both | 48 / 5 | 49 / 6 | 951.91 | 1.68 |
| Name shorter sides as definitions | 48 / 5 | 50 / 6 | 964.04 | 1.70 |
| Nearest sizes from typed banks | 48 / 5 | 46 / 5 | 991.84 | 1.66 |
| Draw by type alone | 48 / 5 | 47 / 6 | 963.56 | 1.70 |
| Name the nearest sizes | 49 / 5 | 47 / 5 | 1,011.47 | 1.69 |

[All arms](results/latent/tables/arms.tsv) include misses in
the work totals. There were three reported rival cases per
arm across the two draws. Eleven wrong answers in most arms
show that bounded review leaves substantial ambiguity. The
[setup charges](results/latent/tables/setup.tsv) are separate.
The shared X6 acquisition took 83,988,184 cells, probing 223,216
and pricing 6,951. The two law searches took 633,052 and
2,798,453. Drawing 11 controls charged 6,883 per draw, with the
diagnostic bank accounting recorded separately. The nearest
controls match size exactly in these draws. The controls can
share terms with the learned selection. The named variants
also pay for description length. None of the reported work
savings alone justifies buying all of X6 for this workload.

| [Paired change](results/latent/tables/contrasts.tsv) | Gain / loss | New / removed errors | Work saved M | On common successes M |
|---|---:|---:|---:|---:|
| Passive to shorter | 4 / 1 | 0 / 0 | 16.35 | −11.82 |
| Nearest to shorter | 3 / 0 | 1 / 0 | 40.69 | 12.30 |
| Uniform to shorter | 2 / 0 | 0 / 0 | 12.45 | −3.15 |
| Named nearest to named shorter | 3 / 1 | 1 / 0 | 47.42 | 25.92 |
| Definitions alone to shorter | 4 / 4 | 0 / 0 | −7.83 | −33.40 |
| Definitions alone to named shorter | 4 / 3 | 0 / 0 | −20.76 | −42.98 |

All four additional checked programs relative to passive
use the same fold context on the second draw. The [loss and
the gains](results/latent/tables/changes.tsv) all have two
operations and scalar outputs. On the 15 instances in the
family used for development, applying a function after a scan,
opening shorter sides leaves eight checked successes unchanged
and costs an extra 3.41M. No change in checked solves survives
on the 96 three-operation tasks either. The inline route
started 644 of 688 short placements. It spent 162.58M on the
contexts and offered nine programs, with four checked final
uses. The longer side gave three. Naming short sides yielded
five checked solutions containing those names. This is useful
evidence for one recurring context. It also identifies a
missing decision about **when** to allocate work to it.


## A general equation can disappear before the solver runs

X5 does run function experiments. A `:lift` event records a
sample of general equations and tries substitutions using
concrete functions. Only successful **specializations** enter
`agenda-lifted` for exploratory use and get nominated for the
measured deployment decision. The complete general pairs stay
in the journal in this version. Reopening bodies in X6 alone
therefore cannot close this part of the learning loop.

### Do more hours make the equations available?

[All eighty releases](results/functions-x5/incidence/lifts.tsv)
of [the original factorial](x5-releases.md#when-can-an-old-operation-take-a-new-function-as-an-argument)
are now available. By hour ten, 1,381 lift jobs have produced
1,888 general equations across eight learners. Removing exact
duplicates within each learner leaves 1,741. There are also
7,195 records of specializations in the acquisition histories.
At the same releases only one equation is deployed. Its left
side has no free function argument. At no hourly checkpoint
does such an argument occur on a deployed left side.

There are two separate restrictions. First, **neither side
can establish a usable pair if the other side is unavailable**.
Reconstruct each general pair as recorded, and check the
current definitions and scope of both sides. At hour ten all
1,741 pairs can be read in their respective archives. None can
be read in the deployed general scopes. Even allowing both
deployed dictionaries together leaves zero usable pairs, as
it does at the other nine hours. Giving access to the pending
names and the archived abstractions along with the general
dictionary makes all 1,741 pairs visible again.

Second, consider an individual proposal. Deduplicate the shorter
sides within each learner. In the archives 866 of the 930 distinct
sides have a free function variable and a compatible signature
for a single sequence input with integer or sequence output.
Testing only the names and current definitions on the shorter
side leaves just nine visible sides in deployed general scopes
and 22 in both scopes together, even before checking signatures.
These are counts of opportunities, with possible overlap between
learners. This is the motivation for measuring explicit
nomination of a side and then separately pricing its effects.

### Would access to a single side have helped?

[Restore](README.md#does-a-general-equation-survive-deployment)
the eight two-hour releases of the function stream. Let a
shorter side compete as an untrusted program whenever it can
be used on its own with the deployed general names and the
data signature of the tasks. These are historical observations,
never certificates of interchangeability. Three dictionaries
allow two, four and two suggestions respectively. The other
five allow none. Run ordinary joint search both ways on the
same 128 problems and their 128 changes of input distribution.

The [corrected solver](results/lift-releases/current/prices.tsv)
opened 1,002 such placements, spent 49,418,951 cells trying
them and held **no** answer from them. Checked solves went
from 973 to 969, with 124 errors either way. The total bill
rose by 7,438,629 cells. The [earlier solver](results/lift-releases/early/prices.tsv)
kept the explicit suggestions during fallback. It opened
1,402 placements and lost two checked decisions instead of
four. No placement succeeded there either.

This comparison needs its own baseline. Using the **original**
X5 scores for the off arm would have credited the experiment
with other solver improvements and errors. [Changing the
solver alone](results/lift-releases/current/changes.tsv)
changed costs on 911 decisions, gained 17 checked answers,
lost three and introduced eleven wrong answers. In the
[matched scoring check](lift-current.py), both implementations
reproduce every decision of their own off arm, including
search, verification, judgment and the program. The two off
arms differ in cost on 84 decisions of `f31981`, the only
one of these eight with a deployed specialization. None of
those changes affects the program or the verdict.


## What must an unknown body return?

Consider an ordinary definition that the agenda learned at
job 6,724 in `n31981`. It tabulates over a list `xs` and calls
its argument on the element, list length and index. The first
[transfer example](make-functions.py) of problem
54 starts with the list `(1 -4 3 5 -4 4)` and asks for
`(13 -21 29 44 -18 39)`. The first call must return 13 when
given `(1 6 0)` in this outer environment. We can ask that
question of the entire space of functions **before** choosing
a body. Every program on another branch of this split fails
the original example. Asking further questions in advance
might waste the budget.

On this problem the lazy joint solver exhausts 5M
cells. Looking only for contradictions still exhausts 5M.
Putting the first answer on each new search tree yields
`x + (n + (x*n + i))` in 1,060,572 cells including verification.
There were two insertions and zero contradictions. The definition
and all three runs are recoverable from the hour-two archive and
[per-task changes](results/required/tables/changes.tsv). The
extra tests below found no counterexample to this solution.

### Which observations are necessary?

[The interpreter](../../v2/required.lisp) works on the actual
call and an exact equality to an output column. Each application
of an unknown function returns a symbol. Its key is the function
slot together with **everything** the body can observe, including
any permitted captures. Slot names, inputs and captures all
matter. The same arguments to two different holes need not have
the same answer. Different symbols can later denote equal values.

The ordinary implementations of `tabulate`, `fold`, `scan` and
`call` can pass these symbols around. For instance, a result
vector may constrain every state of a scan. If a state later
becomes concrete, the solver checks the resulting applications
again for agreement. A fold giving only its final value frequently
leaves the preceding state unknown. An unknown conditional and a
handler can hide whole subcomputations. A program is free to fail
inside a protected expression. No value is required from that
computation. Library implementations and their dependencies must
still be present, checked and executable.

Selection gives a useful distinction. If a predicate sees just
the element of `(3 5 3)` with the same captures, the two threes
must move together. A filter that returns `(3)` is impossible.
If the predicate can see the index, it must drop the five, but
either three could be retained. Picking the first possible
embedding as a required answer would be a bug. The implementation
checks order and counts the multiplicity of each group that is
forced to move together. This may leave genuine contradictions
undetected.

Only a contradiction discards a placement. Interpretation and
preparing the prefix together can spend up to an eighth of the
remaining local allowance, capped at 100,000 cells. A depth,
work or execution limit leaves the prior search intact. The
prefix is built privately. It cannot be inserted into an old
decision tree on resuming after a counterexample. A rejection
derived from one of its questions is still a rejection of the
corresponding class and can be recorded under the usual scope
and grammar checks. Any answer has to pass ordinary execution.

A [small language check](required-check.lisp) enumerates bodies
in 18 contexts. It uses the VM to produce input/output examples,
asks the new code for required answers and re-executes the bodies
on those questions. On [8,873 combinations](results/required/coverage.tsv)
with some defined behavior, all 755,026 forced answers agreed
and no fitting combination was rejected. The 202,636 faulting
executions supplied no target. Several contexts gave zero
required answers. These include a conditional, a handler and
a nested operation with an unobserved intermediate result.
This is a check for unsound conclusions on that finite language.
It cannot certify completeness or arbitrary programs.

### Frozen X5 dictionaries

Each of the eight two-hour models from the harder function
study gets the same joint solver for this test, even if it
learned without joint search. Only proof and prefix use change.
Each sees 128 transfers and the paired changes in support.
The 2,048 decisions are repeated measurements. There are 128
underlying expressions. Costs include failures and verification.
Training, reconstruction and the independent judge are separate.

| Procedure | Checked | Wrong | Gained / lost against lazy | Saved cells | Saved cells on common successes |
|---|---:|---:|---:|---:|---:|
| Lazy search | 973 | 124 | — | — | — |
| Reject contradictions only | 983 | 124 | 10 / 0 | 41,279,329 | 17,970,647 |
| Also ask the first required question | 993 | 124 | 20 / 0 | 95,690,273 | 48,937,052 |
| Ask every required question | 991 | 124 | 23 / 5 | 112,197,148 | 60,428,683 |

These are the [first service measurements](results/required/tables/arms.tsv)
at `requiredAnswers`. The [later accounting correction](protocol.md#cost-of-a-failed-subsequence-test)
requires a separate check. Of the [20 gains](results/required/tables/pairs.tsv)
with one question, 19 are answers from joint calls and 14
occur on tasks where some placement was contradictory. The
other route can also benefit from a cheaper failure. Twelve
gains are on transfers and eight on changed support. There are
18 distinct task IDs and 12 distinct underlying recipes. The
first training order supplies 17 gains, the second three.
Two models get more expensive and two have no eligible plans.
Asking every question saves the most work but loses five
previously accepted answers and changes which tasks are wrong.

With one question the proof ran on 922 decisions. It found
729 contradictory placements, hit its allowance 117 times
and entered 973 answers. The 21,274,204 cells of inference
are part of the 365,403,047 spent on joint calls. Without
the proof the same route spent 522,646,364. Increased work
elsewhere absorbs part of the savings. The total falls from
5,710,035,122 cells to 5,614,344,849, about 1.7 percent.
There is no general guarantee about the balance of the split.

### Hidden functions

[The first two panels](results/required/tables/pairs.tsv) have
192 problems in total. Asking one question in ordinary joint
search gives two additional solutions (94 to 96) and saves
22,856,350 cells. Rejecting contradictions alone gets both.
With the shorter equation sides enabled there are 97 successes
either way, and asking the extra question **costs** 6,984,197
cells. Both-side search also stays at 97 and costs 7,594,573
more. All these arms return 11 wrong fits.

On a [fresh 96](results/required/third) the ordinary joint
solver stays at 45, saving 4,029,102 cells. Both ways of using
the equations go from 49 to 50, with one wrong fit throughout.
They recover the same problem, number 70, by different routes.
One finds a scan from a decremented initial value. The other
maps decrement over a sum scan. Both runs recorded conflicts
and **zero** inserted questions on that task. Crediting the
new solution to a better choice of question would be misleading.

### Would the accepted answers still pass?

After looking at these results we reopened every fit, first
checking the original verdict. For X5 the [additional inputs](results/required-stress/inputs.tsv)
include all 232 examples from the other distribution for the
same recipe and a separate panel of 790 lists. These cover the
full box of lengths 2–4 with values from −2 through 2 and some
constant and alternating lists of lengths 8, 11 and 14. For the
hidden functions use lengths 0–3 with the same values and vary
any initial scalar too. No teacher rows were discarded. Some of
these inputs can coincide with existing tests. The solver has
no access to the new results.

The stricter test [removes 16 X5 passes](results/required-stress/tables/arms.tsv)
from each procedure, 11 caught by the paired inputs and seven
by the box, including two caught by both. An example is
[transfer 49 in n31981](results/required-stress/n31981.tsv).
On `(-2 -2)` the teacher returns `(2 2)` and the solution
returns `(2 0)`. It passed its original judge and the paired
support. The stricter counts for lazy and one-question search
are 957 and 977, each with 140 wrong. [All 20 gains survive](results/required-stress/tables/pairs.tsv).
No additional hidden-function fit fails. These are still finite
checks. In particular the additional examples cannot repair an
incorrect fit without another search.

## When a reply determines the next question

Consider a learned equation that asks for `g(f(x)) = y`.
If `f(x)` is still missing, there is no particular input to give
to `g`. Picking a representative implementation of `f` and imposing
its answer on the other candidates could lose solutions. Instead
ask the whole class for `f(x)` and **split it by that answer**.
Within a branch with reply `v`, `g(v) = y` is compulsory.
If the two calls are to the same function and `v = x`, the first
answer settles the second question too. No candidate body has
to be picked to see that a branch is impossible.

This is a general way a conflict can persist. It depends on the
earlier replies in the branch, the syntax and the examples. An
extra example preserves the old rejection. A *new grammar* may
have programs that answer the question differently, and these
still have to be explored. A true leaf in this procedure means
only that one necessary observation held. Testing the entire
requirement and the ordinary independent checks are still required.

### What the kernel retains

On a placement for which there is already a concrete necessary
answer, use the first one. Otherwise start from the first call
result constrained by the output and trace back only the calls
that compute its arguments. Leave out unrelated evaluations.
An unresolved ancestor without a definition prevents this
inference. The choice of the first request is bounded. It can
miss a different useful observation on a later row.

* [Reconstructing the questions](versions/dependent/SHA256SUMS)
  uses the list in forward order. A request is resolved from
  the shared answers on the path every time it is visited.
* [Retaining the prefix](versions/answerTail/SHA256SUMS) also
  stores the earlier substitutions, the unanswered question and
  the work still to do. The result of that question belongs to
  a child. Siblings can therefore share the prefix. The procedure
  still checks for aliases among *all* earlier questions.
* [Including computations](versions/computedTail/SHA256SUMS) can
  also carry `g(1+f(x))` through this process. A pure, strict
  data operation of the interpreter can wait until the replies
  fix its inputs. It can be the last check too. This handles a
  noninvertible operation such as a remainder without inventing
  an inverse. An unresolved conditional, fault or exhausted
  budget leaves the corresponding work open.

The test of [6,901 questions](results/dependent/continued/chains.tsv)
checks every next request for agreement with a fresh traversal
and applies the actual body in its captured environment.
Reconstruction, continuation and computation all use the same
solver for the remaining requirements.

### Measuring both successes and exhaustions

The [syntax enumerator](dependent-minima.lisp) substitutes all
completions from each finite grammar into the surrounding
expression. It uses no decision graph. For every output vector
it records the minimum price. It also asks about inconsistent
rows and absent vectors. Each method must recover the minimum,
agree on unsatisfiability within the bound and independently
evaluate each returned program.

| Grammar set | Procedure | Tested | Splits | Cells |
|---|---|---:|---:|---:|
| [Original eleven](results/dependent/tables/minima.tsv) | First concrete answer | 26,353 | 72,806 | 7,825,182 |
| | Reconstruct | 12,662 | 74,406 | 6,463,111 |
| | [Retain prefix](results/dependent/continued-tables/minima.tsv) | 12,662 | 74,406 | 6,330,340 |
| [Extended to 23](results/dependent/moreOps-tables/minima.tsv) | First concrete answer | 42,733 | 121,154 | 14,630,925 |
| | [Retain prefix](results/dependent/moreCalls-tables/minima.tsv) | 29,042 | 122,754 | 13,146,191 |
| | Include computations | 21,366 | 124,686 | 11,568,063 |

The first test enumerates 104,667 programs. It has 465 distinct
solvable target columns across grammars and 250 misses. The
extended set includes the first test, with 174,645 programs,
999 solvable columns and 477 misses. The target of an operation
on two arguments is particularly useful. In `two-inputs` the
cost fell from 3.29M to 2.16M with the additional calculations.
For `compare` it increased from 97,927 to 179,779 cells.
A comparison can accept many replies. Splitting them before
trying an inexpensive completion can lose time. No general
logarithmic claim follows from the improvement in aggregate.

### Conditional answers in service

A pricing error affected the previous forced-answer experiments.
When the requested output of a filter was missing an element
of the necessary multiset, the test could exit before billing the
passes over the sequences. The [correction](protocol.md#cost-of-a-failed-subsequence-test)
adds 31,888 cells across 1,152 of 3,456 hidden-function decisions.
All returned programs and verdicts agree with the earlier experiment.
No price changed in the 8,192 X5 decisions. The historical tables
above preserve the original bills. All comparisons below use the
corrected prices.

The [service comparison](results/dependent/tables/service.tsv)
keeps the learned equations, search cap, ordinary reserve,
evidence check and input selection fixed within each pair. The
baseline follows an already concrete necessary answer. The
challenger retains the path to an answer that becomes concrete
after another call returns. The following table counts tasks once
per setting. Its rows overlap.

| Population and allowed sides | Decisions | Checked, before → after | Wrong, before → after | Programs changed | Cells saved | Saved on common checks |
|---|---:|---:|---:|---:|---:|---:|
| Development, calls only | 288 | 141 → 141 | 12 → 12 | 0 | 0 | 0 |
| Short side | 288 | 147 → 151 | 12 → 12 | 13 | 58,159,526 | 37,641,228 |
| Both sides | 288 | 147 → 150 | 12 → 12 | 13 | 53,275,091 | 35,447,926 |
| Eight X5 deployments | 2,048 | 993 → 993 | 124 → 124 | 0 | 50,300 | 129,048 |
| Reserved, calls only | 192 | 103 → 103 | 6 → 6 | 0 | 0 | 0 |
| Short side | 192 | 107 → 114 | 6 → 7 | 18 | 67,502,479 | 26,979,796 |
| Both sides | 192 | 107 → 114 | 6 → 7 | 19 | 66,321,458 | 26,670,308 |

The repeated [development checks](results/dependent/stress/paired.tsv)
include an exhaustive small box and the tests on the paired X5
inputs from the earlier experiment. In X5, 16 more errors emerge
under each policy. Only 977 of the 993 answers still pass. Each of the eight
deployments has at least one such failure. The relative result
stands because all programs agree. Reconstructing the question
from the beginning on every split avoids 79,426 ordinary tests
but costs 1,035,003 more cells and changes four programs. Saving
the prefix reduces the work on follow-up questions from 35.47M to
10.69M and reduces the interruptions on them from 177 to 39.
This yields a saving under 0.001% of service cost. The X5 evidence
for this particular improvement is weak.

In development the short direction gains two checks in the
second draw and two in the third. None are lost. Allowing delayed
primitive computations gives identical deterministic service rows
on the hidden functions, and identical programs, prices and
verdicts on X5. I kept the simpler continuation. The [decision
and draws](protocol.md#reservation-of-further-hidden-function-tasks)
preceded the reserved comparison.

The [fourth and fifth draws](results/dependent/new-stress/paired.tsv)
use the same six strata with previously unseen teacher fingerprints.
Of 192 tasks, the short direction changes the price on 97, lowers
it on 56 and saves 7.33% of total service work. The fourth draw
gains three checks. The fifth gains four and adds one wrong
program. All seven gains occur on both sides of the comparison
between short and unrestricted contexts. They are seven distinct
tasks. None fails on the additional small inputs. Across these
draws the solver follows a further necessary question on 168
tasks and closes at least one branch by contradiction on 62.
The proof itself becomes **more** expensive, from 0.72M to
19.05M, but the callback search including that proof saves
15.87M and performs 317,729 fewer tests. Some savings come
later in the solver, when that search has already returned
an answer.

### Did the new programs learn the intended computation?

These are [all changes](results/dependent/new-stress/changes.tsv)
from miss to fit with the short direction on the two reserved
draws. Let `a` be the state before processing an element `x`,
and `b` the state afterwards. Each computation starts at the
given initial value. A learned `hof_19` implements elementwise
application by ignoring the previous state of a scan. The
[teacher definitions](make-latent.py) and
[recipes](results/dependent/teachers) are independent of the
learner. The following reductions apply to mathematical integers
on completed evaluations.

| Draw, index | Teacher and returned expression after simplification |
|---|---|
| Fourth, 24 | Fold with `b = 2x − a`, then return one minus the final state. |
| Fourth, 35 | Multiply by `x+1`, then increment the final state. The learned update distributes this to `a + ax`. |
| Fourth, 79 | Fold with `b = 2a − x`, then decrement the final state. |
| Fifth, 15 | Use that last update, emitting `3b` at each step. |
| Fifth, 29 | **Wrong.** Multiply, then return the product if it exceeds the initial value. The teacher compares against zero. With initial value 1 and input [1] the program emits [0] and the teacher emits [1]. |
| Fifth, 64 | The teacher raises `−1−x` to the fourth power. The program computes `(1+x)⁴`. |
| Fifth, 65 | Update `b = a − x²`, then emit `b²`. |
| Fifth, 89 | Double the input and use `b = 2(2x) − a`. |

For the [development changes](results/dependent/stress/changes.tsv),
third 36 uses idempotence of clamping below at one. Third 69
first combines `2x` and `x` into `3x` and then uses `6x − a`.
The program instead triples the doubled input inside the update.
Second 6 increments every prefix sum by two. Second 46 computes
the absolute value of a sum `s` via `(try (/ s (/ 1 s)) s)`.
For negative integers the inner floor quotient is −1. For one
it is one. For integers above one the outer division faults, and
for zero the inner one does. The fallback returns `s` in both
cases. The [direct replay](results/dependent/scan-answers.txt)
includes large signed integers and empty sequences.

This is a case where sharing a deduction pays on new problems
with a known source of structure. The counterexample on fifth 29
also explains the limit. No refinement of the same eight examples
can refute that program if it satisfies them all. The distinction
requires another observation, a restriction on allowed captures
or a different preference among surviving programs.
