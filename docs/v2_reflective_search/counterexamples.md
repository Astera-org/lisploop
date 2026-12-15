# Learning from counterexamples and asking for more information

[Findings](../v2_reflective_search.md) · [Index](contents.md) · [Protocol](protocol.md) · [Reproduction](README.md)

- [Two uses of counterexamples](#two-uses-of-counterexamples)
- [Can a counterexample preserve the work of a search?](#can-a-counterexample-preserve-the-work-of-a-search)
- [Which evidence should cross a counterexample?](#which-evidence-should-cross-a-counterexample)
- [A different order exposes an ambiguity](#a-different-order-exposes-an-ambiguity)
- [Which question should the solver ask?](#which-question-should-the-solver-ask)

## Two uses of counterexamples

### An external, finite oracle

The [oracle runner](../../v2/gates/cegis.lisp) sees a prefix of the given examples. A direct attempt sees no oracle. A single checked attempt abstains on a counterexample. The iterative controls can add either the next unused example or the example that separated a proposed program or rival. A constant parameter can also be challenged. The cap is five million cells **for all rounds together**, including verification and oracle work. Eight rounds at most. Independent scoring starts after the last hypothesis is fixed. A fresh VM reads the printed programs. No hidden answer is returned to synthesis.

The table gives checked solves and wrong answers on **both** 200-row samples per task. The last column gives total extra examples for the sequential and separating strategies. [All rows, charges and statuses](results/oracle/summary.txt) include even the tasks which produced no candidate.

| Panel | Given | No oracle | Check once | Sequential | Separating | Extra rows |
|---|---:|---:|---:|---:|---:|---:|
| 61 catalog functions | 3 | 31 / 18 | 31 / 0 | 43 / 0 | 44 / 0 | 55 / 34 |
| | 5 | 38 / 11 | 38 / 0 | 47 / 0 | 48 / 0 | 33 / 20 |
| | 10 | 49 / 0 | 49 / 0 | 50 / 0 | 50 / 0 | 1 / 1 |
| 192 compositions | 3 | 5 / 57 | 5 / 1 | 10 / 1 | 15 / 1 | 188 / 117 |
| | 5 | 8 / 41 | 8 / 1 | 13 / 1 | 14 / 1 | 121 / 63 |
| | 10 | 10 / 21 | 10 / 1 | 16 / 1 | 16 / 1 | 73 / 24 |

The largest effect on errors comes from abstention. At three given rows on compositions, counterexamples also recovered five answers beyond sequential revelation with no paired loss. They used 533.6M cells against 543.5M. At ten rows they recovered the same 16 answers at slightly higher cost. Fewer added examples need not mean less work.

One instructive failure is `stream-00177`. The proposed `(length ys)` passed 64 oracle rows and all 200 long, wide rows. The true expression computes the maximum of that length and the smallest element. Short sequences of large positive values can distinguish them. One of the ordinary 200-row checks did. This is why a distribution shift does not replace an independent ordinary sample. See the [per-case records](results/oracle/cegis-stream-3-counterexample.sexp.xz).

### Inside one problem

[Witness search](../../v2/witness.lisp) also uses counterexamples **within the given examples**. A class on a subset of rows can merge programs that a later row separates. Rebuilding the bank from its original leaves after a refutation restores even the discarded alternatives. This works without any external oracle.

[The packed variant](../../v2/forest.lisp) retains every way to reach a class on the first row. An edge records an operator and its argument classes, including collisions. Equal input values retain distinct leaf edges. On a counterexample it splits only the inverse image of the target. A previous class, a new row and a remaining size allowance identify a local subproblem. Applying an edge decreases the allowance even if it leads back to the same class. A new root edge is examined as it arrives, and old edges can be used again at a larger allowance. One counterexample can divide a whole set of possible completions.

The guarantee has a narrow domain. These runs used strict, unit-priced ground applications over variable leaves. The later implementation also admits positive integer prices. On a complete level the quotient preserves the possible values up to the size bound in that language. A fuel cutoff, an unsupported type or hitting the graph cap conveys no negative information to another search. Every emitted program is still run on all the given rows. [Explicit enumeration](results/forest/check.txt) covered 3,360 trees, including faults and coincident leaves. Both whole-level and streaming searches agreed on sizes and misses for 385 queries.


### Which work does a quotient save?

The [cross-family experiment](results/forest/cross1.txt) uses the same pinned dictionary and caps throughout each row. Cells below include search, verification and the one-off vocabulary build, in millions. Scores are correct / wrong. Early comparison is the ordinary leaf search. Wake adds the multi-step reachability tables. The extra bank offers fully replayed compositions of library calls to that same solver.

| Task set and scheduler | Without bank | Rebuild after each split | Keep the graph and split on demand |
|---|---:|---:|---:|
| X4, early | 298 / 6 · 1,244M | 314 / 9 · 1,994M | 321 / 9 · 745M |
| X4, wake | 307 / 3 · 911M | 312 / 9 · 1,683M | 319 / 8 · 686M |
| Lifted, early | 106 / 2 · 200M | 105 / 3 · 347M | 105 / 4 · 316M |
| Lifted, wake | 108 / 1 · 209M | 104 / 2 · 324M | 104 / 3 · 303M |

Keeping alternatives paid on X4. It lost two former successes with each scheduler and increased false acceptance. The graph was a poor investment on the lifted tasks, despite contributing many of the winning programs. Winning a race gives no estimate of what would have happened without that competitor. Picking a cheap first row and [reconsidering the schedule after each size](results/forest/pace1c.txt) give other tradeoffs. With early comparison on X4, reconsideration recovered eight net correct answers with no paired losses but still added two wrong ones. The search mechanism is optional.

## Can a counterexample preserve the work of a search?

A new row can refute a program that looked convincing on the old
sample. A program already ruled out by one of those old rows cannot
be rescued by adding the new row. This simple asymmetry gives the
kernel a way of keeping an entire class of negative evidence. The
interesting question is whether the **subproblem** still contains
the observation. A change to a partition, a pullback or a variable
binding can change that answer even when all original inputs remain.

### What is conserved

[Demand search](../../v2/demand.lisp) already records which arguments
were supplied to which unknowns, the returned values and the result
of a failed execution. A closed path in this tree rejects every
completion giving those same answers. A hole that was never read
need not be constrained. A branch that was never taken need not be
executed. The identification of a conflict thus survives a change
in the spelling or size of a candidate.

The new `:retain` option on
[solve-with-counterexamples](../../v2/validation.lisp) also lets
evidence cross one refinement boundary at a time.

| Evidence | Required agreement | What becomes unnecessary |
|---|---|---|
| `:traces` | Same ordered contexts, slot positions, types and inputs, same operator identities and the entire earlier sequence of row environments as a prefix | Executing the context again for a completion already known to fail |
| `:levels` | Also compare reachable productions of the typed cyclic grammars, prices and fuel | Exploring consecutive price levels previously exhausted over **all** variants |
| `:graph` | Also retain the exact old graph nodes, and account for resident links against the graph limit | Splitting those nodes again for queries whose partitions have already been computed |

The matcher abstracts fresh hole names. It does not abstract away
a different input order or a different operator with the same
printed name. A compatible trace can cross a grammar change after
its partition tables have been discarded. Enumeration must then
start at the new lower bound. A budget escape cannot certify the
interrupted level. The book is local to one teacher session.
Each tree has one consumer across a boundary. The new search
uses its own ledger. The caller can separately ask to reconsider
a program that survived a challenge to one of its rivals. That
is a positive proposal and still needs validation.

### Checking the boundary

An [independent constructor](retained-check.lisp)
builds all integer expressions in a small language including
conditionals, division and fault recovery. It executes the trees
directly, recording the least cost for every prefix of a result
column. Seven contexts include a repeated read, a slot inside a
binder, a conditional that can avoid an input and two slots whose
combined price is bounded. Together they give 19,302 candidate
trees or pairs across the contexts and 4,583 fault observations
before recovery. Each context is checked against all 125 triples
of five labels at each of three prefix lengths.

The [10,500 comparisons](results/requirements/bindings/persist/enumeration.tsv)
agree on 6,096 fits, their minimum prices and 4,404 misses. This
counts each case with all four methods. The graph variant actually
skips 4,460 price levels. [Changing the problem](results/requirements/bindings/persist/boundaries.txt)
then tests the other direction. Adding multiplication or lowering
its price must expose a size-three solution for a square. Relabeling
the old row must allow even the original input as the answer. In
a separate check I interrupt the original search at **all 330**
possible spending limits. None hides the solution from the next
round. The full solver also has a [regression](../../v2/tests/demand.lisp)
for a scan whose examples leave the reset condition uncertain.

### What is recovered on the earlier tasks?

All 3,552 fresh controls agree with the earlier targeted runs
on programs, verdicts and examples purchased. [Ten differences](results/requirements/bindings/persist/legacy.tsv)
affect cost counters. I therefore repeat all comparisons inside
the [same build](versions/refutations/SHA256SUMS).
Each service method uses one shared budget of 5M cells per task,
including the oracle. The frozen dictionary, when present, has
already been paid for in the acquisition experiment. The *change*
here incurs no further acquisition. The evaluator checks another
192 unseen rows for each accepted answer.

| Solver and evidence | Checked / wrong of 1,184 | Checked gains / losses | New errors / removed | Cells saved | Saved on common successes |
|---|---:|---:|---:|---:|---:|
| Empty library, fresh | 820 / 24 | – | – | – | – |
| Traces | 823 / 23 | 3 / 0 | 1 / 2 | 3,314,778 | 2,693,510 |
| Levels | 828 / 22 | 9 / 1 | 0 / 2 | 21,458,110 | 8,047,078 |
| Graph | 831 / 22 | 11 / 0 | 0 / 2 | 18,613,240 | 7,806,876 |
| Open, fresh | 887 / 27 | – | – | – | – |
| Traces | 888 / 27 | 1 / 0 | 0 / 0 | 4,142,720 | 3,588,906 |
| Levels | 892 / 27 | 5 / 0 | 0 / 0 | 16,080,864 | 6,778,374 |
| Graph | 893 / 27 | 6 / 0 | 0 / 0 | 21,354,606 | 8,532,537 |
| Open with other traces, fresh | 887 / 26 | – | – | – | – |
| Traces | 888 / 26 | 1 / 0 | 0 / 0 | 3,993,446 | 3,452,659 |
| Levels | 892 / 26 | 5 / 0 | 0 / 0 | 14,579,994 | 6,204,522 |
| Graph | 893 / 26 | 6 / 0 | 0 / 0 | 19,759,608 | 8,097,128 |

[The paired results](results/requirements/bindings/persist/pilot/summary.tsv)
are quite concentrated. With other traces reviewed, 135 tasks
originally needed more examples. Retaining graphs finds matches
on 129 tasks and skips 2,733 levels on 126 of them. It saves
work on **68** of the 1,184 decisions and spends more on **833**.
The selector panel supplies four additional successes and 13,778,311
cells of savings. The simple recurrences cost 1,998 more. Removing
the 32 cases used to develop the measurement leaves all six
additional successes and 17,543,983 cells saved. The total drops
by under one percent. Allocated bytes fall from 94.86 to 93.81
billion while recorded CPU rises from 253.18 to 260.96 seconds.
These were concurrent runs with a fixed order of methods. The
benefit is in some search decisions and in the work account. There
is no reliable elapsed-time win here.

### Does the reduction repeat with different teachers?

I drew another 1,184 tasks before measuring the same twelve
methods, with new inputs and the same acquired dictionary. The
[paired results](results/requirements/bindings/persist/replication/summary.tsv)
below compare carrying the graph with solving each refinement
afresh. The other two retention methods save less in each row.

| Solver | Fresh, checked / wrong | Graph, checked / wrong | Checked gains / losses | Saved cells | Saved on shared successes |
|---|---:|---:|---:|---:|---:|
| Empty | 802 / 24 | 812 / 24 | 11 / 1 | 25,808,036 | 7,715,274 |
| Open | 851 / 30 | 856 / 30 | 5 / 0 | 19,580,226 | 11,433,392 |
| Open with other traces | 847 / 28 | 852 / 29 | 5 / 0 | 18,123,623 | 10,184,338 |

In the last comparison 121 tasks account for 702 matches and
2,003 skipped levels. Service costs fall for 63 tasks and rise for
806. The number of labels purchased rises from 141 to 142. CPU rises
from 272.30 to 280.31 seconds while allocation falls by 0.96 billion
bytes. The same caution about concurrent measurements applies.

[Matching the teacher expressions](results/requirements/bindings/persist/replication/teachers.tsv)
to the earlier draw removes 181 cases. Equivalence of expressions
beyond literal identity could remove more. On [the other 1,003](results/requirements/bindings/persist/replication/overlap.tsv)
the last row goes from 701 / 26 to 706 / 27 and saves 17,276,356
cells, including 9,337,057 on common successes. All five gains and
the new error survive.

Two [changed decisions](results/requirements/bindings/persist/replication/changes.tsv)
show why I kept this optional. On pair `each` 83 the empty solver
loses a checked answer to the work limit. On selector `last` 120
the last solver previously ran out of work. It can now return
`(lift_293 (lambda (v0 v1) (< 1 (- v1 (* v0 v0)))) xs)`
in 3,159,418 cells after one label. The finite oracle accepts
it. Five of the next 96 ordinary checks disagree, even though
it passes all 96 wider ones. Refuting families of programs safely
and choosing a good answer among those left are separate problems.

## Which evidence should cross a counterexample?

[This test](protocol.md#what-survives-a-counterexample-to-the-preferred-program)
gives the solver a finite teacher for a function. On each draw,
four frozen 10B dictionaries face the same 192 validation questions.
The 768 decisions share teachers. Each question has 32 examples,
64 additional teacher rows and 200 disjoint checks. The solver can
buy at most seven new examples in eight searches. Five million cells
must cover search, ordinary verification, the oracle and reconsideration.
Only a program the solver accepted and the whole teacher agreed with
goes to the judge. Residuals are off. These scores cannot be compared
directly with a service that allows residuals.

[First draw](results/teachers/primary/p45247.tsv)
20270526 contains a motivating example. For 20270616 the generator
rejected previously seen signatures on the reference inputs, including
those of the first draw. [The generator](function-oracle.py)
replays every question to its original bytes before adding teacher
examples. Both extended sets were checked in the Lisp VM.

| Service | First checked / wrong | Examples bought | Next checked / wrong | Examples bought |
| --- | ---: | ---: | ---: | ---: |
| Veto once | 222 / 7 | 0 | 243 / 4 | 0 |
| Add the next row | 224 / 7 | 193 | 243 / 4 | 149 |
| Add the first counterexample | 239 / 7 | 61 | 248 / 4 | 41 |
| Also keep compatible graphs | 240 / 7 | 60 | 248 / 4 | 41 |
| Also reconsider an agreed program | 240 / 7 | 60 | 248 / 4 | 41 |
| Also reconsider a surviving rival | 240 / 7 | 60 | 248 / 4 | 41 |

**The largest and most repeatable benefit came from selecting the next observation.**
Relative to a veto, targeted questions added 17 checked decisions on
six teachers, then five on two teachers. No checked decisions were
lost. The full teacher test still missed seven and four wrong answers
respectively. [The totals](results/teachers/report/totals.tsv)
include many budget failures. Retrying costs time. Targeting spent
135.94M and 107.82M more cells than a veto. Against taking the next
row it saved 12.75M on the first draw and spent 22.08M more on
the second. Label count alone would miss this distinction.

[Retaining failed observations, completed levels and compatible graphs](results/teachers/report/pairs.tsv)
saved 2.56M and 0.83M over the targeted restart. It gained two
checked decisions and lost one on the first draw. On the second draw
it helped five prices across two teachers and raised 240 prices
across 86 teachers, without changing an answer. This is a sparse gain.
Reconsidering the preferred program when the oracle rejected only a
rival saved another 882,065 cells across four decisions and two
teachers on the first draw. It had no effect on the second.

### What if the oracle rejected the preferred program?

In [question 123](results/teachers/report/changes.tsv)
of the first draw, the preferred membership rule used a position
as the threshold for an element. Another used zero. The eighth
oracle row distinguished them. With `p45247` a targeted restart
exhausted 5M. Keeping the graph recovered the zero rule at
4,788,174 cells. Allowing a rival consistent with the one purchased
row to compete again recovered it at 4,511,840. The preferred
hypothesis failed and a different part of the version space remained
useful. This required no access to the withheld judge.

That case alone saved 276,334 cells. The other 767 decisions cost
120 more cells in aggregate. On the following draw five prices rose
for a total of 88 cells. No verdict changed on either draw.
I left this last extension in the `survivors` experiment.
[The kernel](../../v2/validation.lisp) retains the earlier option to
reconsider a program that agreed with the teacher when its rival failed.
It always reapplies scope and acceptance on the enlarged problem.
A task without a teacher, including a held-out ARC task, cannot buy
these labels.

## A different order exposes an ambiguity

An equivalence class of programs can grow as its price bound rises.
Does the solver need to rebuild it? In the [growing partition](versions/growing/SHA256SUMS)
each node represents a value of an expression in a particular source
class, on a particular question. Store a production when the sum of
its price and its children's minimum prices first fits. At later levels
extend the children. An old edge already represents all the new,
more expensive choices of a child with the same value. Apply the
price bound on every read, including after growth. On interruption
drop the unfinished table.

This [worked on two cyclic traversals](results/growth/cycles.txt)
with three price schedules, 44,416 term instances including repeats,
and all 78 cutoffs for a smaller growth step. [The larger check](results/growth/result/proof.tsv)
also found the same minima and misses. But scanning for changes cost
more on single slots, and the new order of equal-price choices changed
which answer was returned first. [On 544 tasks](results/growth/comparisons/summary.tsv)
ordinary search checked 450 with 14 mistakes at 521.78M cells.
Growing checked 448 with 15 mistakes at 523.59M cells. One recurrence
hit its cutoff. Another, number 125, exposed an important gap.

### What did the final observation conceal?

The initial state is one. For current state `s`, input element `x`
and length `n`, these transitions agree on all 16 observed final
answers.

- `x × (s² mod n)` passes all 192 checks.
- `x × ((−s) mod n)` fails 35 of them.

For the given input `[4, 0, −1]` the states are `[4, 0, 0]` and
`[8, 0, 0]`. Ten of the 16 internal histories differ. There was
no need to consult a judge to discover an ambiguity. The earlier
review, which compared spellings inside the same successful trace,
missed both alternatives. A solver choosing either would have said
`solved`.

I extended the first-disagreement comparison for open library calls
to other requirements. Continue at the same total price using the
unexamined stack, including branches that differ on an input of the
successful trace. Confirm every new substitution in the requirement.
Pass an alternative initial state and transition to their parent
together. The task still tests whole programs on the examples and
needs a distinguishing legal probe to report a rival. No expression
acquires a shorter description from this procedure.

[Ordinary order](results/growth/case-fixed.txt)
and [growing order](results/growth/case-increasing.txt)
both found the other program. Growing ran out of review work after
that discovery. Either way the solver withheld the answer. In the
[full comparison](results/growth/comparisons/paired.tsv)
ordinary order lost three checked answers. Growing lost two checked
answers and avoided one mistake. The additional searches cost 4.26M
and 7.57M cells. The control (`spent`) ran the same comparisons but
withheld the extra alternatives from final review. Its search work
matched exactly, with all the original verdicts. Those losses came
from detecting genuine ambiguity.

### What could the teacher settle?

Each [separate teacher](results/growth/teachers.txt)
provides 32 disjoint observations. The Lisp VM checked all 130,560
rows, including the original examples and checks, outside the solver.
With an allowance of 5M including verification and query work, the
sixteenth oracle row disambiguated recurrence 125. Under ordinary
order the solver reconsidered the surviving program at 1,991,506
cells. Under growing order the preferred program was itself refuted.
The second search used the retained graph and finished at 1,965,825.

In the [rest of the experiment](results/growth/answers/changes.tsv),
`fold` 69 needed two more examples. On `fold` 79 the third oracle row
eliminated one rival but a second survived the entire oracle. Thus
[broader review with a teacher](results/growth/answers/totals.tsv)
withdrew one checked answer under either traversal. Ordinary went
from 461 to 460, growing from 460 to 459, all with five wrong answers.
The program order can matter even with a teacher. I kept the growing
implementation outside the kernel.

### Does searching for other histories still help on two new draws?

The [protocol](protocol.md#check-the-proposed-integration-on-two-further-draws) separates the confirmation from later work on asking questions. On each draw, each of 544 problems had 16 examples and 192 checks. The second test on the same problem supplied 32 further rows through a finite teacher. The no-teacher allowance was 5M search cells. The teacher allowance was 5M including verification, oracle work and restarts. The judge was separate in both.

| Draw | Teacher | Before | Reject early | Review, withhold new alternatives | Review and use them | Added cost of both changes |
|---|---|---|---|---|---|---:|
| 20270814 | None | 413 / 22 | 415 / 22 | 415 / 22 | 415 / 20 | 2,049,169 |
| 20270828 | None | 398 / 35 | 399 / 34 | 399 / 34 | 399 / 33 | 3,524,296 |
| 20270814 | Finite | 429 / 5 | 430 / 5 | 430 / 5 | 429 / 4 | 2,964,454 |
| 20270828 | Finite | 419 / 6 | 420 / 6 | 420 / 6 | 420 / 6 | 1,579,741 |

Each entry gives [checked / wrong](results/trace-review/tables/totals.tsv). Count an ambiguity as neither. The [paired changes](results/trace-review/tables/paired.tsv) separate two effects.

* Rejecting a class before storing it saved 7.75M paid cells without teachers. It found two more checked answers in the first draw. On `last` 92 in the second draw it replaced a wrong answer with a checked one. A change of schedule near a cutoff can affect the answer.
* Using additional rivals withdrew three wrong answers. With the same search work but publication disabled, all three remained. The [changed programs](results/trace-review/tables/changes.tsv) for `fold` 70 are instructive. Both failed outside the demonstrations, on 31 and 11 checks respectively. The existence of a rival gives a reason to ask a question. Preferring that rival would also have failed.

The combined cost without teachers rose 5.57M on 1,416M paid cells. On the finite teachers early rejection gained two checked answers. Additional review withdrew one checked and one wrong on `fold` 71 and 85. All those observations were consistent with more than one answer. The `errors` column for the oracle study only counts errors on published answers, so zero on a withheld case is uninformative.

I kept early rejection and bounded review. They address different problems. A failed row can constrain several replies, while preserving a successful history leaves unanswered what other histories might work. This decision buys some protection against false confidence for a modest cost on these samples. The three checked answers lost during development still count against a blanket recommendation.

### What runs in the kernel

A [single obligation](../../v2/obligations.lisp) stores either an observed step and its forced result or a checked Boolean context and a row. Replaying it stops at the first unknown call. The partial assignment is indexed by slot and argument tuple, including a real false reply. Caught faults, uncaught faults and an exhausted evaluator have distinct outcomes. Only a proven contradiction closes the class.

[Splitting](../../v2/forest.lisp) can now refuse the root class before linking incoming edges. Children remain complete and the memo never gets a filtered root. The original task still checks the winning substitution directly. [Review](../../v2/demand.lisp) continues at the attained price, subject to the existing work and alternate limits. Two expressions that must change together are handed to the [fold builder](../../v2/synth.lisp) together. Separate step and initial-value guesses could otherwise create a rival that never fit. Callback review still respects the caller's choice of `*open-calls*`. The extra experimental growth order, controls and policy switches stay in the archived builds.

The [unit checks](../../v2/tests/demand.lisp) include a cyclic grammar with just one admitted root value. Sixteen of 22 derivations remain. A second row partitions those sixteen into groups of 2, 6, 6 and 2. An unrestricted query using the very same memo recovers all 22.

The merged implementation (`commonClaims`) reproduced every recorded field for the full-review column, both with and without the teacher, as well as the four finite and restart checks. On a separate [four-model comparison](results/merged-teachers/tables/paired.tsv) it bought **no change in decisions**. These were the harder function problems with a deployed library and 64 teacher rows. With or without wider ordinary review we got 243 / 7 and 251 / 4 over 768 attempts per draw. Program, rival, labels and final status were unchanged. Review spent an additional 3,591,893 cells in 28 of 1,536 sessions. That cost is 0.06% overall and 0.51% on common successes. The four attempts on the same problem are paired comparisons.

### When both kinds of calls use the same check

To isolate the change in service, load the four unchanged
[pilot releases](open-programs.md#does-the-change-help-the-actual-releases).
Compare the step treatment on its own with the shared test
and bounded rival review. Repeat all 62 evaluations including
the 256 questions after each individual removal. The deployed
definitions, policy, word tables and setup cost are unchanged.

| Full model | Earlier checked / wrong | Shared test and review | Change in paid service cells |
|---|---:|---:|---:|
| General first 45247 | 128 / 14 | 128 / 14 | +638,047 |
| Additional trials 45247 | 140 / 14 | 142 / 14 | −5,189,259 |
| General first 50417 | 110 / 13 | 110 / 13 | +82,929 |
| Additional trials 50417 | 136 / 16 | 136 / 16 | −697,637 |

Across the [four full models](results/merged-releases/prior.tsv)
the same 256 tasks appear four times. The two gains on 1,024
evaluations take service from 2,673,930,427 to 2,668,764,507 cells.
There are no full-model losses and no change to the 57 errors.
On [shift 42 and transfer 89](results/merged-releases/changes.tsv)
the learner respectively fills a callback of `disc00156` and
returns an ordinary `scan`. Both were previously misses at 5M.

This change reaches ordinary synthesis as well. The cold control
gains one checked answer, the same question on all four runs.
With joint search disabled, general first loses transfer 71 and
additional trials turn a miss into a wrong answer on transfer 77,
both in order 45247. The [within-model comparisons](results/merged-releases/full.tsv)
still show a larger effect of turning the guidance off in some
runs than of changing how a failed call is reused. In 50417 the
first model with the library alone gives 120 checked and 14 wrong,
against 110 and 13 with guidance. These interventions on old models
cannot tell us which definitions the revised learner would acquire.

### An interruption is not a counterexample

There was another way for review to go wrong. On a large input the evaluator can stop before it allocates a sequence. I made a [small reproduction](fuel-review.lisp). Both programs return the count for 1 and 2. One uses the length of a computed sequence. At 20,000,001, comparing the exhausted VM's status with the value of the other program used to declare a rival. A finite teacher giving the count could even get that exact row added as a refutation, in either direction. A batch could include it too.

`timedReview` continues the probe comparison. In the example, −3 actually separates the programs. In the absence of a conclusive probe, an interrupted rival comparison withholds the decision without naming a rival. The teacher session returns `:fuel` on such an interrupted primary check or rival check. A batch omits the inconclusive extra comparison. The original validation check still fails, because the evaluator did not establish a result. See [the regression tests](../../v2/tests/observations.lisp).

### A simpler rival can also run out of time

[Removing a guard](contraction-probe.lisp)
from a tabulated length preserves the observed parities on 0, 1
and 2. On 2,000,000 the shorter expression runs out of fuel.
[Before the repair](results/contraction/before.txt)
this was recorded as a completed comparison with no rival.
[Afterwards](results/contraction/after.txt)
the comparison is explicitly incomplete. On a subsequent input,
11, a different value is still found. The reviewer now accumulates
interruptions from contractions in the same way as those from
stored alternatives. An unresolved interruption withholds the
answer. Only a genuine prediction difference can be offered to
a teacher. Repeating [2,720 sessions](results/contraction/replay.tsv)
with this repair reproduces the earlier directed queries, work
and verdicts exactly.

## Which question should the solver ask?

[Counterexample search](../../v2/validation.lisp) can now take an
optional membership oracle. If two programs agree on every label
available to the solver, it can sometimes supply **one input on
which they disagree**. An independent evaluator can turn that
witness into a new constraint. No search for a special kind of
program or for a particular graph cut is required. The surviving
information is a relation between two computations on an input.

The finite teacher goes first. Only if it gives no new row and
the kernel has withheld the answer due to a concrete rival does
the learner consider a request. It checks the proposed input
against the types, domain, rectangularity, observations and oracle,
then executes both programs again. An interrupted comparison, a
duplicate, an agreement or a refusal supplies no evidence. The
answer may eliminate both rules. Every new decision requires
another round. The [tests](../../v2/tests/observations.lisp)
include two teachers for the same ambiguous data. They select
opposite projections. False is a legal answer distinct from
refusing to answer.

I used a [separate reference process](member-reference.lisp).
The [solver](member-study.lisp) receives
neither the target program nor the final checks. A message
identifies the problem, requested inputs and the remaining work.
The service returns a label, charge and answer flag. Both
sides, the investigations, rejected attempts and the repeated
searches draw on one 5M allowance. There are at most eight
searches and seven new labels, including those from the finite pool.
The blind control takes the next new legal probe, whether it
separates the rivals or not.

The [judge](member-judge.lisp) replays the
service independently. For each problem it also generates 96
short and 96 long checks after the sessions are frozen. It excludes
every prior observation of the teacher and **all** attempted
probe vectors across the corresponding study, including refusals.
Even a different second argument does not make the same sequence
eligible. A solution needs acceptance, consistency with the finite
oracle and all of the new checks.

The `membership` build includes the blind control. The
`questions` build retains the option to ask about a specific
disagreement and removes the blind switch. With the evaluator
started afresh, [all 2,720 directed sessions](results/membership/deployed.tsv)
matched byte for byte, including the 18 requests and replies,
programs, alternate candidates, statuses and price categories.

### When 32 oracle rows still leave an ambiguity

Start with 16 demonstrations and 32 finite teacher rows per task.
These are three earlier panels. The first supplied the motivating
example. The [six problems that led to a request](results/membership/tables/requested.tsv)
are one from the first panel, two from the second and three from
the third. They account for six of twelve withheld results.
The other six had no concrete rival to ask about.

| Method on 1,632 tasks | Fresh checked / wrong | Both samples checked / wrong | Questions | Labels added | Cells paid |
|---|---:|---:|---:|---:|---:|
| Finite only | 1,314 / 11 | 1,310 / 15 | 0 | 117 | 2,068,605,244 |
| Refuse every question | 1,314 / 11 | 1,310 / 15 | 6 | 117 | 2,068,605,785 |
| Next probe | 1,314 / 12 | 1,310 / 16 | 34 | 151 | 2,073,926,020 |
| Separate two programs | 1,319 / 12 | 1,315 / 16 | 6 | 123 | 2,068,782,613 |

There were [five new checked answers and one new error](results/membership/tables/paired.tsv)
using six labels. The latter came on `fold` 85 in the second
panel. On the new sample both candidates were wrong. On four
other tasks the original alone was right, and on one the rival
alone was right. The earlier `fold` 79 is one of the successes.
The blind treatment adds the same error and no checked answers.
No sampled probe coincided with an original judgment row.
The [fresh checks](results/membership/judge.txt)
excluded 30 distinct attempted vectors. Four
[known errors](results/membership/tables/new_judge.tsv)
in the finite result would disappear if we scored only on the new
sample. In each case the original judge had seen a single bad row.
The [joint verdict](results/membership/overlap.tsv)
requires passing both samples.

The comparison uses the rerun finite control. Against the
[earlier controls](results/membership/tables/baseline.tsv)
both later panels reproduce every compared field. The development
panel uses a newer solver than the one in the original growth
study. Of 377 changed records, 373 differ only in price.
The sole change of verdict on that sample is the recovery of
`last` 113, already present without membership. It earns the
question policy no credit.

### When labels are scarce

Use two additional draws with four demonstrations and four oracle
rows. Give a separate control eleven oracle rows, the same four
and seven more. The control can inspect all eleven and add up to
seven to the search. Its label count below measures additions,
so it understates the extra information supplied. The solver of
each task still has the same overall budget.

| Method on 1,088 tasks | Checked | Wrong | Withheld | Inputs requested | Labels added | Cells paid |
|---|---:|---:|---:|---:|---:|---:|
| Four finite rows | 774 | 69 | 94 | 0 | 226 | 730,399,425 |
| Refuse every question | 774 | 69 | 94 | 11 | 226 | 730,399,886 |
| Next probe | 776 | 70 | 87 | 39 | 267 | 750,619,786 |
| Separate two programs | 783 | 70 | 83 | 12 | 238 | 738,300,601 |
| Eleven finite rows | 796 | 33 | 90 | 0 | 303 | 808,653,277 |

Both samples agree on every published verdict here. In the [two draws](results/sparse-membership/tables/totals.tsv),
directed requests added five and four checked answers respectively.
Only 11 problems ever triggered a request. The
[paired results](results/sparse-membership/tables/paired.tsv)
show seven additional checked answers over blind requests at
12.32M **less** cost. Replacing directed requests by the larger
pool added 17 checked answers, lost four, removed 37 errors and
cost 70.35M more. Correcting errors is the largest effect here.
The disagreement rule can never catch a confident error with no
visible competitor. A wider pool can. None of the membership
queries overlapped the previous judge in this study. The
[fresh checks](results/sparse-membership/judge.txt)
exclude 44 different attempted sequences.

There is a useful [failure](results/sparse-membership/tables/requested.tsv)
on `fold` 86 of the first draw. On 192 fresh checks, **both**
original fits are wrong, on 30 and 44 rows. The directed
question leads to a third rule, `(at xs (if (< 1 (at xs 0))
1 0))`, with 30 errors. Both were also wrong on `each` 76 of the second draw,
on 56 and 20 rows. This time two requests and another search
recovered a checked rule. On `each` 90 in the second
draw only the rival survives the new checks. One request leads
to that rival and a checked answer. The blind treatment spends
5M and returns no program.

The interface is for tasks with a real evaluator. It gives no
access to unobserved labels on ARC. The [protocol](protocol.md#when-a-finite-oracle-agrees-with-both-programs)
records the information available under each intervention.
