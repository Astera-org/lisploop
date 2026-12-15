# Finding where a function argument belongs

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

## Learning the missing arguments during discovery

### A small case that can be followed by hand

The [recorded run](results/functions-pilot/scan.txt)
starts without library entries. Nine exercises ask for the sequence
of states of an update. On a negative input, the update can set the
state to the element, subtract it, square it, or perform one of several
other computations. On a nonnegative input the state is unchanged.
The solver gets 16 input/output pairs for each task. All nine programs
also pass six additional examples. The record of accepted solutions
is the input to [the learner](../../v2/bindings.lisp). The generator of
the examples is outside that process.

One common definition emerges. It keeps the test and state transition
and abstracts the calculation inside the negative branch. Here is the
definition followed by the call found on the tenth task, with the
binders renamed for clarity.

```lisp
(scan 0 (lambda (state x) (if (< x 0) (call update state x) state)) xs)
(lift_0 (lambda (state x) (- (length xs) x)) xs)
```

The update in this call depends on the original sequence, a free
input outside the step. Its spelling in the fixture is `v0`, a name
that the solver itself can use for a binder. The name must survive
abstraction, fitting the argument at a new site and executing the
answer. Every result passes the six additional examples and
[200 independent checks](callback-loop.lisp)
including empty sequences.

| Available search on task ten | Winner | Search | Paid, including verification |
|---|---|---:|---:|
| Primitives | Scan | 239,988 | 245,470 |
| Add the definition to ordinary search | Scan | 247,923 | 253,405 |
| Search inside the call and examine the same trace | Callback | 7,355 | 14,145 |
| Also consider different traces | Callback | 7,390 | 14,180 |

The nine searches cost 1,021,401 cells. Finding the definition took
10,236 more and saved 162 bits over the accepted programs. At the
saving of 231,290 cells over cold, five such calls would cover that
entire 1,031,637-cell cost. We have **one**. If the first nine answers
were wanted for their own sake, the extra cost of extracting the
definition is already covered. Judges are separate. This experiment
installs the learned definition directly so it measures availability
to the solver. The agenda has a further decision about deployment.

### What the switches do

* `--infer-callbacks` adds a bounded step to
  [learn-abstractions](../../v2/agenda.lisp). Pairwise typed alignment
  identifies differing computations under common binders. Repeated
  disagreements with the same operands and scope share one parameter.
  The arguments can capture task inputs. The current grammar permits
  one to three explicit inputs per function. Distinct canonical
  solutions are the source of support. Check the proposed calls,
  compare actual description lengths and choose a compatible set
  of profitable uses. A cutoff gives no partial dictionary. The
  campaign can test proposals passing this step. None is automatically
  admitted on the strength of the compression.
* `--open-calls` enables [the joint search](../../v2/demand.lisp).
  It starts with an in-scope result-compatible definition and a
  type-compatible assignment of its ordinary parameters to root
  inputs. The present limit is four injective placements per
  definition. The interpreter poses demands on its missing
  functions. A choice made early in a scan, fold or condition can
  change which arguments the interpreter asks about later. The
  solver can compare programs that make different choices as well
  as alternatives agreeing on the observed calls. It charges a
  bounded share of search to this route, tests the reconstructed
  program and subjects it to normal acceptance and rival checks.
  Finite budgets bound both the search and this review.
* The two switches are independent and off by default. Existing
  higher-order operations are also eligible. One can obtain a
  gain when the new learner is off. Conversely a proposal can
  change exploration, even when the active grammar never uses it.

### A chart must determine the arguments of its answer

A refusal during training exposed a defect in the older higher-order
pullback. The chart at the root grouped 32 sequences by a learned
version of their first element, with zero for an empty input.
Eleven representative sequences remained. A learned `where`
tested a predicate on the **whole sequence** and each element.
It fitted those representatives and failed when expanded back to
32. The evaluator needs the hidden sequence to compute the chart.
Giving the synthesizer that same sequence as an argument violates
the reason that a single representative suffices.

[hof-bindings](../../v2/synth.lisp) now takes its arguments from
`problem-leaves`. The remaining environment is still available to
evaluate a compound coordinate. The [regression](../../v2/tests/bindings.lisp)
uses a sign predicate. One sequence of each length happens to have
the desired pattern, another of the same length does not. The
length alone cannot supply the sequence parameter. A compound
sequence of positions can supply it, and the program returned
through that chart fits every original row. Five of eleven checks
failed before this change. All eleven pass after it.

In a [paired replay](results/functions-pilot/replay.txt)
both solvers started after the same 1,204 jobs and 9,384,292,184
cells. The old one reproduced the refusal on training task 1180.
The corrected one spent 5,000,250 cells in the job and reported
`unsolved`. The root check remains strict. I stopped the other
learners, preserved [all eight starts](results/functions-pilot/stopped.tsv)
and restarted from scratch. The interrupted starts account for at
least 109,770,975,934 cells through their last committed states.
These costs are part of development. They do not enter individual
training curves. Earlier X5 studies predate this repair. Their
recorded outcomes stand for those versions only.

### Did a potentially useful name ever get a trial?

Two more orders of the functions population, 45247 and 50417,
supply a development experiment. Both start with an empty library.
I stopped each at 1,600 jobs. At this point the two general
dictionaries contain two and one entries respectively. None has
a function parameter. The [learning cost](results/isolated/learning.tsv)
is 26,534,766,374 cells in total.

The [journal and independent trials](results/isolated/trials.tsv)
show that the seven and five definitions inferred by abstracting
arguments all reached a placement campaign. **None received a
general nomination.** Some definitions recur in both orders. The
evidence concerns twelve opportunities, with no claim of twelve
independent discoveries.

[Placement](../../v2/agenda.lisp) starts by trying proposed names
together. It then prices groups taken from checked programs in
that trial. A good name may never appear in the group list
because another name got there first, because the trial ran out
of budget, or because of a change of schedule. To measure the
size of that problem I tried each name by itself on top of the
**final** release, on the 64-case module panel in each order.
This is a check of potential use. The release at the time of
nomination can differ. I also used the same number of earlier
higher-order proposals from the other discovery mechanism.

| Scope addition and solver | Limit per task | Checked answers calling the new name | Single-name trials passing the utility test | Passing and called |
|---|---:|---:|---:|---:|
| Learned argument, ordinary pullback | 1M | 3 | 12 | 1 |
| Learned argument, joint call search too | 1M | 14 | 2 | 0 |
| Other proposal, same joint solver | 1M | 9 | 4 | 0 |
| Learned argument, ordinary pullback | 5M | 3 | 12 | 1 |
| Learned argument, joint call search too | 5M | 18 | 4 | 2 |
| Other proposal, same joint solver | 5M | 12 | 4 | 0 |

Each row represents 12 trials with 64 decisions each. [The
totals](results/isolated/totals.tsv) count a
task once within a trial even if the program uses a name twice.
The test vetoes any worse verdict. Absent such a loss, it accepts
an improved verdict, or positive savings both overall and on shared
successes. At 5M the two names with direct support in order 45247
abstract a predicate over positions and a step in a scan.
`disc00201` wins three additional cases, each calling it, at a
net cost of 8,766,257 extra cells. `disc00202` removes one wrong
answer, at a net cost of 9,559,837. This does not establish that
the second change corrected the answer by invoking that definition.
Neither result by itself repays discovery.

### How could an unusable name pass every trial?

The other two passes at 5M require two distinct sequence arguments.
Each panel problem supplies one. The two routes for placing a
higher-order operation at a root assign distinct leaves to its
data parameters. The ordinary grammar here cannot generate a
function argument. A transformed input also starts with a direct
placement. I tried [two controls](inactive.lisp)
asking for four distinct sequences. One also returns a Boolean
sequence, a type absent from all the root goals. Both pass the
same utility test at **both** budgets in **both** orders. No checked
answer uses either one. The [paired control](results/inactive/ineligible.tsv)
still passes with both higher-order routes turned off.

There is a specific mechanism. On problem 46 of the first panel, the
[first differing price](results/positions/before.tsv)
is for tabulation at exactly 53,116 cells. The original rule checks
whether **any signature** in scope returns a sequence. In the
presence of such a name it delays a search over positions until the
element subproblem has spent 12 million cells. Without the name, it
can try those maps after size three. The price of the next tabulation
step is 50,000 in the latter case and 74 with the unusable definition.
A miss at 1M becomes a checked answer for 971,976. It uses only
tabulation, length, indexing and arithmetic. Both orders of replay
give the same traces.

The checked-use filter protected the actual nomination step against
these isolated cases. **Removing that filter to rescue missed names
would introduce false credit.** A real name can also meet the use
criterion once and receive much of its apparent benefit elsewhere
through the same effect. The [reproduction](README.md#observe-the-first-change-in-scheduling)
checks both the original result and the intervened price.

### What should qualify as a possible use?

A global check on the types of *available names* was determining
whether two local search steps could compete. I tried looking for
a sequence producer in the actual element bank (`groundMaps`)
and dropping the library test altogether (`localMaps`). Both
abolish all six spurious wins with the joint caller on, but costs
still change on 48 decisions at 1M and 96 at 5M. They still pay
for attempting to assign inputs to the unusable names.

Both callers now count distinct supplied terms of each requested
data type. A direct placement requires an injection. With monomorphic
parameters and exact types, there is an injection exactly when
there are enough terms of every required type. A transformation of
an input starts from such an injection. Distinct variables count
separately even if their observed values coincide. Guards and evidence
about the desired output play no part in this check. When there
is at least one legal placement, keep counting *all* its alternatives
before inspecting which observations they explain.

With this check and the local schedule (`placed`), the
[unusable-name controls](results/positions/controls.tsv)
change **no solve costs or decisions** at either allowance in
any of the three route configurations. With the routes off, the
[first price trace](results/positions/after.tsv)
also matches all the way to the end. [Rerunning the actual definitions](results/positions/placed/isolated/totals.tsv)
still gives 14 checked uses at 1M with joint calls. No individual
inferred name now passes. At 5M only `disc00201` in the first
order passes. It gains three checked answers at an extra 8,216,213
cells of service.

### How much can a position map cost?

I compared the alternatives on [ten computations](map-trials.lisp)
including clocks supplied as integers or by the length of a
sequence, stride-two recurrences, mirrors, padding and pointwise
functions. Each gets six and 24 demonstrations, two budgets and
96 further checks. The intervention adds a definition needing
two distinct sequences. None of these tasks has two. Each row
below therefore represents forty paired decisions. No arm
returned an incorrect program on the checks.

| [Policy](results/positions/maps/service.tsv) | Checked, empty / addition | Map attempts, empty / addition | Exceeded local allowance, empty | Total cells, empty / addition |
|---|---:|---:|---:|---:|
| Original | 36 / 23 | 28 / 8 | 6 | 22,302,756 / 54,909,251 |
| Local schedule and placement | 36 / 36 | 28 / 28 | 6 | 22,302,756 / 22,302,756 |
| Price at 50,000 and compete with element | 35 / 35 | 24 / 24 | 9 | 24,880,347 / 24,880,347 |
| Price at the whole map reserve | 30 / 30 | 24 / 24 | 6 | 61,233,827 / 61,233,827 |
| No maps | 16 / 16 | 0 / 0 | 0 | 72,596,586 / 72,596,586 |
| Local schedule, hard allowance | 35 / 35 | 28 / 28 | 0 | 22,319,712 / 22,319,712 |
| Also share conflicts | 35 / 35 | 28 / 28 | 0 | 22,123,431 / 22,123,431 |
| Also use size-one addresses | 34 / 34 | 28 / 28 | 0 | 23,499,207 / 23,499,207 |
| Also interleave growth and use | 35 / 35 | 28 / 28 | 0 | 22,952,224 / 22,952,224 |
| Also share missing domains | 36 / 36 | 28 / 28 | 0 | 21,578,948 / 21,578,948 |
| Last method without shared conflicts | 36 / 36 | 28 / 28 | 0 | 21,789,353 / 21,789,353 |

The local reserve was a third of the step budget, up to a million
cells. [Six of the original searches](results/positions/maps/raw/quotientCalls.tsv)
exceeded it by a combined 23,695 cells. Spending was checked between
batches. The outer task deadline held throughout. A nested ledger
limit now protects the rest of the step even during a recursive call.
That change alone costs the larger ordinary mirror at 1M.

### When do two position searches ask the same question?

Look at [the earlier answer](results/positions/maps/raw/placed.tsv)
for that mirror. Before using a fallback on the second half,
it reads position `i + floor(i/n)` where `n` is the input length.
Plain `i` does exactly what is needed on the first half. The
address search had excluded **every** size-one coordinate.
Allow these, then start using the coordinates already paid for at
each price before buying more. For this particular question the
earlier search used the entire 200,000-cell coordinate allowance
first. With the direct index there were 69,002 cells left for a
subproblem needing 69,865. Interleaving gives the new
[direct solution](results/positions/maps/raw/levelMaps.tsv)
at 538,337 cells. It also loses the smaller *negated* mirror.

The latter search now asks for an expression on exactly the same
27 missing positions twice, spending 150,000 and 48,751 cells.
It runs out of time before trying a recurrence on the output. For
a fixed tabulation attempt, once all the defined positions agree,
the **mask of missing positions** determines the entire remaining
question. Its available arguments and desired values are fixed.
[The implementation](../../v2/synth.lisp) schedules that question once
and charges for comparing masks. Each outer program can still be
checked. A failed attempt is local to the job. There is no new
memoized claim of impossibility. The [six actual reuses](results/positions/maps/uses-padMaps.tsv)
allow the other route to win again on the negated mirror.

There is a second equivalence. A sequence element and an address
reading explaining it refer to **the same rows**. A pair with
different desired values refutes every single reading that gives
equal values on those rows. Even before building a column, this
refutes variable padding if *both* addresses are defined. If one
is missing, try the padding problem first. The common
[coordinate test](../../v2/separators.lisp) can then check a fixed
reading against the same row pairs used by charts. This gives
6,165 early hits over 15,176 addresses in the last shared method.
Another 657 hit a prior pair when testing the complete reading.
The count refers to visits, including repeats of the same pair.

In a [finite check](results/positions/maps/equality.tsv),
all 16 binary targets of length four meet three sets of source
sequences and 625 candidate maps each. In both orders of the
sources, the surviving readings agree with the earlier dependency
and support rule on all 5,952 constructible columns. No early hit
rejects any of the 11,776 cases allowing arbitrary padding. This
is an argument for sharing the witnesses within one element goal.
The finite experiment says little about how often that goal is
useful elsewhere.

### Does better scheduling on mirrors buy anything on new questions?

At the first common work mark on the function study, take the
eight actual dictionaries and give them 192 other validation
questions each. Keep the two budgets separate. This is development
data. The independent unit is a question, even when the same
mistake appears with several dictionaries.

| [1,536 decisions per cap](results/positions/outside.tsv) | Checked / wrong, 1M | Checked / wrong, 5M | 5M total savings vs original | 5M savings on common successes |
|---|---:|---:|---:|---:|
| Original | 498 / 51 | 679 / 63 | — | — |
| Test the ground bank | 494 / 51 | 678 / 66 | 12.76M | 1.44M |
| Local eligibility and hard allowance | 493 / 53 | 678 / 69 | 7.63M | −11.84M |
| Shared conflicts, coordinate levels and one padding question | 494 / 54 | 678 / 69 | 13.29M | −7.77M |
| No map search | 498 / 51 | 679 / 59 | −3.91M | 5.46M |

The last shared method loses four checked answers at 1M and one
at 5M. [Every new mistake](results/positions/changes.tsv)
comes from validation question 189. At 5M six earlier misses
now stop early with the wrong answer. These decisions alone
save 23,572,833 cells. **The sign of the saving reverses**
when those decisions are removed. This remains a loss of accuracy
even if one gives no value to resolving misses.

The [recorded answer](results/positions/example.tsv)
from the placement experiment illustrates why. The desired scan
starts at the first item, doubles the state each step and resets
it to zero if the current item is larger than twice the state.
The solution found for `n31981` only looks at the first item and
the position. It keeps doubling a positive initial value and
otherwise returns zeros. The input `[1, 5]` already separates them,
giving `[2, 0]` versus `[2, 4]`. All 32 demonstrations agree.
One of the 200 checks fails despite an evidence score of 1,157.5.
Evidence about the number of matching values can greatly overstate
the evidence for dependence on a particular input.

### What repeats on two additional draws?

I froze the position schedule before asking for the next two
validation sets. These 384 new questions went to eight dictionaries
each at two budgets. The 3,072 decisions per column include repeated
observations of the same teacher. None of these runs trains a new
library. [The totals](results/confirmation-positions/out/totals.tsv)
show the incremental changes. An entry gives checked decisions,
wrong answers and the reduction in total search cost relative to the
original solver. A negative saving means more work.

| Solver at service time | 1M per question | 5M per question |
|---|---:|---:|
| Original, `quotientCalls` | 947 / 62 | 1,427 / 73 |
| Local eligibility and hard limit | 942 / 62, −5.48M | 1,428 / 82, −44.31M |
| Also interleave and reuse padding | 945 / 62, −4.33M | 1,428 / 82, −43.91M |
| Also share conflicts | 947 / 62, −3.30M | 1,428 / 82, −36.03M |
| Also test required outputs of calls, `probes` | 953 / 62, +8.35M | 1,443 / 82, +41.76M |

There are two effects. **Checking a necessary output before trying
to implement a function helped here.** From the penultimate row to
the last, 6 and 15 more decisions passed. No checked answer was lost,
no new one was wrong and the solver saved 11.66M and 77.79M cells.
All of that change is in the four dictionaries using joint search.
On the other four every recorded field agrees. The next section
explains this test.

**Scheduling the position search earlier still has a price.**
At 5M the [overall changes](results/confirmation-positions/out/changes.tsv)
include 17 gains on seven questions, one loss on a question also
gained by other models, and nine new errors on two other questions.
The latter account for 15.91M of the 41.76M saved. Savings on the
1,426 common successes amount to just 0.31M. Both errors occur on
the first draw. The second gained eight decisions, lost none and
had no new errors. At 1M there are nine gains on three questions
and three losses on three others. Restricting the comparison to the
376 previously unseen and unique printed teacher expressions
preserves every verdict change. This exclusion says nothing about
extensional equivalence.

For [one of the affected models](results/confirmation-positions/examples.tsv)
I recovered the actual programs, then repeated each decision without
instrumentation. On question 83, the teacher tests each input to
decide which positions to keep. The answer builds a length from just
the first two values and the input length, and computes the list
of positions without looking at the remaining values. It fails 24
of 200 checks. On 97 the teacher starts with the first item and keeps
the state while the current item is at least the input length. It
resets to one otherwise. The learned tabulation can see only length
and the first item. For example `[3,3,0]` should yield `[3,3,1]`.
The program gives `[3,1,1]`. Nine checks fail. The original budget
order returned no answer in either case. Retaining local scheduling
protects a real independence and budget contract. It gives no
assurance that an earlier exact fit will generalize.

### Which part of a missing function problem is already settled?

A scan preserves the length of its input even if we know nothing
about its transition function. A sequence of selected positions
must be increasing, nonnegative and below the bound when that
bound is known. Both observations can rule out every function
argument at once. The proposal to share a persistent structure
across alternatives applies here without a particular choice of
conflict analysis or search order.

[The implementation](../../v2/demand.lisp) asks what must hold on
**normal return** before opening the joint search. It follows
only the checked executable of a definition built from the
supported primitives. It can inspect the extent of an intermediate
sequence, an empty reduction's initial value, components of a pair
or a fixed fragment evaluated by the VM. An unknown branch or
possible recovery must fail on both sides before it can be
excluded. Missing inputs, a stale body and a parent relation
disable the corresponding inference. Surviving calls still have
to run. In a [finite check](results/projected/proof.tsv),
ten candidate functions in thirteen contexts on forty inputs
gave 4,774 normal results and 426 faults. Of 5,523 proposed
targets, 1,772 were excluded. No exclusion removed a witnessed
answer. This test includes a change to the stored program with
the old executable still installed.

In the [twelve individual trials](results/projected/effects.tsv)
on the two final development libraries, the test ruled out 96
of 476 placements at a cost of 170,556 cells. At 1M, joint search
itself spent 18,650,454 fewer cells. Much of that time went back
to competing searches. The net service saving was 1,566,834.
At 5M it was 17,063,353. **All six recoveries** at 1M were
[answers other searches had supplied](results/projected/changes.tsv)
before the proposed addition. The 14 checked uses did not
change. Three names passed. The intervention prevented useful
work from being displaced, without improving the successful calls.

### What could the original admission decision have known?

Replay both development runs up to their last proposals of
inferred arguments. All 1,466 job decisions, meters and charges
match the journals after excluding clock and allocator counters.
Save [the seven states](results/projected/origins.tsv)
just before any group is tried. The incumbent, new proposals,
dependencies and 64 module questions are now the ones the original
learner actually faced. Repeating the incumbent and wide trial on
the original solver reproduces each original row and price at 1M.

| Solver at the original vote, 1M | Passed alone | Passed with checked use | Nominated by original grouping |
|---|---:|---:|---:|
| Original | 3/12 | 1/12 | 0/12 |
| Local eligibility and placement checks | 0/12 | 0/12 | 0/12 |
| Also reject impossible outputs | 3/12 | 3/12 | 0/12 |

In the [third comparison](results/projected/admission/campaigns.tsv)
the gains are three answers at job 285 and one at 838 in order
45247, and one at 340 in order 50417. The first two trials save
914,849 and 407,500 service cells respectively. The last spends
258,346 more. At 5M only one passes. These are separate additions
to different incumbents. Adding their gains would assume that a
different training history left all later placements unchanged.

[The new admission option](../../v2/agenda.lisp), `probe-unseen`,
gives a proposal that is eligible in only one view and absent from
all proposed groups a trial after those groups. It includes required
dependencies and charges for the extra trials. The candidate itself
must be called in a checked solution and pass ordinary utility
against the incumbent *at the time of the vote*. A helper's success
cannot suffice. A cached vector of prices cannot establish use.
The final removal trials still apply. The option treats handwritten
and inferred bodies alike and stays off by default.

### Does the extra vote help a deployed model?

I repeated two orders of the function population from an empty
archive. Both can infer operations with missing functions and
try to fill several of them together. The control proposes the
groups from the general search first. The intervention additionally
tests eligible names which appeared in no group. The two runs of
an order start with the same inputs, priority rule and prices.
Their subsequent histories can diverge. These are **pilot** panels.
We already know some of the missed opportunities. A second training
population tests the proposed remedy separately.

[Follow the proposals](results/unseen/choices.tsv)
through 1,600 jobs. A use here means a direct occurrence in at
least one checked solution during the isolated vote. Approval
additionally requires utility against the incumbent. A definition
can pass and then disappear under a removal test or in a later
campaign.

| Order | Extra votes | Saw a use | Approved | Admitted | Still active | Cells spent on extra votes |
|---|---:|---:|---:|---:|---:|---:|
| 45247 | 82 | 26 | 5 | 3 | 2 | 1.863B |
| 50417 | 70 | 11 | 4 | 3 | 3 | 2.204B |

Of the ten tested proposals from the new function-argument learner,
one got a use and passed. Five other successful additions came from
earlier abstraction machinery. A learner can also get one of the
new definitions through **ordinary** groups. That happened on
45247 by 10B. The [vote history](results/unseen/path.tsv)
ties each decision to the cost and the campaign that made it.
Interrupting 45247 at job 80 left 24 pending tests. The
[resumed run](results/unseen/raw/m45247/restart.tsv)
agreed with its uninterrupted control at job 120.

The [paired comparisons](results/unseen/paired.tsv)
use all 128 ordinary and 128 shifted questions. The first two
checkpoints are the first jobs to reach the given total charge.
Each cell under service gives checked / wrong. The cold service
gets 111 / 16. The change in total service cost includes misses,
verification and one preparation per batch. The independent judge
is separate. Positive savings favor the extra votes.

| Order | Boundary | Jobs, ordinary / extra | Ordinary | Extra votes | Saved in service |
|---|---|---:|---:|---:|---:|
| 45247 | 4B | 532 / 398 | 113 / 16 | 109 / 16 | −11.59M |
| 45247 | 10B | 1,138 / 1,071 | 120 / 15 | 124 / 13 | −5.25M |
| 45247 | Job 1,600 | 1,600 / 1,600 | 128 / 14 | 127 / 14 | +28.87M |
| 50417 | 4B | 496 / 417 | 120 / 14 | 120 / 13 | −16.16M |
| 50417 | 10B | 1,168 / 1,072 | 119 / 13 | 130 / 15 | +60.74M |
| 50417 | Job 1,600 | 1,600 / 1,600 | 110 / 13 | 133 / 16 | +189.35M |

The two controls diverged in different ways. On 45247 the extra
work increased the [training cost](results/unseen/train.tsv)
from 13.867B to 14.695B at equal job count. Service gained one
answer and lost two. The 50417 learner spent 15.076B against
13.387B. It gained 23 checked answers, lost none, made four new
mistakes and fixed one. Even if those changes had no value or cost,
the measured price advantage would take nine similar batches to
recover the extra learning work. The more expensive learner
retained 172 checked solutions in its archive against 197 for
the control. Both recovered the catalog. The number of solutions
stored is a poor proxy for service.

The [removals](results/unseen/service.tsv)
separate three explanations.

* On 45247 the new inferred definition `disc00124` tabulates its
  argument on indices up to the input length. At 4B it appears in
  19 checked answers. Disabling joint search still gives eight
  such uses through the ordinary higher-order solver and four
  additional checked answers overall. By job 1,600 it has 11
  checked uses. Omitting that name alone gains two answers without
  a loss or a new error and saves 4.97M.
* On 50417, `disc00160` asks a function of the input, its element
  and its position which positions to return. Omitting it and
  the dependent `disc00228` costs twelve checked answers and
  85.58M cells. It also avoids one mistake. Omitting the dependent
  alone changes no verdict and costs 3.81M. Neither definition
  came from the new learner.
* At that same boundary, removing vocabulary from the **control**
  raises its checked count from 110 to 119, leaves two more
  mistakes and saves 102.34M including preparation. With all
  learned guidance removed on both sides the comparison is
  120 / 14 against 131 / 14. The large effect in the full service
  includes a loss induced by the old vocabulary.

So the extra votes sometimes recover valuable structure. They
also displace other work, and the largest gain here depends on the
order and on the guidance. `probe-unseen` remains an option.

### What can be reused from a price?

The earlier admission cache could answer a question about cost.
It could not tell which names an answer used. The
[new record](../../v2/validation.lisp) keeps a copy of the observed
operators with a checked result. An empty observed list is
distinguishable from an unknown list. An observer encountering a
checked price alone has to re-run the search, reproduce the price
and register the missing evidence. Every later observer receives
its own list. Nothing here exports executable terms or reuses a
vote. Reuse still requires the same stage, ordered dictionary,
task, cap and search environment. A learned prior over all names
couples the banks and disables this equivalence.

On [four saved dictionaries](results/call-prices/repeat.tsv)
502 stage results include 109 checked answers. Seeing the calls
after seeing only the prices costs 48,969,676 cells. Asking again
after serialization costs 1,169 against 195,934,126 for a fresh
measurement. Deliberately mutating the returned lists leaves the
other observations unchanged.

Actual learning provides less repetition. I replayed both orders,
both policies and the 120-job interruption. The
[journal comparison](call-prices-journal.lisp)
checks decisions in order, including the trial outcomes that
determined each vote. It compares counters by category. Their
printed order can change when a first charge moves to a different
job. All 6,520 jobs agreed on the decision fields. The final
library, solutions, pending jobs and models agree as well. The
comparison excludes costs, clocks, transient cache contents and
the source identity itself. At equal work the stopping job can
differ.

Across the four [full runs](results/call-prices/totals.tsv),
240 observations replayed checked calls. The total fell from
57,023,708,332 to 56,930,830,096 cells. The saving is **0.163%**
including the comparisons and copies. The interrupted replica
is excluded from that total. An impressive speedup on a repeated
query overstates the frequency of that query in learning.

### Who kept the alternative?

I found a reporting defect in the first hourly omission tests.
Turning off requirement search still produced 74 retained
alternatives on 56 of 1,024 decisions. Both kinds of search use
[the same trace comparison](../../v2/demand.lisp). It unconditionally
incremented the requirement counter. The original count is now
labelled `shared_retained` in the combined study. There is no way
to tell the owner of an individual alternative from the count
alone when both searches ran.

[Replaying the same states](results/rivals/comparison.tsv)
with separate counters attributes all 74 to library calls. Under
full service another 1,024 decisions give 74 from calls and one
from requirement search. Every program, verdict and cell charge
matches. The kernel now records alternatives with the search
paying for their comparison and exposes both counts along with
the cost and hits of the projected-output test. As before, these
are local alternatives. They still need a successful substitution
at the boundary of the task.
