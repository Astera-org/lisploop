# What reaches a released model in X5?

[Report](../v2_reflective_search.md) · [Protocol](protocol.md) · [Reproduction](README.md#the-final-crossed-study)

The agenda can keep finding definitions for hours after its deployed dictionary has stopped changing. The distinction matters for the question of amortization. A cheaper service batch can justify an initial investment over many future tasks. Further training has to repay its **own** cost. These studies follow programs through discovery, eligibility, nomination, voting and use, and intervene on the same model at service time. Each starts from primitives. Numbers of checks and errors are reported separately. A release with more errors fails the joint improvement test.

## A new composition sample after repairing priority

The [generator](results/new-frames.txt) excluded previous compositions on the 64-row frame and kept all five intended training depths. A second frame with 128 rows put two training examples in one bucket. A separating input shows they are distinct. Excluding both reduces first-attempt coverage by one in **every** model, with the same errors. No evaluation examples collide on either frame. I did inspect one transfer example when an earlier pilot exposed an unsound stride proposal. The [stopped pilot](results/contracts/pilot.tsv) contributes no scores. Every run below starts again with [the repair](versions/crossRoot/SHA256SUMS). See [the sensitivity analysis](results/cross/crossed/by-group.tsv) below.

The [experiment](replica.py) crosses transport of order and degree with solving relations on missing calls. Each learner has a packed search, separate grammar views, witness-first nominations, and root acquisition. Each sees the 61 catalog requests and 2,000 stream requests. Each release faces the same 240 further expressions on two input distributions with five million cells per question and independent checks. Reading across the table, the unguided library has the two grammar views. The full model adds its learned guidance. The last column counts savings at service time, including verification and failures on all 480. Positive is cheaper. Cold search got 25 checked and two wrong.

| Run | Transport | Relations | Stream checked / wrong at ten hours | Library checked / wrong at both endpoints | Full, hour one → ten | Saved over hour one, M |
|---|---|---|---:|---:|---:|---:|
| p14503 | off | off | 751 / 2 | 67 / 2 | 73 / 2 → 73 / 2 | 0 |
| p17891 | off | off | 748 / 3 | 61 / 1 | 61 / 1 → 62 / 1 | −3.47 |
| r14503 | off | on | 747 / 3 | 53 / 7 | 53 / 7 → 53 / 7 | 0 |
| r17891 | off | on | 742 / 3 | 57 / 1 | 57 / 1 → 58 / 1 | −8.29 |
| t14503 | on | off | 761 / 1 | 62 / 1 | 62 / 1 → 62 / 1 | 0 |
| t17891 | on | off | 719 / 2 | 41 / 1 | 41 / 1 → 39 / 1 | −12.90 |
| u14503 | on | on | 785 / 3 | 61 / 3 | 61 / 3 → 60 / 3 | −6.87 |
| u17891 | on | on | 786 / 1 | 50 / 3 | 48 / 2 → 50 / 2 | +1.80 |

[Endpoints](results/cross/overview/endpoints.tsv) · [First attempts](results/cross/crossed/first.tsv) · [Every release](results/cross/overview/hours.tsv) · [Every scored arm](results/cross/crossed/evaluation.tsv)

All eight recovered the original 51 by the first hour. The two conditions with transport recovered all 61. The others recovered 57. **Only u17891** improved on all requested dimensions over the next nine hours, and the saving there was 0.081% of the hour-one service cost. In all, seven gains and six losses left one additional check, 18 wrong at either endpoint and 29,729,589 **more** cells. Those totals pool repeated measurements of the same test set. The eight learners spent another 3.71 trillion training cells. All their combined service totals were already at their final values by hour seven.

### Where did the extra definitions go?

The eight archives grew from 6,136 to 6,990 entries. The active union within each learner stayed the same, 246 names summed across learners. The [birth cohorts](results/cross/path/names.tsv) tell us what actually happened. Of the 854 new definitions, 757 reached a campaign and only **two** got a vote in which their name occurred. Neither won. There were also 60 entries from the first hour awaiting a campaign. Hence 817 proposed and 815 untested in the [33 later campaigns](results/cross/campaigns.tsv). There were 541 votes to add groups, of which 524 used only names already active in some view and 15 used older dependencies without a new offer. The [vote counts](results/cross/path/votes.tsv) include retries. Admission was busy. Its effective sample of new names was tiny.

The distinction follows directly from [the nomination procedure](../../v2/agenda.lisp). It first measures each broadened grammar. Only groups in checked programs there can ask for a separate price. Broadening the grammar also brings dependencies back and can make an old name available in a second view. The votes therefore describe a different population from the directly proposed programs. A losing vote can veto a proposal, but most new programs never encountered that test. Lowering the voting threshold alone would miss that failure.

There is real value in the early population. At ten hours 210 active names occurred in returned answers. On removing each name with its callers, 86 met the strict marginal test for keeping it. This requires no worse outcome on any task, and a better outcome somewhere or less search both in total and on shared successes. For 77 there was also a net saving including verification and direct use. These effects can overlap. Of 16,000 first encounters on the training streams 3,587 were checked. Revisits added 2,452, yet the only 16 deployed stream solutions came from first encounters. See [omissions](results/cross/overview/names.tsv) and [revisits](results/cross/overview/visits.tsv).

No active name even changed its grammar membership between these endpoints. The [unguided service comparison](results/cross/path/effects.tsv) has zero changes to returned code, verification status or price in every order. Guidance does move decisions. With learned ordering removed, the two losses of t17891, the loss of u14503 and the two gains of u17891 disappear from the longitudinal comparison, along with every price change in those three. Other changes interact. For example the gains minus losses on p17891 go from +1 to 0 without vocabulary and to −2 without theory. These are paired interventions on the releases. They do not establish what training would have produced with a component absent.

### What if only the solver changes?

In the primary comparison, adding relations during both training and service under transport changes checks by −2 and +11 and errors by +2 and +1. It costs an extra 41.70M in one order and saves 55.97M in the other. Pairing the 240 expressions across regimes yields 95% resampling intervals for these savings of [−104.25M, 17.75M] and [3.52M, 107.73M]. The corresponding check intervals are [−16, 13] and [−2, 24]. With transport absent the changes are −20 and −4 checks with five and zero additional errors. The data give no reason to enable either change unconditionally.

The [paired comparisons](results/cross/crossed/paired.tsv) separate service from acquisition. On the same u dictionaries switching relations **on** at ten hours gives 11 gains against one loss in 14503 and four against one in 17891. It saves 35.60M and 4.55M, leaving errors unchanged or fixing one. The t models have no gain when offered the same solver. Training with relations and serving **without** them instead changes coverage by −12 and +8 against t. This is an interaction with what got learned. Replaying the feature only at service on a baseline dictionary would miss it.

Excluding the inspected transfer example or excluding both regimes of that expression gives the same −2 and +11 net checks. On shift alone the nets are zero and +5. The [shift groups](results/cross/crossed/by-group.tsv) include nine gains and nine losses behind that zero. Difficulty still matters. At depth five or six on shift, even u found just three of 120 on 14503 and two on 17891.

### Is the investment worth it?

Every learner saved cells on a service batch over cold at both endpoints. At ten hours those savings range from 29.35M to 169.53M. For t17891 the 95% resampling interval includes zero. The early models would need 434 to 3,637 repetitions of an equally favorable batch to repay training. At ten hours that rises to 2,596 to 20,788. These [cell ratios](results/cross/returns/returns.tsv) ignore any cost assigned to incorrect answers. In particular r14503 incurs five more errors than cold. No learner by itself establishes a return on further training.

The [work checkpoints](results/cross/crossed/training.tsv) bracket the initial rise at comparable price. The job crossing 30B ended at 30.001B to 30.019B cells after 906 to 1,744 seconds. At 240B the corresponding ranges are 240.000B to 240.203B and 8,658 to 12,539 seconds. Between them only p14503, t17891 and u17891 were cheaper with at least as many checks and no extra errors. No condition did it in both orders. The [eight processes](results/cross/crossed/process.tsv) completed without restart, each well below its 36,000 MiB heap allowance. The largest reported peak was 11,431,224 KiB.

The useful next test is to intervene on the path to a vote. Offering every possible call can swamp search before it reaches the first useful call. A smaller experiment can price an unused definition in isolation, and separately check whether the resulting model can still invoke it outside the panel.


## When a local change alters the learned dictionary

The next [four ten-hour runs](README.md#tracing-the-effect-of-a-change-in-local-search-through-x5) use fresh compositions and [a second frozen version](versions/observations/SHA256SUMS). Both conditions have transport and the same starting policy as t above. The i condition may investigate actual calls and use their argument origins to choose a search grammar. Each model also faces all 480 questions with the alternative solver. All four had the complete catalog by the first hour. Removing two stream examples matching earlier draws on a longer diagnostic frame leaves every [first-attempt count](results/trace-x5/observation/first.tsv) unchanged.

| Run | Training, B cells by hour ten | Stream checked / wrong | Full, hour one → ten | Saved since hour one, M | Full with alternative solver at ten | Library at ten | Witness view alone at ten |
|---|---:|---:|---:|---:|---:|---:|---:|
| t23873 | 441.12 | 679 / 4 | 40 / 3 → 43 / 4 | +12.25 | 43 / 4 | 45 / 5 | 48 / 5 |
| i23873 | 967.39 | 675 / 4 | 21 / 1 → 19 / 1 | −7.40 | 18 / 1 | 21 / 1 | 37 / 5 |
| t29641 | 398.96 | 611 / 7 | 28 / 1 → 30 / 4 | +12.34 | 30 / 4 | 30 / 4 | 36 / 5 |
| i29641 | 341.20 | 624 / 6 | 39 / 3 → 41 / 3 | −2.87 | 41 / 4 | 43 / 4 | 47 / 5 |

[Endpoints](results/trace-x5/overview/endpoints.tsv) · [All arms](results/trace-x5/observation/evaluation.tsv) · [Paired changes](results/trace-x5/observation/paired.tsv) · [Work and deployment](results/trace-x5/observation/training.tsv)

The two t models improved coverage and saved cells between the endpoints. Both made more mistakes. The two i models got more expensive. Across the four, further training cost 1.50 trillion cells, increased checks from 128 to 133, increased errors from eight to twelve and saved 14.32M service cells. No run passed the stronger test between the 30B and 240B work marks either. Cold got 35 / 6 with the t solver and 35 / 5 with i.

Changing training and service together at ten hours on 23873 gained five checks and lost 29. It eliminated three errors. The paired 95% resampling intervals are [−37, −11] for net additional checks and [−138.19M, −48.76M] for savings. On 29641 it gained 15, lost four, fixed two errors and introduced one. The intervals are [1, 22] and [1.66M, 101.49M]. These are intervals over expressions **within** each order. Even the signs reverse with the order.

### What actually answered the questions?

[Training](results/trace-x5/observation/inside.tsv) spent 90.15B and 28.80B cells on the trace search, with 393 and 181 local hits. Only 18 rivals per learner survived review. A rival can pose a distinguishing question. Counting it as a solution would award credit for a possibility the kernel still has to test. At ten hours the i models had six and zero local hits at [service](results/trace-x5/observation/outside.tsv). Enabling the whole mechanism on those same models gained one check on 23873 via a leaf and changed one wrong answer to a miss on 29641. Neither task had a local hit. Changes in the work left for other branches matter.

Across [all 48 fixed-model comparisons](results/trace-x5/observation/changes.tsv) enabling trace and selection together gained 18 checks, lost seven, fixed one error and cost 20.96M more. Relative to the guarded trace alone, selection gained six checks and introduced six errors. The gains were **one** shifted task 114 in t29641 at hours five through ten, a tabulation using a fold for the minimum. The errors were **one** shifted task 41 at those same six releases. The trace alone prevented the latter errors. Treating successive releases as independent tasks would overstate the evidence for both effects.

On i23873 turning off learned ordering restored two checks. Restricting the unguided library to the general view gave 17 / 1. With the primitive grammar and the witness view it reached 37 / 5. A poor deployment can protect against errors while obstructing whole families of successful programs. The biggest difference on this order follows the dictionary, even with the same service switch.

### Did later definitions help?

Only [two of the 304 new definitions](results/trace-x5/path/names.tsv) reached votes. Both entered the witness view in the 29641 runs. Neither appeared in a checked answer. Removing [disc00703](results/trace-x5/t29641/h10/ablations.tsv) saved 253,873 cells at identical verdicts. Removing [disc00734](results/trace-x5/i29641/h10/ablations.tsv) saved 12,135,179 and recovered two checks, but shifted task 213 became wrong again. A definition can change an outcome even when no answer calls it. Of 87 active names, 57 occurred in returned answers, 28 passed the strict marginal test and 22 combined that test with direct use and a net saving. See [the endpoint removals](results/trace-x5/overview/names.tsv) and [effects by policy](results/trace-x5/path/effects.tsv).


## When can an old operation take a new function as an argument?

The [first function study](protocol.md#putting-argument-learning-and-consumption-on-one-agenda) crosses two changes.
Opening a call lets the solver try to determine the missing
function arguments of an existing operation. Inference can also
create a new operation by comparing earlier solutions. These
are different paths to reuse. Neither depends on being told
the functions used by the generator. Both run inside the
ordinary budget, with the original search available. Each
run begins with an empty library. The letters in the
[releases](results/functions-x5/overview/endpoints.tsv) give
the training and service choices together.

* `n` uses neither change.
* `o` opens calls.
* `l` learns new function parameters.
* `f` combines them.

The eight separately trained agendas share the same 128 held-out
expressions, each on ordinary and shifted inputs. Each expression
is seen 16 times per checkpoint across the study, so there are
2,048 service decisions but only 128 units for resampling. The
figures below include verification. Costs are in millions of cells.

| Order | Run | Checked / wrong, hour 1 | Checked / wrong, hour 10 | Gains / losses | Service cells saved, M |
|---|---|---:|---:|---:|---:|
| 31981 | n | 125 / 15 | 124 / 14 | 6 / 7 | −1.76 |
| 31981 | o | 127 / 13 | 127 / 13 | 0 / 0 | 0 |
| 31981 | l | 123 / 15 | 128 / 13 | 12 / 7 | 48.66 |
| 31981 | f | 118 / 13 | 118 / 14 | 0 / 0 | −0.76 |
| 36913 | n | 107 / 17 | 116 / 14 | 15 / 6 | 10.61 |
| 36913 | o | 124 / 13 | 124 / 14 | 0 / 0 | 31.81 |
| 36913 | l | 107 / 15 | 109 / 14 | 2 / 0 | 5.98 |
| 36913 | f | 119 / 14 | 113 / 14 | 0 / 6 | 20.35 |
| **All** | | **950 / 115** | **959 / 110** | **35 / 26** | **114.88** |

### Cost at the end of the run

**Here we have evidence for cheaper later service.** The later
models save 99.00M on the 924 common successes alone. The
[order totals](results/functions-x5/pooled/order.tsv) save
46.13M and 68.75M. Keeping every occurrence of a recipe together
in a [paired bootstrap](results/functions-x5/pooled/study.tsv)
gives a 95% interval of 25.86M to 203.94M saved, or 48.57M
to 154.51M on common successes. This describes repeated draws
from the task sample, conditional on these particular models.
It cannot establish that training a new model will yield that
return.

The 35 gains involve 23 recipes, and the 26 losses involve
thirteen. Three appear on both sides. The interval for the
net increase of nine checks runs from −12 to +29, and that for
the five fewer errors from −15 to +3. A correct solve can
disappear at the same time as another appears. On `f36913`
the reduction in price accompanies six lost checks.
There is no monotone improvement. At hour two the aggregate
cost is already below that of hour ten. Hours eight and nine
both score 964 / 110. See [all ten releases](results/functions-x5/overview/hours.tsv).

The same [comparison at matched work](results/functions-x5/pooled/study.tsv)
is less clear. Between 30B and 240B paid cells per learner
the score goes from 944 / 113 to 953 / 115, gaining 43
and losing 34. Total work at service falls by 127.24M, but
the interval extends from an added 5.17M to a saving of
264.75M. Both the hour and work boundaries are the first
completed job past the limit.

Training for those extra nine hours costs 3,426,078,167,129
cells across eight learners. At the observed saving of
114,882,314 per pooled workload, the incremental bill needs
**29,823 repetitions** to break even. From cold, the eight
ten-hour models gain 139 checks, lose 68, reduce errors
from 120 to 110 and save 266.70M in service. That saving
has an interval spanning zero. Even at its point estimate,
4.32T cells for training would take 16,216 workloads to
recover. These are accounting extrapolations. A changing
distribution, selective reuse or charging actual repeated
queries to a cache would change the calculation.

### Do the two interventions help each other?

[Four-way comparisons](results/functions-x5/functions/factorial.tsv)
at ten hours, each over the two orders combined, give the following.
All changes include the consequences of retraining.

| Change | Checks before → after | Wrong before → after | Gains / losses | Cells saved, M |
|---|---:|---:|---:|---:|
| Open ordinary operations, `n → o` | 240 → 251 | 28 → 27 | 18 / 7 | 146.76 |
| Infer arguments only, `n → l` | 240 → 237 | 28 → 27 | 17 / 20 | 37.94 |
| Learn as well as open, `o → f` | 251 → 231 | 27 → 28 | 9 / 29 | −38.45 |
| Open after learning, `l → f` | 237 → 231 | 27 → 28 | 23 / 29 | 70.37 |
| Do both, `n → f` | 240 → 231 | 28 → 28 | 17 / 26 | 108.31 |

Opening without inference improved coverage at **both** training
orders, by three and eight. Combining them reduced it by six
and three. That direction survives the 240B comparison with
changes of −5 and −2. At 30B the same two changes are −6 and
+16. A snapshot taken then would have given a substantially
different impression.

The [frozen switch](results/functions-x5/functions/paired.tsv)
gives a different answer again. Across all eight final dictionaries,
opening calls at service changes 943 / 108 to 955 / 110,
with 23 gains, eleven losses and 31.96M **more** work.
In the four learners actually using that route it returns
112 checked answers and ten errors, for 357.83M cells spent
inside the call search. Many of the same answers were already
available by another route. Continuing to look for different
traces after finding a fit loses one check and spends an extra
10.77M relative to considering only the identical trace.
Abstaining on a real disagreement can have just this cost.

### Where the learned parameters go

[During training](results/functions-x5/functions/alignment.tsv),
222 comparisons of solved programs spend 968.64M cells and find
773 candidates. The archives contain 69 distinct inferred
definitions across the four enabled runs by hour ten, and
101 uses as dependencies of checked training solutions, counted
once per name per solution. There is a large gap between this
and serving new tasks. Just **one** of the 69 ever appears as
an active name on an hourly release. On its first appearance
at hour two in `l31981`, `disc01146` occurs in six checked
answers. Omitting it and re-solving the 256 tasks loses no
check and fixes no error. Keeping the name saves 41,215 cells
on those six and costs 35,046 elsewhere. It saves 6,169 in
total. Even work on common successes rises by 19,745.
See [first use](results/functions-x5/first-use/tables/first.tsv)
and [returned programs](results/functions-x5/first-use/tables/differences.tsv).

The rest of the library also shows a gap between occurrence
and measured value. The [full removal experiment](results/functions-x5/returns/margins.tsv)
covers every active name in each learner, 97 at hour one and
115 at hour ten. At the end 66 appear directly in checked
answers. Another seven occur through callers. Restoring a
name gains at least one check in 42 comparisons, loses at
least one in 37, and passes the strict trial criterion in
30. Twenty-eight of the latter also save total service work.
Counts of gains from different removals can concern the same
answer. They cannot be added to estimate the benefit of the
whole library.

[The 22 newly active names](results/functions-x5/overview/names.tsv)
are all from after hour one. Sixteen occur in a checked answer
and six meet the strict criterion. These modest changes accompany
growth of the archives from 7,027 to 13,669 definitions and
of the number of checked stream solutions from 4,980 to
10,444. All eight learners already recovered 51/51 reference
functions and 61/61 on the catalog by hour one.

[Following each definition](results/functions-x5/path/names.tsv)
shows how this differs from the previous run. Of the 6,642
additional names, 6,532 were offered and 429 reached a vote.
Twenty-three were added at some point, and one was later lost.
The four `o` and `f` learners ended with exactly the same
active names and placements as at hour one. In `o36913` the
entire saving over hour one occurs without a change in
[placement or guards](results/functions-x5/path/deployment.tsv).

### Which layer accounts for service?

At ten hours the library alone gives 966 / 111. Restoring the
guidance saves 122.69M but gains 19 checks and loses 26.
Removing the route policy alone recovers one net check and
prevents three errors while spending 19.58M more. Removing guards
alone recovers six net checks at an extra 37.57M. The full model
with words disabled is identical in coverage, errors and price.
**There are no wake banks at all in final full service on this
population.** These [controls](results/functions-x5/functions/evaluation.tsv)
give no credit to the vocabulary for the measured saving.
The library alone also improves with time, from 955 / 117 to
966 / 111 with 59.35M cheaper service. The interval on that
saving includes zero.

The [visit costs](results/functions-x5/overview/visits.tsv)
show one place to look for a different return on learning.
Fourth attempts bought 4,041 correct stream solutions, including
twelve new names still deployed at the end, for 1.57T cells.
Fifth and sixth attempts together cost 1.42T, yielded 363
further correct solutions and left no new name active from those
attempts. This does not rule out their indirect effect on a
policy or a later abstraction.

## Is a good dependency a good search choice?

[This experiment](protocol.md#which-definitions-should-the-solver-be-allowed-to-call-directly)
splits an omission in two. Dropping a helper takes its callers
with it. Making it private keeps every authorized caller usable
and removes only the option of using the helper independently.
Undoing that restriction returns the usual solver.

Consider `disc00159` at hour ten in `l36913`. It tabulates a
function of the sequence, the element and its index.
`disc00590` calls it to add the index and subtract the first
element. On `transfer-00095` the previous solver without these
names misses. With the helper private it finds
`(disc01191 (disc00590 (disc00024 (disc00053 xs))))` for
3,921,724 fewer cells. The helper never occurs directly in a
checked answer on this release. [Three of four gains](results/interfaces/tables/changes.tsv)
from restoring the callers involve `disc00590`. Making the
helper directly callable buys no further answers.

I repeated the comparison on every active dependency in
these eight learners at hours one and ten. There were 50
such placements. There are [three comparisons of the same
questions](results/interfaces/tables/totals.tsv) per placement.
Each row below counts the 50 × 256 decisions together.
Positive savings include search and verification. Error change
is later minus earlier.

| Change | Checked gained / lost | Error change | Service saved M | Saved on shared successes M |
|---|---:|---:|---:|---:|
| Restore helper and all callers | 130 / 43 | −13 | 364.18 | 168.67 |
| Restore callers with a private helper | 45 / 32 | −2 | 96.01 | 49.05 |
| Make one helper private in the full library | 16 / 90 | +11 | −268.17 | −111.57 |

Of the 45 gains on restoring callers, 39 use a caller and six
change elsewhere in search. Those 45 decisions cover only 19
distinct questions from 12 recipes. Overlapping omissions
count some work several times. The *net* changes decompose
exactly, e.g. 364.18 − 268.17 = 96.01. Neither the sets of
gained answers nor the common-success costs are additive.

[Breaking this down by placement](results/interfaces/strata.tsv)
shows why suppressing unused names is a weak rule. Twenty-one
helpers are higher-order entries licensed for composition only.
None occurs directly in a checked answer. Hiding them one at a
time leaves every program and service price unchanged on 5,376
decisions and costs 488 cells to set up. Restoring just their
callers from an omission gains eleven checks and loses ten.
These are ground tasks. [Ordinary packed composition](../../v2/witness.lisp)
already screens out an operator needing a missing function
leaf, and a license for composition alone does not make that
name generally available for open calls.

**Hiding every dependency together hurts.** Across 16 releases
the solver goes from 1,909 checked and 225 wrong to 1,840 and
234. Eighteen gains and 87 losses cost an additional 253.96M
on 4,096 decisions, plus 440 cells for setup. No vocabulary was
active here. A changed word table cannot explain this effect.
All 16 unchanged-interface controls reproduce every deterministic
task field on the earlier solver. This [separation of permissions](contracts.md#contract-repairs)
is available for a caller to request. It is useful for measuring
what a dependency does. I left ordinary exposure unchanged.

## A grammar can rule out its own work

[Compare the same solver](protocol.md#which-productions-can-still-contribute-to-the-requested-output)
with and without one proof. In the packed search, a node is a
class of programs returning the same value on a selected observation.
It can serve as a child in many expressions. Suppose it returns a
sequence, we want an integer, and no production can consume a
sequence on any route to an integer. Every edge in that class is
irrelevant for this question, including every as yet unseen spelling.
This conclusion survives a change of examples. It depends on which
productions we permit and which answer we seek.

There is also a size argument. Give the result type the entire
allowance `m`. An operation of cost `p` with `n` arguments
can allow at most `m − p − (n − 1)` at any one of them,
since even a variable costs one. Propagate the largest allowance
at every type until nothing changes. Zero at a type means that
no positive size fits. Every complete tree induces a path of
inequalities from its root to each occurrence. The relaxation
keeps that path, including all repetitions of the same type or
operator. Filtering can only remove derivations. This proves
preservation of all complete trees within the original bound.

The implementation in the [typeOutside snapshot](versions) uses the concrete
signatures in a single private bank. The goal, operators, prices
and final size stay fixed between turns of a paced search.
It needs strict operators with positive integral weights and
charges per production, argument and lookup. The usual cost at
other children is often greater than one. This makes the proof
weaker but keeps it simple. Apply it again on a different task
using that task's own grammar. It confers no authority to
discard an operator from the library, a shared bank, or the
search for a different result.

### The evidence for that proof

* An [independent count](type-law.lisp) compared all subsets of
  nine operations, two price schedules, four goals, three leaf
  sets and seven size limits. The two languages have identical
  cardinality in 86,016 comparisons, including 24,704 empty
  cases. The unfiltered counts sum to 2,046,864 trees with
  repetitions across tests. In 4,096 actual searches the answer,
  status and selected rows agreed byte for byte.
* A [profiler](type-context.lisp) computed stronger lower bounds,
  using minimum achievable tree sizes at sibling positions.
  Every first-row evaluation it flagged on the two validation
  sets had no path to the requested type. The tighter size
  calculation added none. Measure the cheaper proof in operation
  with that profiler removed.

Here is the [standalone bank](results/type-context/validation.tsv)
at a 1.25M allowance, 192 validation tasks per first-hour
dictionary, eight dictionaries per population. Counts of checks
include repeated use of the same task with different dictionaries.

| Population | Checked before and after | Prior cells | With proof | Saved on common checks | Cutoff became completed miss |
|---|---:|---:|---:|---:|---:|
| Function compositions | 52 | 460,504,020 | 459,582,337 | −3,175 | 0 |
| Ground specializations | 186 | 1,654,543,982 | 1,056,610,684 | −11,134 | 458 |

No program, selected row list or verdict changed. On 512
specializations **no buildable production could reach the
answer type**. Search there went from 597,971,327 cells to 24,200,
and from 23,296,885 candidates to zero. The extra checks cost
13,829 cells on the other 1,024. A complete negative search
applies only to that bank under its limits. The supervisor can
spend the remaining budget looking for an answer elsewhere.

### What happens to the released budget?

Freeze the eight `syntaxLoop` agendas at the first hour and
replay their complete policy at 5M per service task. Use
`namedLiterals` as control. [Every deterministic field](results/type-context/frozen/baseline.tsv)
that it shares with the original release agrees. The other
consumer, `typeOutside`, differs from that control only in
`forest.lisp`. The [full comparison](results/type-context/frozen/comparisons.tsv)
has 2,304 decisions. Both versions gave 591 checked, eight
wrong and 1,705 misses with the very same programs. Costs
include verification.

| What is charged | Prior cells | With proof | Saved |
|---|---:|---:|---:|
| Witness route | 2,662,474,426 | 1,725,339,410 | 937,135,016 |
| Everything else in service | 6,987,548,612 | 7,904,697,629 | −917,149,017 |
| Total | 9,650,023,038 | 9,630,037,039 | **19,985,999** |

[Every one of the 16 cheaper decisions](results/type-context/frozen/prices.tsv)
used recipe 124. Accounting by decision hides the dependence
among the eight learners and two input laws. Resampling the
144 pairs of tasks together across all eight learners gives a
[95% interval](results/type-context/frozen/resampling.tsv) of
**−15,344 to 59,984,531** cells saved. The original score gives
a saving of 9,987,159 on common checks. Whether we should call
that a saving on correct answers has a precise answer here.

### When a wider test is easier

Let `M` be the maximum of the input sequence and initial
value. Recipe 124 wants `max(M, M mod 3)`. All eight full
solvers returned `M`. Every nonnegative maximum hides the
difference. Longer sequences can make this more likely even
as we widen the input range. The ordinary test finds an error
at initial value −6 and sequence `[−6, −6, −4]`. The expected
answer is 2 and the program gives −4. It passes all 200 held
rows on the longer inputs. A constant sequence of eight −2s
with seed −2 gives the same counterexample in the longer
domain as two −2s do in the shorter one. The required answer
is 1, the returned answer −2.

I added a [retrospective check](protocol.md#can-a-shift-in-the-input-law-conceal-a-wrong-answer)
after seeing this effect. Retain every original error. Evaluate
each accepted answer on its paired task, then on the extra
cases for its recipe, 90,300 cases across 144 recipes. The latter include every short sequence
of length two and three over five values, and every repeated
pair at length eight, crossing each with all five starting
values when needed. There are 95 overlaps with ordinary
demonstrations and 580 with ordinary held rows, none with
either longer sample. This check has its own judge. No answer
or label flows back to search.

Two more errors come from **one shared computation** in
`b71317`. [Look up the returned programs](results/specialized-stress/original/counterexamples.tsv)
for tasks 68 and 77 on the ordinary distribution. Both apply
two scans whose updates ignore the incoming accumulator. In
the dictionary `disc00447` implements `A(x) = x − 2 + (x mod 3)`.
`disc00594` implements `B(x) = (x mod 2) − max(1,x)`.
On each element both programs compute

```text
C(x) = B(A(B(A(A(A(A(x)))))))
```

Task 68 returns `x − A(C(x))`. Its teacher returns
`x − ((x mod 2) − 2)`. Task 77 returns `C(x) + 2`. Its
teacher returns `((x + 1) mod 2) + 1`. The subtraction in
68 uses `disc00046` on inputs of equal length. Its length
calculation keeps exactly that length. On every integer from
−6 to 6, `C` is 0 on evens and −1 on odds. This explains
how both programs can pass **every** ordinary input.
At 9, `C` is 0. The first program returns 11 instead of
10. The second returns 2 instead of 1. The recorded shifted
failures include 9 in the first case and 15 in the second.
The small exhaustive panel alone misses both.

Both [rejudged consumers](results/specialized-stress/price-fixed/prices.tsv)
have 581 checked and 18 wrong. Among the remaining common
successes, 189 became dearer and **none** became cheaper.
The [partition by verdict](results/specialized-stress/price-fixed/classes.tsv)
puts 9,998,840 saved on known errors and another 9,998,754
on errors the original score missed. Work on common successes
**increased by 11,595**. The total service saving is real.
Here it measures the price of reaching a wrong answer.

This proof is useful for closing a class of impossible searches.
It does not establish that a different route will use the
released work productively. Nor does equality of complete
tree sets guarantee identical results at a cutoff. The
scheduler can spend its time differently. Candidate count
enters the evidence price. An interruption in a discarded
call can disappear. The [new training comparison](protocol.md#does-a-proof-about-the-search-grammar-change-what-gets-learned)
gives these possibilities room to affect later learning.
